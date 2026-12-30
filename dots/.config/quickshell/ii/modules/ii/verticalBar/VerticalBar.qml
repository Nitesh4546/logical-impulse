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
                readonly property var activeWorkspaceForMonitor: workspacesForMonitor.filter(workspace => workspace.active)[0] ?? null
                readonly property bool isActiveWorkspaceEmpty: !activeWorkspaceForMonitor || activeWorkspaceForMonitor.toplevels.values.length === 0
                property var activeWorkspaceWithFullscreen: workspacesForMonitor.filter(workspace => ((workspace.toplevels.values.filter(window => window.wayland?.fullscreen)[0] != undefined) && workspace.active))[0]
                property bool isFullscreen: (activeWorkspaceWithFullscreen != undefined) || (Boolean(Hyprland.activeWindow?.fullscreen) && (Hyprland.activeWindow?.monitor?.name === barRoot.screen?.name || !Hyprland.activeWindow?.monitor))
                property bool hasOpenPanels: GlobalStates.islandOpen || GlobalStates.sidebarLeftOpen || GlobalStates.sidebarRightOpen || (TrayService.openMenuCount > 0)
                visible: !isFullscreen || barRoot.superShow || hasOpenPanels
                
                readonly property bool gameModeAutoHide: GameMode.active && (Config.options?.gameMode?.autoHideBar ?? true)
                readonly property bool effectiveAutoHide: barRoot.gameModeAutoHide || (Config?.options.bar.autoHide.enable ?? false)
                readonly property bool effectivePushWindows: barRoot.gameModeAutoHide ? false : (Config?.options.bar.autoHide.pushWindows ?? false)
                readonly property bool effectiveHoverReveal: Config.options?.bar?.autoHide?.hoverReveal ?? true
                readonly property int effectiveHoverRegionWidth: barRoot.effectiveHoverReveal ? (Config.options.bar.autoHide.hoverRegionWidth ?? 2) : 0

                Timer {
                    id: showBarTimer
                    interval: (Config?.options.bar.autoHide.showWhenPressingSuper.delay ?? 100)
                    repeat: false
                    onTriggered: {
                        if (!GlobalStates.superDown || !GlobalStates.superReleaseMightTrigger || GlobalStates.regionSelectorOpen || GlobalStates.screenLocked || GlobalStates.sessionOpen) {
                            return;
                        }
                        barRoot.superShow = true
                        if (barRoot.effectiveAutoHide) {
                            GlobalStates.superReleaseMightTrigger = false
                        }
                    }
                }
                Connections {
                    target: GlobalStates
                    function onSuperReleaseMightTriggerChanged() {
                        if (!GlobalStates.superReleaseMightTrigger) {
                            showBarTimer.stop();
                        }
                    }
                    function onRegionSelectorOpenChanged() {
                        if (GlobalStates.regionSelectorOpen) {
                            showBarTimer.stop();
                            barRoot.superShow = false;
                        }
                    }
                    function onSuperDownChanged() {
                        if (!(barRoot.gameModeAutoHide || Config?.options.bar.autoHide.showWhenPressingSuper.enable)) return;
                        if (GlobalStates.superDown) showBarTimer.restart();
                        else {
                            showBarTimer.stop();
                            if (barRoot.superShow) {
                                if (hoverRegion.containsMouse) {
                                    barRoot.keepOpenOnHover = true;
                                    barRoot.superShow = false;
                                } else {
                                    checkCursorInBarProc.running = false;
                                    checkCursorInBarProc.running = true;
                                }
                            } else {
                                barRoot.superShow = false;
                            }
                        }
                    }
                }
                Process {
                    id: checkCursorInBarProc
                    command: ["hyprctl", "cursorpos", "-j"]
                    stdout: StdioCollector {
                        id: cursorPosOut
                        onStreamFinished: {
                            let inside = false;
                            try {
                                const pos = JSON.parse(cursorPosOut.text);
                                const cx = Number(pos.x);
                                const cy = Number(pos.y);
                                const sx = Number(barRoot.screen?.x ?? 0);
                                const sy = Number(barRoot.screen?.y ?? 0);
                                const sw = Number(barRoot.screen?.width ?? 0);
                                const sh = Number(barRoot.screen?.height ?? 0);
                                const barW = Number(barContent.width);
                                const margin = Number(Config.options.bar.screenMargin ?? 0);
                                const inY = (cy >= sy && cy <= sy + sh);
                                const inX = Config.options.bar.bottom
                                    ? (cx >= sx + sw - margin - barW && cx <= sx + sw)
                                    : (cx >= sx && cx <= sx + margin + barW);
                                inside = inX && inY;
                            } catch (e) {
                                inside = false;
                            }
                            if (inside) {
                                hoverLeaveHideTimer.stop();
                                barRoot.keepOpenOnHover = true;
                            } else {
                                barRoot.keepOpenOnHover = false;
                            }
                            barRoot.superShow = false;
                            barRoot.activeWindowShowHold = false;
                        }
                    }
                }
                property bool superShow: false
                property bool keepOpenOnHover: false
                property bool specialWorkspaceOpen: false
                property bool activeWindowTouchesBar: true
                property bool activeWindowShowHold: false
                property bool mustShow: (barRoot.effectiveHoverReveal && hoverRegion.containsMouse) || superShow || keepOpenOnHover || (TrayService.openMenuCount > 0) || (GlobalStates.openBarPopupCount > 0) || isActiveWorkspaceEmpty || specialWorkspaceOpen || (barRoot.effectiveAutoHide && !barRoot.isFullscreen && (!barRoot.activeWindowTouchesBar || barRoot.activeWindowShowHold))
                onMustShowChanged: {
                    if (!barRoot.effectiveAutoHide) {
                        GlobalStates.barShowing = true;
                    } else {
                        GlobalStates.barShowing = barRoot.mustShow;
                    }
                }

                onActiveWindowTouchesBarChanged: {
                    if (!barRoot.effectiveAutoHide || barRoot.isFullscreen) {
                        barShowGraceTimer.stop();
                        barRoot.activeWindowShowHold = false;
                        return;
                    }
                    if (!barRoot.activeWindowTouchesBar) {
                        barShowGraceTimer.stop();
                        barRoot.activeWindowShowHold = true;
                    } else if (barRoot.activeWindowShowHold) {
                        // Grace period so if the user rushes the mouse to the bar, it stays visible and latches on hover
                        barShowGraceTimer.restart();
                    }
                }

                Timer {
                    id: barShowGraceTimer
                    interval: 450
                    repeat: false
                    onTriggered: {
                        if (hoverRegion.containsMouse) {
                            barRoot.keepOpenOnHover = true;
                            barRoot.activeWindowShowHold = false;
                        } else {
                            // Double-check physical cursor position before hiding
                            checkCursorInBarProc.running = false;
                            checkCursorInBarProc.running = true;
                        }
                    }
                }

                function scheduleActiveWindowCheck() {
                    if (!barRoot.effectiveAutoHide) {
                        barRoot.activeWindowTouchesBar = true;
                        return;
                    }
                    activeWindowBarTimer.restart();
                }

                Timer {
                    id: activeWindowBarTimer
                    interval: 60
                    repeat: false
                    onTriggered: {
                        if (!barRoot.effectiveAutoHide) return;
                        checkActiveWindowBarProc.running = false;
                        checkActiveWindowBarProc.running = true;
                    }
                }

                Process {
                    id: checkActiveWindowBarProc
                    command: ["hyprctl", "activewindow", "-j"]
                    stdout: StdioCollector {
                        id: activeWinOut
                        onStreamFinished: {
                            try {
                                const w = JSON.parse(activeWinOut.text);
                                if (!w || !w.address || !w.at || !w.size) {
                                    barRoot.activeWindowTouchesBar = false;
                                    return;
                                }
                                const monId = w.monitor;
                                const myMon = Hyprland.monitors.values.find(m => m.name === barRoot.screen?.name);
                                if (myMon && monId !== undefined && myMon.id !== undefined && monId !== myMon.id) {
                                    barRoot.activeWindowTouchesBar = false;
                                    return;
                                }
                                const wx = Number(w.at[0]);
                                const wy = Number(w.at[1]);
                                const ww = Number(w.size[0]);
                                const wh = Number(w.size[1]);
                                const sx = Number(barRoot.screen?.x ?? 0);
                                const sy = Number(barRoot.screen?.y ?? 0);
                                const sw = Number(barRoot.screen?.width ?? 0);
                                const sh = Number(barRoot.screen?.height ?? 0);
                                const barW = Number(barContent.width);
                                const margin = Number(Config.options.bar.screenMargin ?? 0);
                                const vOverlap = (wy < sy + sh) && (wy + wh > sy);
                                const hOverlap = Config.options.bar.bottom
                                    ? (wx + ww > sx + sw - margin - barW)
                                    : (wx < sx + margin + barW);
                                barRoot.activeWindowTouchesBar = hOverlap && vOverlap;
                            } catch (e) {
                                barRoot.activeWindowTouchesBar = false;
                            }
                        }
                    }
                }

                onEffectiveAutoHideChanged: barRoot.scheduleActiveWindowCheck()

                Connections {
                    target: Hyprland
                    function onRawEvent(event) {
                        if (event.name === "activespecial") {
                            const parts = String(event.data ?? "").split(",");
                            const wsName = parts[0] ?? "";
                            const monName = parts[1] ?? "";
                            if (!monName || monName === barRoot.screen?.name) {
                                barRoot.specialWorkspaceOpen = wsName.length > 0;
                            }
                        } else if (event.name === "activespecialv2") {
                            const parts = String(event.data ?? "").split(",");
                            const wsName = parts[1] ?? "";
                            const monName = parts[2] ?? "";
                            if (!monName || monName === barRoot.screen?.name) {
                                barRoot.specialWorkspaceOpen = wsName.length > 0;
                            }
                        } else if (
                            event.name === "configreloaded" ||
                            event.name === "activewindow" ||
                            event.name === "activewindowv2" ||
                            event.name === "movewindow" ||
                            event.name === "movewindowv2" ||
                            event.name === "openwindow" ||
                            event.name === "closewindow" ||
                            event.name === "changefloatingmode" ||
                            event.name === "fullscreen" ||
                            event.name === "workspace" ||
                            event.name === "workspacev2"
                        ) {
                            barRoot.scheduleActiveWindowCheck();
                        }
                    }
                }

                exclusionMode: ExclusionMode.Ignore
                readonly property real effectiveBaseWidth: Config.options?.bar?.pills?.height ?? Appearance.sizes.baseVerticalBarWidth
                readonly property int effectiveEdgeMargin: Config.options?.bar?.pills?.edgeMargin ?? 5
                readonly property real effectiveContentWidth: (Config.options.bar.style === "pills" || Config.options.bar.cornerStyle === 1)
                    ? (barRoot.effectiveBaseWidth + barRoot.effectiveEdgeMargin * 2)
                    : barRoot.effectiveBaseWidth
                exclusiveZone: (barRoot.effectiveAutoHide && (!mustShow || !barRoot.effectivePushWindows)) ? 0 :
                    ((Config.options.bar.screenMargin ?? 0) + barRoot.effectiveBaseWidth + ((Config.options.bar.style === "pills" || Config.options.bar.cornerStyle === 1) ? barRoot.effectiveEdgeMargin : 0))
                WlrLayershell.namespace: "quickshell:verticalBar"
                // WlrLayershell.layer: WlrLayer.Overlay // TODO enable this when bar can hide when fullscreen
                implicitWidth: (Config.options.bar.style === "pills") ?
                    barRoot.effectiveContentWidth :
                    (barRoot.effectiveContentWidth + Appearance.rounding.screenRounding)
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

                margins {
                    left: !Config.options.bar.bottom ? (Config.options.bar.screenMargin ?? 0) : 0
                    right: Config.options.bar.bottom ? (Config.options.bar.screenMargin ?? 0) : 0
                }

                // Include in focus grab
                Component.onCompleted: {
                    GlobalFocusGrab.addPersistent(barRoot);
                    barRoot.scheduleActiveWindowCheck();
                }
                Component.onDestruction: {
                    GlobalFocusGrab.removePersistent(barRoot);
                }

                Timer {
                    id: hoverLeaveHideTimer
                    interval: 450
                    repeat: false
                    onTriggered: {
                        if (hoverRegion.containsMouse) return;
                        checkCursorInBarProc.running = false;
                        checkCursorInBarProc.running = true;
                    }
                }

                MouseArea  {
                    id: hoverRegion
                    hoverEnabled: barRoot.effectiveHoverReveal || barRoot.superShow || barRoot.keepOpenOnHover || barRoot.activeWindowShowHold
                    onContainsMouseChanged: {
                        if (containsMouse) {
                            hoverLeaveHideTimer.stop();
                            if (barRoot.superShow || barRoot.activeWindowShowHold) {
                                barRoot.keepOpenOnHover = true;
                            }
                        } else if (barRoot.keepOpenOnHover) {
                            hoverLeaveHideTimer.restart();
                        }
                    }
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

                        width: barRoot.effectiveContentWidth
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
