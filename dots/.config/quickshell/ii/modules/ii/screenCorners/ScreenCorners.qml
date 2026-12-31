import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.bar
import qs.services
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: screenCorners
    readonly property Toplevel activeWindow: ToplevelManager.activeToplevel
    property var actionForCorner: ({
        [RoundCorner.CornerEnum.TopLeft]: () => GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen,
        [RoundCorner.CornerEnum.BottomLeft]: () => GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen,
        [RoundCorner.CornerEnum.TopRight]: () => GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen,
        [RoundCorner.CornerEnum.BottomRight]: () => GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
    })

    component CornerPanelWindow: PanelWindow {
        id: cornerPanelWindow
        property var brightnessMonitor: Brightness.getMonitorForScreen(screen)
        property bool fullscreen
        readonly property bool isTopCorner: cornerPanelWindow.corner === RoundCorner.CornerEnum.TopLeft || cornerPanelWindow.corner === RoundCorner.CornerEnum.TopRight
        readonly property bool fakeRoundingVisible: (Config.options.appearance.fakeScreenRounding === 1 || (Config.options.appearance.fakeScreenRounding === 2 && !fullscreen))
        visible: isTopCorner || fakeRoundingVisible
        property var corner

        exclusionMode: ExclusionMode.Ignore
        mask: Region {
            item: sidebarCornerOpenInteractionLoader.active ? sidebarCornerOpenInteractionLoader : null
        }
        WlrLayershell.namespace: "quickshell:screenCorners"
        WlrLayershell.layer: WlrLayer.Overlay
        color: "transparent"

        anchors {
            top: cornerWidget.isTopLeft || cornerWidget.isTopRight
            left: cornerWidget.isBottomLeft || cornerWidget.isTopLeft
            bottom: cornerWidget.isBottomLeft || cornerWidget.isBottomRight
            right: cornerWidget.isTopRight || cornerWidget.isBottomRight
        }
        margins {
            right: (Config.options.interactions.deadPixelWorkaround.enable && cornerPanelWindow.anchors.right) * -1
            bottom: (Config.options.interactions.deadPixelWorkaround.enable && cornerPanelWindow.anchors.bottom) * -1
        }

        implicitWidth: Math.max(cornerWidget.implicitWidth, isTopCorner ? 64 : 0)
        implicitHeight: Math.max(cornerWidget.implicitHeight, isTopCorner ? 56 : 0)

        RoundCorner {
            id: cornerWidget
            anchors.fill: parent
            corner: cornerPanelWindow.corner
            color: cornerPanelWindow.fakeRoundingVisible ? "black" : "transparent"
            rightVisualMargin: (Config.options.interactions.deadPixelWorkaround.enable && cornerPanelWindow.anchors.right) * 1
            bottomVisualMargin: (Config.options.interactions.deadPixelWorkaround.enable && cornerPanelWindow.anchors.bottom) * 1

            implicitSize: cornerPanelWindow.fakeRoundingVisible ? Appearance.rounding.screenRounding : 0
            implicitHeight: Math.max(implicitSize, sidebarCornerOpenInteractionLoader.implicitHeight)
            implicitWidth: Math.max(implicitSize, sidebarCornerOpenInteractionLoader.implicitWidth)

            Loader {
                id: sidebarCornerOpenInteractionLoader
                active: {
                    if (cornerPanelWindow.isTopCorner) {
                        // Only take over top corners when the bar is hidden so we never overlap pill/bar icons
                        return !GlobalStates.barShowing;
                    }
                    if (!Config.options.sidebar.cornerOpen.enable) return false;
                    if (cornerPanelWindow.fullscreen) return false;
                    return (Config.options.sidebar.cornerOpen.bottom == cornerWidget.isBottom);
                }
                anchors {
                    top: (cornerWidget.isTopLeft || cornerWidget.isTopRight) ? parent.top : undefined
                    bottom: (cornerWidget.isBottomLeft || cornerWidget.isBottomRight) ? parent.bottom : undefined
                    left: (cornerWidget.isLeft) ? parent.left : undefined
                    right: (cornerWidget.isTopRight || cornerWidget.isBottomRight) ? parent.right : undefined
                }

                sourceComponent: FocusedScrollMouseArea {
                    id: mouseArea
                    implicitWidth: cornerPanelWindow.isTopCorner
                        ? Math.max(28, Config.options.sidebar.cornerOpen.cornerRegionWidth)
                        : Config.options.sidebar.cornerOpen.cornerRegionWidth
                    implicitHeight: cornerPanelWindow.isTopCorner
                        ? Math.max(28, Config.options.sidebar.cornerOpen.cornerRegionHeight)
                        : Config.options.sidebar.cornerOpen.cornerRegionHeight
                    readonly property bool atExtremeCorner: {
                        if (!mouseArea.hovered) return false;
                        const tol = 4;
                        const xOk = cornerWidget.isLeft
                            ? (mouseArea.mouseX <= tol)
                            : (mouseArea.mouseX >= mouseArea.width - tol);
                        const yOk = cornerWidget.isTop
                            ? (mouseArea.mouseY >= 0 && mouseArea.mouseY <= 20)
                            : (mouseArea.mouseY >= mouseArea.height - tol);
                        return xOk && yOk;
                    }
                    hoverEnabled: true
                    onPositionChanged: {
                        if (!Config.options.sidebar.cornerOpen.enable || !Config.options.sidebar.cornerOpen.clicklessCornerEnd) return;
                        if (cornerPanelWindow.isTopCorner && (Config.options.bar.autoHide.enable || GameMode.active)) return;
                        const verticalOffset = Config.options.sidebar.cornerOpen.clicklessCornerVerticalOffset;
                        const correctX = (cornerWidget.isRight && mouseArea.mouseX >= mouseArea.width - 2) || (cornerWidget.isLeft && mouseArea.mouseX <= 2);
                        const correctY = (cornerWidget.isTop && mouseArea.mouseY > verticalOffset || cornerWidget.isBottom && mouseArea.mouseY < mouseArea.height - verticalOffset);
                        if (correctX && correctY)
                            screenCorners.actionForCorner[cornerPanelWindow.corner]();
                    }
                    onEntered: {
                        if (!Config.options.sidebar.cornerOpen.enable || !Config.options.sidebar.cornerOpen.clickless) return;
                        if (cornerPanelWindow.isTopCorner && (Config.options.bar.autoHide.enable || GameMode.active)) return;
                        screenCorners.actionForCorner[cornerPanelWindow.corner]();
                    }
                    onPressed: {
                        if (cornerPanelWindow.isTopCorner && (!Config.options.sidebar.cornerOpen.enable || Config.options.bar.autoHide.enable || GameMode.active)) return;
                        screenCorners.actionForCorner[cornerPanelWindow.corner]();
                    }
                    onScrollDown: {
                        if (!cornerPanelWindow.isTopCorner && !Config.options.sidebar.cornerOpen.valueScroll)
                            return;
                        if (cornerWidget.isLeft)
                            Brightness.decreaseBrightness()
                        else {
                            const currentVolume = Audio.value;
                            const step = currentVolume < 0.1 ? 0.01 : 0.02 || 0.2;
                            Audio.sink.audio.volume -= step;
                        }
                    }
                    onScrollUp: {
                        if (!cornerPanelWindow.isTopCorner && !Config.options.sidebar.cornerOpen.valueScroll)
                            return;
                        if (cornerWidget.isLeft)
                            Brightness.increaseBrightness()
                        else {
                            const currentVolume = Audio.value;
                            const step = currentVolume < 0.1 ? 0.01 : 0.02 || 0.2;
                            Audio.sink.audio.volume = Math.min(1, Audio.sink.audio.volume + step);
                        }
                    }
                    onMovedAway: {
                        if (!cornerPanelWindow.isTopCorner && !Config.options.sidebar.cornerOpen.valueScroll)
                            return;
                        if (cornerWidget.isLeft)
                            GlobalStates.osdBrightnessOpen = false;
                        else
                            GlobalStates.osdVolumeOpen = false;
                    }

                    Loader {
                        active: Config.options.sidebar.cornerOpen.visualize
                        anchors.fill: parent
                        sourceComponent: Rectangle {
                            color: Appearance.colors.colPrimary
                        }
                    }
                }
            }

            // Render ScrollHint as a sibling outside mouseArea so revealing it never alters hit-area or flickers
            ScrollHint {
                visible: cornerPanelWindow.isTopCorner
                reveal: cornerPanelWindow.isTopCorner && (sidebarCornerOpenInteractionLoader.item?.atExtremeCorner ?? false)
                icon: cornerWidget.isLeft ? (Hyprsunset.gamma === 100 ? "light_mode" : "wb_twilight") : "volume_up"
                tooltipText: cornerWidget.isLeft ? Translation.tr("Scroll to change brightness") : Translation.tr("Scroll to change volume")
                side: cornerWidget.isLeft ? "left" : "right"
                anchors.left: cornerWidget.isLeft ? parent.left : undefined
                anchors.right: cornerWidget.isRight ? parent.right : undefined
                anchors.leftMargin: cornerWidget.isLeft ? 2 : 0
                anchors.rightMargin: cornerWidget.isRight ? 2 : 0
                anchors.top: parent.top
                anchors.topMargin: 6
            }
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: monitorScope
            required property var modelData
            property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)

            // Hide when fullscreen
            property list<HyprlandWorkspace> workspacesForMonitor: Hyprland.workspaces.values.filter(workspace => workspace.monitor && workspace.monitor.name == monitor.name)
            property var activeWorkspaceWithFullscreen: workspacesForMonitor.filter(workspace => ((workspace.toplevels.values.filter(window => window.wayland?.fullscreen)[0] != undefined) && workspace.active))[0]
            property bool fullscreen: activeWorkspaceWithFullscreen != undefined

            CornerPanelWindow {
                screen: modelData
                corner: RoundCorner.CornerEnum.TopLeft
                fullscreen: monitorScope.fullscreen
            }
            CornerPanelWindow {
                screen: modelData
                corner: RoundCorner.CornerEnum.TopRight
                fullscreen: monitorScope.fullscreen
            }
            CornerPanelWindow {
                screen: modelData
                corner: RoundCorner.CornerEnum.BottomLeft
                fullscreen: monitorScope.fullscreen
            }
            CornerPanelWindow {
                screen: modelData
                corner: RoundCorner.CornerEnum.BottomRight
                fullscreen: monitorScope.fullscreen
            }
        }
    }
}
