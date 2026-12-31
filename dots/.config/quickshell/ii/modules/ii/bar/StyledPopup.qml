import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

LazyLoader {
    id: root

    property Item hoverTarget
    default property Item contentItem
    property real popupBackgroundMargin: 0
    property bool clickOpen: false
    property bool popupHovered: false
    property bool keepAliveInGap: false

    readonly property bool targetHovered: Boolean(hoverTarget && hoverTarget.containsMouse)
    readonly property bool shouldShowHover: targetHovered || popupHovered || keepAliveInGap

    onTargetHoveredChanged: {
        if (Config.options.bar.tooltips.clickToShow) return;
        if (targetHovered || popupHovered) {
            if (root.hoverCloseTimer) root.hoverCloseTimer.stop();
            keepAliveInGap = true;
        } else {
            if (root.hoverCloseTimer) root.hoverCloseTimer.restart();
        }
    }
    onPopupHoveredChanged: {
        if (Config.options.bar.tooltips.clickToShow) return;
        if (targetHovered || popupHovered) {
            if (root.hoverCloseTimer) root.hoverCloseTimer.stop();
            keepAliveInGap = true;
        } else {
            if (root.hoverCloseTimer) root.hoverCloseTimer.restart();
        }
    }

    property Timer hoverCloseTimer: Timer {
        interval: 220
        repeat: false
        onTriggered: {
            if (!root.targetHovered && !root.popupHovered) {
                root.keepAliveInGap = false;
            }
        }
    }

    active: !GlobalStates.islandOpen && hoverTarget && (Config.options.bar.tooltips.clickToShow ? root.clickOpen : root.shouldShowHover)

    property Connections targetConnections: Connections {
        target: root.hoverTarget
        ignoreUnknownSignals: true
        function onClicked() {
            if (Config.options.bar.tooltips.clickToShow) {
                root.clickOpen = !root.clickOpen;
            }
        }
        function onVisibleChanged() {
            if (!root.hoverTarget?.visible) {
                root.clickOpen = false;
            }
        }
    }

    property Connections configConnections: Connections {
        target: Config.options.bar.tooltips
        function onClickToShowChanged() {
            root.clickOpen = false;
        }
    }

    property Connections islandConnections: Connections {
        target: GlobalStates
        function onIslandOpenChanged() {
            if (GlobalStates.islandOpen) {
                root.clickOpen = false;
                root.keepAliveInGap = false;
            }
        }
    }

    property Connections focusGrabConnections: Connections {
        target: GlobalFocusGrab
        function onDismissed() {
            root.clickOpen = false;
        }
    }

    component: PanelWindow {
        id: popupWindow
        color: "transparent"

        readonly property real barEdgeOffset: (
            Config.options.bar.style === "pills"
                ? ((Config.options?.bar?.pills?.height ?? Appearance.sizes.baseBarHeight) + (Config.options?.bar?.pills?.edgeMargin ?? 6) * 2)
                : Appearance.sizes.barHeight
        ) + (Config.options.bar.screenMargin ?? 0)

        Component.onCompleted: {
            GlobalStates.openBarPopupCount++;
            if (Config.options.bar.tooltips.clickToShow) {
                GlobalFocusGrab.addDismissable(popupWindow);
            }
        }
        Component.onDestruction: {
            GlobalStates.openBarPopupCount = Math.max(0, GlobalStates.openBarPopupCount - 1);
            root.popupHovered = false;
            GlobalFocusGrab.removeDismissable(popupWindow);
        }

        anchors.left: !Config.options.bar.vertical || (Config.options.bar.vertical && !Config.options.bar.bottom)
        anchors.right: Config.options.bar.vertical && Config.options.bar.bottom
        anchors.top: Config.options.bar.vertical || (!Config.options.bar.vertical && !Config.options.bar.bottom)
        anchors.bottom: !Config.options.bar.vertical && Config.options.bar.bottom

        implicitWidth: popupBackground.implicitWidth + Appearance.sizes.elevationMargin * 2 + root.popupBackgroundMargin
        implicitHeight: popupBackground.implicitHeight + Appearance.sizes.elevationMargin * 2 + root.popupBackgroundMargin

        mask: Region {
            item: popupBackground
        }

        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        margins {
            left: {
                if (!Config.options.bar.vertical) return root.QsWindow?.mapFromItem(
                    root.hoverTarget, 
                    (root.hoverTarget.width - popupBackground.implicitWidth) / 2, 0
                ).x;
                return Appearance.sizes.verticalBarWidth
            }
            top: {
                if (!Config.options.bar.vertical) return Math.max(0, popupWindow.barEdgeOffset - Appearance.sizes.elevationMargin);
                return root.QsWindow?.mapFromItem(
                    root.hoverTarget, 
                    (root.hoverTarget.height - popupBackground.implicitHeight) / 2, 0
                ).y;
            }
            right: Appearance.sizes.verticalBarWidth
            bottom: Math.max(0, popupWindow.barEdgeOffset - Appearance.sizes.elevationMargin)
        }
        WlrLayershell.namespace: "quickshell:popup"
        WlrLayershell.layer: WlrLayer.Overlay

        StyledRectangularShadow {
            target: popupBackground
        }

        Rectangle {
            id: popupBackground
            readonly property real margin: 10
            anchors {
                fill: parent
                leftMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.left)
                rightMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.right)
                topMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.top)
                bottomMargin: Appearance.sizes.elevationMargin + root.popupBackgroundMargin * (!popupWindow.anchors.bottom)
            }
            implicitWidth: root.contentItem.implicitWidth + margin * 2
            implicitHeight: root.contentItem.implicitHeight + margin * 2
            color: Appearance.m3colors.m3surfaceContainer
            radius: Appearance.rounding.small
            children: [root.contentItem]

            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            HoverHandler {
                onHoveredChanged: root.popupHovered = hovered
            }
        }
    }
}
