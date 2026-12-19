import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Qt.labs.synchronizer

Item {
    id: root
    required property var scopeRoot
    property int sidebarPadding: 10
    anchors.fill: parent

    readonly property bool aiPolicyEnabled: Config.options.policies.ai !== 0
    readonly property bool aiTabAllowed: aiPolicyEnabled && (Config.options.sidebar.showAiTab ?? true)
    readonly property bool notesTabAllowed: Config.options.sidebar.showNotesTab ?? true
    readonly property bool translatorTabAllowed: Config.options.sidebar.translator.enable ?? false

    readonly property var allTabs: [
        { id: "ai", icon: "neurology", name: Translation.tr("Intelligence"), enabled: aiTabAllowed, component: aiChat },
        { id: "notes", icon: "sticky_note_2", name: Translation.tr("Notes"), enabled: notesTabAllowed, component: notes },
        { id: "translator", icon: "translate", name: Translation.tr("Translate"), enabled: translatorTabAllowed, component: translator }
    ]

    readonly property var visibleTabs: {
        const filtered = allTabs.filter(tab => tab.enabled);
        if (filtered.length > 0) {
            return filtered;
        }
        return [allTabs[1]]; // Fallback to Notes so the sidebar is never empty
    }

    property var tabButtonList: visibleTabs.map(tab => ({ "icon": tab.icon, "name": tab.name }))
    property int tabCount: visibleTabs.length
    property string currentTabId: "notes"
    readonly property bool isNotesTab: (currentTabId === "notes")
    readonly property bool notesHintsOpen: isNotesTab && Boolean(notesTab && notesTab.item && notesTab.item.showHelp)
    property bool updatingPages: false
    property Item aiTab: null
    property Item notesTab: null
    property Item translatorTab: null

    function syncPages() {
        // AI tab
        if (aiTabAllowed) {
            if (!aiTab) {
                aiTab = tabLoaderComponent.createObject(swipeView, {
                    "sourceComponent": aiChat
                });
                swipeView.insertItem(0, aiTab);
            }
        } else {
            if (aiTab) {
                swipeView.removeItem(aiTab);
                aiTab.destroy();
                aiTab = null;
            }
        }

        // Notes tab
        const shouldShowNotes = notesTabAllowed || (!aiTabAllowed && !translatorTabAllowed);
        if (shouldShowNotes) {
            if (!notesTab) {
                notesTab = tabLoaderComponent.createObject(swipeView, {
                    "sourceComponent": notes
                });
                const notesIdx = aiTab ? 1 : 0;
                swipeView.insertItem(notesIdx, notesTab);
            }
        } else {
            if (notesTab) {
                swipeView.removeItem(notesTab);
                notesTab.destroy();
                notesTab = null;
            }
        }

        // Translator tab
        if (translatorTabAllowed) {
            if (!translatorTab) {
                translatorTab = tabLoaderComponent.createObject(swipeView, {
                    "sourceComponent": translator
                });
                swipeView.addItem(translatorTab);
            }
        } else {
            if (translatorTab) {
                swipeView.removeItem(translatorTab);
                translatorTab.destroy();
                translatorTab = null;
            }
        }
    }

    function handleTogglesChanged() {
        updatingPages = true;
        const isCurrentVisible = visibleTabs.some(t => t.id === root.currentTabId);
        if (!isCurrentVisible) {
            root.currentTabId = visibleTabs[0].id;
        }
        syncPages();
        const targetIdx = visibleTabs.findIndex(tab => tab.id === root.currentTabId);
        swipeView.currentIndex = targetIdx >= 0 ? targetIdx : 0;
        if (swipeView.contentItem) {
            swipeView.contentItem.positionViewAtIndex(swipeView.currentIndex, ListView.Beginning);
        }
        updatingPages = false;
    }

    onVisibleTabsChanged: handleTogglesChanged()
    Component.onCompleted: handleTogglesChanged()

    function focusActiveItem() {
        const cur = (swipeView.currentItem && swipeView.currentItem.item) ? swipeView.currentItem.item : swipeView.currentItem;
        if (cur) {
            cur.forceActiveFocus();
        }
    }

    Connections {
        target: GlobalStates
        function onSidebarLeftOpenChanged() {
            if (GlobalStates.sidebarLeftOpen) {
                Qt.callLater(root.focusActiveItem);
            } else {
                if (notesTab && notesTab.item && typeof notesTab.item.saveAndBlur === "function") {
                    notesTab.item.saveAndBlur();
                }
                NotesService.saveNow();
            }
        }
    }

    function nextTab() {
        if (root.visibleTabs.length <= 1) return;
        const nextIdx = (swipeView.currentIndex + 1) % root.visibleTabs.length;
        swipeView.currentIndex = nextIdx;
    }

    function prevTab() {
        if (root.visibleTabs.length <= 1) return;
        const prevIdx = (swipeView.currentIndex - 1 + root.visibleTabs.length) % root.visibleTabs.length;
        swipeView.currentIndex = prevIdx;
    }

    Shortcut {
        sequence: "Alt+Left"
        onActivated: root.prevTab()
    }

    Shortcut {
        sequence: "Alt+Right"
        onActivated: root.nextTab()
    }

    Keys.priority: Keys.BeforeItem
    Keys.onPressed: (event) => {
        if (event.modifiers === Qt.AltModifier) {
            if (event.key === Qt.Key_Left) {
                root.prevTab();
                event.accepted = true;
            } else if (event.key === Qt.Key_Right) {
                root.nextTab();
                event.accepted = true;
            }
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: sidebarPadding
        }
        spacing: sidebarPadding

        Toolbar {
            visible: root.visibleTabs.length > 1
            Layout.alignment: Qt.AlignHCenter
            enableShadow: false
            ToolbarTabBar {
                id: tabBar
                Layout.alignment: Qt.AlignHCenter
                tabButtonList: root.tabButtonList
                enableWheel: false

                Synchronizer on currentIndex {
                    property alias source: swipeView.currentIndex
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            implicitWidth: swipeView.implicitWidth
            implicitHeight: swipeView.implicitHeight
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer1

            SwipeView { // Content pages
                id: swipeView
                anchors.fill: parent
                interactive: false
                spacing: 10

                onCurrentIndexChanged: {
                    if (!root.updatingPages && currentIndex >= 0 && currentIndex < root.visibleTabs.length) {
                        root.currentTabId = root.visibleTabs[currentIndex].id;
                    }
                    if (notesTab && notesTab.item && typeof notesTab.item.saveAndBlur === "function") {
                        notesTab.item.saveAndBlur();
                    }
                    NotesService.saveNow();
                }

                clip: true
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: swipeView.width
                        height: swipeView.height
                        radius: Appearance.rounding.small
                    }
                }
            }
        }

        Component {
            id: tabLoaderComponent
            Loader {
                width: SwipeView.view ? SwipeView.view.width : 0
                height: SwipeView.view ? SwipeView.view.height : 0
                active: true
            }
        }

        Component {
            id: aiChat
            AiChat {}
        }
        Component {
            id: notes
            Notes {}
        }
        Component {
            id: translator
            Translator {}
        }
    }
}