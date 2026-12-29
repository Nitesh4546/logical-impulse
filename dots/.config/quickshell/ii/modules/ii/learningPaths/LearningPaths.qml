pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    readonly property string scriptPath: FileUtils.trimFileProtocol(`${Directories.scriptPath}/learningpaths.py`)
    readonly property string dataRoot: FileUtils.trimFileProtocol(`${Directories.home}/.local/share/learningpaths`)
    readonly property string registryPath: `${dataRoot}/registry.json`
    readonly property string activityPath: `${dataRoot}/activity.json`
    readonly property string promptFilePath: FileUtils.trimFileProtocol(`${Directories.home}/.config/quickshell/ii/docs/learningpaths/learning-path-prompt.md`)

    property bool loadedOnce: false
    property bool isOpen: GlobalStates.learningPathsOpen
    property var pathsList: []
    property var activityData: ({ "days": {}, "today": "", "todayCount": 0, "currentStreak": 0, "longestStreak": 0, "activeDaysTotal": 0 })
    property bool busy: false
    property string statusMessage: ""
    property bool statusIsError: false
    property string confirmingRemoveId: ""
    property bool helpOpen: false
    property bool promptCopied: false

    Timer {
        id: promptCopiedTimer
        interval: 2000
        repeat: false
        onTriggered: root.promptCopied = false
    }
    property string aiPromptTemplate: ""

    property string selectedDayIso: ""
    property int selectedDayCount: 0

    readonly property int runningCount: {
        let n = 0;
        for (let i = 0; i < pathsList.length; i++) {
            if (pathsList[i]?.running) n++;
        }
        return n;
    }
    readonly property int totalCompletedSteps: {
        let n = 0;
        for (let i = 0; i < pathsList.length; i++) {
            n += (pathsList[i]?.summary?.completed ?? 0);
        }
        return n;
    }
    readonly property int totalSteps: {
        let n = 0;
        for (let i = 0; i < pathsList.length; i++) {
            n += (pathsList[i]?.summary?.total ?? 0);
        }
        return n;
    }
    readonly property int overallPercent: {
        if (totalSteps > 0) return Math.round((totalCompletedSteps / totalSteps) * 100);
        if (pathsList.length === 0) return 0;
        let sum = 0;
        for (let i = 0; i < pathsList.length; i++) {
            sum += (pathsList[i]?.summary?.percent ?? 0);
        }
        return Math.round(sum / pathsList.length);
    }

    readonly property string todaySubtitle: Qt.formatDate(new Date(), "dddd, MMMM d, yyyy")

    function syncSelectedDayToToday() {
        const now = new Date();
        const iso = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, "0")}-${String(now.getDate()).padStart(2, "0")}`;
        selectedDayIso = iso;
        selectedDayCount = Number((activityData?.days && activityData.days[iso]) ? activityData.days[iso] : 0);
    }

    onIsOpenChanged: {
        if (isOpen) {
            loadedOnce = true;
            syncSelectedDayToToday();
            refreshStatus();
        } else {
            confirmingRemoveId = "";
        }
    }

    function showBanner(msg, isError) {
        statusMessage = msg || "";
        statusIsError = !!isError;
        bannerClearTimer.restart();
    }

    function runAction(args, refreshAfter = true) {
        if (actionProc.running) {
            showBanner(Translation.tr("Another operation is still running..."), true);
            return;
        }
        root.busy = true;
        actionProc.refreshAfter = refreshAfter;
        actionProc.command = ["python3", root.scriptPath, ...args];
        actionProc.running = true;
    }

    function refreshStatus() {
        if (statusProc.running) return;
        statusProc.command = ["python3", root.scriptPath, "list"];
        statusProc.running = true;
    }

    function openZipPicker() {
        if (pickerProc.running) return;
        GlobalStates.filePickerOpen = true;
        pickerProc.running = true;
    }

    Timer {
        id: bannerClearTimer
        interval: 5000
        repeat: false
        onTriggered: root.statusMessage = ""
    }

    FileView {
        id: promptFileView
        path: root.promptFilePath
        onLoaded: root.aiPromptTemplate = text()
    }

    FileView {
        id: registryFileView
        path: root.registryPath
        watchChanges: true
        onFileChanged: {
            reload();
            root.refreshStatus();
        }
        onLoaded: root.refreshStatus()
    }

    FileView {
        id: activityFileView
        path: root.activityPath
        watchChanges: true
        onFileChanged: {
            reload();
            root.refreshStatus();
        }
    }

    Instantiator {
        model: root.pathsList
        delegate: FileView {
            required property var modelData
            path: `${root.dataRoot}/paths/${modelData.id}/summary.json`
            watchChanges: true
            onFileChanged: {
                reload();
                root.refreshStatus();
            }
        }
    }

    Timer {
        interval: 2500
        repeat: true
        running: root.isOpen
        onTriggered: root.refreshStatus()
    }

    Process {
        id: statusProc
        stdout: StdioCollector { id: statusStdout }
        stderr: StdioCollector { id: statusStderr }
        onExited: (exitCode) => {
            const raw = (statusStdout.text || "").trim();
            if (exitCode === 0 && raw.length > 0) {
                try {
                    const parsed = JSON.parse(raw);
                    if (parsed && Array.isArray(parsed.paths)) {
                        root.pathsList = parsed.paths;
                    }
                    if (parsed && parsed.activity) {
                        root.activityData = parsed.activity;
                        if (root.selectedDayIso.length > 0) {
                            root.selectedDayCount = Number(parsed.activity.days?.[root.selectedDayIso] ?? 0);
                        }
                    }
                } catch (e) {
                    console.warn("[LearningPaths] Failed to parse status JSON:", e);
                }
            }
        }
    }

    Process {
        id: actionProc
        property bool refreshAfter: true
        stdout: StdioCollector { id: actionStdout }
        stderr: StdioCollector { id: actionStderr }
        onExited: (exitCode) => {
            root.busy = false;
            const raw = (actionStdout.text || "").trim();
            const errRaw = (actionStderr.text || "").trim();
            let parsed = null;
            if (raw.length > 0) {
                try {
                    parsed = JSON.parse(raw);
                } catch (e) {
                    parsed = null;
                }
            }
            if (exitCode === 0 && parsed && parsed.ok) {
                const okMsg = parsed.message || Translation.tr("Done");
                root.showBanner(okMsg, false);
                const iconPath = FileUtils.trimFileProtocol(Quickshell.shellPath("assets/icons/learning-paths.svg"));
                Quickshell.execDetached(["notify-send", "-a", "Learning Paths", "-i", iconPath, Translation.tr("Learning Paths"), okMsg]);
                root.confirmingRemoveId = "";
            } else {
                const msg = (parsed && parsed.message) ? parsed.message : (errRaw || raw || Translation.tr("Command failed (exit %1)").arg(exitCode));
                root.showBanner(msg, true);
                Quickshell.execDetached(["notify-send", "-a", "Learning Paths", "-i", "dialog-error", Translation.tr("Learning Paths — Error"), msg]);
            }
            if (actionProc.refreshAfter) {
                root.refreshStatus();
            }
        }
    }

    Process {
        id: pickerProc
        command: [
            "bash", "-c",
            `if command -v zenity >/dev/null 2>&1; then
                zenity --file-selection --title="Select Learning Path Zip" --file-filter="Zip Archives | *.zip"
            elif command -v kdialog >/dev/null 2>&1; then
                kdialog --geometry 900x600 --getopenfilename "$HOME" "*.zip|Zip Archives (*.zip)" --title "Select Learning Path Zip"
            else
                echo "ERROR: Neither zenity nor kdialog is installed" >&2
                exit 2
            fi`
        ]
        stdout: StdioCollector { id: pickerStdout }
        stderr: StdioCollector { id: pickerStderr }
        onExited: (exitCode) => {
            GlobalStates.filePickerOpen = false;
            const selected = (pickerStdout.text || "").trim();
            const errText = (pickerStderr.text || "").trim();
            if (exitCode === 0 && selected.length > 0) {
                root.runAction(["import", selected]);
            } else if (exitCode === 2 && errText.length > 0) {
                root.showBanner(errText, true);
            }
        }
    }

    IpcHandler {
        target: "learningPaths"

        function toggle(): void {
            GlobalStates.learningPathsOpen = !GlobalStates.learningPathsOpen;
        }
        function open(): void {
            GlobalStates.learningPathsOpen = true;
        }
        function close(): void {
            GlobalStates.learningPathsOpen = false;
        }
    }

    GlobalShortcut {
        name: "learningPathsToggle"
        description: "Toggles Learning Paths dashboard"
        onPressed: {
            GlobalStates.learningPathsOpen = !GlobalStates.learningPathsOpen;
        }
    }

    Loader {
        id: windowLoader
        active: root.loadedOnce

        sourceComponent: FloatingWindow {
            id: panelWin
            title: Translation.tr("Learning Paths")
            visible: GlobalStates.learningPathsOpen || cardBg.opacity > 0.01
            color: "transparent"
            implicitWidth: Math.min(1280, Math.max(980, (panelWin.screen?.width ?? 1440) - 96))
            implicitHeight: Math.min(820, Math.max(660, (panelWin.screen?.height ?? 900) - 96))

            Rectangle {
                id: cardBg
                anchors.fill: parent
                radius: 24
                color: Appearance.colors.colLayer0
                border.width: 1
                border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.1)

                opacity: GlobalStates.learningPathsOpen ? 1.0 : 0.0
                Behavior on opacity {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }

                transform: Translate {
                    y: GlobalStates.learningPathsOpen ? 0 : 12
                    Behavior on y {
                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }
                }

                Keys.onEscapePressed: GlobalStates.learningPathsOpen = false

                ColumnLayout {
                    id: mainLayout
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 16

                    // Header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: 40
                            Layout.preferredHeight: 40
                            radius: 12
                            color: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.16)

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "school"
                                iconSize: 22
                                color: Appearance.colors.colPrimary
                            }
                        }

                        ColumnLayout {
                            spacing: 2

                            StyledText {
                                text: Translation.tr("Learning Paths")
                                font.pixelSize: 20
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer0
                            }

                            StyledText {
                                text: root.todaySubtitle
                                font.pixelSize: 12
                                color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.7)
                            }
                        }

                        Item { Layout.fillWidth: true }

                        RippleButton {
                            id: copyPromptBtn
                            implicitHeight: 36
                            implicitWidth: copyPromptRow.implicitWidth + 24
                            padding: 0
                            buttonRadius: Appearance.rounding.full
                            colBackground: Appearance.colors.colSecondaryContainer
                            colBackgroundHover: Appearance.colors.colSecondaryContainerHover
                            scale: pressed ? 0.97 : 1.0
                            Behavior on scale { NumberAnimation { duration: 120 } }
                            onClicked: {
                                Quickshell.clipboardText = root.aiPromptTemplate;
                                root.promptCopied = true;
                                promptCopiedTimer.restart();
                            }

                            StyledToolTip {
                                text: Translation.tr("Copy AI prompt for generating a compatible learning path app")
                            }

                            contentItem: Item {
                                anchors.fill: parent
                                RowLayout {
                                    id: copyPromptRow
                                    anchors.centerIn: parent
                                    spacing: 6
                                    MaterialSymbol {
                                        Layout.alignment: Qt.AlignVCenter
                                        text: root.promptCopied ? "check" : "content_copy"
                                        iconSize: 16
                                        color: Appearance.colors.colOnSecondaryContainer
                                    }
                                    StyledText {
                                        Layout.alignment: Qt.AlignVCenter
                                        text: root.promptCopied ? Translation.tr("Copied!") : Translation.tr("Copy Prompt")
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        color: Appearance.colors.colOnSecondaryContainer
                                    }
                                }
                            }
                        }

                        RippleButton {
                            id: helpBtn
                            implicitWidth: 36
                            implicitHeight: 36
                            buttonRadius: Appearance.rounding.full
                            padding: 0
                            toggled: root.helpOpen
                            colBackground: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.06)
                            colBackgroundHover: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.14)
                            colBackgroundToggled: Appearance.colors.colSecondaryContainer
                            colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                            scale: pressed ? 0.94 : 1.0
                            Behavior on scale { NumberAnimation { duration: 120 } }
                            onClicked: root.helpOpen = !root.helpOpen

                            StyledToolTip {
                                text: Translation.tr("How Learning Paths works")
                            }

                            contentItem: MaterialSymbol {
                                anchors.centerIn: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "help"
                                iconSize: 20
                                color: root.helpOpen ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer0
                            }
                        }

                        RippleButton {
                            id: closeBtn
                            implicitWidth: 36
                            implicitHeight: 36
                            buttonRadius: Appearance.rounding.full
                            padding: 0
                            colBackground: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.06)
                            colBackgroundHover: ColorUtils.applyAlpha(Appearance.colors.colOnLayer0, 0.14)
                            scale: pressed ? 0.94 : 1.0
                            Behavior on scale { NumberAnimation { duration: 120 } }
                            onClicked: GlobalStates.learningPathsOpen = false

                            contentItem: MaterialSymbol {
                                anchors.centerIn: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "close"
                                iconSize: 20
                                color: Appearance.colors.colOnLayer0
                            }
                        }
                    }

                    // 4-card KPI Row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        StatCard {
                            iconName: "monitoring"
                            valueText: `${root.overallPercent}%`
                            labelText: root.totalSteps > 0
                                ? Translation.tr("%1 of %2 steps done").arg(root.totalCompletedSteps).arg(root.totalSteps)
                                : Translation.tr("Overall progress")
                        }

                        StatCard {
                            iconName: "local_fire_department"
                            valueText: Translation.tr("%1 %2").arg(root.activityData?.currentStreak ?? 0).arg((root.activityData?.currentStreak ?? 0) === 1 ? "day" : "days")
                            labelText: Translation.tr("Streak · Best %1 days").arg(root.activityData?.longestStreak ?? 0)
                        }

                        StatCard {
                            iconName: "dns"
                            valueText: Translation.tr("%1 running").arg(root.runningCount)
                            labelText: Translation.tr("of %1 %2").arg(root.pathsList.length).arg(root.pathsList.length === 1 ? Translation.tr("path") : Translation.tr("paths"))
                        }

                        StatCard {
                            iconName: "bolt"
                            valueText: Translation.tr("%1 today").arg(root.activityData?.todayCount ?? 0)
                            labelText: Translation.tr("%1 active days total").arg(root.activityData?.activeDaysTotal ?? 0)
                        }
                    }

                    // Status / error banner
                    Rectangle {
                        visible: root.statusMessage.length > 0
                        Layout.fillWidth: true
                        implicitHeight: bannerRow.implicitHeight + 16
                        radius: 12
                        color: root.statusIsError ? Appearance.colors.colErrorContainer : Appearance.colors.colPrimaryContainer

                        RowLayout {
                            id: bannerRow
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8
                            MaterialSymbol {
                                text: root.statusIsError ? "error" : "check_circle"
                                iconSize: 18
                                color: root.statusIsError ? Appearance.colors.colOnErrorContainer : Appearance.colors.colOnPrimaryContainer
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: root.statusMessage
                                wrapMode: Text.Wrap
                                font.pixelSize: 13
                                color: root.statusIsError ? Appearance.colors.colOnErrorContainer : Appearance.colors.colOnPrimaryContainer
                            }
                        }
                    }

                    // 2-column Dashboard Body
                    RowLayout {
                        id: contentArea
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 16

                        // Left column (~35%): Your paths + Import card at bottom
                        ColumnLayout {
                            Layout.preferredWidth: Math.max(330, Math.round(contentArea.width * 0.36))
                            Layout.fillHeight: true
                            spacing: 12

                            StyledText {
                                text: Translation.tr("Your paths")
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer0
                            }

                            StyledFlickable {
                                id: leftFlick
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                contentWidth: width
                                contentHeight: leftCol.implicitHeight

                                ColumnLayout {
                                    id: leftCol
                                    width: leftFlick.width
                                    spacing: 12

                                    // Empty state
                                    Rectangle {
                                        visible: root.pathsList.length === 0
                                        Layout.fillWidth: true
                                        implicitHeight: emptyCol.implicitHeight + 48
                                        radius: 16
                                        color: Appearance.colors.colLayer1
                                        border.width: 1
                                        border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.08)

                                        ColumnLayout {
                                            id: emptyCol
                                            anchors.centerIn: parent
                                            width: parent.width - 32
                                            spacing: 10

                                            Rectangle {
                                                Layout.alignment: Qt.AlignHCenter
                                                width: 64
                                                height: 64
                                                radius: 32
                                                color: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.14)
                                                MaterialSymbol {
                                                    anchors.centerIn: parent
                                                    text: "school"
                                                    iconSize: 32
                                                    color: Appearance.colors.colPrimary
                                                }
                                            }

                                            StyledText {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                                text: Translation.tr("Import your first learning path")
                                                font.pixelSize: 14
                                                font.weight: Font.DemiBold
                                                color: Appearance.colors.colOnLayer1
                                            }

                                            StyledText {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                                wrapMode: Text.Wrap
                                                text: Translation.tr("Chat with an AI, click Copy Prompt, then import the generated .zip below.")
                                                font.pixelSize: 12
                                                color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.72)
                                            }
                                        }
                                    }

                                    Repeater {
                                        model: root.pathsList
                                        delegate: PathCard {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            pathData: modelData
                                            busy: root.busy
                                            confirmingRemove: root.confirmingRemoveId === modelData.id
                                            onOpenRequested: id => root.runAction(["launch", id])
                                            onStartServerRequested: id => root.runAction(["launch", id, "--no-open"])
                                            onStopRequested: id => root.runAction(["stop", id])
                                            onUpdateRequested: id => root.openZipPicker()
                                            onRemovePromptRequested: id => root.confirmingRemoveId = id
                                            onRemoveConfirmRequested: id => root.runAction(["remove", id])
                                            onRemoveCancelRequested: root.confirmingRemoveId = ""
                                        }
                                    }

                                    // Import a learning path card (at end of list, supports drag & drop)
                                    Rectangle {
                                        id: importCard
                                        Layout.fillWidth: true
                                        implicitHeight: importCardCol.implicitHeight + 32
                                        radius: 16
                                        color: zipDropArea.containsDrag
                                            ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.12)
                                            : Appearance.colors.colLayer1
                                        border.width: 1
                                        border.color: zipDropArea.containsDrag
                                            ? Appearance.colors.colPrimary
                                            : ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.16)

                                        DropArea {
                                            id: zipDropArea
                                            anchors.fill: parent
                                            onDropped: drop => {
                                                if (drop.hasUrls && drop.urls.length > 0) {
                                                    const localPath = FileUtils.trimFileProtocol(drop.urls[0].toString());
                                                    if (localPath.toLowerCase().endsWith(".zip")) {
                                                        root.runAction(["import", localPath]);
                                                    } else {
                                                        root.showBanner(Translation.tr("Please drop a .zip archive"), true);
                                                    }
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            id: importCardCol
                                            anchors.fill: parent
                                            anchors.margins: 16
                                            spacing: 10

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8
                                                MaterialSymbol {
                                                    text: "archive"
                                                    iconSize: 18
                                                    color: Appearance.colors.colPrimary
                                                }
                                                StyledText {
                                                    text: Translation.tr("Import a learning path")
                                                    font.pixelSize: 13
                                                    font.weight: Font.DemiBold
                                                    color: Appearance.colors.colOnLayer1
                                                    Layout.fillWidth: true
                                                }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                implicitHeight: 36
                                                radius: 12
                                                color: Appearance.colors.colLayer2
                                                border.width: 1
                                                border.color: zipPathInput.activeFocus
                                                    ? Appearance.colors.colPrimary
                                                    : ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.1)

                                                TextInput {
                                                    id: zipPathInput
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 12
                                                    anchors.rightMargin: 12
                                                    verticalAlignment: TextInput.AlignVCenter
                                                    color: Appearance.colors.colOnLayer1
                                                    font.family: Appearance.font.family.main
                                                    font.pixelSize: 13
                                                    selectByMouse: true
                                                    clip: true
                                                    Keys.onReturnPressed: if (pasteImportBtn.enabled) pasteImportBtn.clicked()
                                                    Keys.onEnterPressed: if (pasteImportBtn.enabled) pasteImportBtn.clicked()

                                                    Text {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        text: Translation.tr("Paste .zip path or drop file here...")
                                                        color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.55)
                                                        font: parent.font
                                                        visible: parent.text.length === 0
                                                    }
                                                }
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8

                                                RippleButton {
                                                    implicitHeight: 34
                                                    implicitWidth: browseLbl.implicitWidth + 24
                                                    padding: 0
                                                    buttonRadius: Appearance.rounding.full
                                                    colBackground: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.08)
                                                    colBackgroundHover: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.16)
                                                    enabled: !root.busy
                                                    onClicked: root.openZipPicker()
                                                    contentItem: StyledText {
                                                        id: browseLbl
                                                        anchors.centerIn: parent
                                                        horizontalAlignment: Text.AlignHCenter
                                                        verticalAlignment: Text.AlignVCenter
                                                        text: Translation.tr("Browse...")
                                                        font.pixelSize: 12
                                                        font.weight: Font.Medium
                                                        color: Appearance.colors.colOnLayer1
                                                    }
                                                }

                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    implicitHeight: 34
                                                    implicitWidth: pasteImportLbl.implicitWidth + 28
                                                    radius: Appearance.rounding.full
                                                    color: pasteImportBtn.enabled
                                                        ? Appearance.colors.colPrimary
                                                        : ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.1)

                                                    RippleButton {
                                                        id: pasteImportBtn
                                                        anchors.fill: parent
                                                        padding: 0
                                                        buttonRadius: Appearance.rounding.full
                                                        enabled: !root.busy && zipPathInput.text.trim().length > 0
                                                        colBackground: "transparent"
                                                        colBackgroundHover: Appearance.colors.colPrimaryHover
                                                        onClicked: {
                                                            const p = zipPathInput.text.trim();
                                                            if (p.length === 0) return;
                                                            root.runAction(["import", p]);
                                                            zipPathInput.text = "";
                                                        }
                                                        contentItem: StyledText {
                                                            id: pasteImportLbl
                                                            anchors.centerIn: parent
                                                            horizontalAlignment: Text.AlignHCenter
                                                            verticalAlignment: Text.AlignVCenter
                                                            text: Translation.tr("Import")
                                                            font.pixelSize: 12
                                                            font.weight: Font.Medium
                                                            color: pasteImportBtn.enabled
                                                                ? Appearance.colors.colOnPrimary
                                                                : ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.45)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Right column (~64%): Calendar + Selected day panel, then Heatmap below
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 14

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14

                                CalendarGrid {
                                    id: calGrid
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 320
                                    Layout.alignment: Qt.AlignTop
                                    daysMap: root.activityData?.days ?? ({})
                                    selectedIso: root.selectedDayIso
                                    onDaySelected: (iso, cnt) => {
                                        root.selectedDayIso = iso;
                                        root.selectedDayCount = cnt;
                                    }
                                }

                                // Selected day panel
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 240
                                    Layout.preferredHeight: calGrid.implicitHeight
                                    Layout.alignment: Qt.AlignTop
                                    radius: 16
                                    color: Appearance.colors.colLayer1
                                    border.width: 1
                                    border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.08)

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 16
                                        spacing: 10

                                        StyledText {
                                            text: Translation.tr("Selected day")
                                            font.pixelSize: 14
                                            font.weight: Font.DemiBold
                                            color: Appearance.colors.colOnLayer1
                                        }

                                        StyledText {
                                            text: root.selectedDayIso || "-"
                                            font.pixelSize: 12
                                            font.family: Appearance.font.family.monospace
                                            color: Appearance.colors.colPrimary
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: daySummaryCol.implicitHeight + 20
                                            radius: 12
                                            color: Appearance.colors.colLayer2

                                            ColumnLayout {
                                                id: daySummaryCol
                                                anchors.fill: parent
                                                anchors.margins: 10
                                                spacing: 2

                                                StyledText {
                                                    text: Translation.tr("%1 %2").arg(root.selectedDayCount).arg(root.selectedDayCount === 1 ? "step" : "steps")
                                                    font.pixelSize: 18
                                                    font.weight: Font.DemiBold
                                                    color: Appearance.colors.colOnLayer1
                                                }
                                                StyledText {
                                                    text: root.selectedDayCount > 0
                                                        ? Translation.tr("recorded on this day")
                                                        : Translation.tr("No steps recorded")
                                                    font.pixelSize: 12
                                                    color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.72)
                                                }
                                            }
                                        }

                                        StyledText {
                                            visible: root.pathsList.length > 0
                                            text: Translation.tr("Path progress")
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.72)
                                        }

                                        StyledFlickable {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            clip: true
                                            contentWidth: width
                                            contentHeight: dayPathsCol.implicitHeight

                                            ColumnLayout {
                                                id: dayPathsCol
                                                width: parent.width
                                                spacing: 6

                                                Repeater {
                                                    model: root.pathsList
                                                    delegate: RowLayout {
                                                        required property var modelData
                                                        Layout.fillWidth: true
                                                        spacing: 8
                                                        StyledText {
                                                            Layout.fillWidth: true
                                                            elide: Text.ElideRight
                                                            text: modelData.name || modelData.id
                                                            font.pixelSize: 12
                                                            color: Appearance.colors.colOnLayer1
                                                        }
                                                        StyledText {
                                                            text: `${modelData.summary?.completed ?? 0}/${modelData.summary?.total ?? 0}`
                                                            font.pixelSize: 12
                                                            font.family: Appearance.font.family.monospace
                                                            color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.72)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Content-sized Heatmap (no vertical empty stretch)
                            Heatmap {
                                Layout.fillWidth: true
                                daysMap: root.activityData?.days ?? ({})
                            }

                            Item { Layout.fillHeight: true }
                        }
                    }
                }
            }

            // Help popup dialog (fresh instance via Loader, matching Cheatsheet Commands)
            Loader {
                id: helpDialogLoader
                anchors.fill: parent
                active: root.helpOpen
                z: 50
                sourceComponent: WindowDialog {
                    show: true
                    backgroundWidth: 500
                    onDismiss: root.helpOpen = false

                    WindowDialogTitle {
                        text: Translation.tr("How to create & track a Learning Path")
                    }

                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: Appearance.colors.colOnLayer1
                        text: Translation.tr("1. Chat with an AI about what you want to learn (e.g. Cloud Computing, App Dev, Mobile, iOS).\n2. Click 'Copy Prompt' and paste it into the AI or build tool — it instructs the AI to add manifest.json inside the web app.\n3. Import the .zip (browse, paste path, or drag & drop), then click Start server / Open to launch and track your progress, streak, and heatmap.")
                    }

                    WindowDialogButtonRow {
                        Item { Layout.fillWidth: true }
                        DialogButton {
                            buttonText: Translation.tr("Close")
                            onClicked: root.helpOpen = false
                        }
                    }
                }
            }
        }
    }
}
