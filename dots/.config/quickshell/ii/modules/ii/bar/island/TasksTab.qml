pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item {
    id: root

    implicitWidth: 860
    implicitHeight: 460

    // Filters and sort states
    property string filterCategory: Persistent.states?.sidebar?.todo?.islandFilterCategory ?? "all" // "all", "pending", "done", "today", "high"
    property string sortMode: Persistent.states?.sidebar?.todo?.sortMode ?? "due"       // "due", "priority"

    function setFilterCategory(category) {
        root.filterCategory = category;
        if (Persistent.states?.sidebar?.todo) {
            Persistent.states.sidebar.todo.islandFilterCategory = category;
        }
    }
    property bool settingsOpen: false
    property string searchQuery: ""
    property string editingTaskId: ""
    property string editingText: ""

    // Quick Add Bar states
    property int newPriority: 0           // 0: None, 1: Low, 2: Med, 3: High
    property string newDueDate: ""        // YYYY-MM-DD or ISO string

    // Task counters
    readonly property var allTasks: Todo.list || []
    readonly property int totalCount: allTasks.length
    readonly property int pendingCount: allTasks.filter(t => !t.done).length
    readonly property int doneCount: allTasks.filter(t => t.done).length
    readonly property int todayCount: allTasks.filter(t => !t.done && Todo.isDueToday(t)).length
    readonly property int highCount: allTasks.filter(t => !t.done && (t.priority ?? 0) === 3).length

    // Resolved filtered and sorted tasks
    readonly property var filteredTasks: {
        let list = allTasks.map(function(item, idx) {
            return Object.assign({}, item, { originalIndex: idx });
        });

        // Search text filter
        if (root.searchQuery.trim().length > 0) {
            const q = root.searchQuery.toLowerCase();
            list = list.filter(function(t) {
                return (t.content || "").toLowerCase().includes(q);
            });
        }

        // Category filter
        if (root.filterCategory === "pending") {
            list = list.filter(function(t) { return !t.done; });
        } else if (root.filterCategory === "done") {
            list = list.filter(function(t) { return t.done; });
        } else if (root.filterCategory === "today") {
            list = list.filter(function(t) { return Todo.isDueToday(t); });
        } else if (root.filterCategory === "high") {
            list = list.filter(function(t) { return (t.priority ?? 0) === 3; });
        }

        // Sorting
        list.sort(function(a, b) {
            // Keep pending tasks above completed tasks (unless viewing Completed tab)
            if (root.filterCategory !== "done") {
                if (a.done && !b.done) return 1;
                if (!a.done && b.done) return -1;
            }

            if (root.sortMode === "priority") {
                const pA = a.priority ?? 0;
                const pB = b.priority ?? 0;
                if (pA !== pB) return pB - pA;
            }

            const hasDueA = !!(a.due && String(a.due).trim());
            const hasDueB = !!(b.due && String(b.due).trim());
            if (hasDueA && !hasDueB) return -1;
            if (!hasDueA && hasDueB) return 1;
            if (hasDueA && hasDueB) {
                const dA = Todo.dueDate(a);
                const dB = Todo.dueDate(b);
                const tA = dA ? dA.getTime() : Infinity;
                const tB = dB ? dB.getTime() : Infinity;
                if (tA !== tB) return tA - tB;
            }

            return a.originalIndex - b.originalIndex;
        });

        return list;
    }

    // Helper: find actual index in Todo.list
    function resolveTaskIndex(task) {
        if (!task) return -1;
        if (task.id) {
            let idx = Todo.list.findIndex(function(t) { return t && t.id === task.id; });
            if (idx !== -1) return idx;
        }
        return task.originalIndex !== undefined ? task.originalIndex : -1;
    }

    // CRUD: Create
    function submitNewTask() {
        const text = quickAddInput.text.trim();
        if (text.length === 0) return;
        Todo.addTask(text, root.newDueDate, -1, root.newPriority);
        quickAddInput.text = "";
        root.newPriority = 0;
        root.newDueDate = "";
        quickAddInput.focus = true;
    }

    // CRUD: Update Status
    function toggleDone(task) {
        const idx = resolveTaskIndex(task);
        if (idx === -1) return;
        if (task.done) Todo.markUnfinished(idx);
        else Todo.markDone(idx);
    }

    // CRUD: Update Content
    function saveEditContent(task, newText) {
        const idx = resolveTaskIndex(task);
        if (idx === -1) return;
        const trimmed = newText.trim();
        if (trimmed.length > 0) {
            Todo.updateTask(idx, trimmed);
        }
        root.editingTaskId = "";
        root.editingText = "";
    }

    // CRUD: Cycle Priority
    function cyclePriority(task) {
        const idx = resolveTaskIndex(task);
        if (idx === -1) return;
        const cur = task.priority ?? 0;
        const next = (cur + 1) % 4;
        Todo.setPriority(idx, next);
    }

    // CRUD: Delete
    function removeTask(task) {
        const idx = resolveTaskIndex(task);
        if (idx === -1) return;
        Todo.deleteItem(idx);
    }

    // CRUD: Clear All Done
    function clearCompleted() {
        for (let i = Todo.list.length - 1; i >= 0; i--) {
            if (Todo.list[i] && Todo.list[i].done) {
                Todo.deleteItem(i);
            }
        }
    }

    function formatDueText(task) {
        if (!task || !task.due) return "";
        let d = Todo.dueDate(task);
        if (!d || isNaN(d.getTime())) return "";
        let now = new Date();
        let isToday = (d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth() && d.getDate() === now.getDate());
        if (isToday) return Translation.tr("Today");
        let tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
        let isTomorrow = (d.getFullYear() === tomorrow.getFullYear() && d.getMonth() === tomorrow.getMonth() && d.getDate() === tomorrow.getDate());
        if (isTomorrow) return Translation.tr("Tomorrow");
        const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return `${months[d.getMonth()]} ${d.getDate()}`;
    }

    // Priority color mapping
    function getPriorityColor(p) {
        switch (p) {
            case 3: return "#f63737"; // High
            case 2: return "#ffb700"; // Medium
            case 1: return "#1cbaba"; // Low
            default: return "transparent";
        }
    }

    function getPriorityName(p) {
        switch (p) {
            case 3: return Translation.tr("High");
            case 2: return Translation.tr("Medium");
            case 1: return Translation.tr("Low");
            default: return Translation.tr("None");
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // Top Toolbar: Stats counters + Filter Chips + Sort
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            spacing: 8

            // Header Title
            MaterialSymbol {
                text: "checklist"
                iconSize: 22
                color: Appearance.colors.colPrimary
            }

            StyledText {
                text: Translation.tr("Tasks")
                font.pixelSize: Appearance.font.pixelSize.medium
                font.weight: Font.Bold
                color: Appearance.colors.colOnLayer0
            }

            Item { Layout.fillWidth: true }

            // Filter Tabs
            RowLayout {
                spacing: 6

                // All
                Rectangle {
                    implicitWidth: allFilterText.implicitWidth + 16
                    implicitHeight: 28
                    radius: 14
                    color: root.filterCategory === "all" ? Appearance.colors.colPrimary : (allArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2)
                    Behavior on color { ColorAnimation { duration: 150 } }

                    StyledText {
                        id: allFilterText
                        anchors.centerIn: parent
                        text: `${Translation.tr("All")} (${root.totalCount})`
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: root.filterCategory === "all" ? Font.Bold : Font.Normal
                        color: root.filterCategory === "all" ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
                    }

                    MouseArea {
                        id: allArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setFilterCategory("all")
                    }
                }

                // Pending
                Rectangle {
                    implicitWidth: pendFilterText.implicitWidth + 16
                    implicitHeight: 28
                    radius: 14
                    color: root.filterCategory === "pending" ? Appearance.colors.colPrimary : (pendArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2)
                    Behavior on color { ColorAnimation { duration: 150 } }

                    StyledText {
                        id: pendFilterText
                        anchors.centerIn: parent
                        text: `${Translation.tr("Pending")} (${root.pendingCount})`
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: root.filterCategory === "pending" ? Font.Bold : Font.Normal
                        color: root.filterCategory === "pending" ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
                    }

                    MouseArea {
                        id: pendArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setFilterCategory("pending")
                    }
                }

                // Done
                Rectangle {
                    implicitWidth: doneFilterText.implicitWidth + 16
                    implicitHeight: 28
                    radius: 14
                    color: root.filterCategory === "done" ? Appearance.colors.colPrimary : (doneArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2)
                    Behavior on color { ColorAnimation { duration: 150 } }

                    StyledText {
                        id: doneFilterText
                        anchors.centerIn: parent
                        text: `${Translation.tr("Done")} (${root.doneCount})`
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: root.filterCategory === "done" ? Font.Bold : Font.Normal
                        color: root.filterCategory === "done" ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
                    }

                    MouseArea {
                        id: doneArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setFilterCategory("done")
                    }
                }

                // Today
                Rectangle {
                    visible: root.todayCount > 0
                    implicitWidth: todayFilterText.implicitWidth + 16
                    implicitHeight: 28
                    radius: 14
                    color: root.filterCategory === "today" ? Appearance.colors.colPrimary : (todayArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2)
                    Behavior on color { ColorAnimation { duration: 150 } }

                    StyledText {
                        id: todayFilterText
                        anchors.centerIn: parent
                        text: `${Translation.tr("Today")} (${root.todayCount})`
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: root.filterCategory === "today" ? Font.Bold : Font.Normal
                        color: root.filterCategory === "today" ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
                    }

                    MouseArea {
                        id: todayArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setFilterCategory("today")
                    }
                }
            }

            // Clear Completed Button (visible when completed tasks exist)
            Rectangle {
                visible: root.doneCount > 0
                implicitWidth: clearRow.implicitWidth + 14
                implicitHeight: 28
                radius: 14
                color: clearArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2
                border.width: 1
                border.color: Appearance.colors.colLayer0Border

                RowLayout {
                    id: clearRow
                    anchors.centerIn: parent
                    spacing: 4

                    MaterialSymbol {
                        text: "delete_sweep"
                        iconSize: 15
                        color: Appearance.colors.colSubtext
                    }

                    StyledText {
                        text: Translation.tr("Clear Done")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                    }
                }

                MouseArea {
                    id: clearArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.clearCompleted()
                }
            }

            // Settings Button
            RippleButton {
                id: islandTodoSettingsBtn
                implicitWidth: 28
                implicitHeight: 28
                buttonRadius: Appearance.rounding.full
                toggled: root.settingsOpen
                colBackground: Appearance.colors.colLayer2
                colBackgroundHover: Appearance.colors.colLayer2Hover
                colBackgroundToggled: Appearance.colors.colSecondaryContainer
                colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                onClicked: root.settingsOpen = !root.settingsOpen

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "tune"
                    iconSize: 16
                    color: root.settingsOpen ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer2
                }

                StyledToolTip {
                    text: Translation.tr("Tasks settings")
                }
            }
        }

        // Settings Panel
        Rectangle {
            visible: root.settingsOpen
            Layout.fillWidth: true
            implicitHeight: islandTodoSettingsRow.implicitHeight + 16
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer1Base
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            RowLayout {
                id: islandTodoSettingsRow
                anchors.fill: parent
                anchors.margins: 8
                spacing: 12

                StyledText {
                    text: Translation.tr("Sort:")
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                }

                ConfigSelectionArray {
                    Layout.fillWidth: false
                    currentValue: root.sortMode
                    onSelected: newValue => {
                        root.sortMode = newValue;
                        if (Persistent.states?.sidebar?.todo) {
                            Persistent.states.sidebar.todo.sortMode = newValue;
                        }
                    }
                    options: [
                        { displayName: Translation.tr("Due Date"), value: "due" },
                        { displayName: Translation.tr("Priority"), value: "priority" }
                    ]
                }

                Item {
                    Layout.fillWidth: true
                }
            }
        }

        // Quick Add Task Input Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 46
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer1Base
            border.width: 1
            border.color: quickAddInput.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

            Behavior on border.color { ColorAnimation { duration: 150 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 8
                spacing: 8

                MaterialSymbol {
                    text: "add_task"
                    iconSize: 20
                    color: quickAddInput.text.trim().length > 0 ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                }

                TextInput {
                    id: quickAddInput
                    Layout.fillWidth: true
                    verticalAlignment: TextInput.AlignVCenter
                    font.pixelSize: Appearance.font.pixelSize.normal
                    color: Appearance.colors.colOnLayer1
                    clip: true

                    // Placeholder text
                    StyledText {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: Translation.tr("Add a task... Press Enter to save")
                        font.pixelSize: Appearance.font.pixelSize.normal
                        color: Appearance.colors.colSubtext
                        visible: !quickAddInput.text && !quickAddInput.activeFocus
                    }

                    onAccepted: root.submitNewTask()
                }

                // Due date quick buttons
                Rectangle {
                    implicitWidth: dueBtnRow.implicitWidth + 12
                    implicitHeight: 28
                    radius: 14
                    color: root.newDueDate !== "" ? Appearance.colors.colPrimaryContainer : (dueMouseArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2)

                    RowLayout {
                        id: dueBtnRow
                        anchors.centerIn: parent
                        spacing: 4

                        MaterialSymbol {
                            text: "calendar_today"
                            iconSize: 13
                            color: root.newDueDate !== "" ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnLayer2
                        }

                        StyledText {
                            text: {
                                if (!root.newDueDate) return Translation.tr("Due");
                                const now = Todo.formatDateOnly(new Date());
                                if (root.newDueDate === now) return Translation.tr("Today");
                                const tmrw = Todo.formatDateOnly(new Date(Date.now() + 86400000));
                                if (root.newDueDate === tmrw) return Translation.tr("Tmrw");
                                return root.newDueDate.slice(5);
                            }
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: root.newDueDate !== "" ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnLayer2
                        }
                    }

                    MouseArea {
                        id: dueMouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const nowStr = Todo.formatDateOnly(new Date());
                            const tmrwStr = Todo.formatDateOnly(new Date(Date.now() + 86400000));
                            if (root.newDueDate === "") root.newDueDate = nowStr;
                            else if (root.newDueDate === nowStr) root.newDueDate = tmrwStr;
                            else root.newDueDate = "";
                        }
                    }
                }

                // Priority button
                Rectangle {
                    implicitWidth: prioBtnRow.implicitWidth + 12
                    implicitHeight: 28
                    radius: 14
                    color: root.newPriority > 0 ? ColorUtils.applyAlpha(root.getPriorityColor(root.newPriority), 0.25) : (prioMouseArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2)
                    border.width: 1
                    border.color: root.newPriority > 0 ? root.getPriorityColor(root.newPriority) : "transparent"

                    RowLayout {
                        id: prioBtnRow
                        anchors.centerIn: parent
                        spacing: 4

                        Rectangle {
                            visible: root.newPriority > 0
                            width: 8
                            height: 8
                            radius: 4
                            color: root.getPriorityColor(root.newPriority)
                        }

                        MaterialSymbol {
                            visible: root.newPriority === 0
                            text: "flag"
                            iconSize: 13
                            color: Appearance.colors.colSubtext
                        }

                        StyledText {
                            text: root.newPriority === 0 ? Translation.tr("Prio") : root.getPriorityName(root.newPriority)
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: root.newPriority > 0 ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext
                        }
                    }

                    MouseArea {
                        id: prioMouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.newPriority = (root.newPriority + 1) % 4;
                        }
                    }
                }

                // Add Button
                Rectangle {
                    implicitWidth: 64
                    implicitHeight: 30
                    radius: 15
                    color: quickAddInput.text.trim().length > 0 ? (addBtnArea.containsMouse ? ColorUtils.mix(Appearance.colors.colPrimary, Appearance.colors.colOnPrimary, 0.15) : Appearance.colors.colPrimary) : Appearance.colors.colLayer2

                    StyledText {
                        anchors.centerIn: parent
                        text: Translation.tr("Add")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: Font.Bold
                        color: quickAddInput.text.trim().length > 0 ? Appearance.colors.colOnPrimary : Appearance.colors.colSubtext
                    }

                    MouseArea {
                        id: addBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: quickAddInput.text.trim().length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.submitNewTask()
                    }
                }
            }
        }

        // Tasks List / Empty State Container
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Empty state placeholder
            Item {
                anchors.centerIn: parent
                width: 300
                height: 180
                visible: root.filteredTasks.length === 0

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 10

                    MaterialSymbol {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.filterCategory === "done" ? "checklist" : (root.allTasks.length === 0 ? "post_add" : "task_alt")
                        iconSize: 48
                        color: Appearance.colors.colSubtext
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.filterCategory === "done" ? Translation.tr("No completed tasks yet") : (root.allTasks.length === 0 ? Translation.tr("No tasks yet") : Translation.tr("All caught up!"))
                        font.pixelSize: Appearance.font.pixelSize.large
                        font.weight: Font.Bold
                        color: Appearance.colors.colOnLayer0
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.allTasks.length === 0 ? Translation.tr("Add a task using the bar above.") : Translation.tr("Nothing pending in this view.")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                    }
                }
            }

            // Scrollable task list
            Flickable {
                anchors.fill: parent
                contentWidth: width
                contentHeight: taskColumn.implicitHeight + 12
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                visible: root.filteredTasks.length > 0

                ColumnLayout {
                    id: taskColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 8

                    Repeater {
                        model: root.filteredTasks

                        delegate: Rectangle {
                            id: taskCard
                            required property var modelData
                            readonly property var task: modelData
                            readonly property bool isEditing: root.editingTaskId === task.id
                            readonly property bool isHovered: cardHoverHandler.hovered
                            readonly property bool isOverdue: Todo.isOverdue(task)
                            readonly property bool isDueToday: Todo.isDueToday(task)
                            readonly property string dueText: root.formatDueText(task)
                            readonly property color prioColor: root.getPriorityColor(task.priority ?? 0)

                            Layout.fillWidth: true
                            implicitHeight: isEditing ? 50 : 44
                            radius: Appearance.rounding.normal
                            color: taskCard.isHovered ? Appearance.colors.colLayer2Hover : (task.done ? Appearance.colors.colLayer1 : Appearance.colors.colLayer1Base)
                            border.width: 1
                            border.color: taskCard.isEditing ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                            HoverHandler {
                                id: cardHoverHandler
                            }

                            Behavior on color { ColorAnimation { duration: 150 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                // Priority Stripe
                                Rectangle {
                                    visible: (task.priority ?? 0) > 0
                                    width: 4
                                    implicitHeight: 24
                                    radius: 2
                                    color: taskCard.prioColor
                                }

                                // Checkbox Toggle
                                Rectangle {
                                    width: 26
                                    height: 26
                                    radius: 13
                                    color: checkArea.containsMouse ? Appearance.colors.colLayer2Hover : "transparent"

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: task.done ? "check_circle" : "radio_button_unchecked"
                                        iconSize: 20
                                        color: task.done ? Appearance.colors.colPrimary : (checkArea.containsMouse ? Appearance.colors.colPrimary : Appearance.colors.colSubtext)
                                    }

                                    MouseArea {
                                        id: checkArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleDone(task)
                                    }
                                }

                                // Task content: Text or Editing Input
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    // Display Text
                                    StyledText {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        visible: !taskCard.isEditing
                                        text: task.content || ""
                                        font.pixelSize: Appearance.font.pixelSize.normal
                                        font.strikeout: task.done
                                        color: task.done ? Appearance.colors.colSubtext : Appearance.colors.colOnLayer1
                                        elide: Text.ElideRight
                                    }

                                    // Inline Text Editor
                                    TextInput {
                                        id: editInput
                                        anchors.fill: parent
                                        verticalAlignment: TextInput.AlignVCenter
                                        visible: taskCard.isEditing
                                        text: root.editingText
                                        font.pixelSize: Appearance.font.pixelSize.normal
                                        color: Appearance.colors.colOnLayer1
                                        clip: true

                                        Component.onCompleted: {
                                            if (taskCard.isEditing) {
                                                editInput.forceActiveFocus();
                                                editInput.selectAll();
                                            }
                                        }

                                        onAccepted: root.saveEditContent(task, editInput.text)
                                        Keys.onEscapePressed: {
                                            root.editingTaskId = "";
                                            root.editingText = "";
                                        }
                                    }
                                }

                                // Due Date Badge
                                Rectangle {
                                    visible: taskCard.dueText !== "" && !taskCard.isEditing
                                    implicitWidth: dueRow.implicitWidth + 10
                                    implicitHeight: 24
                                    radius: 12
                                    color: taskCard.isOverdue ? ColorUtils.applyAlpha(Appearance.colors.colError, 0.2) : (taskCard.isDueToday ? Appearance.colors.colPrimaryContainer : Appearance.colors.colLayer2)
                                    border.width: taskCard.isOverdue ? 1 : 0
                                    border.color: Appearance.colors.colError

                                    RowLayout {
                                        id: dueRow
                                        anchors.centerIn: parent
                                        spacing: 4

                                        MaterialSymbol {
                                            text: taskCard.isOverdue ? "schedule" : "calendar_today"
                                            iconSize: 12
                                            color: taskCard.isOverdue ? Appearance.colors.colError : (taskCard.isDueToday ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colSubtext)
                                        }

                                        StyledText {
                                            text: taskCard.dueText
                                            font.pixelSize: Appearance.font.pixelSize.smaller
                                            font.weight: (taskCard.isOverdue || taskCard.isDueToday) ? Font.Bold : Font.Normal
                                            color: taskCard.isOverdue ? Appearance.colors.colError : (taskCard.isDueToday ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colSubtext)
                                        }
                                    }
                                }

                                // Priority Badge (Clickable to cycle)
                                Rectangle {
                                    visible: !taskCard.isEditing
                                    width: 24
                                    height: 24
                                    radius: 12
                                    color: prioArea.containsMouse ? Appearance.colors.colLayer2Hover : "transparent"

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: "flag"
                                        iconSize: 16
                                        color: (task.priority ?? 0) > 0 ? taskCard.prioColor : Appearance.colors.colSubtext
                                    }

                                    MouseArea {
                                        id: prioArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.cyclePriority(task)
                                    }
                                }

                                // Edit button / Save edit button
                                Rectangle {
                                    width: 26
                                    height: 26
                                    radius: 13
                                    color: editArea.containsMouse ? Appearance.colors.colLayer2Hover : "transparent"
                                    visible: taskCard.isHovered || taskCard.isEditing

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: taskCard.isEditing ? "check" : "edit"
                                        iconSize: 16
                                        color: taskCard.isEditing ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                                    }

                                    MouseArea {
                                        id: editArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (taskCard.isEditing) {
                                                root.saveEditContent(task, editInput.text);
                                            } else {
                                                root.editingTaskId = task.id;
                                                root.editingText = task.content || "";
                                            }
                                        }
                                    }
                                }

                                // Delete button
                                Rectangle {
                                    width: 26
                                    height: 26
                                    radius: 13
                                    color: delArea.containsMouse ? ColorUtils.applyAlpha(Appearance.colors.colError, 0.2) : "transparent"
                                    visible: taskCard.isHovered

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: "delete_outline"
                                        iconSize: 16
                                        color: delArea.containsMouse ? Appearance.colors.colError : Appearance.colors.colSubtext
                                    }

                                    MouseArea {
                                        id: delArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.removeTask(task)
                                    }
                                }
                            }

                            // Card mouse area: double click to edit
                            MouseArea {
                                id: cardMouseArea
                                anchors.fill: parent
                                hoverEnabled: false
                                z: -1
                                acceptedButtons: Qt.LeftButton
                                onDoubleClicked: {
                                    root.editingTaskId = task.id;
                                    root.editingText = task.content || "";
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
