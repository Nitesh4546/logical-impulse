pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Scope {
    id: root

    readonly property var islandConfig: Config.options?.bar?.island ?? ({})
    readonly property bool isEnabled: islandConfig?.enable ?? false

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: windowRoot
            required property ShellScreen modelData
            screen: modelData
            visible: root.isEnabled && (GlobalStates.islandOpen || panelCard.isAnimating)

            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            color: "transparent"
            WlrLayershell.namespace: "quickshell:islandPopup"
            WlrLayershell.layer: GlobalStates.filePickerOpen ? WlrLayer.Bottom : WlrLayer.Overlay
            WlrLayershell.keyboardFocus: GlobalStates.filePickerOpen ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand

            anchors {
                top: !Config.options.bar.bottom
                bottom: Config.options.bar.bottom
                left: true
                right: true
            }

            // Window height covers the full screen to catch outside clicks and provide keyboard focus
            implicitHeight: windowRoot.screen.height
            implicitWidth: windowRoot.screen.width

            mask: Region {
                item: GlobalStates.filePickerOpen ? null : (GlobalStates.islandOpen ? dismissArea : (panelCard.isAnimating ? panelCard : null))
            }

            // Click outside to dismiss
            MouseArea {
                id: dismissArea
                anchors.fill: parent
                enabled: !GlobalStates.filePickerOpen
                z: 0
                onPressed: mouse => {
                    const pt = mapToItem(panelCard, mouse.x, mouse.y);
                    if (pt.x < 0 || pt.x > panelCard.width || pt.y < 0 || pt.y > panelCard.height) {
                        GlobalStates.islandOpen = false;
                        if (GlobalStates.sidebarLeftOpen && !GlobalStates.sidebarLeftPinned) GlobalStates.sidebarLeftOpen = false;
                        if (GlobalStates.sidebarRightOpen) GlobalStates.sidebarRightOpen = false;
                        GlobalFocusGrab.dismiss();
                    }
                }
                onClicked: mouse => {
                    const pt = mapToItem(panelCard, mouse.x, mouse.y);
                    if (pt.x < 0 || pt.x > panelCard.width || pt.y < 0 || pt.y > panelCard.height) {
                        GlobalStates.islandOpen = false;
                        if (GlobalStates.sidebarLeftOpen && !GlobalStates.sidebarLeftPinned) GlobalStates.sidebarLeftOpen = false;
                        if (GlobalStates.sidebarRightOpen) GlobalStates.sidebarRightOpen = false;
                        GlobalFocusGrab.dismiss();
                    }
                }
            }

                onVisibleChanged: {
                    if (visible) {
                        GlobalFocusGrab.addDismissable(windowRoot);
                    } else {
                        GlobalFocusGrab.removeDismissable(windowRoot);
                    }
                }
                Component.onDestruction: {
                    GlobalFocusGrab.removeDismissable(windowRoot);
                }
                Connections {
                    target: GlobalFocusGrab
                    function onDismissed() {
                        GlobalStates.islandOpen = false;
                    }
                }

                // Escape key listener
                Item {
                    id: focusScopeItem
                    focus: true
                    Keys.onEscapePressed: {
                        GlobalStates.islandOpen = false;
                    }
                    Component.onCompleted: focusScopeItem.forceActiveFocus()
                    Connections {
                        target: GlobalStates
                        function onIslandOpenChanged() {
                            if (GlobalStates.islandOpen) {
                                focusScopeItem.forceActiveFocus();
                                const fallbackTab = (Config.options?.bar?.island?.rememberLastTab ?? false)
                                    ? (Persistent.states?.island?.lastTab || Config.options?.bar?.island?.defaultTab || "dashboard")
                                    : (Config.options?.bar?.island?.defaultTab || "dashboard");
                                islandTabs.currentTab = GlobalStates.currentIslandTab || fallbackTab;
                                if (GlobalStates.currentIslandTab) {
                                    Persistent.states.island.lastTab = GlobalStates.currentIslandTab;
                                }
                                GlobalStates.currentIslandTab = "";
                            } else {
                                Persistent.states.island.lastTab = islandTabs.currentTab;
                                if (!(Config.options?.bar?.island?.rememberLastTab ?? false)) {
                                    islandTabs.currentTab = Config.options?.bar?.island?.defaultTab || "dashboard";
                                }
                            }
                        }
                        function onCurrentIslandTabChanged() {
                            if (GlobalStates.currentIslandTab) {
                                islandTabs.currentTab = GlobalStates.currentIslandTab;
                                Persistent.states.island.lastTab = GlobalStates.currentIslandTab;
                            }
                        }
                    }
                }

                // Shadow for the panel card
                StyledRectangularShadow {
                    target: panelCard
                    opacity: panelCard.opacity
                    visible: opacity > 0.01
                }

                // Main Morphing Panel Card
                Rectangle {
                    id: panelCard
                    z: 1

                    readonly property bool disableAnimations: GameMode.active && (Config.options?.gameMode?.disableAnimations ?? true)
                    property bool isAnimating: !disableAnimations && (widthAnim.running || heightAnim.running || opacityAnim.running || radiusAnim.running)
                    readonly property real targetPanelWidth: 880
                    readonly property real targetPanelHeight: 560
                    readonly property real collapsedWidth: 260
                    readonly property real effectivePillHeight: Config.options?.bar?.pills?.height ?? Appearance.sizes.baseBarHeight
                    readonly property real collapsedHeight: effectivePillHeight

                    readonly property real screenW: windowRoot.screen.width
                    readonly property real desiredX: (screenW - width) / 2
                    readonly property real clampedX: Math.max(Appearance.sizes.hyprlandGapsOut, Math.min(screenW - width - Appearance.sizes.hyprlandGapsOut, desiredX))

                    x: clampedX
                    y: !Config.options.bar.bottom ? (Config.options?.bar?.pills?.edgeMargin ?? 6) : (windowRoot.screen.height - height - (Config.options?.bar?.pills?.edgeMargin ?? 6))

                    width: GlobalStates.islandOpen ? targetPanelWidth : collapsedWidth
                    height: GlobalStates.islandOpen ? targetPanelHeight : collapsedHeight
                    opacity: GlobalStates.islandOpen ? 1.0 : 0.0
                    radius: GlobalStates.islandOpen ? Appearance.rounding.windowRounding : (Config.options?.bar?.pills?.radius ?? 20)

                    color: Appearance.colors.colLayer0
                    border.width: 1
                    border.color: Appearance.colors.colLayer0Border
                    clip: true

                    Connections {
                        target: panelCard
                        function onDisableAnimationsChanged() {
                            if (panelCard.disableAnimations) {
                                widthAnim.complete();
                                heightAnim.complete();
                                opacityAnim.complete();
                                radiusAnim.complete();
                            }
                        }
                    }

                    Behavior on width {
                        enabled: !panelCard.disableAnimations
                        NumberAnimation {
                            id: widthAnim
                            duration: 240
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Appearance.animationCurves.emphasizedDecel
                        }
                    }

                    Behavior on height {
                        enabled: !panelCard.disableAnimations
                        NumberAnimation {
                            id: heightAnim
                            duration: 240
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Appearance.animationCurves.emphasizedDecel
                        }
                    }

                    Behavior on opacity {
                        enabled: !panelCard.disableAnimations
                        NumberAnimation {
                            id: opacityAnim
                            duration: 240
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Appearance.animationCurves.emphasizedDecel
                        }
                    }

                    Behavior on radius {
                        enabled: !panelCard.disableAnimations
                        NumberAnimation {
                            id: radiusAnim
                            duration: 240
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Appearance.animationCurves.emphasizedDecel
                        }
                    }

                    // Prevent clicks on the card from propagating to dismissArea
                    MouseArea {
                        anchors.fill: parent
                        onPressed: event => event.accepted = true
                    }

                    ColumnLayout {
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: panelCard.targetPanelWidth
                        height: panelCard.targetPanelHeight
                        spacing: 0
                        opacity: panelCard.opacity

                        // Top Tab Bar
                        IslandTabs {
                            id: islandTabs
                            Layout.fillWidth: true
                            Layout.preferredHeight: 56
                            currentTab: (Config.options?.bar?.island?.rememberLastTab ?? false)
                                ? (Persistent.states?.island?.lastTab || Config.options?.bar?.island?.defaultTab || "dashboard")
                                : (Config.options?.bar?.island?.defaultTab || "dashboard")
                            onTabSelected: tabId => {
                                islandTabs.currentTab = tabId;
                                Persistent.states.island.lastTab = tabId;
                            }
                        }

                        // Content Stack
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            // Tab 1: Dashboard
                            Loader {
                                anchors.fill: parent
                                active: (GlobalStates.islandOpen || panelCard.isAnimating) && islandTabs.currentTab === "dashboard"
                                visible: active
                                source: "DashboardTab.qml"
                            }

                            // Tab 2: Media
                            Loader {
                                anchors.fill: parent
                                active: (GlobalStates.islandOpen || panelCard.isAnimating) && islandTabs.currentTab === "media"
                                visible: active
                                source: "MediaTab.qml"
                            }

                            // Tab 3: Performance
                            Loader {
                                anchors.fill: parent
                                active: (GlobalStates.islandOpen || panelCard.isAnimating) && islandTabs.currentTab === "performance"
                                visible: active
                                source: "PerformanceTab.qml"
                            }

                            // Tab 4: Tasks
                            Loader {
                                anchors.fill: parent
                                active: (GlobalStates.islandOpen || panelCard.isAnimating) && (islandTabs.currentTab === "tasks" || islandTabs.currentTab === "workspaces")
                                visible: active
                                source: "TasksTab.qml"
                            }

                            // Tab 5: AI Usage
                            Loader {
                                anchors.fill: parent
                                active: (GlobalStates.islandOpen || panelCard.isAnimating) && islandTabs.currentTab === "ai"
                                visible: active
                                source: "AiUsageTab.qml"
                            }
                        }
                    }
                }
            }
        }
    }
