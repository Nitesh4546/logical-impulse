pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.bar

Item {
    id: pillsContentRoot

    property bool vertical: Config.options.bar.vertical
    readonly property var pillsConfig: Config.options?.bar?.pills ?? ({})
    readonly property var defaultCapsules: [
        { "id": "left", "name": "Left", "enabled": true, "anchor": "left", "items": ["launcher", "workspaces", "activeWindow"] },
        { "id": "center", "name": "Center", "enabled": true, "anchor": "center", "items": ["clock", "media", "nextEvent"] },
        { "id": "right", "name": "Right", "enabled": true, "anchor": "right", "items": ["tray", "privacy", "keepAwake", "network", "battery", "volume", "notifications"] }
    ]
    readonly property var allCapsules: {
        const c = pillsConfig?.capsules;
        if (c && c.length && c.length > 0) return c;
        return defaultCapsules;
    }

    readonly property var leftCapsules: allCapsules.filter(c => (c.anchor ?? "left") === "left" && (c.enabled ?? true))
    readonly property var centerCapsules: allCapsules.filter(c => c.anchor === "center" && (c.enabled ?? true))
    readonly property var rightCapsules: allCapsules.filter(c => c.anchor === "right" && (c.enabled ?? true))

    readonly property int edgeMargin: pillsConfig.edgeMargin ?? 5
    readonly property int gap: pillsConfig.gap ?? 8

    anchors.fill: parent

    // Empty space dismiss area: clicking in the empty space between or around pills closes sidebars and island
    MouseArea {
        id: emptySpaceDismissArea
        anchors.fill: parent
        z: 0
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        readonly property bool hasOpenPanels: (GlobalStates.sidebarLeftOpen && !GlobalStates.sidebarLeftPinned) || GlobalStates.sidebarRightOpen || GlobalStates.islandOpen || (GlobalFocusGrab.dismissable.length > 0)

        onPressed: mouse => {
            if (hasOpenPanels) {
                if (!GlobalStates.sidebarLeftPinned) GlobalStates.sidebarLeftOpen = false;
                GlobalStates.sidebarRightOpen = false;
                GlobalStates.islandOpen = false;
                GlobalFocusGrab.dismiss();
                mouse.accepted = true;
            } else {
                mouse.accepted = false;
            }
        }
        onClicked: mouse => {
            if (hasOpenPanels) {
                if (!GlobalStates.sidebarLeftPinned) GlobalStates.sidebarLeftOpen = false;
                GlobalStates.sidebarRightOpen = false;
                GlobalStates.islandOpen = false;
                GlobalFocusGrab.dismiss();
                mouse.accepted = true;
            }
        }
    }

    property alias leftCornerMouseArea: leftCornerMouseArea
    property alias rightCornerMouseArea: rightCornerMouseArea
    property alias topCornerMouseArea: topCornerMouseArea
    property alias bottomCornerMouseArea: bottomCornerMouseArea
    property alias leftRowItem: leftRow
    property alias centerRowItem: centerRow
    property alias rightRowItem: rightRow

    readonly property int cornerMargin: pillsContentRoot.edgeMargin

    // Left screen corner click & scroll (horizontal)
    FocusedScrollMouseArea {
        id: leftCornerMouseArea
        visible: !pillsContentRoot.vertical
        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
        }
        width: Math.max(14, pillsContentRoot.cornerMargin)
        hoverEnabled: true
        z: 0
        readonly property bool atExtremeCorner: hovered && mouseX <= 4 && mouseY >= 0 && mouseY <= 20

        onWheel: event => {
            if (event.angleDelta.y < 0)
                Brightness.decreaseBrightness();
            else if (event.angleDelta.y > 0)
                Brightness.increaseBrightness();
        }
        onScrollDown: Brightness.decreaseBrightness()
        onScrollUp: Brightness.increaseBrightness()
        onMovedAway: GlobalStates.osdBrightnessOpen = false
        onClicked: event => {
            if (event.button === Qt.LeftButton) {
                if (GlobalStates.islandOpen) GlobalStates.islandOpen = false;
                if (GlobalStates.sidebarRightOpen) GlobalStates.sidebarRightOpen = false;
                GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen;
            }
        }
    }

    // Right screen corner click & scroll (horizontal)
    FocusedScrollMouseArea {
        id: rightCornerMouseArea
        visible: !pillsContentRoot.vertical
        anchors {
            right: parent.right
            top: parent.top
            bottom: parent.bottom
        }
        width: Math.max(14, pillsContentRoot.cornerMargin)
        hoverEnabled: true
        z: 0
        readonly property bool atExtremeCorner: hovered && mouseX >= width - 4 && mouseY >= 0 && mouseY <= 20

        onWheel: event => {
            if (event.angleDelta.y < 0)
                Audio.decrementVolume();
            else if (event.angleDelta.y > 0)
                Audio.incrementVolume();
        }
        onScrollDown: Audio.decrementVolume()
        onScrollUp: Audio.incrementVolume()
        onMovedAway: GlobalStates.osdVolumeOpen = false
        onClicked: event => {
            if (event.button === Qt.LeftButton) {
                if (GlobalStates.islandOpen) GlobalStates.islandOpen = false;
                if (GlobalStates.sidebarLeftOpen && !GlobalStates.sidebarLeftPinned) GlobalStates.sidebarLeftOpen = false;
                GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
            }
        }
    }

    // Top screen corner click & scroll (vertical)
    FocusedScrollMouseArea {
        id: topCornerMouseArea
        visible: pillsContentRoot.vertical
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }
        height: Math.max(14, pillsContentRoot.cornerMargin)
        hoverEnabled: true
        z: 0

        onWheel: event => {
            if (event.angleDelta.y < 0)
                Brightness.decreaseBrightness();
            else if (event.angleDelta.y > 0)
                Brightness.increaseBrightness();
        }
        onScrollDown: Brightness.decreaseBrightness()
        onScrollUp: Brightness.increaseBrightness()
        onMovedAway: GlobalStates.osdBrightnessOpen = false
        onClicked: event => {
            if (event.button === Qt.LeftButton) {
                if (GlobalStates.islandOpen) GlobalStates.islandOpen = false;
                if (GlobalStates.sidebarRightOpen) GlobalStates.sidebarRightOpen = false;
                GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen;
            }
        }
    }

    // Bottom screen corner click & scroll (vertical)
    FocusedScrollMouseArea {
        id: bottomCornerMouseArea
        visible: pillsContentRoot.vertical
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: Math.max(14, pillsContentRoot.cornerMargin)
        hoverEnabled: true
        z: 0

        onWheel: event => {
            if (event.angleDelta.y < 0)
                Audio.decrementVolume();
            else if (event.angleDelta.y > 0)
                Audio.incrementVolume();
        }
        onScrollDown: Audio.decrementVolume()
        onScrollUp: Audio.incrementVolume()
        onMovedAway: GlobalStates.osdVolumeOpen = false
        onClicked: event => {
            if (event.button === Qt.LeftButton) {
                if (GlobalStates.islandOpen) GlobalStates.islandOpen = false;
                if (GlobalStates.sidebarLeftOpen && !GlobalStates.sidebarLeftPinned) GlobalStates.sidebarLeftOpen = false;
                GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
            }
        }
    }

    readonly property bool leftmostPillHovered: !pillsContentRoot.vertical && leftRepeater.count > 0 && (leftRepeater.itemAt(0)?.isHovered ?? false)
    readonly property bool rightmostPillHovered: !pillsContentRoot.vertical && rightRepeater.count > 0 && (rightRepeater.itemAt(rightRepeater.count - 1)?.isHovered ?? false)

    ScrollHint {
        z: 20
        visible: !pillsContentRoot.vertical
        reveal: leftCornerMouseArea.atExtremeCorner || pillsContentRoot.leftmostPillHovered
        icon: Hyprsunset.gamma === 100 ? "light_mode" : "wb_twilight"
        tooltipText: Translation.tr("Scroll to change brightness")
        side: "left"
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
    }

    ScrollHint {
        z: 20
        visible: !pillsContentRoot.vertical
        reveal: rightCornerMouseArea.atExtremeCorner || pillsContentRoot.rightmostPillHovered
        icon: "volume_up"
        tooltipText: Translation.tr("Scroll to change volume")
        side: "right"
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
    }

    ScrollHint {
        z: 20
        visible: pillsContentRoot.vertical
        reveal: topCornerMouseArea.hovered
        icon: Hyprsunset.gamma === 100 ? "light_mode" : "wb_twilight"
        tooltipText: Translation.tr("Scroll to change brightness")
        side: "left"
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
    }

    ScrollHint {
        z: 20
        visible: pillsContentRoot.vertical
        reveal: bottomCornerMouseArea.hovered
        icon: "volume_up"
        tooltipText: Translation.tr("Scroll to change volume")
        side: "right"
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
    }

    // Helper property collecting all capsule mask items for the window compound Region mask
    property var activeCapsuleItems: {
        const list = pillsContentRoot.vertical ? [topCornerMouseArea, bottomCornerMouseArea] : [leftCornerMouseArea, rightCornerMouseArea];
        const r1 = pillsContentRoot.vertical ? topRepeater : leftRepeater;
        const r2 = pillsContentRoot.vertical ? centerVerticalRepeater : centerRepeater;
        const r3 = pillsContentRoot.vertical ? bottomRepeater : rightRepeater;
        for (let i = 0; i < r1.count; ++i) {
            const c = r1.itemAt(i);
            if (c && c.maskItem) list.push(c.maskItem);
        }
        for (let i = 0; i < r2.count; ++i) {
            const c = r2.itemAt(i);
            if (c && c.maskItem) list.push(c.maskItem);
        }
        for (let i = 0; i < r3.count; ++i) {
            const c = r3.itemAt(i);
            if (c && c.maskItem) list.push(c.maskItem);
        }
        return list;
    }

    // Left Capsules (Horizontal)
    Row {
        id: leftRow
        visible: !pillsContentRoot.vertical
        width: implicitWidth
        z: 1
        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
            leftMargin: pillsContentRoot.cornerMargin
        }
        spacing: pillsContentRoot.gap

        Repeater {
            id: leftRepeater
            model: !pillsContentRoot.vertical ? pillsContentRoot.leftCapsules : []
            delegate: BarCapsule {
                required property var modelData
                capsuleData: modelData
                vertical: false
            }
        }
    }

    // Center Capsules (Horizontal)
    Row {
        id: centerRow
        visible: !pillsContentRoot.vertical
        width: implicitWidth
        z: 1
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            bottom: parent.bottom
        }
        spacing: pillsContentRoot.gap

        Repeater {
            id: centerRepeater
            model: !pillsContentRoot.vertical ? pillsContentRoot.centerCapsules : []
            delegate: BarCapsule {
                required property var modelData
                capsuleData: modelData
                vertical: false
            }
        }
    }

    // Right Capsules (Horizontal)
    Row {
        id: rightRow
        visible: !pillsContentRoot.vertical
        width: implicitWidth
        z: 1
        anchors {
            right: parent.right
            top: parent.top
            bottom: parent.bottom
            rightMargin: pillsContentRoot.cornerMargin
        }
        spacing: pillsContentRoot.gap

        Repeater {
            id: rightRepeater
            model: !pillsContentRoot.vertical ? pillsContentRoot.rightCapsules : []
            delegate: BarCapsule {
                required property var modelData
                capsuleData: modelData
                vertical: false
            }
        }
    }

    // Top Capsules (Vertical)
    Column {
        id: topColumn
        visible: pillsContentRoot.vertical
        height: implicitHeight
        z: 1
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: pillsContentRoot.cornerMargin
        }
        spacing: pillsContentRoot.gap

        Repeater {
            id: topRepeater
            model: pillsContentRoot.vertical ? pillsContentRoot.leftCapsules : []
            delegate: BarCapsule {
                required property var modelData
                capsuleData: modelData
                vertical: true
            }
        }
    }

    // Center Capsules (Vertical)
    Column {
        id: centerColumn
        visible: pillsContentRoot.vertical
        height: implicitHeight
        z: 1
        anchors {
            verticalCenter: parent.verticalCenter
            left: parent.left
            right: parent.right
        }
        spacing: pillsContentRoot.gap

        Repeater {
            id: centerVerticalRepeater
            model: pillsContentRoot.vertical ? pillsContentRoot.centerCapsules : []
            delegate: BarCapsule {
                required property var modelData
                capsuleData: modelData
                vertical: true
            }
        }
    }

    // Bottom Capsules (Vertical)
    Column {
        id: bottomColumn
        visible: pillsContentRoot.vertical
        height: implicitHeight
        z: 1
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
            bottomMargin: pillsContentRoot.cornerMargin
        }
        spacing: pillsContentRoot.gap

        Repeater {
            id: bottomRepeater
            model: pillsContentRoot.vertical ? pillsContentRoot.rightCapsules : []
            delegate: BarCapsule {
                required property var modelData
                capsuleData: modelData
                vertical: true
            }
        }
    }
}
