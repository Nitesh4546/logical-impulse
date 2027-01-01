//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

// Adjust this to make the app smaller or larger
//@ pragma Env QT_SCALE_FACTOR=1

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions as CF

ApplicationWindow {
    id: root
    property string firstRunFilePath: CF.FileUtils.trimFileProtocol(`${Directories.state}/user/first_run.txt`)
    property string firstRunFileContent: "This file is just here to confirm you've been greeted :>"
    property real contentPadding: 8
    property bool showNextTime: false
    readonly property bool usageEnabled: Config.options?.usage?.enable ?? true
    property var pages: {
        const list = [
            {
                name: Translation.tr("Quick"),
                icon: "instant_mix",
                component: "modules/settings/QuickConfig.qml"
            },
            {
                name: Translation.tr("General"),
                icon: "browse",
                component: "modules/settings/GeneralConfig.qml"
            },
            {
                name: Translation.tr("Bar"),
                icon: "toast",
                iconRotation: 180,
                component: "modules/settings/BarConfig.qml"
            },
            {
                name: Translation.tr("Widgets"),
                icon: "widgets",
                component: "modules/settings/WidgetsConfig.qml"
            },
            {
                name: Translation.tr("Interface"),
                icon: "bottom_app_bar",
                component: "modules/settings/InterfaceConfig.qml"
            }
        ];
        if (root.usageEnabled) {
            list.push({
                name: Translation.tr("Usage"),
                icon: "bar_chart",
                component: "modules/settings/UsageConfig.qml"
            });
        }
        list.push(
            {
                name: Translation.tr("Services"),
                icon: "settings",
                component: "modules/settings/ServicesConfig.qml"
            },
            {
                name: Translation.tr("Advanced"),
                icon: "construction",
                component: "modules/settings/AdvancedConfig.qml"
            },
            {
                name: Translation.tr("About"),
                icon: "info",
                component: "modules/settings/About.qml"
            }
        );
        return list;
    }
    property int currentPage: 0
    property string searchQuery: ""
    property bool searchPopupOpen: false

    function openSearchPopup() {
        root.searchPopupOpen = true;
        Qt.callLater(() => {
            settingsSearchInput.forceActiveFocus();
            settingsSearchInput.selectAll();
        });
    }

    function closeSearchPopup() {
        root.searchPopupOpen = false;
        root.searchQuery = "";
        settingsSearchInput.text = "";
        settingsSearchInput.focus = false;
    }

    readonly property var searchIndex: [
        // Quick
        { page: "Quick", icon: "instant_mix", title: Translation.tr("Wallpaper & Colors"), keywords: "wallpaper theme color palette dark light matugen transition" },
        { page: "Quick", icon: "instant_mix", title: Translation.tr("Bar & screen"), keywords: "bar position top bottom left right style default pills auto hide corner" },
        // General
        { page: "General", icon: "browse", title: Translation.tr("Display & Monitor"), keywords: "monitor resolution scale rotate orientation flip" },
        { page: "General", icon: "language", title: Translation.tr("Language"), keywords: "locale translation gemini ui language" },
        { page: "General", icon: "rule", title: Translation.tr("Policies"), keywords: "ai learning paths policy" },
        { page: "General", icon: "notification_sound", title: Translation.tr("Sounds"), keywords: "audio battery pomodoro sound" },
        { page: "General", icon: "nest_clock_farsight_analog", title: Translation.tr("Time"), keywords: "clock format 12h 24h seconds" },
        { page: "General", icon: "bedtime", title: Translation.tr("Power & idle"), keywords: "lock screen sleep suspend battery plugged in ac hypridle timeout dim" },
        { page: "General", icon: "work_alert", title: Translation.tr("Work safety"), keywords: "nsfw sussy clipboard wallpaper hide" },
        // Bar
        { page: "Bar", icon: "toast", title: Translation.tr("Bar style & Auto-hide"), keywords: "bar style default pills auto hide hover reveal super delay vertical" },
        { page: "Bar", icon: "toast", title: Translation.tr("Utility buttons"), keywords: "screenshot snip record color picker keyboard mic dark mode power profile ocr qr scanner" },
        { page: "Bar", icon: "toast", title: Translation.tr("Pills & Dynamic Island"), keywords: "pills capsules dynamic island dot separator layout customize" },
        { page: "Bar", icon: "workspaces", title: Translation.tr("Workspaces"), keywords: "workspace numbers app icons monochrome" },
        { page: "Bar", icon: "cloud", title: Translation.tr("Weather"), keywords: "weather location celsius fahrenheit forecast" },
        // Widgets
        { page: "Widgets", icon: "widgets", title: Translation.tr("Desktop widgets"), keywords: "clock digital cookie system monitor media player weather visualizer" },
        { page: "Widgets", icon: "schedule", title: Translation.tr("Clock widget font"), keywords: "clock font family style" },
        // Interface
        { page: "Interface", icon: "bottom_app_bar", title: Translation.tr("Mouse cursor style"), keywords: "cursor mouse theme import custom" },
        { page: "Interface", icon: "bottom_app_bar", title: Translation.tr("App icon style"), keywords: "icons theme pack import custom" },
        { page: "Interface", icon: "font_download", title: Translation.tr("Fonts"), keywords: "font main numbers title monospace nerd reading expressive" },
        { page: "Interface", icon: "dock_to_bottom", title: Translation.tr("Dock"), keywords: "dock pin height hover reveal" },
        { page: "Interface", icon: "left_panel_open", title: Translation.tr("Left & Right sidebars"), keywords: "sidebar intelligence notes translate corner open brightness volume" },
        { page: "Interface", icon: "overview_key", title: Translation.tr("Overview"), keywords: "overview rows columns scale center icons" },
        { page: "Interface", icon: "voting_chip", title: Translation.tr("On-screen display (OSD)"), keywords: "osd timeout volume brightness" },
        // Usage
        { page: "Usage", icon: "bar_chart", title: Translation.tr("App usage & Screen time"), keywords: "usage tracker screen time history retention excluded apps" },
        // Services
        { page: "Services", icon: "settings", title: Translation.tr("Services"), keywords: "ai music updates networking search prefix" },
        // Advanced
        { page: "Advanced", icon: "construction", title: Translation.tr("Google Sync"), keywords: "google calendar tasks sync credentials oauth interval" },
        { page: "Advanced", icon: "construction", title: Translation.tr("Advanced options"), keywords: "advanced config hacks" },
        // About
        { page: "About", icon: "info", title: Translation.tr("Config Export & Import"), keywords: "export import backup json share config" },
        { page: "About", icon: "info", title: Translation.tr("Dotfiles & Updates"), keywords: "update backtrack github issues version" }
    ]

    readonly property var filteredSearchResults: {
        const q = root.searchQuery.trim().toLowerCase();
        if (q.length === 0) return [];
        const terms = q.split(/\s+/).filter(Boolean);
        return root.searchIndex.filter(item => {
            if (item.page === "Usage" && !root.usageEnabled) return false;
            const hay = `${item.page} ${item.title} ${item.keywords}`.toLowerCase();
            return terms.every(t => hay.includes(t));
        });
    }

    onPagesChanged: {
        let matched = false;
        if (pageLoader && pageLoader.item) {
            const currentSrc = pageLoader.source ? pageLoader.source.toString() : "";
            for (let i = 0; i < pages.length; i++) {
                if (currentSrc.endsWith(pages[i].component)) {
                    root.currentPage = i;
                    matched = true;
                    break;
                }
            }
        }
        if (!matched) {
            if (root.currentPage >= pages.length) {
                root.currentPage = Math.max(0, pages.length - 1);
            } else if (pageLoader && pageLoader.item) {
                switchAnim.complete();
                switchAnim.start();
            }
        }
    }

    function navigateToPage(pageName) {
        if (!pageName) return;
        let idx = -1;
        let num = parseInt(pageName);
        if (!isNaN(num) && num >= 0 && num < root.pages.length) {
            idx = num;
        } else {
            for (let i = 0; i < root.pages.length; i++) {
                if (root.pages[i].name.toLowerCase() === pageName.toLowerCase() ||
                    root.pages[i].component.toLowerCase().includes(pageName.toLowerCase())) {
                    idx = i;
                    break;
                }
            }
        }
        if (idx >= 0) {
            root.currentPage = idx;
        }
        root.show();
        root.raise();
        root.requestActivate();
        Quickshell.execDetached(["bash", "-c", "printf 'hl.dispatch(hl.dsp.focus{ window = \\\"class:org.quickshell\\\" })\\n' | hyprctl repl 2>/dev/null || hyprctl dispatch focuswindow class:org.quickshell 2>/dev/null"]);
    }

    IpcHandler {
        target: "settings"

        function openPage(pageName: string): void {
            root.navigateToPage(pageName);
        }

        function scrollTo(y: string): void {
            if (pageLoader && pageLoader.item) {
                pageLoader.item.contentY = parseFloat(y);
            }
        }
    }

    visible: true
    onClosing: Qt.quit()
    title: "logical-impulse Settings"

    Component.onCompleted: {
        MaterialThemeLoader.reapplyTheme()
        Config.readWriteDelay = 0 // Settings app always only sets one var at a time so delay isn't needed
        const envPage = Quickshell.env("QS_SETTINGS_PAGE")
        if (envPage && envPage.length > 0) {
            root.navigateToPage(envPage);
        }
    }

    minimumWidth: 750
    minimumHeight: 500
    width: 1100
    height: 750
    color: Appearance.m3colors.m3background

    ColumnLayout {
        anchors {
            fill: parent
            margins: contentPadding
        }

        Keys.onPressed: (event) => {
            if (event.modifiers === Qt.ControlModifier) {
                if (event.key === Qt.Key_F) {
                    root.openSearchPopup();
                    event.accepted = true;
                }
                else if (event.key === Qt.Key_PageDown) {
                    root.currentPage = Math.min(root.currentPage + 1, root.pages.length - 1)
                    event.accepted = true;
                } 
                else if (event.key === Qt.Key_PageUp) {
                    root.currentPage = Math.max(root.currentPage - 1, 0)
                    event.accepted = true;
                }
                else if (event.key === Qt.Key_Tab) {
                    root.currentPage = (root.currentPage + 1) % root.pages.length;
                    event.accepted = true;
                }
                else if (event.key === Qt.Key_Backtab) {
                    root.currentPage = (root.currentPage - 1 + root.pages.length) % root.pages.length;
                    event.accepted = true;
                }
            }
        }

        Item { // Titlebar
            visible: Config.options?.windows.showTitlebar
            Layout.fillWidth: true
            Layout.fillHeight: false
            implicitHeight: Math.max(titleText.implicitHeight, windowControlsRow.implicitHeight)
            StyledText {
                id: titleText
                anchors {
                    left: Config.options.windows.centerTitle ? undefined : parent.left
                    horizontalCenter: Config.options.windows.centerTitle ? parent.horizontalCenter : undefined
                    verticalCenter: parent.verticalCenter
                    leftMargin: 12
                }
                color: Appearance.colors.colOnLayer0
                text: Translation.tr("Settings")
                font {
                    family: Appearance.font.family.title
                    pixelSize: Appearance.font.pixelSize.title
                    variableAxes: Appearance.font.variableAxes.title
                }
            }
            RowLayout { // Window controls row
                id: windowControlsRow
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                RippleButton {
                    buttonRadius: Appearance.rounding.full
                    implicitWidth: 35
                    implicitHeight: 35
                    onClicked: root.close()
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        text: "close"
                        iconSize: 20
                    }
                }
            }
        }

        RowLayout { // Window content with navigation rail and content pane
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: contentPadding
            Item {
                id: navRailWrapper
                Layout.fillHeight: true
                Layout.margins: 5
                implicitWidth: navRail.expanded ? 150 : fab.baseSize
                Behavior on implicitWidth {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
                NavigationRail { // Window content with navigation rail and content pane
                    id: navRail
                    anchors {
                        left: parent.left
                        top: parent.top
                        bottom: parent.bottom
                    }
                    spacing: 10
                    expanded: root.width > 900
                    
                    NavigationRailExpandButton {
                        focus: root.visible
                    }

                    FloatingActionButton {
                        id: fab
                        iconText: "search"
                        buttonText: Translation.tr("Search")
                        expanded: navRail.expanded
                        Layout.preferredWidth: navRail.expanded ? 140 : fab.baseSize
                        downAction: () => {
                            root.openSearchPopup();
                        }

                        StyledToolTip {
                            text: Translation.tr("Search settings (Ctrl+F)")
                        }
                    }

                    NavigationRailTabArray {
                        currentIndex: root.currentPage
                        expanded: navRail.expanded
                        Repeater {
                            model: root.pages
                            NavigationRailButton {
                                required property var index
                                required property var modelData
                                toggled: root.currentPage === index
                                onPressed: root.currentPage = index;
                                expanded: navRail.expanded
                                buttonIcon: modelData.icon
                                buttonIconRotation: modelData.iconRotation || 0
                                buttonText: modelData.name
                                showToggledHighlight: false
                            }
                        }
                    }

                    Item {
                        Layout.fillHeight: true
                    }
                }
            }
            Rectangle { // Content container
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: Appearance.m3colors.m3surfaceContainerLow
                radius: Appearance.rounding.windowRounding - root.contentPadding
                clip: true

                Loader {
                    id: pageLoader
                    anchors.fill: parent
                    opacity: 1.0

                    active: Config.ready
                    Component.onCompleted: {
                        source = root.pages[root.currentPage].component
                    }

                    Connections {
                        target: root
                        function onCurrentPageChanged() {
                            if (pageLoader.source && pageLoader.source.toString().endsWith(root.pages[root.currentPage].component)) {
                                return;
                            }
                            switchAnim.complete();
                            switchAnim.start();
                        }
                    }

                    SequentialAnimation {
                        id: switchAnim

                        NumberAnimation {
                            target: pageLoader
                            properties: "opacity"
                            from: 1
                            to: 0
                            duration: 100
                            easing.type: Appearance.animation.elementMoveExit.type
                            easing.bezierCurve: Appearance.animationCurves.emphasizedFirstHalf
                        }
                        ParallelAnimation {
                            PropertyAction {
                                target: pageLoader
                                property: "source"
                                value: root.pages[root.currentPage].component
                            }
                            PropertyAction {
                                target: pageLoader
                                property: "anchors.topMargin"
                                value: 20
                            }
                        }
                        ParallelAnimation {
                            NumberAnimation {
                                target: pageLoader
                                properties: "opacity"
                                from: 0
                                to: 1
                                duration: 200
                                easing.type: Appearance.animation.elementMoveEnter.type
                                easing.bezierCurve: Appearance.animationCurves.emphasizedLastHalf
                            }
                            NumberAnimation {
                                target: pageLoader
                                properties: "anchors.topMargin"
                                to: 0
                                duration: 200
                                easing.type: Appearance.animation.elementMoveEnter.type
                                easing.bezierCurve: Appearance.animationCurves.emphasizedLastHalf
                            }
                        }
                    }
                }
            }
        }
    }

    // Centered modal Settings Search popup
    Item {
        id: searchPopupOverlay
        anchors.fill: parent
        visible: root.searchPopupOpen
        z: 100

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.45)

            MouseArea {
                anchors.fill: parent
                onClicked: root.closeSearchPopup()
            }
        }

        Rectangle {
            id: searchPopupCard
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(48, parent.height * 0.14)
            width: Math.min(540, parent.width - 48)
            height: Math.min(460, popupCol.implicitHeight + 24)
            radius: Appearance.rounding.large
            color: Appearance.m3colors.m3surfaceContainerHigh
            border.width: 1
            border.color: Appearance.colors.colOutlineVariant
            clip: true

            MouseArea {
                anchors.fill: parent
                // Consume clicks inside the card so backdrop doesn't close it
            }

            ColumnLayout {
                id: popupCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // Search input row
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 42
                    radius: Appearance.rounding.full
                    color: Appearance.m3colors.m3surfaceContainerHighest
                    border.width: 1
                    border.color: Appearance.colors.colPrimary

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 8
                        spacing: 8

                        MaterialSymbol {
                            text: "search"
                            iconSize: 20
                            color: Appearance.colors.colPrimary
                        }

                        TextInput {
                            id: settingsSearchInput
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            verticalAlignment: TextInput.AlignVCenter
                            color: Appearance.colors.colOnLayer1
                            selectionColor: Appearance.colors.colPrimaryContainer
                            selectedTextColor: Appearance.colors.colOnPrimaryContainer
                            font.family: Appearance.font.family.main
                            font.pixelSize: Appearance.font.pixelSize.normal
                            clip: true
                            text: root.searchQuery
                            onTextChanged: root.searchQuery = text

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: settingsSearchInput.text.length === 0
                                text: Translation.tr("Search settings...")
                                color: Appearance.colors.colSubtext
                                font.pixelSize: Appearance.font.pixelSize.normal
                            }

                            Keys.onEscapePressed: root.closeSearchPopup()
                            Keys.onReturnPressed: {
                                if (root.filteredSearchResults.length > 0) {
                                    const first = root.filteredSearchResults[0];
                                    root.closeSearchPopup();
                                    root.navigateToPage(first.page);
                                }
                            }
                        }

                        RippleButton {
                            implicitWidth: 28
                            implicitHeight: 28
                            buttonRadius: Appearance.rounding.full
                            colBackground: "transparent"
                            colBackgroundHover: Appearance.colors.colLayer2Hover
                            onClicked: {
                                if (root.searchQuery.length > 0) {
                                    root.searchQuery = "";
                                    settingsSearchInput.text = "";
                                    settingsSearchInput.forceActiveFocus();
                                } else {
                                    root.closeSearchPopup();
                                }
                            }
                            contentItem: MaterialSymbol {
                                anchors.centerIn: parent
                                text: "close"
                                iconSize: 16
                                color: Appearance.colors.colSubtext
                            }
                        }
                    }
                }

                // Results list
                ListView {
                    id: searchResultsList
                    Layout.fillWidth: true
                    Layout.preferredHeight: {
                        const list = root.searchQuery.trim().length > 0
                            ? root.filteredSearchResults
                            : root.searchIndex.filter(i => i.page !== "Usage" || root.usageEnabled);
                        return Math.min(340, Math.max(88, list.length * 56));
                    }
                    spacing: 6
                    clip: true
                    model: root.searchQuery.trim().length > 0
                        ? root.filteredSearchResults
                        : root.searchIndex.filter(i => i.page !== "Usage" || root.usageEnabled)

                    delegate: RippleButton {
                        required property var modelData
                        width: searchResultsList.width
                        implicitHeight: 50
                        buttonRadius: Appearance.rounding.small
                        colBackground: Appearance.colors.colLayer1
                        colBackgroundHover: Appearance.colors.colLayer2Hover
                        onClicked: {
                            root.closeSearchPopup();
                            root.navigateToPage(modelData.page);
                        }
                        contentItem: RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            MaterialSymbol {
                                text: modelData.icon
                                iconSize: 18
                                color: Appearance.colors.colPrimary
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 1

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.title
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnLayer1
                                }
                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.page
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colSubtext
                                }
                            }

                            MaterialSymbol {
                                text: "arrow_forward"
                                iconSize: 16
                                color: Appearance.colors.colSubtext
                            }
                        }
                    }

                    StyledText {
                        anchors.centerIn: parent
                        visible: root.searchQuery.trim().length > 0 && root.filteredSearchResults.length === 0
                        text: Translation.tr("No matching settings found")
                        color: Appearance.colors.colSubtext
                        font.pixelSize: Appearance.font.pixelSize.small
                    }
                }
            }
        }
    }
}
