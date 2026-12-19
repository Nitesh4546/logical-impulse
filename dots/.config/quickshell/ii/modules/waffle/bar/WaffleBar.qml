import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Scope {
    id: root
    
    LazyLoader {
        id: barLoader
        active: GlobalStates.barOpen
        component: Variants {
            model: Quickshell.screens
            delegate: PanelWindow { // Bar window
                id: barRoot
                required property var modelData
                screen: modelData

                readonly property bool gameModeAutoHide: GameMode.active && (Config.options?.gameMode?.autoHideBar ?? true)
                readonly property bool effectiveAutoHide: barRoot.gameModeAutoHide || (Config?.options.bar.autoHide.enable ?? false)
                readonly property bool effectivePushWindows: barRoot.gameModeAutoHide ? false : (Config?.options.bar.autoHide.pushWindows ?? false)
                readonly property bool effectiveHoverReveal: barRoot.gameModeAutoHide ? (Config.options?.gameMode?.barHoverReveal ?? false) : true
                readonly property int effectiveHoverRegionWidth: barRoot.effectiveHoverReveal ? (Config?.options.bar.autoHide.hoverRegionWidth ?? 2) : 0
                property bool superShow: false
                readonly property bool mustShow: (barRoot.effectiveHoverReveal && hoverRegion.containsMouse) || superShow

                Timer {
                    id: showBarTimer
                    interval: (Config?.options.bar.autoHide.showWhenPressingSuper.delay ?? 100)
                    repeat: false
                    onTriggered: {
                        barRoot.superShow = true;
                        if (barRoot.effectiveAutoHide) {
                            GlobalStates.superReleaseMightTrigger = false;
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

                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: (barRoot.effectiveAutoHide && (!barRoot.mustShow || !barRoot.effectivePushWindows)) ? 0 : implicitHeight
                WlrLayershell.namespace: "quickshell:bar"

                anchors {
                    left: true
                    right: true
                    bottom: Config.options.waffles.bar.bottom
                    top: !Config.options.waffles.bar.bottom
                }

                color: "transparent"
                readonly property real contentHeight: content.item ? content.item.implicitHeight : 48
                implicitHeight: barRoot.contentHeight
                implicitWidth: content.item ? content.item.implicitWidth : barRoot.screen.width
                mask: Region {
                    item: hoverMaskRegion
                }

                MouseArea {
                    id: hoverRegion
                    anchors.fill: parent
                    hoverEnabled: barRoot.effectiveHoverReveal
                    acceptedButtons: Qt.NoButton

                    Item {
                        id: hoverMaskRegion
                        anchors {
                            fill: content
                            topMargin: -barRoot.effectiveHoverRegionWidth
                            bottomMargin: -barRoot.effectiveHoverRegionWidth
                        }
                    }

                    Loader {
                        id: content
                        active: !barRoot.gameModeAutoHide || barRoot.mustShow
                        visible: active
                        height: barRoot.contentHeight
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: Config.options.waffles.bar.bottom ? undefined : parent.top
                            bottom: Config.options.waffles.bar.bottom ? parent.bottom : undefined
                            topMargin: (!Config.options.waffles.bar.bottom && barRoot.effectiveAutoHide && !barRoot.mustShow) ? -barRoot.contentHeight : 0
                            bottomMargin: (Config.options.waffles.bar.bottom && barRoot.effectiveAutoHide && !barRoot.mustShow) ? -barRoot.contentHeight : 0
                        }
                        sourceComponent: WaffleBarContent {}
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
