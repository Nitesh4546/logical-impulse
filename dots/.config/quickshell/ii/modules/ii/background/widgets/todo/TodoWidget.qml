import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.background.widgets

AbstractBackgroundWidget {
    id: root

    configEntryName: "todo"

    readonly property int maxTasks: Math.max(1, Math.min(10, Config.options?.background?.widgets?.todo?.maxTasks ?? 5))
    readonly property bool sortByPriority: Config.options?.background?.widgets?.todo?.sortByPriority ?? true
    readonly property bool showDueDate: Config.options?.background?.widgets?.todo?.showDueDate ?? true

    readonly property var pendingTasks: {
        const src = Todo.list || [];
        const items = [];
        for (let i = 0; i < src.length; i++) {
            const t = src[i];
            if (!t || t.done) continue;
            items.push({
                index: i,
                id: t.id ?? ("idx-" + i),
                content: String(t.content ?? ""),
                priority: Math.max(0, Math.min(3, parseInt(t.priority) || 0)),
                due: t.due ?? "",
                overdue: Todo.isOverdue(t),
                dueToday: Todo.isDueToday(t),
                dueTime: (function() {
                    const d = Todo.dueDate(t);
                    return d ? d.getTime() : Number.MAX_SAFE_INTEGER;
                })()
            });
        }
        items.sort((a, b) => {
            if (root.sortByPriority && b.priority !== a.priority) {
                return b.priority - a.priority;
            }
            if (a.dueTime !== b.dueTime) {
                return a.dueTime - b.dueTime;
            }
            return a.index - b.index;
        });
        return items;
    }

    readonly property var visibleTasks: root.pendingTasks.slice(0, root.maxTasks)

    function shortDueLabel(item) {
        if (!item.due) return "";
        if (item.overdue) return Translation.tr("Overdue");
        if (item.dueToday) return Translation.tr("Today");
        const d = Todo.dueDate({ due: item.due });
        if (!d) return "";
        const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return `${months[d.getMonth()]} ${d.getDate()}`;
    }

    function priorityRingColor(priority) {
        if (priority === 3) return Todo.priorityColors[3] ?? "#f63737";
        if (priority === 2) return Todo.priorityColors[2] ?? "#ffb700";
        if (priority === 1) return Todo.priorityColors[1] ?? "#1cbaba";
        return Appearance.colors.colOutline;
    }

    implicitWidth: 300
    implicitHeight: Math.max(120, cardContent.implicitHeight + 32)
    width: implicitWidth
    height: implicitHeight

    DesktopWidgetCard {
        id: card
        anchors.fill: parent
        clipContent: true

        ColumnLayout {
            id: cardContent
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 16
            }
            spacing: 10

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    width: 28
                    height: 28
                    radius: 8
                    color: Appearance.colors.colPrimaryContainer

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "checklist"
                        iconSize: 16
                        color: Appearance.colors.colOnPrimaryContainer
                    }
                }

                StyledText {
                    text: Translation.tr("To-Do")
                    font.pixelSize: Appearance.font.pixelSize.normal
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colOnLayer1
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    radius: Appearance.rounding.full
                    color: root.pendingTasks.length > 0
                        ? Appearance.colors.colSecondaryContainer
                        : Appearance.colors.colLayer2
                    implicitHeight: 22
                    implicitWidth: countText.implicitWidth + 14

                    StyledText {
                        id: countText
                        anchors.centerIn: parent
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: root.pendingTasks.length > 0
                            ? Appearance.colors.colOnSecondaryContainer
                            : Appearance.colors.colSubtext
                        text: root.pendingTasks.length > 0
                            ? `${root.pendingTasks.length}`
                            : Translation.tr("Done")
                    }
                }
            }

            // Empty state
            RowLayout {
                visible: root.visibleTasks.length === 0
                Layout.fillWidth: true
                Layout.topMargin: 6
                Layout.bottomMargin: 4
                spacing: 8

                MaterialSymbol {
                    text: "task_alt"
                    iconSize: 20
                    color: Appearance.colors.colPrimary
                }

                StyledText {
                    text: Translation.tr("All caught up!")
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colSubtext
                }
            }

            // Task rows (top N highest-priority pending tasks)
            ColumnLayout {
                visible: root.visibleTasks.length > 0
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: root.visibleTasks

                    delegate: Rectangle {
                        id: taskRow
                        required property var modelData
                        readonly property color ringColor: root.priorityRingColor(modelData.priority)
                        readonly property string dueLabel: root.showDueDate ? root.shortDueLabel(modelData) : ""

                        Layout.fillWidth: true
                        implicitHeight: 34
                        radius: 10
                        color: rowMouse.containsMouse
                            ? Appearance.colors.colLayer2Hover
                            : Appearance.colors.colLayer2

                        Behavior on color { ColorAnimation { duration: 120 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 9

                            // Clickable priority-colored check circle
                            Rectangle {
                                id: checkCircle
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16
                                Layout.alignment: Qt.AlignVCenter
                                radius: 8
                                color: checkMouse.containsMouse
                                    ? ColorUtils.applyAlpha(taskRow.ringColor, 0.22)
                                    : "transparent"
                                border.width: 2
                                border.color: taskRow.ringColor

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    visible: checkMouse.containsMouse
                                    text: "check"
                                    iconSize: 11
                                    color: taskRow.ringColor
                                }

                                MouseArea {
                                    id: checkMouse
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Todo.markDone(taskRow.modelData.index)
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 0
                                elide: Text.ElideRight
                                text: taskRow.modelData.content
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: taskRow.modelData.priority === 3 ? Font.Medium : Font.Normal
                                color: Appearance.colors.colOnLayer2
                            }

                            // Priority / Due badge
                            StyledText {
                                visible: taskRow.dueLabel.length > 0
                                text: taskRow.dueLabel
                                font.pixelSize: 11
                                font.weight: taskRow.modelData.overdue ? Font.DemiBold : Font.Normal
                                color: taskRow.modelData.overdue
                                    ? Appearance.colors.colError
                                    : Appearance.colors.colSubtext
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.NoButton
                        }
                    }
                }
            }

            // Overflow indicator
            StyledText {
                visible: root.pendingTasks.length > root.maxTasks
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                font.pixelSize: 11
                color: Appearance.colors.colSubtext
                text: Translation.tr("+%1 more in Tasks").arg(root.pendingTasks.length - root.maxTasks)
            }
        }
    }
}
