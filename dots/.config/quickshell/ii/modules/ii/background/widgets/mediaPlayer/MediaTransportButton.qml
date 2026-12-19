// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/bundled/nandoroid-media/MediaTransportButton.qml
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

import QtQuick
import Qt5Compat.GraphicalEffects
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions as Functions
import qs.services
import qs.modules.ii.background.widgets
import "media_shapes.js" as MediaShapes
import "path-length.js" as PathLength
import "visualizer_bands.js" as VisualizerBands

Item {
    id: root

    // "prev" | "play" | "next"
    required property string role
    // "3x2" | "2x2" | "2x1" | "1x1"
    required property string span

    property real progress: 0
    property string artUrl: ""
    property real ringPhase: 0
    property bool ringWaves: false
    property real ringWaveLevel: 0
    property bool coveredHover: false
    property bool isPlaying: MprisController.isPlaying

    readonly property bool isPlay: root.role === "play"

    readonly property QtObject motion: QtObject {
        property bool hovered: root.hoveredNow
        property bool down: hitArea.pressed
        property real scale: down ? 0.95 : (hovered ? 1.05 : 1.0)
        property real hoverProgress: hovered ? 1 : 0
        property real pressProgress: down ? 1 : 0
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
        Behavior on hoverProgress { NumberAnimation { duration: 150 } }
        Behavior on pressProgress { NumberAnimation { duration: 100 } }
    }

    readonly property color controlColor: Appearance.m3colors.darkmode
        ? Appearance.colors.colOnTertiaryContainer
        : Appearance.colors.colSecondaryContainer
    readonly property color controlIconColor: Appearance.m3colors.darkmode
        ? Appearance.colors.colTertiaryContainer
        : Appearance.colors.colOnSecondaryContainer

    signal activated()

    function trigger() {
        if (root.role === "prev") MprisController.previous();
        else if (root.role === "next") MprisController.next();
        else MprisController.togglePlaying();
    }

    readonly property real appliedBadgeScale: badgeLoader.item ? badgeLoader.item.scale : 1
    Loader {
        id: badgeLoader
        active: !root.isPlay
        anchors.fill: parent
        sourceComponent: Item {
            scale: root.motion.scale

            MaterialShape {
                id: reelShape
                visible: root.span !== "1x1"
                anchors.fill: parent
                shape: root.span === "3x2"
                    ? MaterialShape.Shape.Cookie12Sided
                    : MaterialShape.Shape.Circle
                color: root.controlColor

                property bool spinning: root.span === "3x2" && root.isPlaying
                    && reelShape.visible && !(GameMode.active && ((Config.options?.gameMode?.pauseBackground ?? true) || (Config.options?.gameMode?.disableAnimations ?? true)))
                RotationAnimator on rotation {
                    from: 0
                    to: 360
                    duration: 9000
                    loops: Animation.Infinite
                    running: reelShape.spinning
                }
                onSpinningChanged: if (!spinning) rotation = 0
                Behavior on rotation {
                    enabled: !reelShape.spinning
                    RotationAnimation { direction: RotationAnimation.Shortest; duration: 300; easing.type: Easing.OutCubic }
                }
            }

            MaterialSymbol {
                anchors.centerIn: parent
                text: root.role === "prev" ? "skip_previous" : "skip_next"
                iconSize: root.span === "3x2" ? 28
                    : root.span === "2x2" ? parent.height * 0.46
                    : root.span === "1x1" ? 20
                    : 26
                fill: root.span === "1x1" ? 1 : 0
                color: root.hoveredNow
                    ? (root.span === "3x2" && Appearance.m3colors.darkmode
                        ? Appearance.colors.colTertiaryContainer
                        : Appearance.colors.colPrimary)
                    : root.span === "1x1" ? root.controlColor
                    : root.controlIconColor
                Behavior on color { animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this) }
            }
        }
    }

    Loader {
        active: root.isPlay
        anchors.fill: parent
        sourceComponent: Item {
            id: playRoot
            readonly property real side: Math.min(width, height)
            readonly property real strokeWidth: 4
            scale: root.motion.scale

            Canvas {
                id: body
                anchors.fill: parent
                renderTarget: Canvas.FramebufferObject
                renderStrategy: Canvas.Cooperative

                readonly property real washAlpha: 0.08 * root.motion.hoverProgress
                    + 0.07 * root.motion.pressProgress
                onWashAlphaChanged: requestPaint()
                readonly property color washColor: Appearance.colors.colOnPrimary

                property real morphT: root.span === "3x2" ? 0 : 1
                Behavior on morphT { SpanTravel {} }
                readonly property color bodyColor: Appearance.colors.colPrimary

                readonly property int barCount: 36
                readonly property bool visualizing: root.span === "2x2"
                    && Math.abs(morphT - 1) < 0.01 && root.isPlaying && root.visible
                property var levels: []
                property bool settlingLevels: false
                readonly property var cavaClaim: CavaRef { active: body.visualizing && !(GameMode.active && (Config.options?.gameMode?.pauseBackground ?? true)) }
                function stepLevels() {
                    const count = body.barCount;
                    const half = Math.floor(count / 2);
                    const targets = VisualizerBands.toLobes(
                        body.visualizing ? CavaService.values : [], half, CavaService.maxValue);
                    const next = [];
                    let moved = false;
                    for (let i = 0; i < half; i++) {
                        const current = i < body.levels.length ? body.levels[i] : 0;
                        const level = VisualizerBands.envelope(
                            current, targets[i], VisualizerBands.ATTACK, VisualizerBands.DECAY);
                        const settled = Math.abs(targets[i] - level) <= VisualizerBands.SETTLE_EPSILON
                            ? targets[i] : level;
                        if (settled !== current) moved = true;
                        next.push(settled);
                    }
                    body.settlingLevels = moved;
                    if (moved) { body.levels = next; body.requestPaint(); }
                }
                onVisualizingChanged: body.settlingLevels = true
                readonly property Timer levelTimer: Timer {
                    interval: 16
                    repeat: true
                    running: body.visible && (body.visualizing || body.settlingLevels) && !(GameMode.active && ((Config.options?.gameMode?.pauseBackground ?? true) || (Config.options?.gameMode?.disableAnimations ?? true)))
                    onTriggered: body.stepLevels()
                }

                function washOver(ctx) {
                    if (body.washAlpha <= 0.001) return;
                    ctx.fillStyle = Functions.ColorUtils.applyAlpha(
                        body.washColor, body.washAlpha);
                    ctx.fill();
                }

                onMorphTChanged: requestPaint()
                readonly property real phaseNow: root.ringPhase
                onPhaseNowChanged: if (root.ringWaveLevel > 0.001) requestPaint()
                readonly property real ringLevelNow: root.ringWaveLevel
                onRingLevelNowChanged: requestPaint()
                readonly property bool wavesNow: root.ringWaves
                onWavesNowChanged: requestPaint()
                onBodyColorChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onAvailableChanged: if (available) requestPaint()
                property var ringX: null
                property var ringY: null
                property var ringNX: null
                property var ringNY: null
                property string ringKey: ""
                function rebuildRing(N, w, h, dia) {
                    const key = `${w}|${h}|${dia}`;
                    if (key === body.ringKey && body.ringX) return;
                    body.ringKey = key;
                    const ring = MediaShapes.ringMeasuredAt(1, PathLength.measureCubics);
                    const cubics = ring.cubics, measure = ring.measure;
                    const bx = new Float64Array(N + 1), by = new Float64Array(N + 1);
                    const nx = new Float64Array(N + 1), ny = new Float64Array(N + 1);
                    for (let i = 0; i <= N; i++) {
                        const target = (i / N) * measure.total;
                        let index = 0;
                        while (index < cubics.length - 1 && measure.lengths[index + 1] < target) index++;
                        const span = measure.lengths[index + 1] - measure.lengths[index];
                        const tt = span > 0 ? (target - measure.lengths[index]) / span : 0;
                        const point = PathLength.pointOnCubic(cubics[index], tt);
                        bx[i] = w / 2 + point.x * dia; by[i] = h / 2 + point.y * dia;
                    }
                    for (let i = 0; i <= N; i++) {
                        const b = Math.max(0, i - 1), a = Math.min(N, i + 1);
                        let x = -(by[a] - by[b]), y = bx[a] - bx[b];
                        const len = Math.hypot(x, y) || 1;
                        nx[i] = x / len; ny[i] = y / len;
                    }
                    body.ringX = bx; body.ringY = by; body.ringNX = nx; body.ringNY = ny;
                }
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const waving2x1 = root.span === "2x1" && Math.abs(body.morphT - 1) < 0.01
                        && root.ringWaveLevel > 0.001;
                    if (waving2x1) {
                        const N = 160;
                        const stroke = 4;
                        const dia = Math.min(width, height) - stroke;
                        const amp = stroke * 0.6 * root.ringWaveLevel;
                        body.rebuildRing(N, width, height, dia);
                        const bx = body.ringX, by = body.ringY, nx = body.ringNX, ny = body.ringNY;
                        const k = 12 * 2 * Math.PI / N, phase = root.ringPhase;
                        ctx.beginPath();
                        for (let i = 0; i <= N; i++) {
                            const w = amp * Math.sin(k * i + phase);
                            const x = bx[i] + nx[i] * w, y = by[i] + ny[i] * w;
                            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                        }
                        ctx.closePath();
                        ctx.fillStyle = body.bodyColor;
                        ctx.fill();
                        body.washOver(ctx);
                        return;
                    }
                    if (root.span === "2x2") {
                        const cx = width / 2;
                        const cy = height / 2;
                        const side = Math.min(width, height);
                        const innerRadius = (side * 0.66) / 2 + 2;
                        const maxBarLength = (side / 2) - innerRadius - 3;
                        const barWidth = 4.0;
                        const N = body.barCount;
                        const halfN = Math.floor(N / 2);

                        // Baseline track ring around the center play disc
                        ctx.beginPath();
                        ctx.arc(cx, cy, innerRadius, 0, Math.PI * 2);
                        ctx.strokeStyle = Functions.ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.2);
                        ctx.lineWidth = 1.5;
                        ctx.stroke();

                        for (let i = 0; i < N; i++) {
                            const bandIdx = (i < halfN) ? i : (N - 1 - i);
                            const lvl = (bandIdx < body.levels.length) ? body.levels[bandIdx] : 0;
                            const barH = 3.5 + lvl * maxBarLength;
                            const angle = Math.PI / 2 + (i / N) * Math.PI * 2;
                            const cosA = Math.cos(angle);
                            const sinA = Math.sin(angle);

                            const x1 = cx + innerRadius * cosA;
                            const y1 = cy + innerRadius * sinA;
                            const x2 = cx + (innerRadius + barH) * cosA;
                            const y2 = cy + (innerRadius + barH) * sinA;

                            ctx.beginPath();
                            ctx.moveTo(x1, y1);
                            ctx.lineTo(x2, y2);
                            ctx.lineWidth = barWidth;
                            ctx.lineCap = "round";

                            const t = Math.max(0, Math.min(1, lvl));
                            const colHi = Appearance.colors.colPrimary;
                            const colLo = Appearance.colors.colPrimaryContainer;
                            ctx.strokeStyle = Qt.rgba(
                                colHi.r * t + colLo.r * (1 - t),
                                colHi.g * t + colLo.g * (1 - t),
                                colHi.b * t + colLo.b * (1 - t),
                                0.45 + 0.55 * t
                            );
                            ctx.stroke();
                        }
                        return;
                    }
                    const shape = MediaShapes.bodyAt(body.morphT);
                    if (!shape || !shape.cubics || shape.cubics.length === 0) return;
                    const spanX = Math.max(0.001, shape.maxX - shape.minX);
                    const spanY = Math.max(0.001, shape.maxY - shape.minY);
                    const s = Math.min(width / spanX, height / spanY);
                    ctx.save();
                    ctx.translate(width / 2 - (shape.minX + spanX / 2) * s,
                                  height / 2 - (shape.minY + spanY / 2) * s);
                    ctx.scale(s, s);
                    ctx.beginPath();
                    ctx.moveTo(shape.cubics[0].anchor0X, shape.cubics[0].anchor0Y);
                    for (const cubic of shape.cubics)
                        ctx.bezierCurveTo(cubic.control0X, cubic.control0Y,
                            cubic.control1X, cubic.control1Y, cubic.anchor1X, cubic.anchor1Y);
                    ctx.closePath();
                    ctx.fillStyle = body.bodyColor;
                    ctx.fill();
                    body.washOver(ctx);
                    ctx.restore();
                }
            }

            // Artwork circle clipped within cookie lobes (2x2)
            Item {
                id: artClip
                objectName: "playArtwork"
                anchors.centerIn: parent
                width: root.span === "2x2" ? playRoot.side * 0.66 : 0
                height: width
                Behavior on width { SpanTravel {} }
                visible: width > 1
                property bool artLoaded: false

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Appearance.colors.colOnPrimary
                }
                Canvas {
                    id: artCanvas
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    property string artSource: root.artUrl
                    onArtSourceChanged: {
                        artClip.artLoaded = false;
                        if (artSource !== "") loadImage(artSource);
                        requestPaint();
                    }
                    Component.onCompleted: if (artSource !== "") loadImage(artSource)
                    onImageLoaded: {
                        artClip.artLoaded = artSource !== "" && isImageLoaded(artSource);
                        requestPaint();
                    }
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (!artClip.artLoaded) return;
                        ctx.save();
                        ctx.beginPath();
                        ctx.arc(width / 2, height / 2, Math.min(width, height) / 2, 0, Math.PI * 2);
                        ctx.clip();
                        ctx.drawImage(artCanvas.artSource, 0, 0, width, height);
                        ctx.restore();
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Appearance.colors.colOnPrimary
                    opacity: !artClip.artLoaded ? 0 : (root.hoveredNow ? 0.55 : 0)
                    Behavior on opacity { animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this) }
                }
            }

            MaterialSymbol {
                anchors.centerIn: parent
                visible: !artClip.visible || !artClip.artLoaded || root.hoveredNow
                text: root.isPlaying ? "pause" : "play_arrow"
                iconSize: root.span === "3x2" ? 40 : root.span === "2x2" ? 34
                    : root.span === "1x1" ? 22 : 30
                fill: (root.span === "1x1" || root.span === "2x2") ? 1 : 0
                color: hitArea.pressed
                    ? Functions.ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.7)
                    : (root.span === "2x2" ? Appearance.colors.colPrimary : Appearance.colors.colOnPrimary)
                Behavior on color { ColorAnimation { duration: 100 } }
            }
        }
    }

    readonly property bool hoveredNow: hoverTracker.hovered || root.coveredHover
    HoverHandler { id: hoverTracker }
    MouseArea {
        id: hitArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { root.activated(); root.trigger(); }
    }
}
