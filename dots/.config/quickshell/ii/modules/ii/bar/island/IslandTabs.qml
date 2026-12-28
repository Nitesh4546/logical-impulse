pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item {
    id: root

    property string currentTab: "dashboard"
    signal tabSelected(string tabId)

    readonly property var allTabs: [
        { "id": "dashboard", "label": Translation.tr("Dashboard"), "icon": "grid_view", "enabled": Config.options?.bar?.island?.tabs?.dashboard ?? true },
        { "id": "media", "label": Translation.tr("Media"), "icon": "queue_music", "enabled": Config.options?.bar?.island?.tabs?.media ?? true },
        { "id": "performance", "label": Translation.tr("Performance"), "icon": "speed", "enabled": Config.options?.bar?.island?.tabs?.performance ?? true },
        { "id": "tasks", "label": Translation.tr("Tasks"), "icon": "checklist", "enabled": (Config.options?.bar?.island?.tabs?.tasks ?? (Config.options?.bar?.island?.tabs?.workspaces ?? true)) },
        { "id": "ai", "label": Translation.tr("AI"), "icon": "auto_awesome", "enabled": Config.options?.bar?.island?.tabs?.aiUsage ?? true }
    ]

    readonly property var visibleTabs: allTabs.filter(t => t.enabled)
    readonly property int activeIndex: Math.max(0, visibleTabs.findIndex(t => t.id === root.currentTab))

    implicitWidth: 700
    implicitHeight: 56
    height: implicitHeight

    Layout.fillWidth: true
    Layout.preferredHeight: 56

    function selectPrevious() {
        if (visibleTabs.length <= 1) return;
        const prev = (activeIndex - 1 + visibleTabs.length) % visibleTabs.length;
        root.tabSelected(visibleTabs[prev].id);
    }

    function selectNext() {
        if (visibleTabs.length <= 1) return;
        const next = (activeIndex + 1) % visibleTabs.length;
        root.tabSelected(visibleTabs[next].id);
    }

    // Wheel Scroll support over tabs
    MouseArea {
        anchors.fill: parent
        z: -1
        onWheel: wheel => {
            if (wheel.angleDelta.y < 0 || wheel.angleDelta.x > 0) root.selectNext();
            else if (wheel.angleDelta.y > 0 || wheel.angleDelta.x < 0) root.selectPrevious();
        }
    }

    Row {
        id: tabsRow
        anchors.centerIn: parent
        height: parent.height
        spacing: 20

        Repeater {
            id: tabRepeater
            model: root.visibleTabs

            delegate: ButtonMouseArea {
                id: tabBtn
                required property var modelData
                required property int index

                readonly property bool isActive: root.currentTab === modelData.id
                readonly property bool down: pressed
                readonly property bool hovered: containsMouse

                width: Math.max(104, tabContentCol.implicitWidth + 32)
                height: 48
                anchors.verticalCenter: parent.verticalCenter
                cursorShape: Qt.PointingHandCursor

                scale: down ? 0.94 : (hovered ? 1.02 : 1.0)
                Behavior on scale {
                    NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                }

                onClicked: {
                    root.tabSelected(modelData.id);
                }

                // Settings-style rounded capsule background highlight
                Rectangle {
                    id: btnBg
                    anchors.centerIn: parent
                    width: parent.width - 8
                    height: parent.height - 6
                    radius: Appearance.rounding.full
                    color: {
                        if (tabBtn.isActive) {
                            return tabBtn.down ?
                                Appearance.colors.colSecondaryContainerActive :
                                (tabBtn.hovered ? Appearance.colors.colSecondaryContainerHover : Appearance.colors.colSecondaryContainer);
                        } else {
                            return tabBtn.down ?
                                Appearance.colors.colLayer1Active :
                                (tabBtn.hovered ? Appearance.colors.colLayer1Hover : "transparent");
                        }
                    }

                    Behavior on color {
                        ColorAnimation { duration: Appearance.animation.elementMoveFast.duration }
                    }
                }

                Column {
                    id: tabContentCol
                    anchors.centerIn: parent
                    spacing: 3

                    MaterialSymbol {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tabBtn.modelData.icon
                        iconSize: 20
                        fill: tabBtn.isActive ? 1 : 0
                        font.weight: (tabBtn.isActive || tabBtn.hovered) ? Font.DemiBold : Font.Normal
                        color: tabBtn.isActive ?
                            Appearance.m3colors.m3onSecondaryContainer :
                            (tabBtn.hovered ? Appearance.colors.colOnLayer0 : Appearance.colors.colSubtext)

                        Behavior on color {
                            ColorAnimation { duration: Appearance.animation.elementMoveFast.duration }
                        }
                    }

                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: tabBtn.modelData.label
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: tabBtn.isActive ? Font.Bold : (tabBtn.hovered ? Font.Medium : Font.Normal)
                        color: tabBtn.isActive ?
                            Appearance.m3colors.m3onSecondaryContainer :
                            (tabBtn.hovered ? Appearance.colors.colOnLayer0 : Appearance.colors.colSubtext)

                        Behavior on color {
                            ColorAnimation { duration: Appearance.animation.elementMoveFast.duration }
                        }
                    }
                }

                // Centered Underline indicator under active tab (immune to rushing)
                Rectangle {
                    id: activeUnderline
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 44
                    height: 3
                    radius: 1.5
                    color: Appearance.colors.colPrimary
                    opacity: tabBtn.isActive ? 1.0 : 0.0
                    scale: tabBtn.isActive ? 1.0 : 0.6

                    Behavior on opacity {
                        NumberAnimation { duration: 150 }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                    }
                }
            }
        }
    }

    // Thin Bottom Divider
    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: 1
        color: Appearance.colors.colOutlineVariant
        opacity: 0.4
    }
}
