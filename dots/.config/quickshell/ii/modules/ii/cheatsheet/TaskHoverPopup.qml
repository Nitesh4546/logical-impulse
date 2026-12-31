import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

ToolTip {
    id: tp
    property var taskItem: null
    readonly property int prio: (tp.taskItem && tp.taskItem.task && tp.taskItem.task.priority) ? Number(tp.taskItem.task.priority) : 0
    readonly property string prioLabel: prio === 3 ? Translation.tr("High") : prio === 2 ? Translation.tr("Medium") : prio === 1 ? Translation.tr("Low") : ""
    readonly property color prioColor: (Todo.priorityColors && prio && Todo.priorityColors[prio]) ? Todo.priorityColors[prio] : Appearance.colors.colPrimary
    readonly property string dueLabel: {
        if (!tp.taskItem) return "";
        const loc = Qt.locale();
        const tf = Config.options?.time?.format ?? "hh:mm";
        if (tp.taskItem.isDateOnly) {
            const ds = tp.taskItem.dueDt ? `${tp.taskItem.dueDt.getDate()} ${loc.monthName(tp.taskItem.dueDt.getMonth(), Locale.ShortFormat)}` : String(tp.taskItem.due || "");
            return Translation.tr("Due %1").arg(ds);
        }
        if (tp.taskItem.dueDt) {
            const ds = `${tp.taskItem.dueDt.getDate()} ${loc.monthName(tp.taskItem.dueDt.getMonth(), Locale.ShortFormat)}`;
            const ts = Qt.formatTime(tp.taskItem.dueDt, tf);
            return Translation.tr("Due %1, %2").arg(ds, ts);
        }
        return "";
    }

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
        border.color: (tp.taskItem && tp.taskItem.isOverdue)
            ? Appearance.colors.colError
            : Appearance.colors.colOutlineVariant
    }

    contentItem: ColumnLayout {
        spacing: 6

        RowLayout {
            Layout.maximumWidth: 260
            spacing: 8

            MaterialSymbol {
                text: "task_alt"
                iconSize: 16
                color: (tp.taskItem && tp.taskItem.isOverdue)
                    ? Appearance.colors.colError
                    : Appearance.colors.colPrimary
            }

            StyledText {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: tp.taskItem ? (tp.taskItem.content || Translation.tr("Task")) : ""
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
            }
        }

        RowLayout {
            visible: tp.dueLabel.length > 0 || tp.prio > 0 || (tp.taskItem && tp.taskItem.isOverdue)
            spacing: 6

            Rectangle {
                visible: Boolean(tp.taskItem && tp.taskItem.isOverdue)
                radius: Appearance.rounding.full
                color: Appearance.colors.colErrorContainer
                implicitHeight: 18
                implicitWidth: overdueTxt.implicitWidth + 10

                StyledText {
                    id: overdueTxt
                    anchors.centerIn: parent
                    text: Translation.tr("Overdue")
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: Appearance.colors.colOnErrorContainer
                }
            }

            Rectangle {
                visible: tp.dueLabel.length > 0
                radius: Appearance.rounding.full
                color: Appearance.colors.colLayer2
                implicitHeight: 18
                implicitWidth: dueTxt.implicitWidth + 10

                StyledText {
                    id: dueTxt
                    anchors.centerIn: parent
                    text: tp.dueLabel
                    font.pixelSize: 10
                    color: Appearance.colors.colOnLayer2
                }
            }

            Rectangle {
                visible: tp.prio > 0
                radius: Appearance.rounding.full
                color: ColorUtils.transparentize(tp.prioColor, 0.80)
                border.width: 1
                border.color: ColorUtils.transparentize(tp.prioColor, 0.45)
                implicitHeight: 18
                implicitWidth: prioRow.implicitWidth + 10

                Row {
                    id: prioRow
                    anchors.centerIn: parent
                    spacing: 4
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6; height: 6; radius: 3
                        color: tp.prioColor
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: tp.prioLabel
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        color: tp.prioColor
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
