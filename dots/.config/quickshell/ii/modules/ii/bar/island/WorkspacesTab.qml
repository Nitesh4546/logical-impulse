pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root

    implicitWidth: 700
    implicitHeight: 400

    readonly property int currentWorkspaceId: Hyprland.focusedMonitor?.activeWorkspace?.id ?? 1
    readonly property var allWindows: HyprlandData.windowList ?? []

    function getWindowsForWorkspace(wsId) {
        return allWindows.filter(w => w.workspace && w.workspace.id === wsId);
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 14
        contentWidth: width
        contentHeight: wsGrid.implicitHeight + 20
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        GridLayout {
            id: wsGrid
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            columns: 5
            rowSpacing: 12
            columnSpacing: 12

            Repeater {
                model: 10

                delegate: ButtonMouseArea {
                    id: wsTile
                    required property int index
                    readonly property int wsId: index + 1
                    readonly property bool isCurrent: root.currentWorkspaceId === wsId
                    readonly property var wsWindows: root.getWindowsForWorkspace(wsId)
                    readonly property bool hasWindows: wsWindows.length > 0

                    Layout.fillWidth: true
                    Layout.preferredHeight: 160
                    cursorShape: Qt.PointingHandCursor

                    onClicked: {
                        Hyprland.dispatch("workspace", String(wsId));
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Appearance.rounding.normal
                        color: wsTile.isCurrent ? Appearance.colors.colLayer1Hover : (wsTile.hovered ? Appearance.colors.colLayer1Hover : Appearance.colors.colLayer1)
                        border.width: wsTile.isCurrent ? 2 : 1
                        border.color: wsTile.isCurrent ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                        Behavior on border.color { ColorAnimation { duration: 150 } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            // Header: Workspace number pill + status
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle {
                                    implicitWidth: 24
                                    implicitHeight: 24
                                    radius: 12
                                    color: wsTile.isCurrent ? Appearance.colors.colPrimary : (wsTile.hasWindows ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer2)

                                    StyledText {
                                        anchors.centerIn: parent
                                        text: String(wsTile.wsId)
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        font.weight: Font.Bold
                                        color: wsTile.isCurrent ? Appearance.colors.colOnPrimary : (wsTile.hasWindows ? Appearance.m3colors.m3onSecondaryContainer : Appearance.colors.colSubtext)
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                MaterialSymbol {
                                    visible: wsTile.isCurrent
                                    text: "visibility"
                                    iconSize: 16
                                    color: Appearance.colors.colPrimary
                                }
                            }

                            // Window icons / apps in this workspace
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Flow {
                                    anchors.fill: parent
                                    spacing: 6
                                    clip: true
                                    visible: wsTile.hasWindows

                                    Repeater {
                                        model: wsTile.wsWindows.slice(0, 6)

                                        delegate: Rectangle {
                                            id: winBadge
                                            required property var modelData
                                            implicitWidth: 28
                                            implicitHeight: 28
                                            radius: 6
                                            color: Appearance.colors.colLayer2
                                            border.width: 1
                                            border.color: Appearance.colors.colLayer0Border

                                            IconImage {
                                                anchors.centerIn: parent
                                                width: 18
                                                height: 18
                                                source: Quickshell.iconPath(winBadge.modelData.class || "application-x-executable", "application-x-executable")
                                            }
                                        }
                                    }
                                }

                                // Empty workspace state
                                ColumnLayout {
                                    anchors.centerIn: parent
                                    visible: !wsTile.hasWindows
                                    spacing: 2
                                    opacity: 0.45

                                    MaterialSymbol {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "crop_square"
                                        iconSize: 24
                                        color: Appearance.colors.colSubtext
                                    }
                                    StyledText {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: Translation.tr("Empty")
                                        font.pixelSize: Appearance.font.pixelSize.smaller * 0.85
                                        color: Appearance.colors.colSubtext
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
