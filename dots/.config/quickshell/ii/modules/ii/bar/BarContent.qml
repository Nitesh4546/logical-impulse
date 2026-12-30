import qs.modules.ii.bar.weather
import qs.modules.ii.bar.pills
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item { // Bar content region
    id: root

    readonly property real effectivePillHeight: Config.options?.bar?.pills?.height ?? Appearance.sizes.baseBarHeight
    readonly property int pillEdgeMargin: Config.options?.bar?.pills?.edgeMargin ?? 5
    readonly property var defaultBarCapsules: Config.options?.bar?.pills?.capsules ?? []
    readonly property bool useDynamicDefaultBar: (Config.options.bar.style !== "pills") && defaultBarCapsules.length > 0
    readonly property var defaultLeftCapsules: defaultBarCapsules.filter(c => (c.anchor ?? "left") === "left" && (c.enabled ?? true))
    readonly property var defaultCenterCapsules: defaultBarCapsules.filter(c => c.anchor === "center" && (c.enabled ?? true))
    readonly property var defaultRightCapsules: defaultBarCapsules.filter(c => c.anchor === "right" && (c.enabled ?? true))
    implicitHeight: (Config.options.bar.style === "pills" || Config.options.bar.cornerStyle === 1)
        ? (effectivePillHeight + pillEdgeMargin * 2)
        : effectivePillHeight
    height: implicitHeight

    property var screen: root.QsWindow.window?.screen
    property bool warpConnected: false // Property for tracking the vpn toggling
    property var brightnessMonitor: Brightness.getMonitorForScreen(screen)
    property real useShortenedForm: (Appearance.sizes.barHellaShortenScreenWidthThreshold >= screen?.width) ? 2 : (Appearance.sizes.barShortenScreenWidthThreshold >= screen?.width) ? 1 : 0
    readonly property int centerSideModuleWidth: (useShortenedForm == 2) ? Appearance.sizes.barCenterSideModuleWidthHellaShortened : (useShortenedForm == 1) ? Appearance.sizes.barCenterSideModuleWidthShortened : Appearance.sizes.barCenterSideModuleWidth
    readonly property var pillsContent: pillsContentLoader.item

    component VerticalBarSeparator: Rectangle {
        Layout.topMargin: Appearance.sizes.baseBarHeight / 3
        Layout.bottomMargin: Appearance.sizes.baseBarHeight / 3
        Layout.fillHeight: true
        implicitWidth: 1
        color: Appearance.colors.colOutlineVariant
    }

    Loader {
        id: pillsContentLoader
        anchors.fill: parent
        active: Config.options.bar.style === "pills"
        visible: active
        sourceComponent: PillsBarContent {
            anchors.fill: parent
        }
    }

    // Background shadow
    Loader {
        active: (Config.options.bar.style !== "pills") && Config.options.bar.showBackground && Config.options.bar.cornerStyle === 1 && Config.options.bar.floatStyleShadow
        anchors.fill: barBackground
        sourceComponent: StyledRectangularShadow {
            anchors.fill: undefined // The loader's anchors act on this, and this should not have any anchor
            target: barBackground
        }
    }
    // Background
    Rectangle {
        id: barBackground
        visible: (Config.options.bar.style !== "pills")
        anchors {
            fill: parent
            margins: Config.options.bar.cornerStyle === 1 ? (Config.options?.bar?.pills?.edgeMargin ?? Appearance.sizes.hyprlandGapsOut) : 0
        }
        color: Config.options.bar.showBackground
            ? ColorUtils.applyAlpha(Appearance.colors.colLayer0, Appearance.disableEffects ? 1.0 : (Config.options?.bar?.pills?.bgOpacity ?? 0.92))
            : "transparent"
        radius: Config.options.bar.cornerStyle === 1 ? Appearance.rounding.windowRounding : 0
        border.width: Config.options.bar.cornerStyle === 1 ? 1 : 0
        border.color: Appearance.colors.colLayer0Border
    }

    // Dynamic customizable Default bar content (shares capsule/element layout from Settings -> Bar)
    Item {
        id: dynamicDefaultBarContent
        visible: root.useDynamicDefaultBar
        anchors {
            fill: parent
            topMargin: Config.options.bar.cornerStyle === 1 ? root.pillEdgeMargin : 0
            bottomMargin: Config.options.bar.cornerStyle === 1 ? root.pillEdgeMargin : 0
            leftMargin: (Config.options.bar.cornerStyle === 1 ? root.pillEdgeMargin : 0) + 10
            rightMargin: (Config.options.bar.cornerStyle === 1 ? root.pillEdgeMargin : 0) + 10
        }

        // Left click/scroll area (covers full top-left corner & empty space -> left sidebar / brightness)
        FocusedScrollMouseArea {
            id: dynLeftMouseArea
            z: 0
            anchors {
                top: parent.top
                topMargin: -(Config.options.bar.cornerStyle === 1 ? root.pillEdgeMargin : 0)
                bottom: parent.bottom
                bottomMargin: -(Config.options.bar.cornerStyle === 1 ? root.pillEdgeMargin : 0)
                left: parent.left
                leftMargin: -((Config.options.bar.cornerStyle === 1 ? root.pillEdgeMargin : 0) + 10)
                right: dynCenterRow.left
            }
            hoverEnabled: true
            readonly property bool atExtremeCorner: hovered && mouseX <= 4 && mouseY <= 4
            onScrollDown: Brightness.decreaseBrightness()
            onScrollUp: Brightness.increaseBrightness()
            onMovedAway: GlobalStates.osdBrightnessOpen = false
            onPressed: event => {
                if (event.button === Qt.LeftButton)
                    GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen;
            }

            ScrollHint {
                reveal: dynLeftMouseArea.atExtremeCorner
                icon: Hyprsunset.gamma === 100 ? "light_mode" : "wb_twilight"
                tooltipText: Translation.tr("Scroll to change brightness")
                side: "left"
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        // Right click/scroll area (covers full top-right corner & empty space -> right sidebar / volume)
        FocusedScrollMouseArea {
            id: dynRightMouseArea
            z: 0
            anchors {
                top: parent.top
                topMargin: -(Config.options.bar.cornerStyle === 1 ? root.pillEdgeMargin : 0)
                bottom: parent.bottom
                bottomMargin: -(Config.options.bar.cornerStyle === 1 ? root.pillEdgeMargin : 0)
                left: dynCenterRow.right
                right: parent.right
                rightMargin: -((Config.options.bar.cornerStyle === 1 ? root.pillEdgeMargin : 0) + 10)
            }
            hoverEnabled: true
            readonly property bool atExtremeCorner: hovered && mouseX >= width - 4 && mouseY <= 4
            onScrollDown: Audio.decrementVolume()
            onScrollUp: Audio.incrementVolume()
            onMovedAway: GlobalStates.osdVolumeOpen = false
            onPressed: event => {
                if (event.button === Qt.LeftButton)
                    GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
            }

            ScrollHint {
                reveal: dynRightMouseArea.atExtremeCorner
                icon: "volume_up"
                tooltipText: Translation.tr("Scroll to change volume")
                side: "right"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        // Left groups
        RowLayout {
            id: dynLeftRow
            z: 1
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Config.options?.bar?.pills?.gap ?? 8

            Repeater {
                model: root.useDynamicDefaultBar ? root.defaultLeftCapsules : []
                delegate: RowLayout {
                    required property var modelData
                    spacing: 6
                    Repeater {
                        model: modelData?.items ?? []
                        delegate: BarPillItem {
                            required property string modelData
                            itemId: modelData
                            vertical: false
                        }
                    }
                }
            }
        }

        // Center groups
        RowLayout {
            id: dynCenterRow
            z: 1
            anchors.centerIn: parent
            spacing: Config.options?.bar?.pills?.gap ?? 8

            Repeater {
                model: root.useDynamicDefaultBar ? root.defaultCenterCapsules : []
                delegate: RowLayout {
                    required property var modelData
                    spacing: 6
                    Repeater {
                        model: modelData?.items ?? []
                        delegate: BarPillItem {
                            required property string modelData
                            itemId: modelData
                            vertical: false
                        }
                    }
                }
            }
        }

        // Right groups
        RowLayout {
            id: dynRightRow
            z: 1
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Config.options?.bar?.pills?.gap ?? 8

            Repeater {
                model: root.useDynamicDefaultBar ? root.defaultRightCapsules : []
                delegate: RowLayout {
                    required property var modelData
                    spacing: 6
                    Repeater {
                        model: modelData?.items ?? []
                        delegate: BarPillItem {
                            required property string modelData
                            itemId: modelData
                            vertical: false
                        }
                    }
                }
            }
        }
    }

    FocusedScrollMouseArea { // Left side | scroll to change brightness
        id: barLeftSideMouseArea
        visible: (Config.options.bar.style !== "pills") && !root.useDynamicDefaultBar

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: parent.left
            right: middleSection.left
        }
        implicitWidth: leftSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight
        readonly property bool atExtremeCorner: hovered && mouseX <= 4 && mouseY <= 4

        onScrollDown: Brightness.decreaseBrightness()
        onScrollUp: Brightness.increaseBrightness()
        onMovedAway: GlobalStates.osdBrightnessOpen = false
        onPressed: event => {
            if (event.button === Qt.LeftButton)
                GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen;
        }

        // Visual content
        ScrollHint {
            reveal: barLeftSideMouseArea.atExtremeCorner
            icon: Hyprsunset.gamma === 100 ? "light_mode" : "wb_twilight"
            tooltipText: Translation.tr("Scroll to change brightness")
            side: "left"
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: leftSectionRowLayout
            anchors.fill: parent
            spacing: 0

            LeftSidebarButton { // Left sidebar button
                id: leftSidebarButton
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: Appearance.rounding.screenRounding
                colBackground: barLeftSideMouseArea.hovered ? Appearance.colors.colLayer1Hover : ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)
            }

            ActiveWindow {
                Layout.leftMargin: 10 + (leftSidebarButton.visible ? 0 : Appearance.rounding.screenRounding)
                Layout.rightMargin: Appearance.rounding.screenRounding
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.useShortenedForm === 0
            }
        }
    }

    Row { // Middle section
        id: middleSection
        visible: (Config.options.bar.style !== "pills") && !root.useDynamicDefaultBar
        anchors {
            top: parent.top
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }
        spacing: Math.min(16, Config.options?.bar?.pills?.gap ?? 4)

        BarGroup {
            id: leftCenterGroup
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: root.useShortenedForm === 0
                ? Math.min(root.centerSideModuleWidth, 300)
                : root.centerSideModuleWidth

            Resources {
                alwaysShowAllResources: root.useShortenedForm === 2
                Layout.fillWidth: root.useShortenedForm === 2
            }

            Media {
                visible: root.useShortenedForm < 2
                Layout.fillWidth: true
            }
        }

        VerticalBarSeparator {
            visible: Config.options?.bar.borderless
        }

        BarGroup {
            id: middleCenterGroup
            anchors.verticalCenter: parent.verticalCenter
            padding: workspacesWidget.widgetPadding ?? 0

            Workspaces {
                id: workspacesWidget
                Layout.fillHeight: true
                MouseArea {
                    // Right-click to toggle overview
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton

                    onPressed: event => {
                        if (event.button === Qt.RightButton) {
                            GlobalStates.overviewOpen = !GlobalStates.overviewOpen;
                        }
                    }
                }
            }
        }

        VerticalBarSeparator {
            visible: Config.options?.bar.borderless
        }

        MouseArea {
            id: rightCenterGroup
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: root.useShortenedForm === 0
                ? Math.min(root.centerSideModuleWidth, Math.max(240, rightCenterGroupContent.implicitWidth))
                : root.centerSideModuleWidth
            implicitHeight: rightCenterGroupContent.implicitHeight

            onPressed: {
                GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
            }

            BarGroup {
                id: rightCenterGroupContent
                anchors.fill: parent

                ClockWidget {
                    showDate: (Config.options.bar.verbose && root.useShortenedForm < 2)
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: true
                }

                UtilButtons {
                    visible: (Config.options.bar.verbose && root.useShortenedForm === 0)
                    Layout.alignment: Qt.AlignVCenter
                }

                BatteryIndicator {
                    visible: (root.useShortenedForm < 2 && Battery.available)
                    Layout.alignment: Qt.AlignVCenter
                }
            }
        }
    }

    FocusedScrollMouseArea { // Right side | scroll to change volume
        id: barRightSideMouseArea
        visible: (Config.options.bar.style !== "pills") && !root.useDynamicDefaultBar
        clip: true

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: middleSection.right
            right: parent.right
        }
        implicitWidth: rightSectionRowLayout.implicitWidth
        implicitHeight: Appearance.sizes.baseBarHeight
        readonly property bool atExtremeCorner: hovered && mouseX >= width - 4 && mouseY <= 4

        onScrollDown: Audio.decrementVolume();
        onScrollUp: Audio.incrementVolume();
        onMovedAway: GlobalStates.osdVolumeOpen = false;
        onPressed: event => {
            if (event.button === Qt.LeftButton) {
                GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
            }
        }

        // Visual content
        ScrollHint {
            reveal: barRightSideMouseArea.atExtremeCorner
            icon: "volume_up"
            tooltipText: Translation.tr("Scroll to change volume")
            side: "right"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
        }

        RowLayout {
            id: rightSectionRowLayout
            anchors.fill: parent
            spacing: 5
            layoutDirection: Qt.RightToLeft

            RippleButton { // Right sidebar button
                id: rightSidebarButton

                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                Layout.rightMargin: Appearance.rounding.screenRounding
                Layout.fillWidth: false

                implicitWidth: indicatorsRowLayout.implicitWidth + 10 * 2
                implicitHeight: indicatorsRowLayout.implicitHeight + 5 * 2

                buttonRadius: Appearance.rounding.full
                colBackground: rightSidebarButton.hovered ? Appearance.colors.colLayer1Hover : ColorUtils.transparentize(Appearance.colors.colLayer1Hover, 1)
                colBackgroundHover: Appearance.colors.colLayer1Hover
                colRipple: Appearance.colors.colLayer1Active
                colBackgroundToggled: Appearance.colors.colSecondaryContainer
                colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                colRippleToggled: Appearance.colors.colSecondaryContainerActive
                toggled: GlobalStates.sidebarRightOpen
                property color colText: toggled ? Appearance.m3colors.m3onSecondaryContainer : Appearance.colors.colOnLayer0

                Behavior on colText {
                    animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                }

                onPressed: {
                    GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
                }

                RowLayout {
                    id: indicatorsRowLayout
                    anchors.centerIn: parent
                    property real realSpacing: 10
                    spacing: 0

                    Revealer {
                        reveal: Audio.sink?.audio?.muted ?? false
                        Layout.fillHeight: true
                        Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                        Behavior on Layout.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        MaterialSymbol {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "volume_off"
                            iconSize: Appearance.font.pixelSize.larger
                            color: rightSidebarButton.colText
                        }
                    }
                    Revealer {
                        reveal: Audio.source?.audio?.muted ?? false
                        Layout.fillHeight: true
                        Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                        Behavior on Layout.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        MaterialSymbol {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "mic_off"
                            iconSize: Appearance.font.pixelSize.larger
                            color: rightSidebarButton.colText
                        }
                    }
                    HyprlandXkbIndicator {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.rightMargin: indicatorsRowLayout.realSpacing
                        color: rightSidebarButton.colText
                    }
                    Revealer {
                        reveal: Notifications.silent || Notifications.unread > 0
                        Layout.fillHeight: true
                        Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                        implicitHeight: reveal ? notificationUnreadCount.implicitHeight : 0
                        implicitWidth: reveal ? notificationUnreadCount.implicitWidth : 0
                        Behavior on Layout.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        NotificationUnreadCount {
                            id: notificationUnreadCount
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                    // Keep System Awake
                    Revealer {
                        reveal: Idle.inhibit
                        Layout.fillHeight: true
                        Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                        Behavior on Layout.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        MaterialSymbol {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "coffee"
                            iconSize: Appearance.font.pixelSize.larger
                            color: rightSidebarButton.colText
                        }
                    }
                    //Cloudflare WARP (polled only on demand; disabled at idle since indicator icon is not displayed)
                    Timer {
                        interval: 5000
                        repeat: false
                        triggeredOnStart: false
                        running: false
                        onTriggered: warpCheckProcess.running = true
                    }

                    Process {
                        id: warpCheckProcess
                        command: ["bash", "-c", "warp-cli status 2>/dev/null | grep -q Connected"]
                        running: false
                        onExited: (exitCode) => root.warpConnected = exitCode === 0
                    }
                    Revealer {
                        reveal: root.warpConnected
                        Layout.fillHeight: true
                        Layout.rightMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                        Behavior on Layout.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        // not required to show
                        // MaterialSymbol {
                        //     text: "cloud_lock"
                        //     iconSize: Appearance.font.pixelSize.larger
                        //     color: rightSidebarButton.colText
                        // }
                    }
                    MaterialSymbol {
                        text: Network.materialSymbol
                        iconSize: Appearance.font.pixelSize.larger
                        color: rightSidebarButton.colText
                    }
                    Revealer {
                        reveal: HotspotService.active
                        Layout.leftMargin: reveal ? indicatorsRowLayout.realSpacing : 0
                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "wifi_tethering"
                            iconSize: Appearance.font.pixelSize.larger
                            color: rightSidebarButton.colText
                        }
                    }
                    MaterialSymbol {
                        Layout.leftMargin: indicatorsRowLayout.realSpacing
                        visible: BluetoothStatus.available
                        text: BluetoothStatus.connected ? "bluetooth_connected" : BluetoothStatus.enabled ? "bluetooth" : "bluetooth_disabled"
                        iconSize: Appearance.font.pixelSize.larger
                        color: rightSidebarButton.colText
                    }
                    Revealer {
                        reveal: (Config.options?.bar?.privacyIndicator ?? true) && (Privacy.micActive || Privacy.cameraActive)
                        Layout.fillHeight: true
                        Layout.leftMargin: reveal ? 8 : 0
                        implicitHeight: Appearance.font.pixelSize.larger
                        Behavior on Layout.leftMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }

                        PrivacyIndicator {
                            id: privacyIndicator
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            SysTray {
                visible: root.useShortenedForm === 0
                Layout.fillWidth: false
                Layout.fillHeight: true
                Layout.rightMargin: 4
                invertSide: Config?.options.bar.bottom
            }

            // Weather (grouped cleanly beside SysTray on the right)
            Loader {
                Layout.rightMargin: 4
                Layout.leftMargin: 6
                Layout.alignment: Qt.AlignVCenter
                active: Config.options.bar.weather.enable

                sourceComponent: BarGroup {
                    WeatherBar {}
                }
            }

            // Next event & task indicator
            Loader {
                Layout.rightMargin: (item && item.hasItem) ? 4 : 0
                Layout.preferredWidth: (item && item.hasItem) ? item.implicitWidth : 0
                Layout.preferredHeight: item ? item.implicitHeight : 0
                Layout.alignment: Qt.AlignVCenter
                active: Config.options?.bar?.nextEvent?.enable ?? true
                visible: active && item && item.hasItem

                sourceComponent: NextEventWidget {
                    useShortenedForm: root.useShortenedForm
                }
            }

            // Pomodoro & Stopwatch counter
            TimerIndicator {
                id: barTimerIndicator
                Layout.rightMargin: active ? 4 : 0
                Layout.leftMargin: active ? 2 : 0
                Layout.alignment: Qt.AlignVCenter
                vertical: false
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }
    }
}
