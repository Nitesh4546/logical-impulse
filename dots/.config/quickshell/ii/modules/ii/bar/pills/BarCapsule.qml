pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.bar
import qs.modules.ii.bar.island

Item {
    id: capsuleRoot

    property bool vertical: false
    required property var capsuleData
    readonly property var pillsConfig: Config.options?.bar?.pills ?? ({})
    readonly property real effectivePillHeight: pillsConfig.height ?? (vertical ? Appearance.sizes.baseVerticalBarWidth : Appearance.sizes.baseBarHeight)
    readonly property int edgeMargin: pillsConfig.edgeMargin ?? 5
    readonly property bool isEnabled: capsuleData?.enabled ?? true
    readonly property var itemsList: capsuleData?.items ?? []
    readonly property string anchorSide: capsuleData?.anchor ?? "left"
    readonly property bool isCenter: anchorSide === "center"
    readonly property bool isIsland: ((capsuleData?.island ?? false) || (isCenter && itemsList.length === 0)) && (Config.options?.bar?.island?.enable ?? false)

    readonly property bool dynamicIslandActive: isCenter && (pillsConfig.dynamicIsland ?? false) && (
        MprisController.isPlaying ||
        (GlobalStates.recording ?? false) ||
        (Notifications.unread > 0)
    )

    readonly property bool hasContent: isIsland || (isEnabled && itemsList.length > 0)
    readonly property real estimatedWidth: Math.max(36, itemsList.length * 32)
    readonly property real contentWidth: Math.max(contentLayoutLoader.item ? contentLayoutLoader.item.implicitWidth : 0, estimatedWidth)
    readonly property real targetWidth: isIsland ? (collapsedIsland.implicitWidth + 24) : (hasContent ? (contentWidth + 24 + (dynamicIslandActive ? 12 : 0)) : 0)

    readonly property real estimatedHeight: Math.max(36, itemsList.length * 32)
    readonly property real contentHeight: Math.max(contentLayoutLoader.item ? contentLayoutLoader.item.implicitHeight : 0, estimatedHeight)
    readonly property real targetHeight: isIsland ? (collapsedIsland.implicitHeight + 24) : (hasContent ? (contentHeight + 24 + (dynamicIslandActive ? 12 : 0)) : 0)

    readonly property real targetOpacity: hasContent && (vertical ? targetHeight > 0 : targetWidth > 0) ? (hoverArea.containsMouse ? 1.0 : ((pillsConfig.fadeWhenIdle ?? false) ? 0.75 : 1.0)) : 0.0

    width: vertical ? (effectivePillHeight + edgeMargin * 2) : targetWidth
    height: vertical ? targetHeight : (effectivePillHeight + edgeMargin * 2)
    implicitWidth: width
    implicitHeight: height
    opacity: targetOpacity
    visible: opacity > 0

    Behavior on width {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    Behavior on height {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    Behavior on opacity {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    property alias maskItem: capsuleRoot

    HoverHandler {
        id: capsuleHoverHandler
    }
    readonly property bool isHovered: capsuleHoverHandler.hovered

    // Full interaction area covering pill
    FocusedScrollMouseArea {
        id: hoverArea
        anchors.fill: parent
        z: 0
        hoverEnabled: true

        onWheel: event => {
            if (capsuleRoot.isIsland || (capsuleRoot.isCenter && (Config.options?.bar?.island?.enable ?? false))) {
                const action = Config.options?.bar?.island?.scrollAction ?? "none";
                if (action === "volume") {
                    if (event.angleDelta.y < 0) Audio.decrementVolume();
                    else if (event.angleDelta.y > 0) Audio.incrementVolume();
                } else if (action === "track") {
                    if (event.angleDelta.y < 0) MprisController.activePlayer?.previous();
                    else if (event.angleDelta.y > 0) MprisController.activePlayer?.next();
                }
            } else if (capsuleRoot.anchorSide === "left") {
                if (event.angleDelta.y < 0) Brightness.decreaseBrightness();
                else if (event.angleDelta.y > 0) Brightness.increaseBrightness();
            } else if (capsuleRoot.anchorSide === "right") {
                if (event.angleDelta.y < 0) Audio.decrementVolume();
                else if (event.angleDelta.y > 0) Audio.incrementVolume();
            }
        }

        onScrollDown: {
            if (capsuleRoot.isIsland || (capsuleRoot.isCenter && (Config.options?.bar?.island?.enable ?? false))) {
                const action = Config.options?.bar?.island?.scrollAction ?? "none";
                if (action === "volume") Audio.decrementVolume();
                else if (action === "track") MprisController.activePlayer?.previous();
            } else if (capsuleRoot.anchorSide === "left") Brightness.decreaseBrightness();
            else if (capsuleRoot.anchorSide === "right") Audio.decrementVolume();
        }
        onScrollUp: {
            if (capsuleRoot.isIsland || (capsuleRoot.isCenter && (Config.options?.bar?.island?.enable ?? false))) {
                const action = Config.options?.bar?.island?.scrollAction ?? "none";
                if (action === "volume") Audio.incrementVolume();
                else if (action === "track") MprisController.activePlayer?.next();
            } else if (capsuleRoot.anchorSide === "left") Brightness.increaseBrightness();
            else if (capsuleRoot.anchorSide === "right") Audio.incrementVolume();
        }
        onMovedAway: {
            if (capsuleRoot.anchorSide === "left") GlobalStates.osdBrightnessOpen = false;
            else if (capsuleRoot.anchorSide === "right") GlobalStates.osdVolumeOpen = false;
        }
        onClicked: event => {
            if (event.button === Qt.LeftButton) {
                if (capsuleRoot.isCenter && (Config.options?.bar?.island?.enable ?? false)) {
                    if (GlobalStates.sidebarLeftOpen && !GlobalStates.sidebarLeftPinned) GlobalStates.sidebarLeftOpen = false;
                    if (GlobalStates.sidebarRightOpen) GlobalStates.sidebarRightOpen = false;
                    GlobalStates.islandOpen = !GlobalStates.islandOpen;
                } else if (capsuleRoot.anchorSide === "left") {
                    if (GlobalStates.islandOpen) GlobalStates.islandOpen = false;
                    if (GlobalStates.sidebarRightOpen) GlobalStates.sidebarRightOpen = false;
                    GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen;
                } else if (capsuleRoot.anchorSide === "right") {
                    if (GlobalStates.islandOpen) GlobalStates.islandOpen = false;
                    if (GlobalStates.sidebarLeftOpen && !GlobalStates.sidebarLeftPinned) GlobalStates.sidebarLeftOpen = false;
                    GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
                }
            }
        }
    }

    // Island Click Area
    MouseArea {
        id: islandClickArea
        anchors.fill: parent
        visible: capsuleRoot.isIsland
        z: 3
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            if (event.button === Qt.LeftButton) {
                if (GlobalStates.sidebarLeftOpen && !GlobalStates.sidebarLeftPinned) GlobalStates.sidebarLeftOpen = false;
                if (GlobalStates.sidebarRightOpen) GlobalStates.sidebarRightOpen = false;
                GlobalStates.islandOpen = !GlobalStates.islandOpen;
            }
        }
    }

    // Capsule Body (Visual card with hover lift)
    Rectangle {
        id: capsuleCard
        z: 1
        anchors.verticalCenter: capsuleRoot.vertical ? undefined : parent.verticalCenter
        anchors.horizontalCenter: capsuleRoot.vertical ? parent.horizontalCenter : undefined
        height: capsuleRoot.vertical ? parent.height : capsuleRoot.effectivePillHeight
        width: capsuleRoot.vertical ? capsuleRoot.effectivePillHeight : parent.width
        clip: true

        property real liftAmount: (capsuleRoot.pillsConfig.hoverLift ?? true) && hoverArea.containsMouse ? 2 : 0
        y: !capsuleRoot.vertical ? (Config.options.bar.bottom ? liftAmount : -liftAmount) : 0
        x: capsuleRoot.vertical ? (Config.options.bar.bottom ? -liftAmount : liftAmount) : 0

        Behavior on y {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }
        Behavior on x {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }

        radius: capsuleRoot.pillsConfig.radius ?? 20
        antialiasing: true
        border.width: (capsuleRoot.pillsConfig.border ?? true) ? 1 : 0
        border.pixelAligned: false
        border.color: Appearance.colors.colLayer0Border
        layer.enabled: !Appearance.disableEffects
        layer.samples: 4
        layer.smooth: true

        color: {
            const baseCol = (capsuleRoot.pillsConfig.materialTint ?? false) ?
                ColorUtils.blend(Appearance.colors.colLayer0, Appearance.colors.colPrimaryContainer, 0.25) :
                Appearance.colors.colLayer0;
            const opacity = (Appearance.disableEffects || ((capsuleRoot.pillsConfig.adaptiveOpacity ?? false) && Hyprland.activeWindow?.fullscreen)) ?
                1.0 : (capsuleRoot.pillsConfig.bgOpacity ?? 0.92);
            return ColorUtils.applyAlpha(baseCol, opacity);
        }

        IslandCollapsed {
            id: collapsedIsland
            anchors.centerIn: parent
            vertical: capsuleRoot.vertical
            visible: capsuleRoot.isIsland
            z: 2
        }

        Loader {
            id: contentLayoutLoader
            anchors.centerIn: parent
            visible: !capsuleRoot.isIsland
            z: 2
            sourceComponent: capsuleRoot.vertical ? verticalContentComp : horizontalContentComp
        }

        Component {
            id: horizontalContentComp
            RowLayout {
                spacing: 6

                // Dynamic Island media indicator if active
                Revealer {
                    reveal: capsuleRoot.dynamicIslandActive && MprisController.isPlaying
                    Layout.alignment: Qt.AlignVCenter
                    MaterialSymbol {
                        text: "music_note"
                        iconSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colPrimary
                    }
                }

                // Dynamic Island recording indicator if active
                Revealer {
                    reveal: capsuleRoot.dynamicIslandActive && (GlobalStates.recording ?? false)
                    Layout.alignment: Qt.AlignVCenter
                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: Appearance.colors.colError
                    }
                }

                Repeater {
                    id: itemsRepeaterHorizontal
                    model: capsuleRoot.itemsList
                    delegate: BarPillItem {
                        required property string modelData
                        itemId: modelData
                        capsuleItems: capsuleRoot.itemsList
                        vertical: false
                        Layout.alignment: Qt.AlignVCenter
                    }
                }

                // Privacy indicator at the right end of the right capsule if active and not already in items
                Revealer {
                    reveal: capsuleRoot.anchorSide === "right" &&
                            (Config.options?.bar?.privacyIndicator ?? true) &&
                            (Privacy.micActive || Privacy.cameraActive) &&
                            capsuleRoot.itemsList.indexOf("privacy") === -1 &&
                            capsuleRoot.itemsList.indexOf("statusIndicators") === -1
                    Layout.alignment: Qt.AlignVCenter
                    PrivacyIndicator {
                        vertical: false
                    }
                }
            }
        }

        Component {
            id: verticalContentComp
            ColumnLayout {
                spacing: 6

                // Dynamic Island media indicator if active
                Revealer {
                    reveal: capsuleRoot.dynamicIslandActive && MprisController.isPlaying
                    Layout.alignment: Qt.AlignHCenter
                    MaterialSymbol {
                        text: "music_note"
                        iconSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colPrimary
                    }
                }

                // Dynamic Island recording indicator if active
                Revealer {
                    reveal: capsuleRoot.dynamicIslandActive && (GlobalStates.recording ?? false)
                    Layout.alignment: Qt.AlignHCenter
                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: Appearance.colors.colError
                    }
                }

                Repeater {
                    id: itemsRepeaterVertical
                    model: capsuleRoot.itemsList
                    delegate: BarPillItem {
                        required property string modelData
                        itemId: modelData
                        capsuleItems: capsuleRoot.itemsList
                        vertical: true
                        Layout.alignment: Qt.AlignHCenter
                    }
                }

                // Privacy indicator at the bottom end of the bottom capsule if active and not already in items
                Revealer {
                    reveal: capsuleRoot.anchorSide === "right" &&
                            (Config.options?.bar?.privacyIndicator ?? true) &&
                            (Privacy.micActive || Privacy.cameraActive) &&
                            capsuleRoot.itemsList.indexOf("privacy") === -1 &&
                            capsuleRoot.itemsList.indexOf("statusIndicators") === -1
                    Layout.alignment: Qt.AlignHCenter
                    PrivacyIndicator {
                        vertical: true
                    }
                }
            }
        }
    }
}
