pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.bar
import qs.modules.ii.bar.weather
import qs.modules.ii.verticalBar as VBar

Item {
    id: pillItemRoot
    property bool vertical: false
    required property string itemId
    property var capsuleItems: []

    readonly property bool fallbackKeepAwake: itemId === "network" && Idle.inhibit && (capsuleItems?.indexOf("keepAwake") ?? -1) === -1

    readonly property bool isItemActive: {
        switch (itemId) {
            case "privacy":
                return (Config.options?.bar?.privacyIndicator ?? true) && (Privacy.micActive || Privacy.cameraActive);
            case "keepAwake":
                return Idle.inhibit;
            case "media":
                return MprisController.activePlayer != null;
            case "battery":
                return Battery.available;
            case "weather":
                return Config.options?.bar?.weather?.enable ?? false;
            case "resources":
                return true;
            case "nextEvent":
                return (Config.options?.bar?.nextEvent?.enable ?? true) && (loader.item ? loader.item.hasItem : false);
            case "pomodoro":
                return TimerService.pomodoroRunning ||
                    ((Persistent.states?.timer?.pomodoro?.pausedSecondsLeft ?? 0) > 0 &&
                     (Persistent.states?.timer?.pomodoro?.phaseDuration ?? 0) > 0);
            case "stopwatch":
                return TimerService.stopwatchRunning || TimerService.stopwatchTime > 0;
            case "timer":
                return TimerService.pomodoroRunning || TimerService.stopwatchRunning ||
                    TimerService.stopwatchTime > 0 ||
                    ((Persistent.states?.timer?.pomodoro?.pausedSecondsLeft ?? 0) > 0 &&
                     (Persistent.states?.timer?.pomodoro?.phaseDuration ?? 0) > 0);
            default:
                return true;
        }
    }

    readonly property real effectivePillHeight: Config.options?.bar?.pills?.height ?? (vertical ? Appearance.sizes.baseVerticalBarWidth : Appearance.sizes.baseBarHeight)
    readonly property real buttonSize: Math.max(22, effectivePillHeight - 8)
    readonly property real pillIconSize: (effectivePillHeight >= 44) ? Appearance.font.pixelSize.huge : ((effectivePillHeight >= 34) ? Appearance.font.pixelSize.larger : Appearance.font.pixelSize.normal)

    readonly property real baseWidth: isItemActive ? (loader.item ? (loader.item.implicitWidth !== undefined ? loader.item.implicitWidth : buttonSize) : buttonSize) : 0
    readonly property real baseHeight: isItemActive ? (loader.item ? (loader.item.implicitHeight !== undefined ? loader.item.implicitHeight : buttonSize) : buttonSize) : 0

    implicitWidth: vertical ?
        ((isItemActive || fallbackKeepAwake) ? (loader.item?.implicitWidth ? Math.min(effectivePillHeight, loader.item.implicitWidth) : buttonSize) : 0) :
        (baseWidth + (fallbackKeepAwake ? (buttonSize + 6) : 0))

    implicitHeight: vertical ?
        (baseHeight + (fallbackKeepAwake ? (buttonSize + 6) : 0)) :
        ((isItemActive || fallbackKeepAwake) ? buttonSize : 0)

    width: implicitWidth
    height: implicitHeight
    visible: isItemActive || fallbackKeepAwake
    Layout.alignment: vertical ? Qt.AlignHCenter : Qt.AlignVCenter
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight

    GridLayout {
        anchors.centerIn: parent
        columns: pillItemRoot.vertical ? 1 : 2
        rowSpacing: 6
        columnSpacing: 6

        Revealer {
            reveal: pillItemRoot.fallbackKeepAwake
            Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            RippleButton {
                id: dynamicKeepAwakeBtn
                implicitWidth: pillItemRoot.buttonSize
                implicitHeight: pillItemRoot.buttonSize
                buttonRadius: Appearance.rounding.full
                colBackground: "transparent"
                colBackgroundHover: Appearance.colors.colLayer1Hover
                colRipple: Appearance.colors.colLayer1Active
                onClicked: Idle.toggle()

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "coffee"
                    iconSize: pillItemRoot.pillIconSize
                    color: Appearance.colors.colOnLayer0
                }

                PopupToolTip {
                    visible: dynamicKeepAwakeBtn.hovered
                    text: Translation.tr("Keep system awake: active (click to toggle)")
                }
            }
        }

        Loader {
            id: loader
            Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            Layout.preferredWidth: pillItemRoot.isItemActive ? (item ? (item.implicitWidth !== undefined ? item.implicitWidth : 28) : 28) : 0
            Layout.preferredHeight: pillItemRoot.isItemActive ? (item ? (item.implicitHeight !== undefined ? item.implicitHeight : 28) : 28) : 0
            visible: pillItemRoot.isItemActive
            sourceComponent: {
                switch (pillItemRoot.itemId) {
                case "launcher": return launcherComp;
                case "workspaces": return workspacesComp;
                case "activeWindow": return activeWindowComp;
                case "clock": return clockComp;
                case "media": return mediaComp;
                case "nextEvent": return nextEventComp;
                case "pomodoro": return pomodoroComp;
                case "stopwatch": return stopwatchComp;
                case "timer": return timerComp;
                case "dot": return dotComp;
                case "tray": return trayComp;
                case "privacy": return privacyComp;
                case "keepAwake": return keepAwakeComp;
                case "battery": return batteryComp;
                case "utilButtons": return utilButtonsComp;
                case "weather": return weatherComp;
                case "resources": return resourcesComp;
                case "statusIndicators": return statusIndicatorsComp;
                case "network": return networkComp;
                case "hotspot": return hotspotComp;
                case "volume": return volumeComp;
                case "notifications": return notificationsComp;
                case "bluetooth": return bluetoothComp;
                case "keyboard": return keyboardComp;
                case "ocr": return ocrComp;
                case "qrScanner": return qrScannerComp;
                default: return null;
                }
            }
        }
    }

    Component {
        id: launcherComp
        LeftSidebarButton {
            colBackground: "transparent"
        }
    }

    Component {
        id: workspacesComp
        Workspaces {
            vertical: pillItemRoot.vertical
            Layout.fillHeight: !pillItemRoot.vertical
            Layout.fillWidth: pillItemRoot.vertical
        }
    }

    Component {
        id: activeWindowComp
        Loader {
            sourceComponent: pillItemRoot.vertical ? verticalActiveWindowComp : horizontalActiveWindowComp
        }
    }

    Component {
        id: horizontalActiveWindowComp
        ActiveWindow {
            Layout.fillHeight: true
            implicitWidth: 160
            width: 160
        }
    }

    Component {
        id: verticalActiveWindowComp
        Item {
            implicitWidth: pillItemRoot.buttonSize
            implicitHeight: pillItemRoot.buttonSize
            AppIcon {
                anchors.centerIn: parent
                implicitSize: 22
                source: {
                    const win = ToplevelManager.activeToplevel;
                    const appClass = win?.appId || win?.HyprlandToplevel?.class;
                    return Quickshell.iconPath(AppSearch.guessIcon(appClass), "application-x-executable");
                }
            }
        }
    }

    Component {
        id: clockComp
        Loader {
            sourceComponent: pillItemRoot.vertical ? verticalClockComp : horizontalClockComp
        }
    }

    Component {
        id: horizontalClockComp
        ClockWidget {
            id: clockWidget
            Layout.alignment: Qt.AlignVCenter
            showDate: Config.options?.bar?.verbose ?? true
        }
    }

    Component {
        id: verticalClockComp
        VBar.VerticalClockWidget {
            implicitWidth: pillItemRoot.buttonSize
            Layout.alignment: Qt.AlignHCenter
        }
    }

    Component {
        id: mediaComp
        Loader {
            visible: MprisController.activePlayer != null
            sourceComponent: pillItemRoot.vertical ? verticalMediaComp : horizontalMediaComp
        }
    }

    Component {
        id: horizontalMediaComp
        Media {
            visible: MprisController.activePlayer != null
            compactTitle: true
            maxTextWidth: 160
        }
    }

    Component {
        id: verticalMediaComp
        VBar.VerticalMedia {
            implicitWidth: pillItemRoot.buttonSize
            visible: MprisController.activePlayer != null
        }
    }

    Component {
        id: nextEventComp
        NextEventWidget {
            vertical: pillItemRoot.vertical
            visible: Config.options?.bar?.nextEvent?.enable ?? true
        }
    }

    Component {
        id: pomodoroComp
        TimerIndicator {
            vertical: pillItemRoot.vertical
            mode: "pomodoro"
        }
    }

    Component {
        id: stopwatchComp
        TimerIndicator {
            vertical: pillItemRoot.vertical
            mode: "stopwatch"
        }
    }

    Component {
        id: timerComp
        TimerIndicator {
            vertical: pillItemRoot.vertical
            mode: "both"
        }
    }

    Component {
        id: dotComp
        Item {
            implicitWidth: pillItemRoot.vertical ? pillItemRoot.buttonSize : 10
            implicitHeight: pillItemRoot.vertical ? 10 : pillItemRoot.buttonSize

            Rectangle {
                anchors.centerIn: parent
                width: 4
                height: 4
                radius: 2
                color: Appearance.colors.colOutline
            }
        }
    }

    Component {
        id: trayComp
        SysTray {
            vertical: pillItemRoot.vertical
            invertSide: Config?.options?.bar?.bottom ?? false
        }
    }

    Component {
        id: privacyComp
        PrivacyIndicator {
            vertical: pillItemRoot.vertical
        }
    }

    Component {
        id: keepAwakeComp
        RippleButton {
            id: keepAwakeBtn
            visible: Idle.inhibit
            implicitWidth: pillItemRoot.buttonSize
            implicitHeight: pillItemRoot.buttonSize
            buttonRadius: Appearance.rounding.full
            colBackground: "transparent"
            colBackgroundHover: Appearance.colors.colLayer1Hover
            colRipple: Appearance.colors.colLayer1Active
            onClicked: Idle.toggle()

            MaterialSymbol {
                anchors.centerIn: parent
                text: "coffee"
                iconSize: pillItemRoot.pillIconSize
                color: Appearance.colors.colOnLayer0
            }

            PopupToolTip {
                visible: keepAwakeBtn.hovered
                text: Translation.tr("Keep system awake: active (click to toggle)")
            }
        }
    }

    Component {
        id: batteryComp
        Loader {
            visible: Battery.available
            sourceComponent: pillItemRoot.vertical ? verticalBatteryComp : horizontalBatteryComp
        }
    }

    Component {
        id: horizontalBatteryComp
        BatteryIndicator {
            visible: Battery.available
        }
    }

    Component {
        id: verticalBatteryComp
        VBar.BatteryIndicator {
            visible: Battery.available
        }
    }

    Component {
        id: utilButtonsComp
        UtilButtons {
            vertical: pillItemRoot.vertical
        }
    }

    Component {
        id: weatherComp
        WeatherBar {
            vertical: pillItemRoot.vertical
            visible: Config.options?.bar?.weather?.enable ?? false
        }
    }

    Component {
        id: resourcesComp
        Loader {
            sourceComponent: pillItemRoot.vertical ? verticalResourcesComp : horizontalResourcesComp
        }
    }

    Component {
        id: horizontalResourcesComp
        Resources {
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        }
    }

    Component {
        id: verticalResourcesComp
        VBar.Resources {
            anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
        }
    }

    Component {
        id: statusIndicatorsComp
        RippleButton {
            id: statusBtn
            implicitWidth: pillItemRoot.vertical ? pillItemRoot.buttonSize : (indLayout.implicitWidth + 14)
            implicitHeight: pillItemRoot.vertical ? (indLayout.implicitHeight + 14) : pillItemRoot.buttonSize
            buttonRadius: Appearance.rounding.full
            colBackground: "transparent"
            colBackgroundHover: Appearance.colors.colLayer1Hover
            colRipple: Appearance.colors.colLayer1Active
            colBackgroundToggled: Appearance.colors.colSecondaryContainer
            colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
            colRippleToggled: Appearance.colors.colSecondaryContainerActive
            toggled: GlobalStates.sidebarRightOpen
            property color colText: toggled ? Appearance.m3colors.m3onSecondaryContainer : Appearance.colors.colOnLayer0

            onPressed: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen

            GridLayout {
                id: indLayout
                anchors.centerIn: parent
                columns: pillItemRoot.vertical ? 1 : 8
                rowSpacing: 8
                columnSpacing: 8

                Revealer {
                    reveal: Audio.sink?.audio?.muted ?? false
                    Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "volume_off"
                        iconSize: pillItemRoot.pillIconSize
                        color: statusBtn.colText
                    }
                }
                Revealer {
                    reveal: Audio.source?.audio?.muted ?? false
                    Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "mic_off"
                        iconSize: pillItemRoot.pillIconSize
                        color: statusBtn.colText
                    }
                }
                Revealer {
                    reveal: Notifications.silent || Notifications.unread > 0
                    Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    NotificationUnreadCount {
                        anchors.centerIn: parent
                        color: statusBtn.colText
                        iconSize: pillItemRoot.pillIconSize
                    }
                }
                MaterialSymbol {
                    Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    text: Network.materialSymbol
                    iconSize: pillItemRoot.pillIconSize
                    color: statusBtn.colText
                }
                Revealer {
                    reveal: HotspotService.active
                    Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "wifi_tethering"
                        iconSize: pillItemRoot.pillIconSize
                        color: statusBtn.colText
                    }
                }
                MaterialSymbol {
                    Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    visible: BluetoothStatus.available
                    text: BluetoothStatus.connected ? "bluetooth_connected" : BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled"
                    iconSize: pillItemRoot.pillIconSize
                    color: statusBtn.colText
                }
                Revealer {
                    reveal: Idle.inhibit
                    Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "coffee"
                        iconSize: pillItemRoot.pillIconSize
                        color: statusBtn.colText
                    }
                }
                Revealer {
                    reveal: (Config.options?.bar?.privacyIndicator ?? true) &&
                            (Privacy.micActive || Privacy.cameraActive) &&
                            (pillItemRoot.capsuleItems?.indexOf("privacy") ?? -1) === -1
                    Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    implicitHeight: pillItemRoot.pillIconSize
                    PrivacyIndicator {
                        vertical: pillItemRoot.vertical
                        anchors.centerIn: parent
                    }
                }
            }
        }
    }

    Component {
        id: volumeComp
        FocusedScrollMouseArea {
            implicitWidth: pillItemRoot.vertical ? pillItemRoot.buttonSize : (volLayout.implicitWidth + 12)
            implicitHeight: pillItemRoot.vertical ? (volLayout.implicitHeight + 8) : pillItemRoot.buttonSize
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onScrollDown: Audio.decrementVolume()
            onScrollUp: Audio.incrementVolume()
            onMovedAway: GlobalStates.osdVolumeOpen = false
            onClicked: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen

            GridLayout {
                id: volLayout
                anchors.centerIn: parent
                columns: pillItemRoot.vertical ? 1 : 2
                rowSpacing: 2
                columnSpacing: 4
                MaterialSymbol {
                    Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    text: (Audio.sink?.audio?.muted ?? false) ? "volume_off" : (Audio.volume > 0.5 ? "volume_up" : (Audio.volume > 0 ? "volume_down" : "volume_mute"))
                    iconSize: pillItemRoot.pillIconSize
                    color: Appearance.colors.colOnLayer0
                }
                StyledText {
                    Layout.alignment: pillItemRoot.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                    text: Math.round((Audio.volume ?? 0) * 100) + (pillItemRoot.vertical ? "" : "%")
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colOnLayer0
                }
            }
        }
    }

    Component {
        id: networkComp
        RippleButton {
            implicitWidth: pillItemRoot.buttonSize
            implicitHeight: pillItemRoot.buttonSize
            buttonRadius: Appearance.rounding.full
            colBackground: "transparent"
            colBackgroundHover: Appearance.colors.colLayer1Hover
            colRipple: Appearance.colors.colLayer1Active
            colBackgroundToggled: Appearance.colors.colSecondaryContainer
            colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
            colRippleToggled: Appearance.colors.colSecondaryContainerActive
            toggled: GlobalStates.sidebarRightOpen
            onPressed: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
            MaterialSymbol {
                anchors.centerIn: parent
                text: Network.materialSymbol
                iconSize: pillItemRoot.pillIconSize
                color: parent.toggled ? Appearance.m3colors.m3onSecondaryContainer : Appearance.colors.colOnLayer0
            }
        }
    }

    Component {
        id: hotspotComp
        RippleButton {
            visible: HotspotService.active
            implicitWidth: pillItemRoot.buttonSize
            implicitHeight: pillItemRoot.buttonSize
            buttonRadius: Appearance.rounding.full
            colBackground: "transparent"
            colBackgroundHover: Appearance.colors.colLayer1Hover
            colRipple: Appearance.colors.colLayer1Active
            colBackgroundToggled: Appearance.colors.colSecondaryContainer
            colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
            colRippleToggled: Appearance.colors.colSecondaryContainerActive
            toggled: GlobalStates.sidebarRightOpen
            onPressed: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
            MaterialSymbol {
                anchors.centerIn: parent
                text: "wifi_tethering"
                iconSize: pillItemRoot.pillIconSize
                color: parent.toggled ? Appearance.m3colors.m3onSecondaryContainer : Appearance.colors.colPrimary
            }
        }
    }

    Component {
        id: notificationsComp
        RippleButton {
            implicitWidth: pillItemRoot.buttonSize
            implicitHeight: pillItemRoot.buttonSize
            buttonRadius: Appearance.rounding.full
            colBackground: "transparent"
            colBackgroundHover: Appearance.colors.colLayer1Hover
            colRipple: Appearance.colors.colLayer1Active
            colBackgroundToggled: Appearance.colors.colSecondaryContainer
            colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
            colRippleToggled: Appearance.colors.colSecondaryContainerActive
            toggled: GlobalStates.sidebarRightOpen
            onPressed: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
            NotificationUnreadCount {
                anchors.centerIn: parent
                color: parent.toggled ? Appearance.m3colors.m3onSecondaryContainer : Appearance.colors.colOnLayer0
                iconSize: pillItemRoot.pillIconSize
            }
        }
    }

    Component {
        id: bluetoothComp
        RippleButton {
            visible: BluetoothStatus.available
            implicitWidth: pillItemRoot.buttonSize
            implicitHeight: pillItemRoot.buttonSize
            buttonRadius: Appearance.rounding.full
            colBackground: "transparent"
            colBackgroundHover: Appearance.colors.colLayer1Hover
            colRipple: Appearance.colors.colLayer1Active
            colBackgroundToggled: Appearance.colors.colSecondaryContainer
            colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
            colRippleToggled: Appearance.colors.colSecondaryContainerActive
            toggled: GlobalStates.sidebarRightOpen
            onPressed: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
            MaterialSymbol {
                anchors.centerIn: parent
                text: BluetoothStatus.connected ? "bluetooth_connected" : BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled"
                iconSize: pillItemRoot.pillIconSize
                color: parent.toggled ? Appearance.m3colors.m3onSecondaryContainer : Appearance.colors.colOnLayer0
            }
        }
    }

    Component {
        id: keyboardComp
        HyprlandXkbIndicator {
            vertical: pillItemRoot.vertical
            color: Appearance.colors.colOnLayer0
        }
    }

    Component {
        id: ocrComp
        RippleButton {
            id: ocrBtn
            implicitWidth: pillItemRoot.buttonSize
            implicitHeight: pillItemRoot.buttonSize
            buttonRadius: Appearance.rounding.full
            colBackground: "transparent"
            colBackgroundHover: Appearance.colors.colLayer1Hover
            colRipple: Appearance.colors.colLayer1Active
            onClicked: Quickshell.execDetached(["qs", "-p", Quickshell.shellPath(""), "ipc", "call", "region", "ocr"])
            MaterialSymbol {
                anchors.centerIn: parent
                text: "document_scanner"
                iconSize: pillItemRoot.pillIconSize
                color: Appearance.colors.colOnLayer0
            }
            PopupToolTip {
                visible: ocrBtn.hovered
                text: Translation.tr("Extract text (OCR)")
            }
        }
    }

    Component {
        id: qrScannerComp
        RippleButton {
            id: qrBtn
            implicitWidth: pillItemRoot.buttonSize
            implicitHeight: pillItemRoot.buttonSize
            buttonRadius: Appearance.rounding.full
            colBackground: "transparent"
            colBackgroundHover: Appearance.colors.colLayer1Hover
            colRipple: Appearance.colors.colLayer1Active
            onClicked: Quickshell.execDetached(["qs", "-p", Quickshell.shellPath(""), "ipc", "call", "region", "qr"])
            MaterialSymbol {
                anchors.centerIn: parent
                text: "qr_code_scanner"
                iconSize: pillItemRoot.pillIconSize
                color: Appearance.colors.colOnLayer0
            }
            PopupToolTip {
                visible: qrBtn.hovered
                text: Translation.tr("Scan QR code")
            }
        }
    }
}
