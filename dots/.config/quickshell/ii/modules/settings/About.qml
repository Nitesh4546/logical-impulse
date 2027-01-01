import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions as CF

ContentPage {
    id: aboutRoot
    forceWidth: true

    readonly property string updaterScript: Quickshell.shellPath("scripts/dotfiles/update_dotfiles.sh").replace(/^file:\/\//, "")
    readonly property string portabilityScript: Quickshell.shellPath("scripts/appearance/config_portability.py").replace(/^file:\/\//, "")
    property string configStatusMessage: ""
    property bool configStatusIsError: false
    property bool configBusy: false
    property bool hasBackup: false
    property int backupCount: 0
    property string latestBackup: ""
    property string latestCommit: ""
    property bool runningAction: false
    property string activeAction: "" // "update" | "rollback"
    property int progressPercent: 0
    property string statusMessage: ""
    property bool statusIsError: false

    function refreshDotfilesStatus() {
        if (!statusProc.running) {
            statusProc.running = true;
        }
    }

    function runDotfilesAction(action) {
        if (aboutRoot.runningAction) return;
        aboutRoot.runningAction = true;
        aboutRoot.activeAction = action;
        aboutRoot.progressPercent = 5;
        aboutRoot.statusIsError = false;
        aboutRoot.statusMessage = action === "rollback"
            ? Translation.tr("Starting rollback…")
            : Translation.tr("Starting dotfiles update…");
        actionProc.command = ["bash", aboutRoot.updaterScript, action];
        actionProc.running = false;
        actionProc.running = true;
    }

    function handleProgressLine(line) {
        const trimmed = String(line ?? "").trim();
        if (!trimmed) return;
        if (trimmed.startsWith("PROGRESS:")) {
            const parts = trimmed.split(":");
            const pct = parseInt(parts[1], 10);
            if (!isNaN(pct)) {
                aboutRoot.progressPercent = Math.max(0, Math.min(100, pct));
            }
            aboutRoot.statusMessage = parts.slice(2).join(":");
            aboutRoot.statusIsError = false;
        } else if (trimmed.startsWith("DONE:")) {
            aboutRoot.progressPercent = 100;
            aboutRoot.statusMessage = trimmed.slice(5);
            aboutRoot.statusIsError = false;
        } else if (trimmed.startsWith("ERROR:")) {
            aboutRoot.statusMessage = trimmed.slice(6);
            aboutRoot.statusIsError = true;
        }
    }

    Process {
        id: statusProc
        command: ["bash", aboutRoot.updaterScript, "status"]
        stdout: StdioCollector {
            id: statusOut
            onStreamFinished: {
                try {
                    const data = JSON.parse(statusOut.text);
                    aboutRoot.hasBackup = Boolean(data.hasBackup);
                    aboutRoot.backupCount = Number(data.backupCount || 0);
                    aboutRoot.latestBackup = String(data.latestBackup || "");
                    aboutRoot.latestCommit = String(data.latestCommit || "");
                } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
        stdout: SplitParser {
            onRead: data => aboutRoot.handleProgressLine(data)
        }
        onExited: (exitCode) => {
            aboutRoot.runningAction = false;
            if (exitCode !== 0 && !aboutRoot.statusIsError) {
                aboutRoot.statusIsError = true;
                aboutRoot.statusMessage = Translation.tr("Operation failed (exit code %1)").arg(exitCode);
            }
            aboutRoot.refreshDotfilesStatus();
        }
    }

    Component.onCompleted: {
        aboutRoot.refreshDotfilesStatus();
    }

    ContentSection {
        icon: "box"
        title: Translation.tr("Distro")
        
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 20
            Layout.topMargin: 10
            Layout.bottomMargin: 10
            IconImage {
                implicitSize: 80
                source: Quickshell.iconPath(SystemInfo.logo)
            }
            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                // spacing: 10
                StyledText {
                    text: SystemInfo.distroName
                    font.pixelSize: Appearance.font.pixelSize.title
                }
                StyledText {
                    font.pixelSize: Appearance.font.pixelSize.normal
                    text: SystemInfo.homeUrl
                    textFormat: Text.MarkdownText
                    onLinkActivated: (link) => {
                        Qt.openUrlExternally(link)
                    }
                    PointingHandLinkHover {}
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 5

            RippleButtonWithIcon {
                materialIcon: "auto_stories"
                mainText: Translation.tr("Documentation")
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colPrimaryContainer
                onClicked: {
                    Qt.openUrlExternally(SystemInfo.documentationUrl)
                }
            }
            RippleButtonWithIcon {
                materialIcon: "support"
                mainText: Translation.tr("Help & Support")
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colPrimaryContainer
                onClicked: {
                    Qt.openUrlExternally(SystemInfo.supportUrl)
                }
            }
            RippleButtonWithIcon {
                materialIcon: "bug_report"
                mainText: Translation.tr("Report a Bug")
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colPrimaryContainer
                onClicked: {
                    Qt.openUrlExternally(SystemInfo.bugReportUrl)
                }
            }
            RippleButtonWithIcon {
                materialIcon: "policy"
                materialIconFill: false
                mainText: Translation.tr("Privacy Policy")
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colPrimaryContainer
                onClicked: {
                    Qt.openUrlExternally(SystemInfo.privacyPolicyUrl)
                }
            }
            
        }

    }

    ContentSection {
        icon: "folder_special"
        title: Translation.tr("Dotfiles")

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 20
            Layout.topMargin: 10
            Layout.bottomMargin: 10
            Image {
                Layout.preferredWidth: 80
                Layout.preferredHeight: 80
                width: 80
                height: 80
                sourceSize: Qt.size(160, 160)
                fillMode: Image.PreserveAspectFit
                smooth: true
                asynchronous: true
                source: Quickshell.shellPath("assets/icons/logical-impulse.svg")
            }
            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                StyledText {
                    text: "logical-impulse"
                    font.pixelSize: Appearance.font.pixelSize.title
                }
                StyledText {
                    font.pixelSize: Appearance.font.pixelSize.normal
                    text: "https://github.com/Nitesh4546/logical-impulse"
                    textFormat: Text.MarkdownText
                    onLinkActivated: (link) => {
                        Qt.openUrlExternally(link)
                    }
                    PointingHandLinkHover {}
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 5

            RippleButtonWithIcon {
                materialIcon: "folder"
                mainText: Translation.tr("Files")
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colPrimaryContainer
                onClicked: {
                    Qt.openUrlExternally("https://github.com/Nitesh4546/logical-impulse")
                }
            }
            RippleButtonWithIcon {
                materialIcon: "bug_report"
                mainText: Translation.tr("Issues")
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colPrimaryContainer
                onClicked: {
                    Qt.openUrlExternally("https://github.com/Nitesh4546/logical-impulse/issues")
                }
            }
            RippleButtonWithIcon {
                materialIcon: "system_update_alt"
                mainText: aboutRoot.runningAction && aboutRoot.activeAction === "update"
                    ? Translation.tr("Updating…")
                    : Translation.tr("Update dotfiles")
                enabled: !aboutRoot.runningAction
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colPrimaryContainer
                onClicked: aboutRoot.runDotfilesAction("update")
            }
            RippleButtonWithIcon {
                materialIcon: "history"
                mainText: aboutRoot.runningAction && aboutRoot.activeAction === "rollback"
                    ? Translation.tr("Restoring…")
                    : Translation.tr("Backtrack")
                enabled: !aboutRoot.runningAction && aboutRoot.hasBackup
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colPrimaryContainer
                onClicked: aboutRoot.runDotfilesAction("rollback")
                StyledToolTip {
                    text: aboutRoot.hasBackup
                        ? Translation.tr("Restore previous backup (%1)").arg(aboutRoot.latestBackup)
                        : Translation.tr("No previous backup saved yet")
                }
            }
        }

        // Progress bar & live status for update / backtrack
        ColumnLayout {
            visible: aboutRoot.runningAction || aboutRoot.statusMessage.length > 0
            Layout.fillWidth: true
            Layout.topMargin: 8
            spacing: 6

            Rectangle {
                id: progressTrack
                Layout.fillWidth: true
                implicitHeight: 8
                radius: 4
                color: Appearance.colors.colLayer2
                clip: true

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    radius: 4
                    width: parent.width * Math.max(0, Math.min(1, aboutRoot.progressPercent / 100.0))
                    color: aboutRoot.statusIsError
                        ? Appearance.colors.colError
                        : Appearance.colors.colPrimary

                    Behavior on width {
                        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: aboutRoot.statusIsError
                        ? Appearance.colors.colError
                        : Appearance.colors.colSubtext
                    text: aboutRoot.statusMessage
                }

                StyledText {
                    visible: aboutRoot.runningAction || aboutRoot.progressPercent > 0
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: Font.Medium
                    color: aboutRoot.statusIsError
                        ? Appearance.colors.colError
                        : Appearance.colors.colPrimary
                    text: `${aboutRoot.progressPercent}%`
                }
            }
        }

        StyledText {
            visible: !aboutRoot.runningAction && aboutRoot.statusMessage.length === 0 && aboutRoot.hasBackup
            Layout.fillWidth: true
            Layout.topMargin: 4
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
            text: Translation.tr("Saved backups: %1 (latest: %2)").arg(aboutRoot.backupCount).arg(aboutRoot.latestBackup)
        }
    }

    FileDialog {
        id: exportConfigDialog
        title: Translation.tr("Export config (private info excluded)")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: [Translation.tr("JSON files (*.json)")]
        onAccepted: {
            const p = CF.FileUtils.trimFileProtocol(selectedFile.toString());
            if (!p) return;
            aboutRoot.configBusy = true;
            aboutRoot.configStatusIsError = false;
            aboutRoot.configStatusMessage = Translation.tr("Exporting config…");
            portabilityProc.action = "export";
            portabilityProc.command = ["python3", aboutRoot.portabilityScript, "export", p];
            portabilityProc.running = false;
            portabilityProc.running = true;
        }
    }

    FileDialog {
        id: importConfigDialog
        title: Translation.tr("Import config")
        fileMode: FileDialog.OpenFile
        nameFilters: [Translation.tr("JSON files (*.json)"), Translation.tr("All files (*)")]
        onAccepted: {
            const p = CF.FileUtils.trimFileProtocol(selectedFile.toString());
            if (!p) return;
            aboutRoot.configBusy = true;
            aboutRoot.configStatusIsError = false;
            aboutRoot.configStatusMessage = Translation.tr("Importing config…");
            portabilityProc.action = "import";
            portabilityProc.command = ["python3", aboutRoot.portabilityScript, "import", p];
            portabilityProc.running = false;
            portabilityProc.running = true;
        }
    }

    Process {
        id: portabilityProc
        property string action: "export"
        stdout: StdioCollector {
            id: portabilityOut
            onStreamFinished: {
                aboutRoot.configBusy = false;
                try {
                    const res = JSON.parse(portabilityOut.text || "{}");
                    if (res.ok) {
                        aboutRoot.configStatusIsError = false;
                        if (portabilityProc.action === "export") {
                            aboutRoot.configStatusMessage = Translation.tr("Exported %1 sections to %2 (passwords, keys, and personal info excluded).").arg(res.sections).arg(res.path);
                        } else {
                            aboutRoot.configStatusMessage = Translation.tr("Imported %1 sections! Your local private info was preserved. Reloading…").arg(res.sections);
                            Quickshell.execDetached(["qs", "-c", "ii", "ipc", "call", "panelFamily", "reload"]);
                        }
                    } else {
                        aboutRoot.configStatusIsError = true;
                        aboutRoot.configStatusMessage = res.error || Translation.tr("Operation failed.");
                    }
                } catch (e) {
                    aboutRoot.configStatusIsError = true;
                    aboutRoot.configStatusMessage = Translation.tr("Failed to parse result.");
                }
            }
        }
        onExited: (code) => {
            if (code !== 0 && aboutRoot.configBusy) {
                aboutRoot.configBusy = false;
                aboutRoot.configStatusIsError = true;
                aboutRoot.configStatusMessage = Translation.tr("Config operation failed (exit code %1)").arg(code);
            }
        }
    }

    ContentSection {
        icon: "tune"
        title: Translation.tr("Configuration")

        Flow {
            Layout.fillWidth: true
            spacing: 8

            RippleButtonWithIcon {
                id: openConfigFileBtn
                property bool justCopied: false
                materialIcon: justCopied ? "check" : "edit"
                mainText: justCopied ? Translation.tr("Path copied") : Translation.tr("Config file")
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colPrimaryContainer
                onClicked: Qt.openUrlExternally(`${Directories.config}/logical-impulse/config.json`)
                altAction: () => {
                    Quickshell.clipboardText = CF.FileUtils.trimFileProtocol(`${Directories.config}/logical-impulse/config.json`);
                    openConfigFileBtn.justCopied = true;
                    configCopyTimer.restart();
                }
                StyledToolTip {
                    text: Translation.tr("Open the shell config file\nAlternatively right-click to copy path")
                }
                Timer {
                    id: configCopyTimer
                    interval: 1500
                    onTriggered: openConfigFileBtn.justCopied = false
                }
            }

            RippleButtonWithIcon {
                materialIcon: "upload"
                mainText: Translation.tr("Export config")
                enabled: !aboutRoot.configBusy
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colPrimaryContainer
                onClicked: exportConfigDialog.open()
            }

            RippleButtonWithIcon {
                materialIcon: "download"
                mainText: Translation.tr("Import config")
                enabled: !aboutRoot.configBusy
                colBackground: Appearance.colors.colLayer1
                colBackgroundHover: Appearance.colors.colPrimaryContainer
                onClicked: importConfigDialog.open()
            }
        }

        Rectangle {
            visible: aboutRoot.configStatusMessage.length > 0
            Layout.fillWidth: true
            implicitHeight: configStatusRow.implicitHeight + 14
            radius: Appearance.rounding.small
            color: aboutRoot.configStatusIsError
                ? Appearance.colors.colErrorContainer
                : Appearance.colors.colPrimaryContainer

            RowLayout {
                id: configStatusRow
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8

                MaterialSymbol {
                    text: aboutRoot.configStatusIsError ? "error" : "check_circle"
                    iconSize: 16
                    color: aboutRoot.configStatusIsError
                        ? Appearance.colors.colOnErrorContainer
                        : Appearance.colors.colOnPrimaryContainer
                }

                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: aboutRoot.configStatusIsError
                        ? Appearance.colors.colOnErrorContainer
                        : Appearance.colors.colOnPrimaryContainer
                    text: aboutRoot.configStatusMessage
                }

                RippleButton {
                    implicitWidth: 22
                    implicitHeight: 22
                    padding: 0
                    buttonRadius: Appearance.rounding.full
                    onClicked: aboutRoot.configStatusMessage = ""
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        text: "close"
                        iconSize: 14
                        color: aboutRoot.configStatusIsError
                            ? Appearance.colors.colOnErrorContainer
                            : Appearance.colors.colOnPrimaryContainer
                    }
                }
            }
        }
    }
}
