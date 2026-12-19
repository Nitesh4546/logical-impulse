import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentPage {
    id: advancedConfigRoot
    forceWidth: true
    property bool showResetGoogleSyncDialog: false

    function linkifyErrorText(raw) {
        if (!raw) return "";
        const escaped = String(raw)
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;");
        return escaped.replace(/(https?:\/\/[^\s<>"']+)/g, '<a href="$1">here</a>');
    }

    Process {
        id: pickGoogleCredsProc
        command: [
            "bash", "-c",
            `if command -v kdialog &>/dev/null; then
                kdialog --geometry 900x600 --getopenfilename "$HOME" "*.json|JSON Files" --title "Select Google OAuth credentials.json"
            elif command -v zenity &>/dev/null; then
                zenity --file-selection --title="Select Google OAuth credentials.json" --file-filter="JSON Files | *.json"
            fi`
        ]
        stdout: StdioCollector {
            id: googleCredsPickerStdout
            onStreamFinished: {
                const selected = googleCredsPickerStdout.text.trim();
                if (selected.length > 0) {
                    googleCredsPathField.text = selected;
                }
            }
        }
    }

    ContentSection {
        icon: "colors"
        title: Translation.tr("Color generation")

        ConfigSwitch {
            buttonIcon: "hardware"
            text: Translation.tr("Shell & utilities")
            checked: Config.options.appearance.wallpaperTheming.enableAppsAndShell
            onCheckedChanged: {
                Config.options.appearance.wallpaperTheming.enableAppsAndShell = checked;
            }
        }
        ConfigSwitch {
            buttonIcon: "tv_options_input_settings"
            text: Translation.tr("Qt apps")
            checked: Config.options.appearance.wallpaperTheming.enableQtApps
            onCheckedChanged: {
                Config.options.appearance.wallpaperTheming.enableQtApps = checked;
            }
            StyledToolTip {
                text: Translation.tr("Shell & utilities theming must also be enabled")
            }
        }
        ConfigSwitch {
            buttonIcon: "terminal"
            text: Translation.tr("Terminal")
            checked: Config.options.appearance.wallpaperTheming.enableTerminal
            onCheckedChanged: {
                Config.options.appearance.wallpaperTheming.enableTerminal = checked;
            }
            StyledToolTip {
                text: Translation.tr("Shell & utilities theming must also be enabled")
            }
        }
        ConfigRow {
            uniform: true
            ConfigSwitch {
                buttonIcon: "dark_mode"
                text: Translation.tr("Force dark mode in terminal")
                checked: Config.options.appearance.wallpaperTheming.terminalGenerationProps.forceDarkMode
                onCheckedChanged: {
                     Config.options.appearance.wallpaperTheming.terminalGenerationProps.forceDarkMode= checked;
                }
                StyledToolTip {
                    text: Translation.tr("Ignored if terminal theming is not enabled")
                }
            }
        }

        ConfigSpinBox {
            icon: "invert_colors"
            text: Translation.tr("Terminal: Harmony (%)")
            value: Config.options.appearance.wallpaperTheming.terminalGenerationProps.harmony * 100
            from: 0
            to: 100
            stepSize: 10
            onValueChanged: {
                Config.options.appearance.wallpaperTheming.terminalGenerationProps.harmony = value / 100;
            }
        }
        ConfigSpinBox {
            icon: "gradient"
            text: Translation.tr("Terminal: Harmonize threshold")
            value: Config.options.appearance.wallpaperTheming.terminalGenerationProps.harmonizeThreshold
            from: 0
            to: 100
            stepSize: 10
            onValueChanged: {
                Config.options.appearance.wallpaperTheming.terminalGenerationProps.harmonizeThreshold = value;
            }
        }
        ConfigSpinBox {
            icon: "format_color_text"
            text: Translation.tr("Terminal: Foreground boost (%)")
            value: Config.options.appearance.wallpaperTheming.terminalGenerationProps.termFgBoost * 100
            from: 0
            to: 100
            stepSize: 10
            onValueChanged: {
                Config.options.appearance.wallpaperTheming.terminalGenerationProps.termFgBoost = value / 100;
            }
        }
    }

    ContentSection {
        icon: "privacy_tip"
        title: Translation.tr("Privacy")

        ConfigSwitch {
            buttonIcon: "fiber_manual_record"
            text: Translation.tr("Show privacy indicator (mic/camera in use)")
            checked: Config.options.bar.privacyIndicator
            onCheckedChanged: {
                Config.options.bar.privacyIndicator = checked;
            }
        }

        ConfigSwitch {
            buttonIcon: "visibility_off"
            text: Translation.tr("Hide window previews in Overview (privacy mode)")
            checked: Config.options.overview.privacyMode
            onCheckedChanged: {
                Config.options.overview.privacyMode = checked;
            }
            StyledToolTip {
                text: Translation.tr("Overview shows only app icons. Press Super+, to open the full Overview.")
            }
        }

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: 12
            color: Appearance.colors.colSubtext
            font.pixelSize: Appearance.font.pixelSize.smaller
            text: Translation.tr("Overview shows only app icons. Press Super+, to open the full Overview.")
        }
    }

    ContentSection {
        icon: "sync"
        title: Translation.tr("Google Sync")
        headerAction: RippleButton {
            implicitWidth: 28
            implicitHeight: 28
            padding: 0
            buttonRadius: 14
            colBackground: Appearance.colors.colLayer2
            colBackgroundHover: Appearance.colors.colLayer2Hover
            onClicked: Quickshell.execDetached([Quickshell.shellPath("scripts/google/open-guide.sh").replace(/^file:\/\//, "")])
            contentItem: Item {
                anchors.fill: parent
                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "help"
                    iconSize: 18
                    color: Appearance.colors.colSubtext
                }
            }
            StyledToolTip {
                text: Translation.tr("Google Sync setup guide")
            }
        }

        // State A: no credentials yet
        ColumnLayout {
            visible: !GoogleSync.hasCredentials && !GoogleSync.authorizing
            Layout.fillWidth: true
            spacing: 8

            ConfigRow {
                Layout.fillWidth: true

                MaterialTextField {
                    id: googleCredsPathField
                    Layout.fillWidth: true
                    Layout.minimumWidth: 120
                    Layout.preferredWidth: 200
                    placeholderText: Translation.tr("Path to Google OAuth credentials.json")
                    onAccepted: GoogleSync.submitCredentialsPath(googleCredsPathField.text)
                }

                RippleButtonWithIcon {
                    materialIcon: "folder_open"
                    mainText: Translation.tr("Browse")
                    enabled: !pickGoogleCredsProc.running
                    onClicked: {
                        pickGoogleCredsProc.running = false;
                        pickGoogleCredsProc.running = true;
                    }
                }

                RippleButtonWithIcon {
                    materialIcon: "key"
                    mainText: Translation.tr("Connect")
                    colBackground: Appearance.colors.colPrimaryContainer
                    colBackgroundHover: Appearance.colors.colPrimaryContainerHover
                    onClicked: GoogleSync.submitCredentialsPath(googleCredsPathField.text)
                }
            }

            StyledText {
                visible: GoogleSync.setupError.length > 0
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                wrapMode: Text.Wrap
                textFormat: Text.RichText
                linkColor: Appearance.colors.colPrimary
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colError
                text: advancedConfigRoot.linkifyErrorText(GoogleSync.setupError)
                onLinkActivated: link => Quickshell.execDetached(["xdg-open", link])
                HoverHandler {
                    cursorShape: parent.hoveredLink.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
            }
        }

        // State B: authorizing
        ColumnLayout {
            visible: GoogleSync.authorizing
            Layout.fillWidth: true
            spacing: 8

            ConfigRow {
                Layout.fillWidth: true

                MaterialSymbol {
                    Layout.leftMargin: 10
                    Layout.alignment: Qt.AlignVCenter
                    text: "hourglass_top"
                    iconSize: 20
                    color: Appearance.colors.colPrimary
                }

                StyledText {
                    Layout.fillWidth: true
                    text: Translation.tr("Waiting for Google authorization…")
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer1
                }

                RippleButtonWithIcon {
                    materialIcon: "close"
                    mainText: Translation.tr("Cancel")
                    onClicked: GoogleSync.cancelAuth()
                }
            }
        }

        // Credentials present but not yet authorized (e.g. after cancelling auth)
        ColumnLayout {
            visible: GoogleSync.hasCredentials && !GoogleSync.authenticated && !GoogleSync.authorizing
            Layout.fillWidth: true
            spacing: 8

            ConfigRow {
                Layout.fillWidth: true

                StyledText {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                    text: Translation.tr("Credentials saved. Authorize your Google account to start syncing.")
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colSubtext
                    wrapMode: Text.Wrap
                }

                RippleButtonWithIcon {
                    materialIcon: "login"
                    mainText: Translation.tr("Authorize")
                    colBackground: Appearance.colors.colPrimaryContainer
                    colBackgroundHover: Appearance.colors.colPrimaryContainerHover
                    onClicked: GoogleSync.startAuth()
                }

                RippleButtonWithIcon {
                    materialIcon: "restart_alt"
                    mainText: Translation.tr("Reset sync")
                    onClicked: advancedConfigRoot.showResetGoogleSyncDialog = true
                }
            }

            StyledText {
                visible: GoogleSync.setupError.length > 0
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                wrapMode: Text.Wrap
                textFormat: Text.RichText
                linkColor: Appearance.colors.colPrimary
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colError
                text: advancedConfigRoot.linkifyErrorText(GoogleSync.setupError)
                onLinkActivated: link => Quickshell.execDetached(["xdg-open", link])
                HoverHandler {
                    cursorShape: parent.hoveredLink.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
            }
        }

        // State C: connected
        ColumnLayout {
            visible: GoogleSync.authenticated && !GoogleSync.authorizing
            Layout.fillWidth: true
            spacing: 8

            ConfigRow {
                Layout.fillWidth: true

                MaterialSymbol {
                    Layout.leftMargin: 10
                    Layout.alignment: Qt.AlignVCenter
                    text: "account_circle"
                    iconSize: 20
                    color: Appearance.colors.colPrimary
                }

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer1
                    text: GoogleSync.account.length > 0
                        ? Translation.tr("Account: %1").arg(GoogleSync.account)
                        : Translation.tr("Connected")
                }

                RippleButtonWithIcon {
                    materialIcon: "restart_alt"
                    mainText: Translation.tr("Reset sync")
                    onClicked: advancedConfigRoot.showResetGoogleSyncDialog = true
                }
            }

            ConfigSwitch {
                buttonIcon: "sync"
                text: Translation.tr("Enable Google Sync")
                checked: Config.options.googleSync.enable
                onCheckedChanged: {
                    Config.options.googleSync.enable = checked;
                }
            }

            ConfigRow {
                Layout.fillWidth: true

                ConfigSwitch {
                    Layout.fillWidth: true
                    enabled: Config.options.googleSync.enable
                    buttonIcon: "calendar_month"
                    text: Translation.tr("Google Calendar")
                    checked: Config.options.googleSync.calendar.enable
                    onCheckedChanged: {
                        Config.options.googleSync.calendar.enable = checked;
                    }
                }

                RippleButton {
                    id: calSyncNowBtn
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 34
                    implicitHeight: 34
                    padding: 0
                    buttonRadius: Appearance.rounding.full
                    colBackground: Appearance.colors.colLayer2
                    colBackgroundHover: Appearance.colors.colLayer2Hover
                    enabled: GoogleSync.canSyncCalendar && !GoogleSync.calendarSyncing
                    onClicked: GoogleSync.syncNow("calendar")

                    contentItem: MaterialSymbol {
                        id: calSyncIcon
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: GoogleSync.calendarSyncing ? "progress_activity" : "sync"
                        iconSize: 18
                        color: calSyncNowBtn.enabled ? Appearance.colors.colPrimary : Appearance.colors.colSubtext

                        RotationAnimation on rotation {
                            running: GoogleSync.calendarSyncing
                            from: 0
                            to: 360
                            duration: 900
                            loops: Animation.Infinite
                            onStopped: calSyncIcon.rotation = 0
                        }
                    }

                    StyledToolTip {
                        text: GoogleSync.calendarLastSyncedAt.length > 0
                            ? Translation.tr("Sync now (last: %1)").arg(GoogleSync.calendarLastSyncedAt)
                            : Translation.tr("Sync now")
                    }
                }
            }

            ConfigRow {
                Layout.fillWidth: true

                ConfigSwitch {
                    Layout.fillWidth: true
                    enabled: Config.options.googleSync.enable
                    buttonIcon: "task_alt"
                    text: Translation.tr("Google Tasks")
                    checked: Config.options.googleSync.tasks.enable
                    onCheckedChanged: {
                        Config.options.googleSync.tasks.enable = checked;
                    }
                }

                RippleButton {
                    id: tasksSyncNowBtn
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 34
                    implicitHeight: 34
                    padding: 0
                    buttonRadius: Appearance.rounding.full
                    colBackground: Appearance.colors.colLayer2
                    colBackgroundHover: Appearance.colors.colLayer2Hover
                    enabled: GoogleSync.canSyncTasks && !GoogleSync.tasksSyncing
                    onClicked: GoogleSync.syncNow("tasks")

                    contentItem: MaterialSymbol {
                        id: tasksSyncIcon
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: GoogleSync.tasksSyncing ? "progress_activity" : "sync"
                        iconSize: 18
                        color: tasksSyncNowBtn.enabled ? Appearance.colors.colPrimary : Appearance.colors.colSubtext

                        RotationAnimation on rotation {
                            running: GoogleSync.tasksSyncing
                            from: 0
                            to: 360
                            duration: 900
                            loops: Animation.Infinite
                            onStopped: tasksSyncIcon.rotation = 0
                        }
                    }

                    StyledToolTip {
                        text: GoogleSync.tasksLastSyncedAt.length > 0
                            ? Translation.tr("Sync now (last: %1)").arg(GoogleSync.tasksLastSyncedAt)
                            : Translation.tr("Sync now")
                    }
                }
            }

            // Per-service error area
            ColumnLayout {
                visible: GoogleSync.calendarLastError.length > 0 || GoogleSync.tasksLastError.length > 0
                Layout.fillWidth: true
                spacing: 4

                StyledText {
                    visible: GoogleSync.calendarLastError.length > 0
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                    wrapMode: Text.Wrap
                    textFormat: Text.RichText
                    linkColor: Appearance.colors.colPrimary
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colError
                    text: advancedConfigRoot.linkifyErrorText(
                        Translation.tr("Calendar (%1): %2").arg(GoogleSync.calendarLastErrorTime).arg(GoogleSync.calendarLastError)
                    )
                    onLinkActivated: link => Quickshell.execDetached(["xdg-open", link])
                    HoverHandler {
                        cursorShape: parent.hoveredLink.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }

                StyledText {
                    visible: GoogleSync.tasksLastError.length > 0
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                    wrapMode: Text.Wrap
                    textFormat: Text.RichText
                    linkColor: Appearance.colors.colPrimary
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colError
                    text: advancedConfigRoot.linkifyErrorText(
                        Translation.tr("Tasks (%1): %2").arg(GoogleSync.tasksLastErrorTime).arg(GoogleSync.tasksLastError)
                    )
                    onLinkActivated: link => Quickshell.execDetached(["xdg-open", link])
                    HoverHandler {
                        cursorShape: parent.hoveredLink.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }
            }
        }
    }

    Item {
        Layout.preferredWidth: 0
        Layout.preferredHeight: 0
        visible: false

        Loader {
            id: resetGoogleSyncDialogLoader
            active: advancedConfigRoot.showResetGoogleSyncDialog
            sourceComponent: WindowDialog {
                parent: Overlay.overlay
                anchors.fill: parent
                backgroundWidth: 400
                show: true
                onDismiss: advancedConfigRoot.showResetGoogleSyncDialog = false

                WindowDialogTitle {
                    text: Translation.tr("Reset Google Sync?")
                }

                WindowDialogParagraph {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: Translation.tr("This will delete your saved Google credentials and token, and clear cached synced events and tasks.")
                }

                WindowDialogButtonRow {
                    DialogButton {
                        buttonText: Translation.tr("Cancel")
                        onClicked: advancedConfigRoot.showResetGoogleSyncDialog = false
                    }
                    DialogButton {
                        buttonText: Translation.tr("Reset")
                        onClicked: {
                            advancedConfigRoot.showResetGoogleSyncDialog = false;
                            GoogleSync.reset();
                        }
                    }
                }
            }
        }
    }
}
