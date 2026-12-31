import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

ToolTip {
    id: dtp
    property var dayTasks: []

    delay: 180
    timeout: 0
    padding: 10
    verticalPadding: 10
    horizontalPadding: 12

    background: Rectangle {
        radius: Appearance.rounding.small
        color: {
            const c = Qt.color(Appearance.m3colors.m3surfaceContainerHigh ?? Appearance.m3colors.m3surfaceContainer);
            return Qt.rgba(c.r, c.g, c.b, 1.0);
        }
        border.width: 1
        border.color: Appearance.colors.colOutlineVariant
    }

    contentItem: ColumnLayout {
        spacing: 6

        RowLayout {
            Layout.maximumWidth: 280
            spacing: 8

            MaterialSymbol {
                text: "checklist"
                iconSize: 16
                color: Appearance.colors.colPrimary
            }

            StyledText {
                Layout.fillWidth: true
                text: Translation.tr("Tasks for this day (%1)").arg(dtp.dayTasks ? dtp.dayTasks.length : 0)
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
            }
        }

        ColumnLayout {
            Layout.maximumWidth: 280
            spacing: 4

            Repeater {
                model: dtp.dayTasks || []

                delegate: RowLayout {
                    id: taskRow
                    required property var modelData
                    readonly property int prio: (modelData && modelData.task && modelData.task.priority) ? Number(modelData.task.priority) : 0
                    readonly property color prioColor: (Todo.priorityColors && prio && Todo.priorityColors[prio]) ? Todo.priorityColors[prio] : (modelData && modelData.isOverdue ? Appearance.colors.colError : Appearance.colors.colPrimary)

                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        width: 6
                        height: 6
                        radius: 3
                        color: taskRow.prioColor
                    }

                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: modelData ? (modelData.content || Translation.tr("Task")) : ""
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOnLayer1
                    }
                }
            }
        }

        StyledText {
            text: Translation.tr("Click to open in To Do")
            font.pixelSize: 10
            color: Appearance.colors.colSubtext
            opacity: 0.8
        }
    }
}
