pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "linux_commands.js" as LinuxCommands
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

Item {
    id: root
    property real padding: 4
    implicitWidth: QsWindow?.window?.screen.width * 0.76 ?? 0
    implicitHeight: QsWindow?.window?.screen.height * 0.72 ?? 0

    property string searchQuery: ""
    property bool settingsOpen: false
    property bool addDialogOpen: false
    property string lastCopiedCmd: ""

    property bool moveDialogOpen: false
    property int moveTargetIndex: -1
    property string moveCurrentCategory: ""
    property string moveCommandText: ""
    property string moveError: ""

    property bool importPathDialogOpen: false
    property bool importResultDialogOpen: false
    property bool importErrorsExpanded: false
    property string importTopError: ""
    property int importAddedCount: 0
    property int importSkippedCount: 0
    property int importInvalidCount: 0
    property var importErrors: []
    property bool formatHelpDialogOpen: false
    property bool exampleCopied: false

    function startImportFlow() {
        GlobalStates.filePickerOpen = true;
        pickImportFileProc.running = false;
        pickImportFileProc.running = true;
    }

    function importFromPath(rawPath) {
        const trimmed = (rawPath || "").trim();
        if (trimmed.length === 0) return;
        readImportFileProc.targetPath = trimmed;
        readImportFileProc.running = false;
        readImportFileProc.running = true;
    }

    function showImportError(msg) {
        root.importTopError = msg;
        root.importAddedCount = 0;
        root.importSkippedCount = 0;
        root.importInvalidCount = 0;
        root.importErrors = [];
        root.importErrorsExpanded = false;
        root.importResultDialogOpen = true;
    }

    function processImportedJson(rawText) {
        let parsed;
        try {
            parsed = JSON.parse(rawText);
        } catch (e) {
            root.showImportError(Translation.tr("Invalid JSON: %1").arg(String(e)));
            return;
        }

        if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) {
            root.showImportError(Translation.tr("Top-level value must be a JSON object"));
            return;
        }

        let version = 1;
        if (parsed.version !== undefined) {
            if (typeof parsed.version !== "number" || !Number.isInteger(parsed.version) || parsed.version < 1) {
                root.showImportError(Translation.tr("version: must be a positive integer"));
                return;
            }
            if (parsed.version > 1) {
                root.showImportError(Translation.tr("Unsupported version %1 (max supported: 1)").arg(parsed.version));
                return;
            }
            version = parsed.version;
        }

        if (!Array.isArray(parsed.commands)) {
            root.showImportError(Translation.tr("commands: must be an array of 1–500 items"));
            return;
        }
        if (parsed.commands.length < 1 || parsed.commands.length > 500) {
            root.showImportError(Translation.tr("commands: array must contain between 1 and 500 items (got %1)").arg(parsed.commands.length));
            return;
        }

        const errs = [];
        const toAdd = [];
        const batchExtraCats = [];
        const batchSeen = {};
        let skipped = 0;
        let invalid = 0;

        for (let i = 0; i < parsed.commands.length; i++) {
            const item = parsed.commands[i];
            const prefix = `commands[${i}]`;
            if (!item || typeof item !== "object" || Array.isArray(item)) {
                invalid++;
                if (errs.length < 10) errs.push(`${prefix}: must be an object`);
                continue;
            }

            if (typeof item.command !== "string") {
                invalid++;
                if (errs.length < 10) errs.push(`${prefix}.command: must be a non-empty string`);
                continue;
            }
            const cmdTrimmed = item.command.trim();
            if (cmdTrimmed.length === 0) {
                invalid++;
                if (errs.length < 10) errs.push(`${prefix}.command: must be a non-empty string`);
                continue;
            }
            if (cmdTrimmed.indexOf("\n") !== -1 || cmdTrimmed.indexOf("\r") !== -1) {
                invalid++;
                if (errs.length < 10) errs.push(`${prefix}.command: must not contain newline characters`);
                continue;
            }
            if (cmdTrimmed.length > 500) {
                invalid++;
                if (errs.length < 10) errs.push(`${prefix}.command: exceeds 500 character limit`);
                continue;
            }

            let desc = "";
            if (item.description !== undefined && item.description !== null) {
                if (typeof item.description !== "string") {
                    invalid++;
                    if (errs.length < 10) errs.push(`${prefix}.description: must be a string`);
                    continue;
                }
                if (item.description.length > 200) {
                    invalid++;
                    if (errs.length < 10) errs.push(`${prefix}.description: exceeds 200 character limit`);
                    continue;
                }
                desc = item.description.trim();
            }

            let rawCat = "";
            if (item.category !== undefined && item.category !== null) {
                if (typeof item.category !== "string") {
                    invalid++;
                    if (errs.length < 10) errs.push(`${prefix}.category: must be a string`);
                    continue;
                }
                rawCat = item.category.trim();
                if (rawCat.length > 40) {
                    invalid++;
                    if (errs.length < 10) errs.push(`${prefix}.category: exceeds 40 character limit`);
                    continue;
                }
            }

            const resolvedCat = root.resolveCategory(rawCat, batchExtraCats);
            if (resolvedCat !== root.savedCommandsCategory &&
                !root.builtinCategoryNames.includes(resolvedCat) &&
                !root.userCategoryNames.includes(resolvedCat) &&
                !batchExtraCats.includes(resolvedCat)) {
                batchExtraCats.push(resolvedCat);
            }

            const batchKey = resolvedCat + "\n" + cmdTrimmed;
            if (root.hasDuplicateInCategory(cmdTrimmed, resolvedCat, -1) || batchSeen[batchKey]) {
                skipped++;
                continue;
            }
            batchSeen[batchKey] = true;

            const storedCat = (resolvedCat === root.savedCommandsCategory) ? "" : resolvedCat;
            toAdd.push({
                cmd: cmdTrimmed,
                desc: desc,
                category: storedCat
            });
        }

        if (toAdd.length > 0) {
            Config.options.cheatsheet.commands.customCommands = [...root.customCommands, ...toAdd];
        }

        root.importTopError = "";
        root.importAddedCount = toAdd.length;
        root.importSkippedCount = skipped;
        root.importInvalidCount = invalid;
        root.importErrors = errs;
        root.importErrorsExpanded = false;
        root.importResultDialogOpen = true;
    }

    Process {
        id: pickImportFileProc
        command: ["bash", "-c",
            "if command -v kdialog &>/dev/null; then " +
            "kdialog --geometry 900x600 --getopenfilename \"$HOME\" \"*.json|JSON Files\" --title \"Import Commands JSON\"; " +
            "elif command -v zenity &>/dev/null; then " +
            "zenity --file-selection --title=\"Import Commands JSON\" --file-filter=\"JSON Files | *.json\"; " +
            "else echo \"__NO_PICKER__\"; fi"
        ]
        stdout: StdioCollector {
            id: pickImportStdout
            onStreamFinished: {
                GlobalStates.filePickerOpen = false;
                const chosen = pickImportStdout.text.trim();
                if (chosen === "__NO_PICKER__") {
                    root.importPathDialogOpen = true;
                } else if (chosen.length > 0) {
                    root.importFromPath(chosen);
                }
            }
        }
        onExited: (exitCode) => {
            GlobalStates.filePickerOpen = false;
        }
    }

    Process {
        id: readImportFileProc
        property string targetPath: ""
        command: ["python3", "-c",
            "import os, sys\n" +
            "p = os.path.expanduser(sys.argv[1])\n" +
            "if not os.path.isfile(p):\n" +
            "    print('__ERR__:File not found: ' + p)\n" +
            "    sys.exit(0)\n" +
            "if os.path.getsize(p) > 1048576:\n" +
            "    print('__ERR__:File exceeds 1 MB size limit')\n" +
            "    sys.exit(0)\n" +
            "try:\n" +
            "    with open(p, 'r', encoding='utf-8') as f:\n" +
            "        sys.stdout.write(f.read())\n" +
            "except Exception as e:\n" +
            "    print('__ERR__:Could not read file: ' + str(e))\n",
            readImportFileProc.targetPath
        ]
        stdout: StdioCollector {
            id: readImportStdout
            onStreamFinished: {
                const raw = readImportStdout.text;
                if (raw.startsWith("__ERR__:")) {
                    root.showImportError(raw.slice(8).trim());
                } else if (raw.length === 0) {
                    root.showImportError(Translation.tr("File is empty"));
                } else {
                    root.processImportedJson(raw);
                }
            }
        }
    }

    function openMoveDialog(customIndex) {
        if (customIndex < 0 || customIndex >= root.customCommands.length) return;
        const entry = root.customCommands[customIndex];
        root.moveTargetIndex = customIndex;
        root.moveCurrentCategory = root.resolveCategory(entry?.category);
        root.moveCommandText = entry?.cmd ?? "";
        root.moveError = "";
        root.moveDialogOpen = true;
    }

    function submitMove(targetCategory) {
        const res = root.moveCustomCommand(root.moveTargetIndex, targetCategory);
        if (res.ok) {
            root.moveDialogOpen = false;
            root.moveError = "";
        } else {
            root.moveError = res.error || Translation.tr("Could not move command");
        }
    }

    readonly property bool showDescriptions: Config.options?.cheatsheet?.commands?.showDescriptions ?? true
    readonly property bool compactMode: Config.options?.cheatsheet?.commands?.compactMode ?? false
    readonly property int commandFontSize: Config.options?.cheatsheet?.commands?.fontSize ?? Appearance.font.pixelSize.smaller
    readonly property var customCommands: Config.options?.cheatsheet?.commands?.customCommands ?? []

    readonly property string savedCommandsCategory: "Saved Commands"
    readonly property string exampleJson: JSON.stringify({
        version: 1,
        commands: [
            { command: "docker ps -a", description: "List all containers", category: "Docker" },
            { command: "ip -br a", description: "Show network interfaces", category: "Networking" },
            { command: "echo hello" }
        ]
    }, null, 2)

    readonly property var builtinCategoryNames: {
        const cats = LinuxCommands.categories || [];
        return cats.map(c => c.name);
    }

    readonly property var userCategoryNames: {
        const seen = {};
        const names = [];
        for (let i = 0; i < root.customCommands.length; i++) {
            const entry = root.customCommands[i];
            if (!entry || !entry.cmd) continue;
            const raw = (entry.category || "").trim();
            if (raw.length === 0) continue;
            const low = raw.toLowerCase();
            if (low === root.savedCommandsCategory.toLowerCase()) continue;
            if (root.builtinCategoryNames.some(b => b.toLowerCase() === low)) continue;
            if (!seen[low]) {
                seen[low] = true;
                names.push(raw);
            }
        }
        return names;
    }

    function resolveCategory(rawCategory, extraUserNames) {
        const trimmed = (rawCategory || "").trim();
        if (trimmed.length === 0) return root.savedCommandsCategory;
        const low = trimmed.toLowerCase();
        if (low === root.savedCommandsCategory.toLowerCase()) return root.savedCommandsCategory;
        for (let i = 0; i < root.builtinCategoryNames.length; i++) {
            if (root.builtinCategoryNames[i].toLowerCase() === low) {
                return root.builtinCategoryNames[i];
            }
        }
        for (let i = 0; i < root.userCategoryNames.length; i++) {
            if (root.userCategoryNames[i].toLowerCase() === low) {
                return root.userCategoryNames[i];
            }
        }
        if (extraUserNames) {
            for (let i = 0; i < extraUserNames.length; i++) {
                if (extraUserNames[i].toLowerCase() === low) {
                    return extraUserNames[i];
                }
            }
        }
        return trimmed;
    }

    function hasDuplicateInCategory(cmdText, resolvedCategory, excludeCustomIndex) {
        for (let i = 0; i < root.customCommands.length; i++) {
            if (i === excludeCustomIndex) continue;
            const entry = root.customCommands[i];
            if (!entry || !entry.cmd) continue;
            if (entry.cmd === cmdText && root.resolveCategory(entry.category) === resolvedCategory) {
                return true;
            }
        }
        const builtin = LinuxCommands.categories || [];
        for (let i = 0; i < builtin.length; i++) {
            if (builtin[i].name === resolvedCategory) {
                const cmds = builtin[i].commands || [];
                for (let j = 0; j < cmds.length; j++) {
                    if (cmds[j].cmd === cmdText) return true;
                }
            }
        }
        return false;
    }

    function addCustomCommand(cmd, desc, category) {
        const trimmedCmd = (cmd || "").trim();
        if (trimmedCmd.length === 0) return;
        const trimmedDesc = (desc || "").trim();
        const resolvedCat = root.resolveCategory(category);
        const storedCat = (resolvedCat === root.savedCommandsCategory) ? "" : resolvedCat;
        const next = [...root.customCommands, {
            cmd: trimmedCmd,
            desc: trimmedDesc,
            category: storedCat
        }];
        Config.options.cheatsheet.commands.customCommands = next;
    }

    function moveCustomCommand(customIndex, targetCategory) {
        if (customIndex < 0 || customIndex >= root.customCommands.length) {
            return { ok: false, error: Translation.tr("Command not found") };
        }
        const entry = root.customCommands[customIndex];
        const resolvedCat = root.resolveCategory(targetCategory);
        if (root.hasDuplicateInCategory(entry.cmd, resolvedCat, customIndex)) {
            return { ok: false, error: Translation.tr("An identical command already exists in %1").arg(resolvedCat) };
        }
        const storedCat = (resolvedCat === root.savedCommandsCategory) ? "" : resolvedCat;
        const next = [...root.customCommands];
        next[customIndex] = {
            cmd: entry.cmd,
            desc: entry.desc || "",
            category: storedCat
        };
        Config.options.cheatsheet.commands.customCommands = next;
        return { ok: true };
    }

    function removeCustomCommand(customIndex) {
        if (customIndex < 0 || customIndex >= root.customCommands.length) return;
        const next = [...root.customCommands];
        next.splice(customIndex, 1);
        Config.options.cheatsheet.commands.customCommands = next;
    }

    readonly property var allCategories: {
        const customByCat = {};
        const userOrder = [];
        for (let i = 0; i < root.customCommands.length; i++) {
            const entry = root.customCommands[i];
            if (!entry || !entry.cmd) continue;
            const catName = root.resolveCategory(entry.category);
            if (!customByCat[catName]) {
                customByCat[catName] = [];
                if (catName !== root.savedCommandsCategory && !root.builtinCategoryNames.includes(catName)) {
                    userOrder.push(catName);
                }
            }
            customByCat[catName].push({
                cmd: entry.cmd,
                desc: entry.desc || "",
                isCustom: true,
                customIndex: i,
                category: catName
            });
        }
        const out = [];
        if (customByCat[root.savedCommandsCategory] && customByCat[root.savedCommandsCategory].length > 0) {
            out.push({ name: Translation.tr("Saved Commands"), rawName: root.savedCommandsCategory, commands: customByCat[root.savedCommandsCategory] });
        }
        for (let i = 0; i < userOrder.length; i++) {
            const name = userOrder[i];
            out.push({ name: name, rawName: name, commands: customByCat[name] });
        }
        const builtin = LinuxCommands.categories || [];
        for (let i = 0; i < builtin.length; i++) {
            const bCat = builtin[i];
            const extra = customByCat[bCat.name] || [];
            out.push({
                name: bCat.name,
                rawName: bCat.name,
                commands: extra.length > 0 ? [...bCat.commands, ...extra] : bCat.commands
            });
        }
        return out;
    }

    readonly property var filteredCategories: {
        const q = root.searchQuery.trim().toLowerCase();
        const raw = root.allCategories;
        if (q.length === 0) return raw;
        const out = [];
        for (let i = 0; i < raw.length; i++) {
            const cat = raw[i];
            const catMatches = cat.name.toLowerCase().includes(q);
            const items = catMatches
                ? cat.commands
                : cat.commands.filter(item =>
                    item.cmd.toLowerCase().includes(q) ||
                    item.desc.toLowerCase().includes(q)
                );
            if (items.length > 0) {
                out.push({ name: cat.name, commands: items });
            }
        }
        return out;
    }

    readonly property int columnCount: Math.max(1, Math.min(3, Math.floor((flickable.width + 24) / 380)))

    readonly property var columnData: {
        const cats = [...filteredCategories];
        const numCols = Math.max(1, columnCount);
        const cols = [];
        const heights = [];
        for (let i = 0; i < numCols; i++) {
            cols.push([]);
            heights.push(0);
        }
        for (let i = 0; i < cats.length; i++) {
            let minCol = 0;
            for (let c = 1; c < numCols; c++) {
                if (heights[c] < heights[minCol]) minCol = c;
            }
            cols[minCol].push(cats[i]);
            heights[minCol] += cats[i].commands.length + 2;
        }
        return cols;
    }

    Timer {
        id: copiedResetTimer
        interval: 1500
        repeat: false
        onTriggered: root.lastCopiedCmd = ""
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.rounding.small
        spacing: 10

        // Top toolbar: search filter + per-tab settings toggle
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: Appearance.rounding.full
                color: Appearance.colors.colLayer1
                border.width: 1
                border.color: searchInput.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    spacing: 8

                    MaterialSymbol {
                        text: "search"
                        iconSize: 18
                        color: Appearance.colors.colSubtext
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: Appearance.colors.colOnLayer1
                        font.family: Appearance.font.family.main
                        font.pixelSize: Appearance.font.pixelSize.small
                        selectByMouse: true
                        clip: true
                        text: root.searchQuery
                        onTextChanged: root.searchQuery = text

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Translation.tr("Filter Linux commands or descriptions...")
                            color: Appearance.colors.colSubtext
                            font: parent.font
                            visible: parent.text.length === 0
                        }
                    }

                    RippleButton {
                        visible: root.searchQuery.length > 0
                        implicitWidth: 26
                        implicitHeight: 26
                        buttonRadius: Appearance.rounding.full
                        onClicked: {
                            searchInput.text = "";
                            root.searchQuery = "";
                        }
                        contentItem: MaterialSymbol {
                            anchors.centerIn: parent
                            text: "close"
                            iconSize: 16
                            color: Appearance.colors.colSubtext
                        }
                    }
                }
            }

            RippleButton {
                id: addCmdBtn
                implicitHeight: 36
                implicitWidth: addCmdRow.implicitWidth + 20
                buttonRadius: Appearance.rounding.full
                toggled: root.addDialogOpen
                colBackground: Appearance.colors.colPrimaryContainer
                colBackgroundHover: Appearance.colors.colPrimaryContainerHover
                colBackgroundToggled: Appearance.colors.colPrimary
                colBackgroundToggledHover: Appearance.colors.colPrimaryHover
                onClicked: {
                    root.addDialogOpen = !root.addDialogOpen;
                    if (root.addDialogOpen) {
                        newCmdInput.forceActiveFocus();
                    }
                }

                StyledToolTip {
                    text: Translation.tr("Save a custom command")
                }

                contentItem: RowLayout {
                    id: addCmdRow
                    anchors.centerIn: parent
                    spacing: 6
                    MaterialSymbol {
                        text: root.addDialogOpen ? "close" : "add"
                        iconSize: 18
                        color: root.addDialogOpen ? Appearance.colors.colOnPrimary : Appearance.colors.colOnPrimaryContainer
                    }
                    StyledText {
                        text: Translation.tr("Add command")
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.Medium
                        color: root.addDialogOpen ? Appearance.colors.colOnPrimary : Appearance.colors.colOnPrimaryContainer
                    }
                }
            }

            RippleButton {
                id: importCmdBtn
                implicitHeight: 36
                implicitWidth: importCmdRow.implicitWidth + 20
                buttonRadius: Appearance.rounding.full
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colLayer1Hover
                onClicked: root.startImportFlow()

                StyledToolTip {
                    text: Translation.tr("Import commands from JSON")
                }

                contentItem: RowLayout {
                    id: importCmdRow
                    anchors.centerIn: parent
                    spacing: 6
                    MaterialSymbol {
                        text: "upload_file"
                        iconSize: 18
                        color: Appearance.colors.colOnLayer1
                    }
                    StyledText {
                        text: Translation.tr("Import")
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.Medium
                        color: Appearance.colors.colOnLayer1
                    }
                }
            }

            RippleButton {
                id: formatHelpBtn
                implicitWidth: 36
                implicitHeight: 36
                padding: 0
                buttonRadius: Appearance.rounding.full
                toggled: root.formatHelpDialogOpen
                colBackground: Appearance.colors.colLayer1
                colBackgroundToggled: Appearance.colors.colSecondaryContainer
                colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                onClicked: {
                    root.exampleCopied = false;
                    root.formatHelpDialogOpen = true;
                }

                StyledToolTip {
                    text: Translation.tr("JSON format")
                }

                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "help"
                    iconSize: 18
                    color: root.formatHelpDialogOpen ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                }
            }

            RippleButton {
                id: tabSettingsBtn
                implicitWidth: 36
                implicitHeight: 36
                buttonRadius: Appearance.rounding.full
                toggled: root.settingsOpen
                colBackground: Appearance.colors.colLayer1
                colBackgroundToggled: Appearance.colors.colSecondaryContainer
                colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                onClicked: root.settingsOpen = !root.settingsOpen

                StyledToolTip {
                    text: Translation.tr("Commands tab settings")
                }

                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    text: "tune"
                    iconSize: 18
                    color: root.settingsOpen ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                }
            }
        }

        // Add custom command card
        Rectangle {
            visible: root.addDialogOpen
            Layout.fillWidth: true
            implicitHeight: addCmdGrid.implicitHeight + 20
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer1
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            RowLayout {
                id: addCmdGrid
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 220
                    implicitHeight: 34
                    radius: Appearance.rounding.small
                    color: Appearance.colors.colLayer2
                    border.width: 1
                    border.color: newCmdInput.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                    TextInput {
                        id: newCmdInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: Appearance.colors.colOnLayer1
                        font.family: Appearance.font.family.monospace
                        font.pixelSize: Appearance.font.pixelSize.small
                        selectByMouse: true
                        clip: true
                        Keys.onReturnPressed: saveCmdBtn.clicked()
                        Keys.onEnterPressed: saveCmdBtn.clicked()

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Translation.tr("Command (e.g. git status)")
                            color: Appearance.colors.colSubtext
                            font: parent.font
                            visible: parent.text.length === 0
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Appearance.rounding.small
                    color: Appearance.colors.colLayer2
                    border.width: 1
                    border.color: newDescInput.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                    TextInput {
                        id: newDescInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: Appearance.colors.colOnLayer1
                        font.family: Appearance.font.family.main
                        font.pixelSize: Appearance.font.pixelSize.small
                        selectByMouse: true
                        clip: true
                        Keys.onReturnPressed: saveCmdBtn.clicked()
                        Keys.onEnterPressed: saveCmdBtn.clicked()

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Translation.tr("Description (optional)")
                            color: Appearance.colors.colSubtext
                            font: parent.font
                            visible: parent.text.length === 0
                        }
                    }
                }

                RippleButton {
                    id: saveCmdBtn
                    implicitHeight: 34
                    implicitWidth: saveCmdLabel.implicitWidth + 24
                    buttonRadius: Appearance.rounding.small
                    enabled: newCmdInput.text.trim().length > 0
                    colBackground: enabled ? Appearance.colors.colPrimary : Appearance.colors.colLayer2
                    colBackgroundHover: enabled ? Appearance.colors.colPrimaryHover : Appearance.colors.colLayer2
                    onClicked: {
                        if (newCmdInput.text.trim().length === 0) return;
                        root.addCustomCommand(newCmdInput.text, newDescInput.text, "");
                        newCmdInput.text = "";
                        newDescInput.text = "";
                        root.addDialogOpen = false;
                    }

                    contentItem: StyledText {
                        id: saveCmdLabel
                        anchors.centerIn: parent
                        text: Translation.tr("Save")
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.Medium
                        color: saveCmdBtn.enabled ? Appearance.colors.colOnPrimary : Appearance.colors.colSubtext
                    }
                }
            }
        }

        // Per-tab settings card
        Rectangle {
            visible: root.settingsOpen
            Layout.fillWidth: true
            implicitHeight: settingsGrid.implicitHeight + 20
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer1
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            RowLayout {
                id: settingsGrid
                anchors.fill: parent
                anchors.margins: 10
                spacing: 16

                ConfigSwitch {
                    buttonIcon: "notes"
                    text: Translation.tr("Show descriptions")
                    checked: Config.options.cheatsheet.commands.showDescriptions
                    onCheckedChanged: Config.options.cheatsheet.commands.showDescriptions = checked
                }

                ConfigSwitch {
                    buttonIcon: "density_small"
                    text: Translation.tr("Compact layout")
                    checked: Config.options.cheatsheet.commands.compactMode
                    onCheckedChanged: Config.options.cheatsheet.commands.compactMode = checked
                }

                ConfigSpinBox {
                    text: Translation.tr("Font size")
                    value: Config.options.cheatsheet.commands.fontSize
                    from: 9
                    to: 22
                    stepSize: 1
                    onValueChanged: Config.options.cheatsheet.commands.fontSize = value
                }

                Item { Layout.fillWidth: true }
            }
        }

        // Commands grid
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            StyledFlickable {
                id: flickable
                clip: true
                anchors.fill: parent
                flickableDirection: Flickable.VerticalFlick
                contentWidth: width
                contentHeight: columnsRow.implicitHeight + Appearance.rounding.small * 2

                Row {
                    id: columnsRow
                    width: flickable.width
                    spacing: 20

                    Repeater {
                        model: root.columnCount

                        Column {
                            id: colItem
                            required property int index
                            property real availableWidth: flickable.width - (columnsRow.spacing * (root.columnCount - 1))
                            width: Math.floor(availableWidth / root.columnCount)
                            spacing: root.compactMode ? 14 : 22

                            readonly property var categories: (root.columnData && root.columnData[index]) ? root.columnData[index] : []

                            Repeater {
                                model: colItem.categories

                                Column {
                                    id: catCol
                                    required property var modelData
                                    width: colItem.width
                                    spacing: root.compactMode ? 4 : 7

                                    StyledText {
                                        text: catCol.modelData.name
                                        textFormat: Text.PlainText
                                        font.pixelSize: Appearance.font.pixelSize.title
                                        font.weight: Font.DemiBold
                                        color: Appearance.colors.colOnLayer0
                                    }

                                    Repeater {
                                        model: catCol.modelData.commands

                                        RippleButton {
                                            id: cmdBtn
                                            required property var modelData
                                            width: catCol.width
                                            implicitHeight: cmdRow.implicitHeight + (root.compactMode ? 6 : 10)
                                            buttonRadius: Appearance.rounding.small
                                            colBackground: "transparent"
                                            colBackgroundHover: Appearance.colors.colLayer1Hover
                                            colRipple: Appearance.colors.colLayer1Active

                                            onClicked: {
                                                Quickshell.clipboardText = cmdBtn.modelData.cmd;
                                                root.lastCopiedCmd = cmdBtn.modelData.cmd;
                                                copiedResetTimer.restart();
                                            }

                                            contentItem: RowLayout {
                                                id: cmdRow
                                                anchors.fill: parent
                                                anchors.leftMargin: 6
                                                anchors.rightMargin: 6
                                                spacing: 10

                                                Rectangle {
                                                    Layout.alignment: Qt.AlignVCenter
                                                    Layout.maximumWidth: (root.showDescriptions && cmdBtn.modelData.desc.length > 0)
                                                        ? Math.max(120, Math.floor(cmdRow.width * 0.55))
                                                        : Math.max(120, cmdRow.width - ((root.settingsOpen && cmdBtn.modelData.isCustom) ? 92 : 34))
                                                    implicitWidth: Math.min(cmdText.implicitWidth + 12, Layout.maximumWidth)
                                                    implicitHeight: cmdText.implicitHeight + 6
                                                    radius: Appearance.rounding.verysmall
                                                    color: Appearance.colors.colLayer2
                                                    border.width: 1
                                                    border.color: Appearance.colors.colLayer0Border

                                                    StyledText {
                                                        id: cmdText
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.leftMargin: 6
                                                        anchors.rightMargin: 6
                                                        elide: Text.ElideRight
                                                        textFormat: Text.PlainText
                                                        font.family: Appearance.font.family.monospace
                                                        font.pixelSize: root.commandFontSize
                                                        color: Appearance.colors.colPrimary
                                                        text: cmdBtn.modelData.cmd
                                                    }
                                                }

                                                StyledText {
                                                    visible: root.showDescriptions
                                                    Layout.fillWidth: true
                                                    Layout.minimumWidth: 0
                                                    Layout.alignment: Qt.AlignVCenter
                                                    wrapMode: Text.Wrap
                                                    maximumLineCount: 2
                                                    textFormat: Text.PlainText
                                                    font.pixelSize: root.commandFontSize
                                                    color: Appearance.colors.colOnLayer0
                                                    elide: Text.ElideRight
                                                    text: cmdBtn.modelData.desc
                                                }

                                                Item {
                                                    visible: !root.showDescriptions
                                                    Layout.fillWidth: true
                                                }

                                                RippleButton {
                                                    visible: root.settingsOpen && !!(cmdBtn.modelData.isCustom)
                                                    Layout.alignment: Qt.AlignVCenter
                                                    implicitWidth: 24
                                                    implicitHeight: 24
                                                    padding: 0
                                                    buttonRadius: Appearance.rounding.full
                                                    colBackground: "transparent"
                                                    colBackgroundHover: Appearance.colors.colSecondaryContainer
                                                    opacity: (cmdBtn.hovered || hovered) ? 1 : 0.45
                                                    onClicked: root.openMoveDialog(cmdBtn.modelData.customIndex)
                                                    StyledToolTip {
                                                        text: Translation.tr("Move command")
                                                    }
                                                    contentItem: MaterialSymbol {
                                                        anchors.centerIn: parent
                                                        horizontalAlignment: Text.AlignHCenter
                                                        verticalAlignment: Text.AlignVCenter
                                                        text: "drive_file_move"
                                                        iconSize: 14
                                                        color: parent.hovered ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colSubtext
                                                    }
                                                }

                                                RippleButton {
                                                    visible: root.settingsOpen && !!(cmdBtn.modelData.isCustom)
                                                    Layout.alignment: Qt.AlignVCenter
                                                    implicitWidth: 24
                                                    implicitHeight: 24
                                                    padding: 0
                                                    buttonRadius: Appearance.rounding.full
                                                    colBackground: "transparent"
                                                    colBackgroundHover: Appearance.colors.colErrorContainer
                                                    opacity: (cmdBtn.hovered || hovered) ? 1 : 0.45
                                                    onClicked: root.removeCustomCommand(cmdBtn.modelData.customIndex)
                                                    StyledToolTip {
                                                        text: Translation.tr("Delete saved command")
                                                    }
                                                    contentItem: MaterialSymbol {
                                                        anchors.centerIn: parent
                                                        horizontalAlignment: Text.AlignHCenter
                                                        verticalAlignment: Text.AlignVCenter
                                                        text: "delete"
                                                        iconSize: 14
                                                        color: parent.hovered ? Appearance.colors.colOnErrorContainer : Appearance.colors.colSubtext
                                                    }
                                                }

                                                MaterialSymbol {
                                                    Layout.alignment: Qt.AlignVCenter
                                                    text: root.lastCopiedCmd === cmdBtn.modelData.cmd ? "check" : "content_copy"
                                                    iconSize: 15
                                                    color: root.lastCopiedCmd === cmdBtn.modelData.cmd ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                                                    opacity: (cmdBtn.hovered || root.lastCopiedCmd === cmdBtn.modelData.cmd) ? 1 : 0.35
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            ScrollEdgeFade {
                target: flickable
                vertical: true
                color: Appearance.colors.colLayer0Base
            }
        }
    }

    // Move command dialog (fresh instance via Loader on every open)
    Loader {
        id: moveDialogLoader
        anchors.fill: parent
        active: root.moveDialogOpen
        z: 50
        sourceComponent: WindowDialog {
            id: moveDlg
            show: true
            backgroundWidth: 400
            onDismiss: root.moveDialogOpen = false

            WindowDialogTitle {
                text: Translation.tr("Move command")
            }

            StyledText {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                font.family: Appearance.font.family.monospace
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colPrimary
                elide: Text.ElideRight
                text: root.moveCommandText
            }

            StyledText {
                visible: root.moveError.length > 0
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colError
                text: root.moveError
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(240, catChoiceCol.implicitHeight)
                clip: true
                contentWidth: width
                contentHeight: catChoiceCol.implicitHeight
                flickableDirection: Flickable.VerticalFlick

                ColumnLayout {
                    id: catChoiceCol
                    width: parent.width
                    spacing: 4

                    Repeater {
                        model: {
                            const list = [root.savedCommandsCategory, ...root.userCategoryNames, ...root.builtinCategoryNames];
                            return list;
                        }
                        delegate: RippleButton {
                            id: catChoiceBtn
                            required property string modelData
                            readonly property bool isCurrent: modelData === root.moveCurrentCategory
                            Layout.fillWidth: true
                            implicitHeight: 34
                            enabled: !isCurrent
                            buttonRadius: Appearance.rounding.small
                            colBackground: Appearance.colors.colLayer2
                            colBackgroundHover: Appearance.colors.colSecondaryContainer
                            onClicked: root.submitMove(catChoiceBtn.modelData)

                            contentItem: RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8
                                StyledText {
                                    Layout.fillWidth: true
                                    textFormat: Text.PlainText
                                    text: catChoiceBtn.modelData === root.savedCommandsCategory ? Translation.tr("Saved Commands") : catChoiceBtn.modelData
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    color: catChoiceBtn.isCurrent ? Appearance.colors.colSubtext : Appearance.colors.colOnLayer2
                                    elide: Text.ElideRight
                                }
                                StyledText {
                                    visible: catChoiceBtn.isCurrent
                                    text: Translation.tr("Current")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colSubtext
                                }
                            }
                        }
                    }
                }
            }

            WindowDialogSeparator {}

            StyledText {
                text: Translation.tr("New category…")
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Appearance.rounding.small
                    color: Appearance.colors.colLayer2
                    border.width: 1
                    border.color: newCatInput.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                    MouseArea {
                        anchors.fill: parent
                        onClicked: newCatInput.forceActiveFocus()
                    }

                    TextInput {
                        id: newCatInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        maximumLength: 40
                        color: Appearance.colors.colOnLayer1
                        font.family: Appearance.font.family.main
                        font.pixelSize: Appearance.font.pixelSize.small
                        selectByMouse: true
                        clip: true
                        Keys.onReturnPressed: moveNewCatBtn.clicked()
                        Keys.onEnterPressed: moveNewCatBtn.clicked()

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Translation.tr("Category name (max 40 chars)")
                            color: Appearance.colors.colSubtext
                            font: parent.font
                            visible: parent.text.length === 0
                        }
                    }
                }

                RippleButton {
                    id: moveNewCatBtn
                    implicitHeight: 34
                    implicitWidth: moveNewCatTxt.implicitWidth + 20
                    buttonRadius: Appearance.rounding.small
                    enabled: newCatInput.text.trim().length > 0
                    colBackground: enabled ? Appearance.colors.colPrimary : Appearance.colors.colLayer2
                    colBackgroundHover: enabled ? Appearance.colors.colPrimaryHover : Appearance.colors.colLayer2
                    onClicked: {
                        const raw = newCatInput.text.trim();
                        if (raw.length === 0) return;
                        if (raw.toLowerCase() === root.savedCommandsCategory.toLowerCase()) {
                            root.moveError = Translation.tr("\"Saved Commands\" is reserved and cannot be used as a new category name");
                            return;
                        }
                        root.submitMove(raw);
                    }
                    contentItem: StyledText {
                        id: moveNewCatTxt
                        anchors.centerIn: parent
                        text: Translation.tr("Move")
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.Medium
                        color: moveNewCatBtn.enabled ? Appearance.colors.colOnPrimary : Appearance.colors.colSubtext
                    }
                }
            }

            WindowDialogButtonRow {
                Item { Layout.fillWidth: true }
                DialogButton {
                    buttonText: Translation.tr("Cancel")
                    onClicked: root.moveDialogOpen = false
                }
            }
        }
    }

    // Fallback path input dialog if kdialog/zenity is unavailable
    Loader {
        id: importPathDialogLoader
        anchors.fill: parent
        active: root.importPathDialogOpen
        z: 50
        sourceComponent: WindowDialog {
            show: true
            backgroundWidth: 420
            onDismiss: root.importPathDialogOpen = false

            WindowDialogTitle {
                text: Translation.tr("Import commands from JSON")
            }

            StyledText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: Translation.tr("Enter the path to a .json file (supports ~ expansion):")
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 34
                radius: Appearance.rounding.small
                color: Appearance.colors.colLayer2
                border.width: 1
                border.color: importPathInput.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                MouseArea {
                    anchors.fill: parent
                    onClicked: importPathInput.forceActiveFocus()
                }

                TextInput {
                    id: importPathInput
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    color: Appearance.colors.colOnLayer1
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: Appearance.font.pixelSize.small
                    selectByMouse: true
                    clip: true
                    Component.onCompleted: Qt.callLater(() => forceActiveFocus())
                    Keys.onReturnPressed: {
                        if (text.trim().length > 0) {
                            const p = text;
                            root.importPathDialogOpen = false;
                            root.importFromPath(p);
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "~/commands.json"
                        color: Appearance.colors.colSubtext
                        font: parent.font
                        visible: parent.text.length === 0
                    }
                }
            }

            WindowDialogButtonRow {
                Item { Layout.fillWidth: true }
                DialogButton {
                    buttonText: Translation.tr("Cancel")
                    onClicked: root.importPathDialogOpen = false
                }
                DialogButton {
                    buttonText: Translation.tr("Import")
                    enabled: importPathInput.text.trim().length > 0
                    onClicked: {
                        const p = importPathInput.text;
                        root.importPathDialogOpen = false;
                        root.importFromPath(p);
                    }
                }
            }
        }
    }

    // Import result dialog
    Loader {
        id: importResultDialogLoader
        anchors.fill: parent
        active: root.importResultDialogOpen
        z: 50
        sourceComponent: WindowDialog {
            show: true
            backgroundWidth: 440
            onDismiss: root.importResultDialogOpen = false

            WindowDialogTitle {
                text: root.importTopError.length > 0
                    ? Translation.tr("Import failed")
                    : Translation.tr("Import complete")
            }

            StyledText {
                visible: root.importTopError.length > 0
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colError
                text: root.importTopError
            }

            StyledText {
                visible: root.importTopError.length === 0
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colOnLayer1
                text: Translation.tr("Imported %1 · Skipped %2 duplicates · %3 invalid")
                    .arg(root.importAddedCount)
                    .arg(root.importSkippedCount)
                    .arg(root.importInvalidCount)
            }

            RippleButton {
                visible: root.importErrors.length > 0
                Layout.fillWidth: true
                implicitHeight: 30
                buttonRadius: Appearance.rounding.small
                colBackground: Appearance.colors.colLayer2
                colBackgroundHover: Appearance.colors.colLayer2Hover
                onClicked: root.importErrorsExpanded = !root.importErrorsExpanded

                contentItem: RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    StyledText {
                        Layout.fillWidth: true
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colError
                        text: root.importErrorsExpanded
                            ? Translation.tr("Hide errors (first %1)").arg(root.importErrors.length)
                            : Translation.tr("Show errors (first %1)").arg(root.importErrors.length)
                    }
                    MaterialSymbol {
                        text: root.importErrorsExpanded ? "expand_less" : "expand_more"
                        iconSize: 16
                        color: Appearance.colors.colSubtext
                    }
                }
            }

            Rectangle {
                visible: root.importErrorsExpanded && root.importErrors.length > 0
                Layout.fillWidth: true
                implicitHeight: Math.min(180, errListCol.implicitHeight + 16)
                radius: Appearance.rounding.small
                color: Appearance.colors.colLayer2
                clip: true

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 8
                    contentWidth: width
                    contentHeight: errListCol.implicitHeight
                    flickableDirection: Flickable.VerticalFlick

                    ColumnLayout {
                        id: errListCol
                        width: parent.width
                        spacing: 4

                        Repeater {
                            model: root.importErrors
                            delegate: StyledText {
                                required property string modelData
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                textFormat: Text.PlainText
                                font.family: Appearance.font.family.monospace
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colError
                                text: modelData
                            }
                        }
                    }
                }
            }

            WindowDialogButtonRow {
                Item { Layout.fillWidth: true }
                DialogButton {
                    buttonText: Translation.tr("Close")
                    onClicked: root.importResultDialogOpen = false
                }
            }
        }
    }

    // JSON format help dialog
    Loader {
        id: formatHelpDialogLoader
        anchors.fill: parent
        active: root.formatHelpDialogOpen
        z: 50
        sourceComponent: WindowDialog {
            show: true
            backgroundWidth: 500
            onDismiss: root.formatHelpDialogOpen = false

            WindowDialogTitle {
                text: Translation.tr("Commands JSON format")
            }

            StyledText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: Translation.tr("Import commands from a .json file (up to 1 MB). Valid items are merged into your existing commands without replacing them.")
            }

            StyledText {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colOnLayer1
                text: "• version: optional integer (default 1; newer versions rejected)\n" +
                      "• commands: required array of 1–500 objects\n" +
                      "• command: required non-empty string, max 500 chars, no newlines\n" +
                      "• description: optional string, max 200 chars\n" +
                      "• category: optional string, max 40 chars (case-insensitive; omitted/empty/\"Saved Commands\" → Saved Commands; matches built-in/existing → merged; otherwise creates new user category)"
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: exampleCodeText.implicitHeight + 20
                radius: Appearance.rounding.small
                color: Appearance.colors.colLayer2
                border.width: 1
                border.color: Appearance.colors.colLayer0Border

                StyledText {
                    id: exampleCodeText
                    anchors.fill: parent
                    anchors.margins: 10
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colPrimary
                    text: root.exampleJson
                }
            }

            WindowDialogButtonRow {
                DialogButton {
                    buttonText: root.exampleCopied ? Translation.tr("Copied!") : Translation.tr("Copy example")
                    onClicked: {
                        Quickshell.clipboardText = root.exampleJson;
                        root.exampleCopied = true;
                    }
                }
                Item { Layout.fillWidth: true }
                DialogButton {
                    buttonText: Translation.tr("Close")
                    onClicked: root.formatHelpDialogOpen = false
                }
            }
        }
    }
}
