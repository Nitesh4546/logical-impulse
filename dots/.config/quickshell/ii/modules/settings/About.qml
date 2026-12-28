import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentPage {
    id: aboutRoot
    forceWidth: true

    readonly property string updaterScript: Quickshell.shellPath("scripts/dotfiles/update_dotfiles.sh").replace(/^file:\/\//, "")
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
                onClicked: {
                    Qt.openUrlExternally(SystemInfo.documentationUrl)
                }
            }
            RippleButtonWithIcon {
                materialIcon: "support"
                mainText: Translation.tr("Help & Support")
                onClicked: {
                    Qt.openUrlExternally(SystemInfo.supportUrl)
                }
            }
            RippleButtonWithIcon {
                materialIcon: "bug_report"
                mainText: Translation.tr("Report a Bug")
                onClicked: {
                    Qt.openUrlExternally(SystemInfo.bugReportUrl)
                }
            }
            RippleButtonWithIcon {
                materialIcon: "policy"
                materialIconFill: false
                mainText: Translation.tr("Privacy Policy")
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
                onClicked: {
                    Qt.openUrlExternally("https://github.com/Nitesh4546/logical-impulse")
                }
            }
            RippleButtonWithIcon {
                materialIcon: "bug_report"
                mainText: Translation.tr("Issues")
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
                colBackground: Appearance.colors.colPrimaryContainer
                colBackgroundHover: Appearance.colors.colPrimaryContainerHover
                onClicked: aboutRoot.runDotfilesAction("update")
            }
            RippleButtonWithIcon {
                materialIcon: "history"
                mainText: aboutRoot.runningAction && aboutRoot.activeAction === "rollback"
                    ? Translation.tr("Restoring…")
                    : Translation.tr("Backtrack")
                enabled: !aboutRoot.runningAction && aboutRoot.hasBackup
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
}
