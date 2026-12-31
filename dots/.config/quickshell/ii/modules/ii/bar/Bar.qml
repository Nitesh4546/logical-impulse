pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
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
                                    // Mouse may already be resting inside the bar without firing a hover event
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
                                const barH = Number(barContent.height);
                                const margin = Number(Config.options.bar.screenMargin ?? 0);
                                const inX = (cx >= sx && cx <= sx + sw);
                                const inY = Config.options.bar.bottom
                                    ? (cy >= sy + sh - margin - barH && cy <= sy + sh)
                                    : (cy >= sy && cy <= sy + margin + barH);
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
                                const barH = Number(barContent.height);
                                const margin = Number(Config.options.bar.screenMargin ?? 0);
                                const hOverlap = (wx < sx + sw) && (wx + ww > sx);
                                const vOverlap = Config.options.bar.bottom
                                    ? (wy + wh > sy + sh - margin - barH)
                                    : (wy < sy + margin + barH);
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
                        } else if (event.name === "configreloaded") {
                            specialGapSyncTimer.restart();
                            barRoot.scheduleActiveWindowCheck();
                        } else if (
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

                Timer {
                    id: specialGapSyncTimer
                    interval: 120
                    repeat: false
                    onTriggered: barRoot.syncSpecialWorkspaceGap()
                }

                Connections {
                    target: GameMode
                    function onActiveChanged() {
                        specialGapSyncTimer.restart();
                    }
                }
                exclusionMode: ExclusionMode.Ignore
                readonly property real effectiveBaseHeight: (Config.options.bar.style === "pills")
                    ? (Config.options?.bar?.pills?.height ?? Appearance.sizes.baseBarHeight)
                    : Appearance.sizes.baseBarHeight
                readonly property int effectiveEdgeMargin: (Config.options.bar.style === "pills")
                    ? (Config.options?.bar?.pills?.edgeMargin ?? 5)
                    : Appearance.sizes.hyprlandGapsOut
                readonly property real effectiveContentHeight: (Config.options.bar.style === "pills" || Config.options.bar.cornerStyle === 1)
                    ? (barRoot.effectiveBaseHeight + barRoot.effectiveEdgeMargin * 2)
                    : barRoot.effectiveBaseHeight
                exclusiveZone: (barRoot.effectiveAutoHide && (!mustShow || !barRoot.effectivePushWindows)) ? 0 :
                    ((Config.options.bar.screenMargin ?? 0) + barRoot.effectiveBaseHeight + ((Config.options.bar.style === "pills" || Config.options.bar.cornerStyle === 1) ? barRoot.effectiveEdgeMargin : 0))
                WlrLayershell.namespace: "quickshell:bar"
                implicitHeight: (Config.options.bar.style === "pills") ?
                    barRoot.effectiveContentHeight :
                    (barRoot.effectiveContentHeight + Appearance.rounding.screenRounding)
                mask: Region {
                    item: hoverMaskRegion
                }
                color: "transparent"

                Item {
                    id: autoHideEdgeStrip
                    visible: barRoot.effectiveHoverRegionWidth > 0
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: !Config.options.bar.bottom ? parent.top : undefined
                        bottom: Config.options.bar.bottom ? parent.bottom : undefined
                    }
                    height: barRoot.effectiveHoverRegionWidth
                }

                // Positioning
                anchors {
                    top: !Config.options.bar.bottom
                    bottom: Config.options.bar.bottom
                    left: true
                    right: true
                }

                margins {
                    top: !Config.options.bar.bottom ? (Config.options.bar.screenMargin ?? 0) : 0
                    right: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.right) * -1
                    bottom: Config.options.bar.bottom
                        ? ((Config.options.bar.screenMargin ?? 0) + (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.bottom) * -1)
                        : ((Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.bottom) * -1)
                }

                readonly property int specialGapOut: 35
                readonly property int specialBarGap: 5
                readonly property real barVisualEdge: (Config.options.bar.screenMargin ?? 0) + barRoot.effectiveBaseHeight + ((Config.options.bar.style === "pills" || Config.options.bar.cornerStyle === 1) ? barRoot.effectiveEdgeMargin : 0)
                readonly property real barShowingExclusiveZone: (barRoot.effectiveAutoHide && !barRoot.effectivePushWindows) ? 0 :
                    ((Config.options.bar.screenMargin ?? 0) + barRoot.effectiveBaseHeight + ((Config.options.bar.style === "pills" || Config.options.bar.cornerStyle === 1) ? barRoot.effectiveEdgeMargin : 0))
                readonly property int specialTopGap: (!Config.options.bar.bottom && !Config.options.bar.vertical)
                    ? Math.max(0, Math.round(barRoot.barVisualEdge + barRoot.specialBarGap - barRoot.barShowingExclusiveZone))
                    : barRoot.specialGapOut
                readonly property int specialBottomGap: (Config.options.bar.bottom && !Config.options.bar.vertical)
                    ? Math.max(0, Math.round(barRoot.barVisualEdge + barRoot.specialBarGap - barRoot.barShowingExclusiveZone))
                    : barRoot.specialGapOut
                function syncSpecialWorkspaceGap() {
                    const g = barRoot.specialGapOut;
                    const t = barRoot.specialTopGap;
                    const b = barRoot.specialBottomGap;
                    Quickshell.execDetached([
                        "hyprctl", "eval",
                        `hl.workspace_rule({ workspace = "special:special", gaps_out = { top = ${t}, right = ${g}, bottom = ${b}, left = ${g} } })`
                    ]);
                }
                onSpecialTopGapChanged: syncSpecialWorkspaceGap()
                onSpecialBottomGapChanged: syncSpecialWorkspaceGap()

                // Include in focus grab
                Component.onCompleted: {
                    GlobalFocusGrab.addPersistent(barRoot);
                    syncSpecialWorkspaceGap();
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
                        // Double-check physical cursor position so hovering child controls or a brief slip never hides the bar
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
                    anchors {
                        fill: parent
                        rightMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.right) * 1
                        bottomMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.bottom) * 1
                    }

                    onPressed: mouse => {
                        const hasOpenPanels = (GlobalStates.sidebarLeftOpen && !GlobalStates.sidebarLeftPinned) || GlobalStates.sidebarRightOpen || GlobalStates.islandOpen || (GlobalFocusGrab.dismissable.length > 0);
                        if (Config.options.bar.style === "pills" && hasOpenPanels) {
                            if (!GlobalStates.sidebarLeftPinned) GlobalStates.sidebarLeftOpen = false;
                            GlobalStates.sidebarRightOpen = false;
                            GlobalStates.islandOpen = false;
                            GlobalFocusGrab.dismiss();
                            mouse.accepted = true;
                        } else {
                            mouse.accepted = false;
                        }
                    }
                    onClicked: mouse => {
                        const hasOpenPanels = (GlobalStates.sidebarLeftOpen && !GlobalStates.sidebarLeftPinned) || GlobalStates.sidebarRightOpen || GlobalStates.islandOpen || (GlobalFocusGrab.dismissable.length > 0);
                        if (Config.options.bar.style === "pills" && hasOpenPanels) {
                            if (!GlobalStates.sidebarLeftPinned) GlobalStates.sidebarLeftOpen = false;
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
                            topMargin: -barRoot.effectiveHoverRegionWidth
                            bottomMargin: -barRoot.effectiveHoverRegionWidth
                        }
                    }

                    Loader {
                        id: barContent
                        active: !barRoot.gameModeAutoHide || barRoot.mustShow
                        visible: active

                        height: barRoot.effectiveContentHeight
                        anchors {
                            right: parent.right
                            left: parent.left
                            top: parent.top
                            bottom: undefined
                            topMargin: (barRoot.effectiveAutoHide && !barRoot.mustShow) ? -barContent.height : 0
                            bottomMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.bottom) * -1
                            rightMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.right) * -1
                        }
                        Behavior on anchors.topMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        Behavior on anchors.bottomMargin {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }

                        states: State {
                            name: "bottom"
                            when: Config.options.bar.bottom
                            AnchorChanges {
                                target: barContent
                                anchors {
                                    right: parent.right
                                    left: parent.left
                                    top: undefined
                                    bottom: parent.bottom
                                }
                            }
                            PropertyChanges {
                                target: barContent
                                anchors.topMargin: 0
                                anchors.bottomMargin: (barRoot.effectiveAutoHide && !barRoot.mustShow) ? -barContent.height : 0
                            }
                        }

                        sourceComponent: BarContent {
                            anchors.fill: parent
                        }
                    }

                    // Round decorators
                    Loader {
                        id: roundDecorators
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: barContent.bottom
                            bottom: undefined
                        }
                        height: Appearance.rounding.screenRounding
                        active: (!barRoot.gameModeAutoHide || barRoot.mustShow) && (Config.options.bar.style !== "pills") && showBarBackground && Config.options.bar.cornerStyle === 0 // Hug

                        states: State {
                            name: "bottom"
                            when: Config.options.bar.bottom
                            AnchorChanges {
                                target: roundDecorators
                                anchors {
                                    right: parent.right
                                    left: parent.left
                                    top: undefined
                                    bottom: barContent.top
                                }
                            }
                        }

                        sourceComponent: Item {
                            implicitHeight: Appearance.rounding.screenRounding
                            RoundCorner {
                                id: leftCorner
                                anchors {
                                    top: parent.top
                                    bottom: parent.bottom
                                    left: parent.left
                                }

                                implicitSize: Appearance.rounding.screenRounding
                                color: showBarBackground
                                    ? ColorUtils.applyAlpha(Appearance.colors.colLayer0, Appearance.disableEffects ? 1.0 : 0.92)
                                    : "transparent"

                                corner: RoundCorner.CornerEnum.TopLeft
                                states: State {
                                    name: "bottom"
                                    when: Config.options.bar.bottom
                                    PropertyChanges {
                                        leftCorner.corner: RoundCorner.CornerEnum.BottomLeft
                                    }
                                }
                            }
                            RoundCorner {
                                id: rightCorner
                                anchors {
                                    right: parent.right
                                    top: !Config.options.bar.bottom ? parent.top : undefined
                                    bottom: Config.options.bar.bottom ? parent.bottom : undefined
                                }
                                implicitSize: Appearance.rounding.screenRounding
                                color: showBarBackground
                                    ? ColorUtils.applyAlpha(Appearance.colors.colLayer0, Appearance.disableEffects ? 1.0 : 0.92)
                                    : "transparent"

                                corner: RoundCorner.CornerEnum.TopRight
                                states: State {
                                    name: "bottom"
                                    when: Config.options.bar.bottom
                                    PropertyChanges {
                                        rightCorner.corner: RoundCorner.CornerEnum.BottomRight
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

        function toggleIsland(): void {
            GlobalStates.islandOpen = !GlobalStates.islandOpen;
        }

        function openIsland(): void {
            GlobalStates.islandOpen = true;
        }

        function closeIsland(): void {
            GlobalStates.islandOpen = false;
        }

        function selectIslandTab(name: string): void {
            GlobalStates.islandOpen = true;
        }
    }

    IpcHandler {
        target: "island"

        function toggle(): void {
            if (!GlobalStates.islandOpen) {
                GlobalStates.currentIslandTab = "";
            }
            GlobalStates.islandOpen = !GlobalStates.islandOpen;
        }

        function close(): void {
            GlobalStates.islandOpen = false;
        }

        function open(): void {
            GlobalStates.currentIslandTab = "";
            GlobalStates.islandOpen = true;
        }

        function tab(name: string): void {
            GlobalStates.currentIslandTab = name;
            GlobalStates.islandOpen = true;
        }

        function setKeepAwake(active: bool): void {
            Idle.toggleInhibit(Boolean(active));
        }

        function setPrivacy(mic: bool, cam: bool): void {
            Privacy.rawMicActive = mic;
            Privacy.micActive = mic;
            Privacy.rawCameraActive = cam;
            Privacy.cameraActive = cam;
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
