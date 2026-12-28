pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.widgets.widgetCanvas
import qs.modules.common.functions as CF
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

import qs.modules.ii.background.widgets
import qs.modules.ii.background.widgets.clock
import qs.modules.ii.background.widgets.weather
import qs.modules.ii.background.widgets.usage
import qs.modules.ii.background.widgets.systemMonitor
import qs.modules.ii.background.widgets.visualizer
import qs.modules.ii.background.widgets.customImage
import qs.modules.ii.background.widgets.mediaPlayer
import qs.modules.ii.background.widgets.todo

Variants {
    id: root
    model: Quickshell.screens
    property string lastFallbackAppliedFor: "__init__"

    PanelWindow {
        id: bgRoot

        required property var modelData

        // Hide when fullscreen
        property list<HyprlandWorkspace> workspacesForMonitor: Hyprland.workspaces.values.filter(workspace => workspace.monitor && workspace.monitor.name == monitor.name)
        property var activeWorkspaceWithFullscreen: workspacesForMonitor.filter(workspace => ((workspace.toplevels.values.filter(window => window.wayland?.fullscreen)[0] != undefined) && workspace.active))[0]
        visible: GlobalStates.screenLocked || (!(activeWorkspaceWithFullscreen != undefined)) || !Config?.options.background.hideWhenFullscreen

        // Workspaces
        property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
        property list<var> relevantWindows: HyprlandData.windowList.filter(win => win.monitor == monitor?.id && win.workspace.id >= 0).sort((a, b) => a.workspace.id - b.workspace.id)
        property int firstWorkspaceId: relevantWindows[0]?.workspace.id || 1
        property int lastWorkspaceId: relevantWindows[relevantWindows.length - 1]?.workspace.id || 10
        property int workspaceChunkSize: Config?.options.bar.workspaces.shown ?? 10
        property int totalWorkspaces: Math.ceil(lastWorkspaceId / workspaceChunkSize) * workspaceChunkSize

        function isValidWorkspaceId(id) {
            return typeof id === "number" && !isNaN(id) && id >= 1 && id < 1000000;
        }

        property int lastValidWorkspaceId: 1
        readonly property int activeWorkspaceId: {
            if (GlobalStates.screenLocked) {
                return lastValidWorkspaceId;
            }
            const wsId = bgRoot.monitor?.activeWorkspace?.id;
            return isValidWorkspaceId(wsId) ? wsId : lastValidWorkspaceId;
        }
        onActiveWorkspaceIdChanged: {
            if (isValidWorkspaceId(activeWorkspaceId)) {
                lastValidWorkspaceId = activeWorkspaceId;
            }
            bgRoot.logDebug("workspaceChanged");
        }

        function logDebug(action, extra) {
            if (!Config?.options?.background?.parallax?.debugLog) return;
            const now = Date.now();
            const mon = bgRoot.monitor?.name ?? (bgRoot.screen?.name ?? "unknown");
            const rawWs = bgRoot.monitor?.activeWorkspace?.id;
            const valWs = bgRoot.activeWorkspaceId;
            const p = bgRoot.getWorkspaceProgress(valWs, bgRoot.workspaceChunkSize, bgRoot.effectiveOverflowMode);
            const sb = bgRoot.sidebarShift;
            const offset = bgRoot.mainAxisOffset;
            console.log(`[ParallaxDebug ${now}] mon=${mon} act=${action} rawWs=${rawWs} valWs=${valWs} p=${p.toFixed(3)} sb=${sb.toFixed(1)} off=${offset.toFixed(1)}${extra ? " " + extra : ""}`);
        }

        onTargetShiftChanged: {
            bgRoot.logDebug("targetShiftChanged");
        }

        // Overflow mode and loop detection
        readonly property string effectiveOverflowMode: {
            const rawMode = Config?.options?.background?.parallax?.workspaceOverflow;
            let mode = rawMode;
            if (mode !== "stop" && mode !== "bounce" && mode !== "loop" && mode !== "loopMirror") {
                mode = "auto";
            }
            if (mode === "auto") {
                mode = (bgRoot.workspaceChunkSize >= 2) ? "bounce" : "stop";
            }
            if (bgRoot.wallpaperIsVideo && (mode === "loop" || mode === "loopMirror")) {
                // Video wallpapers are rendered via external mpvpaper process on layer-shell;
                // duplicating video surfaces across loops is unsupported, so fall back to bounce.
                mode = "bounce";
            }
            return mode;
        }
        readonly property bool isLoopMode: effectiveOverflowMode === "loop" || effectiveOverflowMode === "loopMirror"

        // Pure function to compute parallax progress (0..1)
        function getWorkspaceProgress(id, n, mode) {
            if (n <= 1 || id <= 0) {
                return 0;
            }
            let effectiveMode = mode;
            if (effectiveMode !== "stop" && effectiveMode !== "bounce" && effectiveMode !== "loop" && effectiveMode !== "loopMirror") {
                // "auto": resolves to bounce when N >= 2, and to stop when N < 2.
                // Reason: bounce is always smooth, while wrap makes the wallpaper slide across its whole range in one workspace step.
                effectiveMode = n >= 2 ? "bounce" : "stop";
            }

            if (effectiveMode === "stop") {
                return Math.max(0, Math.min(1, (id - 1) / (n - 1)));
            } else if (effectiveMode === "bounce") {
                const period = 2 * (n - 1);
                const k = (((id - 1) % period) + period) % period;
                return (k <= n - 1) ? (k / (n - 1)) : ((period - k) / (n - 1));
            }
            return 0;
        }

        // Pan axis dimensions and step
        readonly property real panLength: verticalParallax ? scaledWallpaperHeight : scaledWallpaperWidth
        readonly property real panPixels: verticalParallax ? parallaxTotalPixelsY : parallaxTotalPixelsX
        readonly property real panStep: (workspaceChunkSize > 1) ? (panPixels / (workspaceChunkSize - 1)) : 0

        readonly property bool pauseBackground: GameMode.active && (Config.options?.gameMode?.pauseBackground ?? true)

        // Sidebar parallax shift in pixels along pan axis
        readonly property real sidebarShift: {
            if (bgRoot.pauseBackground || !Config?.options?.background?.parallax?.enableSidebar || verticalParallax || workspaceChunkSize <= 0) {
                return 0;
            }
            const sidebarFraction = parallaxRation / workspaceChunkSize / 2;
            return parallaxTotalPixelsX * sidebarFraction * (GlobalStates.sidebarRightOpen - GlobalStates.sidebarLeftOpen);
        }

        // Target shifts along pan axis
        readonly property real targetShift: {
            if (bgRoot.pauseBackground) {
                return 0;
            }
            if (!Config?.options?.background?.parallax?.enableWorkspace) {
                return sidebarShift;
            }
            if (isLoopMode) {
                // Unwrapped shift: keeps advancing continuously by panStep per workspace
                return (activeWorkspaceId - 1) * panStep + sidebarShift;
            } else if (effectiveOverflowMode === "stop") {
                const p = getWorkspaceProgress(activeWorkspaceId, workspaceChunkSize, "stop");
                return p * panPixels + sidebarShift;
            } else {
                // "bounce" (including auto fallback)
                const p = getWorkspaceProgress(activeWorkspaceId, workspaceChunkSize, "bounce");
                return p * panPixels + sidebarShift;
            }
        }

        // Target shift for bounce motion (used by desktop widgets in loop modes to prevent drifting away)
        readonly property real targetShiftBounce: {
            if (bgRoot.pauseBackground) {
                return 0;
            }
            if (!Config?.options?.background?.parallax?.enableWorkspace) {
                return sidebarShift;
            }
            const p = getWorkspaceProgress(activeWorkspaceId, workspaceChunkSize, "bounce");
            return p * panPixels + sidebarShift;
        }

        // Animate the UNWRAPPED shift with existing duration and easing to eliminate boundary jumps
        property real animatedShift: targetShift
        Behavior on animatedShift {
            enabled: !GlobalStates.screenLocked && !bgRoot.pauseBackground
            NumberAnimation {
                duration: Math.round(450 * Appearance.animationScale)
                easing.type: Easing.OutCubic
            }
        }

        property real animatedShiftBounce: targetShiftBounce
        Behavior on animatedShiftBounce {
            enabled: !GlobalStates.screenLocked && !bgRoot.pauseBackground
            NumberAnimation {
                duration: Math.round(450 * Appearance.animationScale)
                easing.type: Easing.OutCubic
            }
        }

        // Modulo position along pan axis
        readonly property real moduloShift: {
            const L = panLength;
            if (L <= 0 || bgRoot.pauseBackground) return 0;
            if (effectiveOverflowMode === "loopMirror") {
                const period = 2 * L;
                return ((animatedShift % period) + period) % period;
            } else if (effectiveOverflowMode === "loop") {
                return ((animatedShift % L) + L) % L;
            } else {
                return animatedShift;
            }
        }

        readonly property real basePan: {
            const screenLen = verticalParallax ? screen.height : screen.width;
            if (bgRoot.pauseBackground) return (screenLen - panLength) / 2;
            return (screenLen > panLength) ? ((screenLen - panLength) / 2) : 0;
        }

        readonly property real mainAxisOffset: basePan - moduloShift

        readonly property real crossAxisOffset: {
            const screenCross = verticalParallax ? screen.width : screen.height;
            const imgCross = verticalParallax ? scaledWallpaperWidth : scaledWallpaperHeight;
            return (screenCross - imgCross) / 2;
        }
        // Wallpaper
        property bool wallpaperIsVideo: Config.options.background.wallpaperPath.endsWith(".mp4") || Config.options.background.wallpaperPath.endsWith(".webm") || Config.options.background.wallpaperPath.endsWith(".mkv") || Config.options.background.wallpaperPath.endsWith(".avi") || Config.options.background.wallpaperPath.endsWith(".mov")
        property string wallpaperPath: wallpaperIsVideo ? Config.options.background.thumbnailPath : Config.options.background.wallpaperPath
        readonly property string fallbackWallpaperPath: Quickshell.shellPath(Appearance.m3colors.darkmode ? "assets/images/dark.png" : "assets/images/light.png")
        property bool useFallbackWallpaper: false
        function applyFallbackPalette() {
            const fallbackFsPath = CF.FileUtils.trimFileProtocol(bgRoot.fallbackWallpaperPath);
            const curPath = (bgRoot.wallpaperPath ?? "").trim();
            if (curPath === fallbackFsPath || root.lastFallbackAppliedFor === curPath) return;
            root.lastFallbackAppliedFor = curPath;
            const modeStr = Appearance.m3colors.darkmode ? "dark" : "light";
            Quickshell.execDetached([Directories.wallpaperSwitchScriptPath, "--mode", modeStr, fallbackFsPath]);
        }
        onUseFallbackWallpaperChanged: {
            bgRoot.updateZoomScale();
            if (bgRoot.useFallbackWallpaper) {
                bgRoot.applyFallbackPalette();
            }
        }
        property bool wallpaperSafetyTriggered: {
            const enabled = Config.options.workSafety.enable.wallpaper;
            const sensitiveWallpaper = (CF.StringUtils.stringListContainsSubstring(wallpaperPath.toLowerCase(), Config.options.workSafety.triggerCondition.fileKeywords));
            const sensitiveNetwork = (CF.StringUtils.stringListContainsSubstring(Network.networkName.toLowerCase(), Config.options.workSafety.triggerCondition.networkNameKeywords));
            return enabled && sensitiveWallpaper && sensitiveNetwork;
        }
        readonly property real parallaxRation: bgRoot.pauseBackground ? 1.0 : Config.options.background.parallax.workspaceZoom
        readonly property int screenRotationAngle: {
            const t = bgRoot.monitor?.transform ?? 0;
            return (t % 4) * 90;
        }
        readonly property int wallpaperRotationAngle: {
            const userRot = Config.options?.background?.wallpaperRotation ?? 0;
            const autoSync = Config.options?.background?.autoRotateWithScreen ?? false;
            if (autoSync) {
                return (userRot + bgRoot.screenRotationAngle) % 360;
            }
            return userRot % 360;
        }
        readonly property real calculatedMinSuitableScale: {
            if (wallpaperWidth <= 0 || wallpaperHeight <= 0) return 1.0;
            const sw = bgRoot.screen ? bgRoot.screen.width : modelData.width;
            const sh = bgRoot.screen ? bgRoot.screen.height : modelData.height;
            const rot = bgRoot.wallpaperRotationAngle;
            const targetW = (rot % 180 !== 0) ? sh : sw;
            const targetH = (rot % 180 !== 0) ? sw : sh;
            return Math.max(targetW / wallpaperWidth, targetH / wallpaperHeight);
        }
        property real minSuitableScale: calculatedMinSuitableScale
        property real effectiveWallpaperScale: minSuitableScale * parallaxRation
        property int wallpaperWidth: modelData.width // Some reasonable init value, to be updated
        property int wallpaperHeight: modelData.height // Some reasonable init value, to be updated
        property real scaledWallpaperWidth: wallpaperWidth * effectiveWallpaperScale
        property real scaledWallpaperHeight: wallpaperHeight * effectiveWallpaperScale
        property real parallaxTotalPixelsX: Math.max(0, scaledWallpaperWidth - screen.width)
        property real parallaxTotalPixelsY: Math.max(0, scaledWallpaperHeight - screen.height)
        readonly property bool verticalParallax: (Config.options.background.parallax.autoVertical && wallpaperHeight > wallpaperWidth) || Config.options.background.parallax.vertical
        // Colors
        property bool shouldBlur: !Appearance.disableEffects && (GlobalStates.screenLocked && Config.options.lock.blur.enable)
        property color dominantColor: Appearance.colors.colPrimary // Default, to be changed
        property bool dominantColorIsDark: dominantColor.hslLightness < 0.5
        property color colText: {
            if (wallpaperSafetyTriggered)
                return CF.ColorUtils.mix(Appearance.colors.colOnLayer0, Appearance.colors.colPrimary, 0.75);
            return (GlobalStates.screenLocked && shouldBlur) ? Appearance.colors.colOnLayer0 : CF.ColorUtils.colorWithLightness(Appearance.colors.colPrimary, (dominantColorIsDark ? 0.8 : 0.12));
        }
        Behavior on colText {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }

        // Layer props
        screen: modelData
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: (GlobalStates.screenLocked && !scaleAnim.running) ? WlrLayer.Overlay : WlrLayer.Bottom
        // WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "quickshell:background"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: {
            if (!bgRoot.wallpaperSafetyTriggered || bgRoot.wallpaperIsVideo)
                return "transparent";
            return CF.ColorUtils.mix(Appearance.colors.colLayer0, Appearance.colors.colPrimary, 0.75);
        }
        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }

        onWallpaperPathChanged: {
            bgRoot.useFallbackWallpaper = false;
            bgRoot.updateZoomScale();
            // Clock position gets updated after zoom scale is updated
        }

        // Wallpaper zoom scale
        function updateZoomScale() {
            getWallpaperSizeProc.path = bgRoot.useFallbackWallpaper || !bgRoot.wallpaperPath
                ? CF.FileUtils.trimFileProtocol(bgRoot.fallbackWallpaperPath)
                : bgRoot.wallpaperPath;
            getWallpaperSizeProc.running = true;
        }
        Process {
            id: getWallpaperSizeProc
            property string path: bgRoot.wallpaperPath
            command: ["magick", "identify", "-format", "%w %h", path]
            stdout: StdioCollector {
                id: wallpaperSizeOutputCollector
                onStreamFinished: {
                    const output = wallpaperSizeOutputCollector.text;
                    const [width, height] = output.split(" ").map(Number);
                    if (!isNaN(width) && !isNaN(height) && width > 0 && height > 0) {
                        bgRoot.wallpaperWidth = width;
                        bgRoot.wallpaperHeight = height;
                    }
                }
            }
        }

        Item {
            id: wallpaperStage
            anchors.fill: parent
            clip: true

            readonly property string transitionType: Config.options?.background?.transition?.type ?? "fade"
            readonly property int rawDuration: Math.max(100, Math.min(3000, Config.options?.background?.transition?.duration ?? 450))
            readonly property int effectiveDuration: (transitionType === "none" || Appearance.disableAnimations || bgRoot.pauseBackground)
                ? 0
                : Math.max(0, Math.round(rawDuration * Appearance.animationScale))
            // Keep sourceSize independent of wallpaperWidth/Height so async magick identify updates never force Image reloads mid-transition
            readonly property size fixedSourceSize: {
                const dpr = (QsWindow.window as QsWindow)?.devicePixelRatio ?? 1;
                return Qt.size(Math.ceil(Math.max(1, width) * dpr * 1.25), Math.ceil(Math.max(1, height) * dpr * 1.25));
            }

            property bool transitioning: false
            property real transitionProgress: 1.0

            function startTransition() {
                if (effectiveDuration <= 0 || bgRoot.wallpaperIsVideo) {
                    transitionProgress = 1.0;
                    transitioning = false;
                    prevWallpaper.source = "";
                } else {
                    transitionAnim.restart();
                }
            }

            NumberAnimation {
                id: transitionAnim
                target: wallpaperStage
                property: "transitionProgress"
                from: 0.0
                to: 1.0
                duration: wallpaperStage.effectiveDuration
                easing.type: Easing.InOutCubic
                onFinished: {
                    wallpaperStage.transitioning = false;
                    prevWallpaper.source = "";
                }
            }

            // Previous Wallpaper layer stays solid underneath while the new wallpaper transitions in
            Image {
                id: prevWallpaper
                visible: opacity > 0 && !blurLoader.active
                opacity: (status === Image.Ready && !bgRoot.wallpaperIsVideo && source.toString().length > 0 && wallpaperStage.transitioning) ? 1.0 : 0.0
                cache: true
                smooth: true
                asynchronous: false
                retainWhileLoading: false
                source: ""
                fillMode: Image.PreserveAspectCrop
                width: wallpaper.width
                height: wallpaper.height
                x: wallpaper.x
                y: wallpaper.y
                rotation: wallpaper.rotation
                sourceSize: wallpaperStage.fixedSourceSize
            }

            // Offscreen mask item for Circle Reveal (must live in visual tree without layer.enabled so OpacityMask samples live changes)
            Item {
                id: circleMaskItem
                visible: false
                width: wallpaperStage.width
                height: wallpaperStage.height

                Rectangle {
                    anchors.centerIn: parent
                    readonly property real maxDiag: Math.hypot(wallpaperStage.width, wallpaperStage.height)
                    width: Math.max(1, maxDiag * wallpaperStage.transitionProgress)
                    height: width
                    radius: width / 2
                }
            }

            // Clipping container for Wipe transition
            Item {
                id: wipeClipContainer
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: (wallpaperStage.transitioning && wallpaperStage.transitionType === "wipe")
                    ? Math.max(1, wallpaperStage.width * wallpaperStage.transitionProgress)
                    : wallpaperStage.width
                clip: wallpaperStage.transitioning && wallpaperStage.transitionType === "wipe"

                // Unified layer for main wallpaper + parallax loop copies
                Item {
                    id: newWallpaperLayer
                    width: wallpaperStage.width
                    height: wallpaperStage.height

                    readonly property real p: wallpaperStage.transitionProgress
                    readonly property string t: wallpaperStage.transitionType
                    readonly property bool activeTrans: wallpaperStage.transitioning

                    scale: (activeTrans && t === "zoom") ? (1.12 - 0.12 * p) : 1.0
                    opacity: {
                        if (wallpaper.status !== Image.Ready || bgRoot.wallpaperSafetyTriggered || bgRoot.wallpaperIsVideo) return 0.0;
                        if (!activeTrans) return 1.0;
                        if (t === "fade" || t === "zoom") return p;
                        return 1.0;
                    }

                    layer.enabled: activeTrans && t === "circle" && !Appearance.disableEffects && wallpaper.status === Image.Ready
                    layer.effect: OpacityMask {
                        maskSource: circleMaskItem
                    }

                    // Wallpaper (Main copy / Copy 0)
                    Image {
                        id: wallpaper
                        visible: !blurLoader.active && newWallpaperLayer.opacity > 0
                        asynchronous: true
                        retainWhileLoading: false
                        cache: true
                        smooth: true
                        sourceSize: wallpaperStage.fixedSourceSize

                        property string committedSource: ""
                        property bool pendingLoadStart: false
                        onSourceChanged: {
                            const nextSrc = source.toString();
                            if (committedSource.length > 0 && committedSource !== nextSrc) {
                                transitionAnim.stop();
                                prevWallpaper.source = committedSource;
                                wallpaperStage.transitionProgress = 0.0;
                                wallpaperStage.transitioning = true;
                                pendingLoadStart = true;
                                Qt.callLater(() => {
                                    if (wallpaper.pendingLoadStart && wallpaper.status === Image.Ready && wallpaperStage.transitioning) {
                                        wallpaper.pendingLoadStart = false;
                                        wallpaper.committedSource = wallpaper.source.toString();
                                        wallpaperStage.startTransition();
                                    }
                                });
                            } else if (committedSource.length === 0 && status === Image.Ready) {
                                committedSource = nextSrc;
                            }
                        }
                        onStatusChanged: {
                            if (status === Image.Loading) {
                                pendingLoadStart = false;
                            } else if (status === Image.Error && !bgRoot.useFallbackWallpaper && !bgRoot.wallpaperSafetyTriggered && !bgRoot.wallpaperIsVideo) {
                                bgRoot.useFallbackWallpaper = true;
                            } else if (status === Image.Ready) {
                                const curSrc = source.toString();
                                if (!bgRoot.wallpaperPath.trim() && !bgRoot.wallpaperSafetyTriggered && !bgRoot.wallpaperIsVideo) {
                                    bgRoot.applyFallbackPalette();
                                }
                                if (wallpaperStage.transitioning) {
                                    pendingLoadStart = false;
                                    committedSource = curSrc;
                                    wallpaperStage.startTransition();
                                } else if (committedSource.length === 0) {
                                    committedSource = curSrc;
                                }
                            }
                        }

                        property int workspaceIndex: bgRoot.activeWorkspaceId - 1

                        source: bgRoot.wallpaperSafetyTriggered ? "" : ((bgRoot.useFallbackWallpaper || !bgRoot.wallpaperPath) ? bgRoot.fallbackWallpaperPath : bgRoot.wallpaperPath)
                        fillMode: Image.PreserveAspectCrop
                        width: bgRoot.scaledWallpaperWidth
                        height: bgRoot.scaledWallpaperHeight
                        x: (bgRoot.wallpaperRotationAngle % 180 !== 0) ? (parent.width - width) / 2 : (bgRoot.verticalParallax ? bgRoot.crossAxisOffset : bgRoot.mainAxisOffset)
                        y: (bgRoot.wallpaperRotationAngle % 180 !== 0) ? (parent.height - height) / 2 : (bgRoot.verticalParallax ? bgRoot.mainAxisOffset : bgRoot.crossAxisOffset)
                        rotation: bgRoot.wallpaperRotationAngle
                        Behavior on rotation {
                            NumberAnimation { duration: Math.round(350 * Appearance.animationScale); easing.type: Easing.OutCubic }
                        }
                    }

                    // Extra copies for loop and loopMirror modes along pan axis
                    Loader {
                        id: loopCopiesLoader
                        active: !bgRoot.pauseBackground && bgRoot.isLoopMode && !bgRoot.wallpaperIsVideo && Config.options.background.parallax.enableWorkspace
                        anchors.fill: parent
                        sourceComponent: Item {
                            // Copy 1 (at base - s + L; mirrored along pan axis in loopMirror mode)
                            Image {
                                id: copy1
                                visible: !blurLoader.active && newWallpaperLayer.opacity > 0
                                asynchronous: true
                                retainWhileLoading: false
                                cache: true
                                smooth: true
                                sourceSize: wallpaper.sourceSize
                                source: wallpaper.source
                                fillMode: wallpaper.fillMode
                                width: wallpaper.width
                                height: wallpaper.height
                                rotation: wallpaper.rotation
                                mirror: (bgRoot.effectiveOverflowMode === "loopMirror") && !bgRoot.verticalParallax
                                transform: Scale {
                                    yScale: ((bgRoot.effectiveOverflowMode === "loopMirror") && bgRoot.verticalParallax) ? -1 : 1
                                    origin.y: copy1.height / 2
                                }
                                x: bgRoot.verticalParallax ? bgRoot.crossAxisOffset : (bgRoot.mainAxisOffset + bgRoot.panLength)
                                y: bgRoot.verticalParallax ? (bgRoot.mainAxisOffset + bgRoot.panLength) : bgRoot.crossAxisOffset
                            }

                            // Copy 2 (at base - s + 2L; unmirrored, only needed in loopMirror mode)
                            Image {
                                id: copy2
                                visible: !blurLoader.active && newWallpaperLayer.opacity > 0 && (bgRoot.effectiveOverflowMode === "loopMirror")
                                asynchronous: true
                                retainWhileLoading: false
                                cache: true
                                smooth: true
                                sourceSize: wallpaper.sourceSize
                                source: visible ? wallpaper.source : ""
                                fillMode: wallpaper.fillMode
                                width: wallpaper.width
                                height: wallpaper.height
                                rotation: wallpaper.rotation
                                x: bgRoot.verticalParallax ? bgRoot.crossAxisOffset : (bgRoot.mainAxisOffset + 2 * bgRoot.panLength)
                                y: bgRoot.verticalParallax ? (bgRoot.mainAxisOffset + 2 * bgRoot.panLength) : bgRoot.crossAxisOffset
                            }
                        }
                    }
                }
            }

            Loader {
                id: blurLoader
                active: !Appearance.disableEffects && Config.options.lock.blur.enable && (GlobalStates.screenLocked || scaleAnim.running)
                x: wallpaper.x
                y: wallpaper.y
                width: wallpaper.width
                height: wallpaper.height
                scale: GlobalStates.screenLocked ? Config.options.lock.blur.extraZoom : 1
                Behavior on scale {
                    NumberAnimation {
                        id: scaleAnim
                        duration: Math.round(400 * Appearance.animationScale)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Appearance.animationCurves.expressiveDefaultSpatial
                    }
                }
                sourceComponent: GaussianBlur {
                    source: wallpaper
                    radius: GlobalStates.screenLocked ? Config.options.lock.blur.radius : 0
                    samples: radius * 2 + 1

                    Rectangle {
                        opacity: GlobalStates.screenLocked ? 1 : 0
                        anchors.fill: parent
                        color: CF.ColorUtils.transparentize(Appearance.colors.colLayer0, 0.7)
                    }
                }
            }

            WidgetCanvas {
                id: widgetCanvas
                width: parent.width
                height: parent.height
                readonly property real parallaxFactor: {
                    var f = Config.options.background.parallax.widgetsFactor;
                    return f / bgRoot.parallaxRation;
                }
                readonly property real baseWallpaperOffsetX: (bgRoot.screen.width - wallpaper.width) / 2
                readonly property real baseWallpaperOffsetY: (bgRoot.screen.height - wallpaper.height) / 2
                // Desktop widgets (clock, weather, usage): their offset must not drift away forever.
                // In loop modes, the wallpaper repeats indefinitely so its offset wraps modulo L.
                // Using unwrapped shift would make desktop widgets drift off-screen to infinity,
                // while using wrapped wallpaper.x would make them jump abruptly across the screen.
                // Bounding widget motion to the bounce progress keeps them smooth, continuous,
                // and always safely on-screen. In all other modes, they keep their current behavior.
                readonly property real wallpaperTotalOffsetX: {
                    if (bgRoot.isLoopMode) {
                        return bgRoot.verticalParallax ? 0 : (-bgRoot.animatedShiftBounce - baseWallpaperOffsetX);
                    }
                    return wallpaper.x - baseWallpaperOffsetX;
                }
                readonly property real wallpaperTotalOffsetY: {
                    if (bgRoot.isLoopMode) {
                        return bgRoot.verticalParallax ? (-bgRoot.animatedShiftBounce - baseWallpaperOffsetY) : 0;
                    }
                    return wallpaper.y - baseWallpaperOffsetY;
                }
                readonly property bool locked: GlobalStates.screenLocked
                x: bgRoot.pauseBackground ? 0 : (wallpaperTotalOffsetX * parallaxFactor * !locked)
                y: bgRoot.pauseBackground ? 0 : (wallpaperTotalOffsetY * parallaxFactor * !locked)

                transitions: Transition {
                    PropertyAnimation {
                        properties: "width,height"
                        duration: Appearance.animation.elementMove.duration
                        easing.type: Appearance.animation.elementMove.type
                        easing.bezierCurve: Appearance.animation.elementMove.bezierCurve
                    }
                    AnchorAnimation {
                        duration: Appearance.animation.elementMove.duration
                        easing.type: Appearance.animation.elementMove.type
                        easing.bezierCurve: Appearance.animation.elementMove.bezierCurve
                    }
                }

                FadeLoader {
                    shown: Config.options.background.widgets.weather.enable
                    sourceComponent: WeatherWidget {
                        screenWidth: bgRoot.screen.width
                        screenHeight: bgRoot.screen.height
                        scaledScreenWidth: bgRoot.screen.width
                        scaledScreenHeight: bgRoot.screen.height
                        wallpaperScale: 1
                    }
                }

                FadeLoader {
                    shown: Config.options.background.widgets.clock.enable
                    sourceComponent: ClockWidget {
                        screenWidth: bgRoot.screen.width
                        screenHeight: bgRoot.screen.height
                        scaledScreenWidth: bgRoot.screen.width
                        scaledScreenHeight: bgRoot.screen.height
                        wallpaperScale: 1
                        wallpaperSafetyTriggered: bgRoot.wallpaperSafetyTriggered
                    }
                }

                FadeLoader {
                    shown: Config.options.background.widgets.usage.enable && (Config.options.usage?.enable ?? true)
                    sourceComponent: UsageWidget {
                        screenWidth: bgRoot.screen.width
                        screenHeight: bgRoot.screen.height
                        scaledScreenWidth: bgRoot.screen.width
                        scaledScreenHeight: bgRoot.screen.height
                        wallpaperScale: 1
                    }
                }

                FadeLoader {
                    shown: Config.options.background.widgets.systemMonitor.enable
                    sourceComponent: SystemMonitorWidget {
                        screenWidth: bgRoot.screen.width
                        screenHeight: bgRoot.screen.height
                        scaledScreenWidth: bgRoot.screen.width
                        scaledScreenHeight: bgRoot.screen.height
                        wallpaperScale: 1
                    }
                }

                FadeLoader {
                    shown: Config.options.background.widgets.customImage.enable
                    sourceComponent: CustomImageWidget {
                        screenWidth: bgRoot.screen.width
                        screenHeight: bgRoot.screen.height
                        scaledScreenWidth: bgRoot.screen.width
                        scaledScreenHeight: bgRoot.screen.height
                        wallpaperScale: 1
                    }
                }

                FadeLoader {
                    shown: Config.options.background.widgets.mediaPlayer?.enable ?? false
                    sourceComponent: MediaPlayerWidget {
                        screenWidth: bgRoot.screen.width
                        screenHeight: bgRoot.screen.height
                        scaledScreenWidth: bgRoot.screen.width
                        scaledScreenHeight: bgRoot.screen.height
                        wallpaperScale: 1
                        screenName: bgRoot.screen.name
                    }
                }

                FadeLoader {
                    shown: Config.options.background.widgets.todo?.enable ?? false
                    sourceComponent: TodoWidget {
                        screenWidth: bgRoot.screen.width
                        screenHeight: bgRoot.screen.height
                        scaledScreenWidth: bgRoot.screen.width
                        scaledScreenHeight: bgRoot.screen.height
                        wallpaperScale: 1
                    }
                }
            }

            FadeLoader {
                shown: Config.options.background.widgets.visualizer.enable && (!GameMode.active || (Config.options?.gameMode?.showVisualizer ?? false) || !(Config.options?.gameMode?.pauseBackground ?? true))
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                sourceComponent: DesktopVisualizerWidget {
                    screenWidth: bgRoot.screen.width
                    screenHeight: bgRoot.screen.height
                    screenName: bgRoot.screen.name
                }
            }
        }
    }
}
