import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Scope {
    id: bar
    property bool showBarBackground: Config.options.bar.showBackground

    Variants {
        // For each monitor
        model: {
            const screens = Quickshell.screens;
            const list = Config.options.bar.screenList;
            if (!list || list.length === 0)
                return screens;
            return screens.filter(screen => list.includes(screen.name));
        }
        LazyLoader {
            id: barLoader
            active: GlobalStates.barOpen && !GlobalStates.screenLocked
            required property ShellScreen modelData
            component: PanelWindow { // Bar window
                id: barRoot
                screen: barLoader.modelData

                property var brightnessMonitor: Brightness.getMonitorForScreen(barLoader.modelData)
                property var workspacesForMonitor: Hyprland.workspaces.values.filter(workspace => workspace.monitor?.name === barRoot.screen?.name)
                property var activeWorkspaceWithFullscreen: workspacesForMonitor.filter(workspace => ((workspace.toplevels.values.filter(window => window.wayland?.fullscreen)[0] != undefined) && workspace.active))[0]
                property bool isFullscreen: (activeWorkspaceWithFullscreen != undefined) || (Boolean(Hyprland.activeWindow?.fullscreen) && (Hyprland.activeWindow?.monitor?.name === barRoot.screen?.name || !Hyprland.activeWindow?.monitor))
                property bool hasOpenPanels: GlobalStates.islandOpen || GlobalStates.sidebarLeftOpen || GlobalStates.sidebarRightOpen || (TrayService.openMenuCount > 0)
                visible: !isFullscreen || barRoot.superShow || hasOpenPanels
                
                readonly property bool gameModeAutoHide: GameMode.active && (Config.options?.gameMode?.autoHideBar ?? true)
                readonly property bool effectiveAutoHide: barRoot.gameModeAutoHide || (Config?.options.bar.autoHide.enable ?? false)
                readonly property bool effectivePushWindows: barRoot.gameModeAutoHide ? false : (Config?.options.bar.autoHide.pushWindows ?? false)
                readonly property bool effectiveHoverReveal: barRoot.gameModeAutoHide ? (Config.options?.gameMode?.barHoverReveal ?? false) : true
                readonly property int effectiveHoverRegionWidth: barRoot.effectiveHoverReveal ? (Config.options.bar.autoHide.hoverRegionWidth ?? 2) : 0

                Timer {
                    id: showBarTimer
                    interval: (Config?.options.bar.autoHide.showWhenPressingSuper.delay ?? 100)
                    repeat: false
                    onTriggered: {
                        barRoot.superShow = true
                        if (barRoot.effectiveAutoHide) {
                            GlobalStates.superReleaseMightTrigger = false
                        }
                    }
                }
                Connections {
                    target: GlobalStates
                    function onSuperDownChanged() {
                        if (!(barRoot.gameModeAutoHide || Config?.options.bar.autoHide.showWhenPressingSuper.enable)) return;
                        if (GlobalStates.superDown) showBarTimer.restart();
                        else {
                            showBarTimer.stop();
                            barRoot.superShow = false;
                        }
                    }
                }
                property bool superShow: false
                property bool mustShow: (barRoot.effectiveHoverReveal && hoverRegion.containsMouse) || superShow || (TrayService.openMenuCount > 0)
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: (barRoot.effectiveAutoHide && (!mustShow || !barRoot.effectivePushWindows)) ? 0 :
                    (Config.options.bar.style === "pills" ?
                        ((Config.options?.bar?.pills?.height ?? Appearance.sizes.baseVerticalBarWidth) + (Config.options?.bar?.pills?.edgeMargin ?? 5)) :
                        (Appearance.sizes.baseVerticalBarWidth + (Config.options.bar.cornerStyle === 1 ? Appearance.sizes.hyprlandGapsOut : 0)))
                WlrLayershell.namespace: "quickshell:verticalBar"
                // WlrLayershell.layer: WlrLayer.Overlay // TODO enable this when bar can hide when fullscreen
                implicitWidth: (Config.options.bar.style === "pills") ?
                    ((Config.options?.bar?.pills?.height ?? Appearance.sizes.baseVerticalBarWidth) + (Config.options?.bar?.pills?.edgeMargin ?? 5) * 2) :
                    (Appearance.sizes.verticalBarWidth + Appearance.rounding.screenRounding)
                mask: Region {
                    item: hoverMaskRegion
                }
                color: "transparent"

                // Positioning
                anchors {
                    left: !Config.options.bar.bottom
                    right: Config.options.bar.bottom
                    top: true
                    bottom: true
                }

                // Include in focus grab
                Component.onCompleted: {
                    GlobalFocusGrab.addPersistent(barRoot);
                }
                Component.onDestruction: {
                    GlobalFocusGrab.removePersistent(barRoot);
                }

                MouseArea  {
                    id: hoverRegion
                    hoverEnabled: barRoot.effectiveHoverReveal
                    anchors.fill: parent

                    onPressed: mouse => {
                        const hasOpenPanels = GlobalStates.sidebarLeftOpen || GlobalStates.sidebarRightOpen || GlobalStates.islandOpen || (GlobalFocusGrab.dismissable.length > 0);
                        if (Config.options.bar.style === "pills" && hasOpenPanels) {
                            GlobalStates.sidebarLeftOpen = false;
                            GlobalStates.sidebarRightOpen = false;
                            GlobalStates.islandOpen = false;
                            GlobalFocusGrab.dismiss();
                            mouse.accepted = true;
                        } else {
                            mouse.accepted = false;
                        }
                    }
                    onClicked: mouse => {
                        const hasOpenPanels = GlobalStates.sidebarLeftOpen || GlobalStates.sidebarRightOpen || GlobalStates.islandOpen || (GlobalFocusGrab.dismissable.length > 0);
                        if (Config.options.bar.style === "pills" && hasOpenPanels) {
                            GlobalStates.sidebarLeftOpen = false;
                            GlobalStates.sidebarRightOpen = false;
                            GlobalStates.islandOpen = false;
                            GlobalFocusGrab.dismiss();
                            mouse.accepted = true;
                        }
                    }

                    Item {
                        id: hoverMaskRegion
                        anchors {
                            fill: barContent
                            leftMargin: -barRoot.effectiveHoverRegionWidth
                            rightMargin: -barRoot.effectiveHoverRegionWidth
                        }
                    }

                    Loader {
                        id: barContent
                        active: !barRoot.gameModeAutoHide || barRoot.mustShow
                        visible: active

                        width: (Config.options.bar.style === "pills") ?
                            ((Config.options?.bar?.pills?.height ?? Appearance.sizes.baseVerticalBarWidth) + (Config.options?.bar?.pills?.edgeMargin ?? 5) * 2) :
                            Appearance.sizes.verticalBarWidth
                        anchors {
                            top: parent.top
                            bottom: parent.bottom
                            left: parent.left
                            right: undefined
                            leftMargin: (barRoot.effectiveAutoHide && !barRoot.mustShow) ? -barContent.width : 0
                            rightMargin: 0
                        }
                        Behavior on anchors.leftMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        Behavior on anchors.rightMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }

                        states: State {
                            name: "right"
                            when: Config.options.bar.bottom
                            AnchorChanges {
                                target: barContent
                                anchors {
                                    top: parent.top
                                    bottom: parent.bottom
                                    left: undefined
                                    right: parent.right
                                }
                            }
                            PropertyChanges {
                                target: barContent
                                anchors.leftMargin: 0
                                anchors.topMargin: 0
                                anchors.rightMargin: (barRoot.effectiveAutoHide && !barRoot.mustShow) ? -barContent.width : 0
                            }
                        }

                        sourceComponent: VerticalBarContent {
                            anchors.fill: parent
                        }
                    }

                    // Round decorators
                    Loader {
                        id: roundDecorators
                        anchors {
                            top: parent.top
                            bottom: parent.bottom
                            left: barContent.right
                            right: undefined
                        }
                        width: Appearance.rounding.screenRounding
                        active: (!barRoot.gameModeAutoHide || barRoot.mustShow) && (Config.options.bar.style !== "pills") && showBarBackground && Config.options.bar.cornerStyle === 0 // Hug

                        states: State {
                            name: "right"
                            when: Config.options.bar.bottom
                            AnchorChanges {
                                target: roundDecorators
                                anchors {
                                    top: parent.top
                                    bottom: parent.bottom
                                    left: undefined
                                    right: barContent.left
                                }
                            }
                        }

                        sourceComponent: Item {
                            implicitHeight: Appearance.rounding.screenRounding
                            RoundCorner {
                                id: topCorner
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                }

                                implicitSize: Appearance.rounding.screenRounding
                                color: showBarBackground ? Appearance.colors.colLayer0 : "transparent"

                                corner: RoundCorner.CornerEnum.TopLeft
                                states: State {
                                    name: "bottom"
                                    when: Config.options.bar.bottom
                                    PropertyChanges {
                                        topCorner.corner: RoundCorner.CornerEnum.TopRight
                                    }
                                }
                            }
                            RoundCorner {
                                id: bottomCorner
                                anchors {
                                    bottom: parent.bottom
                                    left: !Config.options.bar.bottom ? parent.left : undefined
                                    right: Config.options.bar.bottom ? parent.right : undefined
                                }
                                implicitSize: Appearance.rounding.screenRounding
                                color: showBarBackground ? Appearance.colors.colLayer0 : "transparent"

                                corner: RoundCorner.CornerEnum.BottomLeft
                                states: State {
                                    name: "bottom"
                                    when: Config.options.bar.bottom
                                    PropertyChanges {
                                        bottomCorner.corner: RoundCorner.CornerEnum.BottomRight
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "bar"

        function toggle(): void {
            GlobalStates.barOpen = !GlobalStates.barOpen
        }

        function close(): void {
            GlobalStates.barOpen = false
        }

        function open(): void {
            GlobalStates.barOpen = true
        }
    }

    GlobalShortcut {
        name: "barToggle"
        description: "Toggles bar on press"

        onPressed: {
            GlobalStates.barOpen = !GlobalStates.barOpen;
        }
    }

    GlobalShortcut {
        name: "barOpen"
        description: "Opens bar on press"

        onPressed: {
            GlobalStates.barOpen = true;
        }
    }

    GlobalShortcut {
        name: "barClose"
        description: "Closes bar on press"

        onPressed: {
            GlobalStates.barOpen = false;
        }
    }
}
