pragma ComponentBehavior: Bound

import Qt.labs.synchronizer
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import Quickshell

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item { // Wrapper
    id: root

    readonly property string xdgConfigHome: Directories.config
    readonly property int typingDebounceInterval: 200
    readonly property int typingResultLimit: 15 // Should be enough to cover the whole view

    property string searchingText: LauncherSearch.query
    property bool suppressResults: false
    property bool showResults: !suppressResults && searchingText != ""
    readonly property string appMenuStyle: Config.options?.search?.appMenuStyle ?? "list"
    readonly property string appPrefix: Config.options?.search?.prefix?.app ?? ">"
    readonly property bool isAppBrowseMode: (root.searchingText ?? "").startsWith(appPrefix)
    readonly property bool showEmbeddedAppGrid: (appMenuStyle === "grid" || appMenuStyle === "categorized") && isAppBrowseMode
    readonly property real appGridWidth: Math.min(860, Math.max(root.defaultContentWidth, (root.QsWindow.window?.screen?.width ?? 1920) - 80))
    readonly property bool isClipboardMode: root.searchingText.startsWith(Config.options.search.prefix.clipboard)
    readonly property bool showPinnedPane: root.isClipboardMode && ClipboardPins.hasPins
    onShowPinnedPaneChanged: console.log("[SearchWidget] showPinnedPane:", showPinnedPane, "isClipboardMode:", isClipboardMode, "hasPins:", ClipboardPins.hasPins, "count:", ClipboardPins.count)
    readonly property bool isTwoPane: showPinnedPane
    property string activePane: "left"
    readonly property real defaultContentWidth: searchBar.implicitWidth + searchBar.Layout.leftMargin + searchBar.Layout.rightMargin

    property var pinnedListViewRef: null
    readonly property int pinnedCurrentIndex: pinnedListViewRef ? pinnedListViewRef.currentIndex : 0
    readonly property var pinnedResults: LauncherSearch.pinnedResults
    property var pendingDeleteKeys: ({})
    Timer {
        id: pendingDeleteSafetyTimer
        interval: 1000
        repeat: false
        onTriggered: root.pendingDeleteKeys = ({})
    }

    onSearchingTextChanged: {
        root.pendingDeleteKeys = ({});
        root.activePane = "left";
        if (appResults.count > 0)
            appResults.currentIndex = 0;
        if (root.pinnedListViewRef)
            root.pinnedListViewRef.currentIndex = -1;
    }

    onActivePaneChanged: {
        if (root.activePane === "right") {
            if (root.pinnedListViewRef && (root.pinnedResults?.length ?? 0) > 0) {
                if (root.pinnedListViewRef.currentIndex < 0) {
                    root.pinnedListViewRef.currentIndex = 0;
                }
            }
        }
    }

    property bool _readyToAnimate: false

    Timer {
        id: openAnimReadyTimer
        interval: 80
        repeat: false
        onTriggered: {
            if (GlobalStates.overviewOpen) {
                root._readyToAnimate = true;
            }
        }
    }

    Connections {
        target: GlobalStates
        function onOverviewOpenChanged() {
            root.activePane = "left";
            if (root.pinnedListViewRef)
                root.pinnedListViewRef.currentIndex = -1;
            if (GlobalStates.overviewOpen) {
                root._readyToAnimate = false;
                openAnimReadyTimer.restart();
            } else {
                openAnimReadyTimer.stop();
                root._readyToAnimate = false;
            }
        }
    }

    Connections {
        target: ClipboardPins
        function onHasPinsChanged() {
            if (!ClipboardPins.hasPins && root.activePane === "right") {
                root.activePane = "left";
                root.focusFirstItem();
            }
        }
    }

    function moveSelectionDownRight() {
        if (!pinnedListViewRef) return;
        const count = pinnedResults.length;
        if (count === 0) return;
        let next = pinnedListViewRef.currentIndex + 1;
        if (next < count) {
            pinnedListViewRef.currentIndex = next;
        }
    }

    function moveSelectionUpRight() {
        if (!pinnedListViewRef) return;
        let prev = pinnedListViewRef.currentIndex - 1;
        if (prev >= 0) {
            pinnedListViewRef.currentIndex = prev;
        }
    }

    function movePinnedItemUp(index) {
        if (!root.isClipboardMode || !ClipboardPins.hasPins) return;
        if (index > 0 && index < ClipboardPins.count) {
            ClipboardPins.reorder(index, index - 1);
            if (pinnedListViewRef) pinnedListViewRef.currentIndex = index - 1;
        }
    }

    function movePinnedItemDown(index) {
        if (!root.isClipboardMode || !ClipboardPins.hasPins) return;
        if (index >= 0 && index < ClipboardPins.count - 1) {
            ClipboardPins.reorder(index, index + 1);
            if (pinnedListViewRef) pinnedListViewRef.currentIndex = index + 1;
        }
    }

    function togglePinSelected() {
        if (!root.isClipboardMode) return;
        if (root.activePane === "left") {
            const entry = resultModel.values?.[appResults.currentIndex];
            if (entry && entry.rawValue) {
                ClipboardPins.pin(entry.rawValue);
            }
        } else if (root.activePane === "right") {
            const entry = pinnedResults?.[root.pinnedCurrentIndex];
            if (entry) {
                const unpinAction = entry.actions?.find(a => a.name === Translation.tr("Unpin"));
                if (unpinAction) {
                    unpinAction.execute();
                }
            }
        }
    }

    function deleteOrUnpinSelected() {
        if (root.activePane === "right" && root.isTwoPane) {
            const entry = pinnedResults?.[root.pinnedCurrentIndex];
            if (!entry) return;
            const key = "pin:" + (entry.rawValue || entry.name);
            if (!key || root.pendingDeleteKeys[key]) return;
            const unpinAction = entry.actions?.find(a => a.name === Translation.tr("Unpin") || a.name === "Unpin");
            if (unpinAction) {
                root.pendingDeleteKeys[key] = true;
                pendingDeleteSafetyTimer.restart();
                unpinAction.execute();
            }
        } else {
            const entry = resultModel.values?.[appResults.currentIndex];
            if (!entry) return;
            const key = entry.rawValue || entry.name;
            if (!key || root.pendingDeleteKeys[key]) return;
            const delAction = entry.actions?.find(a => a.name === Translation.tr("Delete") || a.name === "Delete");
            if (delAction) {
                root.pendingDeleteKeys[key] = true;
                pendingDeleteSafetyTimer.restart();
                delAction.execute();
            }
        }
    }

    width: implicitWidth
    implicitWidth: searchWidgetContent.implicitWidth + Appearance.sizes.elevationMargin * 2
    implicitHeight: searchWidgetContent.implicitHeight + searchBar.verticalPadding * 2 + Appearance.sizes.elevationMargin * 2

    function focusFirstItem() {
        root.activePane = "left";
        if (root.pinnedListViewRef)
            root.pinnedListViewRef.currentIndex = -1;
        let idx = 0;
        const values = appResults.model?.values ?? [];
        while (idx < values.length && values[idx]?.isSeparator)
            idx++;
        appResults.currentIndex = idx;
    }

    function focusSearchInput() {
        searchBar.forceFocus();
    }

    function disableExpandAnimation() {
        searchBar.animateWidth = false;
    }

    function cancelSearch() {
        searchBar.searchInput.selectAll();
        LauncherSearch.query = "";
        searchBar.animateWidth = true;
    }

    function setSearchingText(text) {
        root.activePane = "left";
        if (root.pinnedListViewRef)
            root.pinnedListViewRef.currentIndex = -1;
        searchBar.searchInput.text = text;
        LauncherSearch.query = text;
    }

    Keys.onPressed: event => {
        // Prevent Esc and Backspace from registering
        if (event.key === Qt.Key_Escape)
            return;

        if (event.modifiers & Qt.ControlModifier) {
            if (event.key === Qt.Key_Right && root.isTwoPane) {
                root.activePane = "right";
                if (root.pinnedListViewRef && (root.pinnedResults?.length ?? 0) > 0) {
                    if (root.pinnedListViewRef.currentIndex < 0) {
                        root.pinnedListViewRef.currentIndex = 0;
                    }
                }
                event.accepted = true;
                return;
            } else if (event.key === Qt.Key_Left && root.isTwoPane) {
                root.activePane = "left";
                event.accepted = true;
                return;
            }
        }

        // Handle Backspace: focus and delete character if not focused
        if (event.key === Qt.Key_Backspace) {
            if (!searchBar.searchInput.activeFocus) {
                root.focusSearchInput();
                if (event.modifiers & Qt.ControlModifier) {
                    // Delete word before cursor
                    let text = searchBar.searchInput.text;
                    let pos = searchBar.searchInput.cursorPosition;
                    if (pos > 0) {
                        // Find the start of the previous word
                        let left = text.slice(0, pos);
                        let match = left.match(/(\s*\S+)\s*$/);
                        let deleteLen = match ? match[0].length : 1;
                        searchBar.searchInput.text = text.slice(0, pos - deleteLen) + text.slice(pos);
                        searchBar.searchInput.cursorPosition = pos - deleteLen;
                    }
                } else {
                    // Delete character before cursor if any
                    if (searchBar.searchInput.cursorPosition > 0) {
                        searchBar.searchInput.text = searchBar.searchInput.text.slice(0, searchBar.searchInput.cursorPosition - 1) + searchBar.searchInput.text.slice(searchBar.searchInput.cursorPosition);
                        searchBar.searchInput.cursorPosition -= 1;
                    }
                }
                // Always move cursor to end after programmatic edit
                searchBar.searchInput.cursorPosition = searchBar.searchInput.text.length;
                event.accepted = true;
            }
            // If already focused, let TextField handle it
            return;
        }

        // Only handle visible printable characters (ignore control chars, arrows, etc.)
        if (event.text && event.text.length === 1 && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Return && event.key !== Qt.Key_Delete && event.text.charCodeAt(0) >= 0x20) // ignore control chars like Backspace, Tab, etc.
        {
            if (!searchBar.searchInput.activeFocus) {
                root.focusSearchInput();
                // Insert the character at the cursor position
                searchBar.searchInput.text = searchBar.searchInput.text.slice(0, searchBar.searchInput.cursorPosition) + event.text + searchBar.searchInput.text.slice(searchBar.searchInput.cursorPosition);
                searchBar.searchInput.cursorPosition += 1;
                event.accepted = true;
                root.focusFirstItem();
            }
        }
    }

    StyledRectangularShadow {
        target: searchWidgetContent
    }
    Rectangle { // Background
        id: searchWidgetContent
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: Appearance.sizes.elevationMargin
        }
        clip: true
        width: implicitWidth
        implicitWidth: root.showPinnedPane
            ? Math.round(root.defaultContentWidth * 1.55)
            : (root.showEmbeddedAppGrid ? root.appGridWidth : root.defaultContentWidth)
        implicitHeight: columnLayout.implicitHeight
        radius: searchBar.height / 2 + searchBar.verticalPadding
        color: Appearance.colors.colBackgroundSurfaceContainer

        Behavior on implicitWidth {
            id: searchWidthBehavior
            enabled: root._readyToAnimate
            animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
        }

        Behavior on implicitHeight {
            id: searchHeightBehavior
            enabled: root._readyToAnimate
            animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
        }
        
        ColumnLayout {
            id: columnLayout
            width: searchWidgetContent.width
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
            }
            spacing: 0

            // clip: true
            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: searchWidgetContent.width
                    height: searchWidgetContent.height
                    radius: searchWidgetContent.radius
                }
            }

            SearchBar {
                id: searchBar
                searchWidget: root
                property real verticalPadding: 4
                Layout.fillWidth: true
                Layout.leftMargin: 10
                Layout.rightMargin: 4
                Layout.topMargin: verticalPadding
                Layout.bottomMargin: verticalPadding
                Synchronizer on searchingText {
                    property alias source: root.searchingText
                }
            }

            Rectangle {
                // Separator
                visible: root.showResults || root.showEmbeddedAppGrid
                Layout.fillWidth: true
                height: 1
                color: Appearance.colors.colOutlineVariant
            }

            Loader {
                id: embeddedAppGridLoader
                Layout.fillWidth: true
                active: root.showEmbeddedAppGrid
                visible: active
                sourceComponent: AppGridView {
                    embedded: true
                    style: root.appMenuStyle
                    filterText: root.searchingText.startsWith(root.appPrefix)
                        ? root.searchingText.slice(root.appPrefix.length)
                        : root.searchingText
                    maxPanelWidth: root.appGridWidth
                    maxPanelHeight: Math.min(480, Math.round((root.QsWindow.window?.screen?.height ?? 1080) * 0.54))
                }
            }

            RowLayout {
                id: panesRowLayout
                visible: root.showResults && !root.showEmbeddedAppGrid
                Layout.fillWidth: true
                spacing: 8
                Layout.leftMargin: 4
                Layout.rightMargin: 4

                ColumnLayout {
                    id: leftPaneColumn
                    Layout.fillWidth: !root.showPinnedPane
                    Layout.preferredWidth: root.showPinnedPane ? (root.defaultContentWidth - 8) : -1
                    Layout.alignment: Qt.AlignTop
                    spacing: 0

                    RowLayout {
                        id: clipboardHeaderRow
                        visible: root.isClipboardMode
                        Layout.fillWidth: true
                        Layout.leftMargin: 16
                        Layout.rightMargin: 14
                        Layout.topMargin: 8
                        Layout.bottomMargin: 4
                        spacing: 8

                        StyledText {
                            text: Translation.tr("Clipboard")
                            font.pixelSize: Appearance.font.pixelSize.smallie
                            color: Appearance.colors.colSubtext
                            font.weight: Font.DemiBold
                        }

                        Item { Layout.fillWidth: true }

                        RippleButton {
                            id: clearHistoryButton
                            visible: root.isClipboardMode
                            enabled: (Cliphist.entries?.length ?? 0) > 0
                            buttonRadius: Appearance.rounding.verysmall
                            padding: 4
                            leftPadding: 8
                            rightPadding: 8
                            implicitHeight: 24
                            implicitWidth: clearHistoryText.implicitWidth + 16
                            colBackground: "transparent"
                            colBackgroundHover: Appearance.colors.colLayer1Hover
                            colRipple: Appearance.colors.colLayer1Active

                            contentItem: StyledText {
                                id: clearHistoryText
                                text: Translation.tr("Clear all")
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.weight: Font.Medium
                                color: clearHistoryButton.enabled ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                            }

                            StyledToolTip {
                                text: Translation.tr("Clear clipboard history")
                            }

                            onClicked: {
                                Cliphist.wipe();
                            }
                        }
                    }

                    ListView { // App results (Left pane)
                        id: appResults
                        Layout.fillWidth: true
                        Layout.preferredWidth: leftPaneColumn.width
                        Layout.alignment: Qt.AlignTop
                        implicitHeight: {
                            if (root.isClipboardMode && (resultModel.values?.length ?? 0) === 0) {
                                return root.showPinnedPane ? Math.max(140, pinnedPaneLoader.item ? pinnedPaneLoader.item.implicitHeight : 140) : 140;
                            }
                            return Math.min(600, appResults.contentHeight + topMargin + bottomMargin);
                        }
                        clip: true
                        topMargin: root.isClipboardMode ? 4 : 10
                        bottomMargin: 10
                    spacing: 2
                    KeyNavigation.up: searchBar
                    highlightMoveDuration: 100

                    onFocusChanged: {
                        if (focus)
                            appResults.currentIndex = 1;
                    }

                    // Skip over separator (letter header) rows when the current
                    // index lands on one, in whichever direction we were moving.
                    property int previousIndex: -1
                    onCurrentIndexChanged: {
                        const values = resultModel.values ?? [];
                        if (currentIndex < 0 || currentIndex >= values.length) {
                            previousIndex = currentIndex;
                            return;
                        }
                        if (values[currentIndex]?.isSeparator) {
                            const direction = currentIndex >= previousIndex ? 1 : -1;
                            let next = currentIndex + direction;
                            while (next >= 0 && next < values.length && values[next]?.isSeparator)
                                next += direction;
                            if (next >= 0 && next < values.length) {
                                previousIndex = next;
                                currentIndex = next;
                                return;
                            }
                        }
                        previousIndex = currentIndex;
                    }

                    Connections {
                        target: root
                        function onSearchingTextChanged() {
                            if (appResults.count > 0)
                                appResults.currentIndex = 0;
                        }
                    }

                    Timer {
                        id: debounceTimer
                        interval: root.typingDebounceInterval
                        onTriggered: {
                            const prevIdx = appResults.currentIndex;
                            resultModel.values = LauncherSearch.results ?? [];
                            root.pendingDeleteKeys = ({});
                            if (root.isClipboardMode) {
                                const vals = resultModel.values ?? [];
                                if (vals.length === 0) {
                                    appResults.currentIndex = -1;
                                } else {
                                    const maxIdx = vals.length - 1;
                                    appResults.currentIndex = Math.max(0, Math.min(prevIdx >= 0 ? prevIdx : 0, maxIdx));
                                }
                            }
                        }
                    }

                    Connections {
                        target: LauncherSearch
                        function onResultsChanged() {
                            const prevIdx = appResults.currentIndex;
                            const isAllAppsMode = root.searchingText === Config.options.search.prefix.app;
                            resultModel.values = isAllAppsMode ? LauncherSearch.results : LauncherSearch.results.slice(0, root.typingResultLimit);
                            root.pendingDeleteKeys = ({});
                            if (root.isClipboardMode) {
                                const vals = resultModel.values ?? [];
                                if (vals.length === 0) {
                                    appResults.currentIndex = -1;
                                } else {
                                    const maxIdx = vals.length - 1;
                                    appResults.currentIndex = Math.max(0, Math.min(prevIdx >= 0 ? prevIdx : 0, maxIdx));
                                }
                            } else {
                                root.focusFirstItem();
                            }
                            debounceTimer.restart();
                        }
                    }

                    Connections {
                        target: Cliphist
                        function onEntriesChanged() {
                            root.pendingDeleteKeys = ({});
                            if (root.isClipboardMode && Cliphist.entries.length === 0) {
                                resultModel.values = [];
                                appResults.currentIndex = -1;
                            }
                        }
                    }

                    model: ScriptModel {
                        id: resultModel
                        objectProp: "key"
                    }

                    delegate: Item {
                        id: delegateItem
                        required property var modelData
                        required property int index
                        width: appResults.width
                        implicitHeight: contentLoader.item ? contentLoader.item.implicitHeight : 0
                        height: implicitHeight

                        Loader {
                            id: contentLoader
                            anchors.left: parent.left
                            anchors.right: parent.right
                            sourceComponent: delegateItem.modelData.isSeparator ? separatorComponent : searchItemComponent
                        }

                        Component {
                            id: separatorComponent
                            SearchListSeparator {
                                anchors.left: parent?.left
                                anchors.right: parent?.right
                                letter: delegateItem.modelData.name
                            }
                        }

                        Component {
                            id: searchItemComponent
                            SearchItem {
                                id: searchItem
                                anchors.left: parent?.left
                                anchors.right: parent?.right
                                entry: delegateItem.modelData
                                forcedSelected: (root.activePane === "left" || !root.isTwoPane) && delegateItem.ListView.isCurrentItem
                                query: StringUtils.cleanOnePrefix(root.searchingText, [Config.options.search.prefix.action, Config.options.search.prefix.app, Config.options.search.prefix.clipboard, Config.options.search.prefix.emojis, Config.options.search.prefix.math, Config.options.search.prefix.shellCommand, Config.options.search.prefix.webSearch])

                                onHoveredChanged: {
                                    if (hovered) {
                                        root.activePane = "left";
                                        appResults.currentIndex = delegateItem.index;
                                    }
                                }
                                onClicked: {
                                    root.activePane = "left";
                                    appResults.currentIndex = delegateItem.index;
                                }

                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Tab) {
                                        if (LauncherSearch.results.length === 0)
                                            return;
                                        const tabbedText = searchItem.entry.name;
                                        LauncherSearch.query = tabbedText;
                                        searchBar.searchInput.text = tabbedText;
                                        event.accepted = true;
                                        root.focusSearchInput();
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        id: emptyClipboardState
                        width: appResults.width
                        height: appResults.height
                        visible: root.isClipboardMode && (resultModel.values?.length ?? 0) === 0

                        readonly property string filterText: StringUtils.cleanPrefix(root.searchingText, Config.options.search.prefix.clipboard).trim()
                        readonly property bool isFiltering: filterText !== ""

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 8

                            MaterialSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                text: emptyClipboardState.isFiltering ? "search_off" : "content_paste_off"
                                iconSize: 40
                                color: Appearance.colors.colSubtext
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: emptyClipboardState.isFiltering ? Translation.tr("No matching clipboard items") : Translation.tr("Clipboard history is empty")
                                font.pixelSize: Appearance.font.pixelSize.normal
                                font.weight: Font.Medium
                                color: Appearance.colors.colOnSurface
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: emptyClipboardState.isFiltering ? Translation.tr("Try searching for something else") : Translation.tr("Copied text and images will appear here")
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colSubtext
                            }
                        }
                    }
                }
                }

                // Right pane: loader active only when showPinnedPane
                Loader {
                    id: pinnedPaneLoader
                    active: root.showPinnedPane
                    visible: root.showPinnedPane
                    Layout.fillWidth: root.showPinnedPane
                    Layout.preferredWidth: root.showPinnedPane ? (Math.round(root.defaultContentWidth * 0.55) - 12) : 0
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 8
                    Layout.bottomMargin: 10
                    Layout.rightMargin: 4
                    sourceComponent: pinnedPaneComponent
                }
            }
        }
    }

    Component {
        id: pinnedPaneComponent
        Rectangle {
            id: pinnedCard
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer1
            clip: true
            width: parent ? parent.width : implicitWidth
            implicitWidth: parent?.width ?? (Math.round(root.defaultContentWidth * 0.55) - 12)
            implicitHeight: headerRow.implicitHeight + pinnedListContainer.implicitHeight + 16

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                // Header row
                RowLayout {
                    id: headerRow
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    Layout.topMargin: 4
                    spacing: 6

                    MaterialSymbol {
                        text: "push_pin"
                        font.pixelSize: Appearance.font.pixelSize.smallie
                        color: Appearance.colors.colPrimary
                    }

                    StyledText {
                        text: Translation.tr("Pinned")
                        font.pixelSize: Appearance.font.pixelSize.smallie
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colOnLayer1
                    }

                    StyledText {
                        text: `(${ClipboardPins.count})`
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        color: Appearance.colors.colSubtext
                    }

                    Item { Layout.fillWidth: true }

                    RippleButton {
                        id: clearPinnedButton
                        enabled: ClipboardPins.count > 0
                        buttonRadius: Appearance.rounding.verysmall
                        padding: 4
                        leftPadding: 8
                        rightPadding: 8
                        implicitHeight: 24
                        implicitWidth: clearPinnedText.implicitWidth + 16
                        colBackground: "transparent"
                        colBackgroundHover: Appearance.colors.colLayer2Hover
                        colRipple: Appearance.colors.colLayer2Active

                        contentItem: StyledText {
                            id: clearPinnedText
                            text: Translation.tr("Clear all")
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            font.weight: Font.Medium
                            color: clearPinnedButton.enabled ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                        }

                        StyledToolTip {
                            text: Translation.tr("Clear all pinned items")
                        }

                        onClicked: {
                            ClipboardPins.clearAll();
                        }
                    }
                }

                // List container or empty state
                Item {
                    id: pinnedListContainer
                    Layout.fillWidth: true
                    implicitHeight: {
                        if (pinnedResultModel.values.length === 0) {
                            return 44;
                        }
                        const maxH = Math.max(80, appResults.height - headerRow.implicitHeight - 24);
                        return Math.min(maxH, pinnedListView.contentHeight + pinnedListView.topMargin + pinnedListView.bottomMargin);
                    }

                    StyledText {
                        anchors.centerIn: parent
                        visible: pinnedResultModel.values.length === 0
                        text: Translation.tr("No matching pinned items")
                        color: Appearance.colors.colSubtext
                        font.pixelSize: Appearance.font.pixelSize.small
                    }

                    ListView {
                        id: pinnedListView
                        anchors.fill: parent
                        visible: pinnedResultModel.values.length > 0
                        clip: true
                        spacing: 2
                        topMargin: 2
                        bottomMargin: 2
                        currentIndex: -1

                        property int draggedIndex: -1
                        property int targetIndex: -1
                        property real draggedItemHeight: 0
                        property string draggedPinId: ""
                        property real autoScrollSpeed: 0
                        readonly property bool isDragging: draggedIndex >= 0

                        function updateDrag(centerY) {
                            if (!isDragging) return;
                            let target = pinnedListView.indexAt(pinnedListView.width / 2, centerY);
                            if (target >= 0 && target < pinnedListView.count) {
                                pinnedListView.targetIndex = target;
                            } else if (centerY <= 10) {
                                pinnedListView.targetIndex = 0;
                            } else if (centerY >= pinnedListView.contentHeight - 10) {
                                pinnedListView.targetIndex = pinnedListView.count - 1;
                            }
                        }

                        function drop() {
                            if (!isDragging) return;
                            const fromIdx = draggedIndex;
                            const toIdx = targetIndex;
                            const sourceId = draggedPinId;

                            draggedIndex = -1;
                            targetIndex = -1;
                            draggedPinId = "";
                            autoScrollSpeed = 0;
                            pinnedListView.interactive = true;

                            if (fromIdx !== toIdx && fromIdx >= 0 && toIdx >= 0) {
                                const targetId = pinnedResultModel.values[toIdx]?.id ?? "";
                                if (sourceId && targetId && sourceId !== targetId) {
                                    ClipboardPins.movePinRelative(sourceId, targetId);
                                } else {
                                    ClipboardPins.reorder(fromIdx, toIdx);
                                }
                                pinnedListView.currentIndex = toIdx;
                            }
                        }

                        Timer {
                            id: autoScrollTimer
                            interval: 16
                            repeat: true
                            running: pinnedListView.isDragging && pinnedListView.autoScrollSpeed !== 0
                            onTriggered: {
                                const nextY = pinnedListView.contentY + pinnedListView.autoScrollSpeed;
                                const maxY = Math.max(0, pinnedListView.contentHeight - pinnedListView.height);
                                pinnedListView.contentY = Math.max(0, Math.min(maxY, nextY));
                            }
                        }

                        Component.onCompleted: {
                            root.pinnedListViewRef = pinnedListView;
                            if (root.activePane === "right" && (pinnedResultModel.values?.length ?? 0) > 0 && pinnedListView.currentIndex < 0) {
                                pinnedListView.currentIndex = 0;
                            }
                        }
                        Component.onDestruction: {
                            if (root.pinnedListViewRef === pinnedListView) {
                                root.pinnedListViewRef = null;
                            }
                        }

                        model: ScriptModel {
                            id: pinnedResultModel
                            values: LauncherSearch.pinnedResults
                        }

                        Connections {
                            target: LauncherSearch
                            function onPinnedResultsChanged() {
                                root.pendingDeleteKeys = ({});
                                if (!pinnedListView) return;
                                const count = (LauncherSearch.pinnedResults ?? []).length;
                                if (count === 0 || root.activePane !== "right") {
                                    pinnedListView.currentIndex = -1;
                                } else {
                                    const prevIdx = pinnedListView.currentIndex;
                                    const maxIdx = count - 1;
                                    pinnedListView.currentIndex = Math.max(0, Math.min(prevIdx >= 0 ? prevIdx : 0, maxIdx));
                                }
                            }
                        }

                        delegate: Item {
                            id: pinnedDelegate
                            required property var modelData
                            required property int index
                            width: pinnedListView.width
                            implicitHeight: pinnedSearchItem.implicitHeight
                            height: implicitHeight

                            readonly property bool isDraggedItem: pinnedListView.draggedIndex === pinnedDelegate.index
                            property real dragY: 0

                            readonly property real displacementY: {
                                if (!pinnedListView.isDragging || isDraggedItem) return 0;
                                const dIdx = pinnedListView.draggedIndex;
                                const tIdx = pinnedListView.targetIndex;
                                const myIdx = pinnedDelegate.index;
                                const shift = pinnedListView.draggedItemHeight + pinnedListView.spacing;

                                if (dIdx < tIdx) {
                                    if (myIdx > dIdx && myIdx <= tIdx) return -shift;
                                } else if (dIdx > tIdx) {
                                    if (myIdx >= tIdx && myIdx < dIdx) return shift;
                                }
                                return 0;
                            }

                            z: isDraggedItem ? 1000 : 1

                            Item {
                                id: itemContent
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: parent.height
                                y: pinnedDelegate.isDraggedItem ? pinnedDelegate.dragY : pinnedDelegate.displacementY

                                Behavior on y {
                                    enabled: !pinnedDelegate.isDraggedItem
                                    NumberAnimation {
                                        duration: 150
                                        easing.type: Easing.OutQuad
                                    }
                                }

                                scale: pinnedDelegate.isDraggedItem ? 1.02 : 1.0
                                Behavior on scale {
                                    NumberAnimation { duration: 100 }
                                }

                                opacity: pinnedDelegate.isDraggedItem ? 0.95 : 1.0

                                Rectangle {
                                    anchors.fill: parent
                                    visible: pinnedDelegate.isDraggedItem
                                    radius: Appearance.rounding.normal
                                    color: Appearance.colors.colLayer2Active
                                    border.width: 1.5
                                    border.color: Appearance.colors.colPrimary
                                    z: -1
                                }

                                Item {
                                    id: dragHandle
                                    width: 24
                                    anchors {
                                        left: parent.left
                                        top: parent.top
                                        bottom: parent.bottom
                                        leftMargin: 2
                                    }
                                    z: 10

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: "drag_indicator"
                                        iconSize: 18
                                        color: dragArea.pressed
                                            ? Appearance.colors.colPrimary
                                            : (dragArea.containsMouse
                                                ? Appearance.colors.colOnLayer1
                                                : Appearance.colors.colSubtext)
                                        opacity: dragArea.containsMouse || dragArea.pressed || pinnedDelegate.isDraggedItem
                                            ? 1.0
                                            : (pinnedSearchItem.hovered ? 0.6 : 0.25)
                                        Behavior on opacity {
                                            NumberAnimation { duration: 150 }
                                        }
                                    }

                                    MouseArea {
                                        id: dragArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                        property real startMouseY: 0
                                        property real startDelegateY: 0

                                        onPressed: mouse => {
                                            pinnedListView.interactive = false;
                                            pinnedListView.draggedIndex = pinnedDelegate.index;
                                            pinnedListView.targetIndex = pinnedDelegate.index;
                                            pinnedListView.draggedItemHeight = pinnedDelegate.height;
                                            pinnedListView.draggedPinId = pinnedDelegate.modelData.id ?? "";

                                            const pt = dragArea.mapToItem(pinnedListView.contentItem, mouse.x, mouse.y);
                                            startMouseY = pt.y;
                                            startDelegateY = pinnedDelegate.y;
                                            pinnedDelegate.dragY = 0;
                                        }

                                        onPositionChanged: mouse => {
                                            if (!pinnedDelegate.isDraggedItem) return;
                                            const pt = dragArea.mapToItem(pinnedListView.contentItem, mouse.x, mouse.y);
                                            const delta = pt.y - startMouseY;
                                            pinnedDelegate.dragY = delta;

                                            const centerY = startDelegateY + (pinnedDelegate.height / 2) + delta;
                                            pinnedListView.updateDrag(centerY);

                                            const ptInView = dragArea.mapToItem(pinnedListView, mouse.x, mouse.y);
                                            if (ptInView.y < 30) {
                                                pinnedListView.autoScrollSpeed = -Math.max(2, Math.min(10, (30 - ptInView.y) / 3));
                                            } else if (ptInView.y > pinnedListView.height - 30) {
                                                pinnedListView.autoScrollSpeed = Math.max(2, Math.min(10, (ptInView.y - (pinnedListView.height - 30)) / 3));
                                            } else {
                                                pinnedListView.autoScrollSpeed = 0;
                                            }
                                        }

                                        onReleased: {
                                            pinnedListView.drop();
                                            pinnedDelegate.dragY = 0;
                                        }

                                        onCanceled: {
                                            pinnedListView.drop();
                                            pinnedDelegate.dragY = 0;
                                        }
                                    }
                                }

                                SearchItem {
                                    id: pinnedSearchItem
                                    anchors {
                                        left: dragHandle.right
                                        right: parent.right
                                        leftMargin: 2
                                    }
                                    entry: pinnedDelegate.modelData
                                    forcedSelected: root.activePane === "right" && pinnedListView.currentIndex >= 0 && pinnedDelegate.ListView.isCurrentItem
                                    query: StringUtils.cleanPrefix(root.searchingText, Config.options.search.prefix.clipboard)

                                    onHoveredChanged: {
                                        if (hovered && !pinnedListView.isDragging) {
                                            root.activePane = "right";
                                            pinnedListView.currentIndex = pinnedDelegate.index;
                                        }
                                    }
                                    onClicked: {
                                        root.activePane = "right";
                                        pinnedListView.currentIndex = pinnedDelegate.index;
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
