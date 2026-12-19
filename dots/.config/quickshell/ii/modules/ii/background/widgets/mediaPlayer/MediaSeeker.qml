// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/bundled/nandoroid-media/MediaSeeker.qml
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

import QtQuick
import qs.modules.common
import qs.modules.common.functions as Functions
import qs.services
import qs.modules.ii.background.widgets
import "media_shapes.js" as MediaShapes
import "path-length.js" as PathLength

Item {
    id: root

    property string span: "3x2"
    property real progress: 0
    property bool playing: false

    property real bend: (root.span === "3x2" || root.span === "1x1") ? 0 : 1
    Behavior on bend { SpanTravel {} }
    property real ringT: root.span === "2x1" ? 1 : 0
    property real onBody: root.span === "2x2" ? 1 : 0
    Behavior on onBody { SpanFade {} }
    Behavior on ringT { SpanTravel {} }

    property real phase: 0
    property bool behindSpecial: false
    readonly property bool waves: root.playing && root.span !== "2x2" && !root.behindSpecial
    property real waveLevel: root.waves ? 1 : 0
    Behavior on waveLevel { NumberAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Appearance.animationCurves.expressiveEffects } }
    FrameAnimation {
        running: root.visible && root.opacity > 0 && root.waveLevel > 0.001 && !(GameMode.active && ((Config.options?.gameMode?.pauseBackground ?? true) || (Config.options?.gameMode?.disableAnimations ?? true)))
        onTriggered: { root.phase += frameTime * 2.5; canvas.requestPaint(); }
    }

    property real shownProgress: root.progress
    Behavior on shownProgress { NumberAnimation { duration: 700 } }

    readonly property real lineWidthPx: 4

    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t,
                       a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t);
    }

    function baselinePoints(sampleCount) {
        const N = sampleCount || 160;
        const stroke = root.lineWidthPx;
        const pad = stroke;
        const cx = width / 2, cy = height / 2;
        const dia = Math.min(width, height) - stroke;
        const ring = MediaShapes.ringMeasuredAt(root.ringT, PathLength.measureCubics);
        const cubics = ring.cubics;
        const measure = ring.measure;
        const out = [];
        for (let i = 0; i <= N; i++) {
            const u = i / N;
            const line = { x: pad + u * (width - 2 * pad), y: cy };
            if (root.bend <= 0.0001) { out.push(line); continue; }
            const target = u * measure.total;
            let index = 0;
            while (index < cubics.length - 1 && measure.lengths[index + 1] < target) index++;
            const span = measure.lengths[index + 1] - measure.lengths[index];
            const t = span > 0 ? (target - measure.lengths[index]) / span : 0;
            const point = PathLength.pointOnCubic(cubics[index], t);
            const ringPoint = { x: cx + point.x * dia, y: cy + point.y * dia };
            out.push({ x: line.x + (ringPoint.x - line.x) * root.bend,
                       y: line.y + (ringPoint.y - line.y) * root.bend });
        }
        return out;
    }

    function strokeDistance(x, y) {
        const pts = root.baselinePoints(96);
        let best = Infinity;
        for (const p of pts) {
            const d = Math.hypot(p.x - x, p.y - y);
            if (d < best) best = d;
        }
        return best;
    }

    signal sought(real fraction)

    Canvas {
        id: canvas
        anchors.fill: parent
        renderTarget: Canvas.FramebufferObject
        renderStrategy: Canvas.Cooperative

        readonly property real bendNow: root.bend
        readonly property real waveLevelNow: root.waveLevel
        onWaveLevelNowChanged: requestPaint()
        readonly property real ringNow: root.ringT
        readonly property real progressNow: Math.max(0, Math.min(1, root.shownProgress))
        readonly property color arcColor: root.mix(Appearance.colors.colPrimary, Appearance.colors.colOnPrimary, root.onBody)
        readonly property color trackColor: root.mix(
            Functions.ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.25),
            Functions.ColorUtils.applyAlpha(Appearance.colors.colOnPrimary, 0.3), root.onBody)
        readonly property bool playingNow: root.playing
        readonly property string spanNow: root.span
        onSpanNowChanged: requestPaint()

        onBendNowChanged: requestPaint()
        onRingNowChanged: requestPaint()
        onProgressNowChanged: requestPaint()
        onArcColorChanged: requestPaint()
        onTrackColorChanged: requestPaint()
        onPlayingNowChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        property var baseX: null
        property var baseY: null
        property var normX: null
        property var normY: null
        property string baseKey: ""
        function rebuildBase(N) {
            const key = `${width}|${height}|${root.bend}|${root.ringT}|${root.lineWidthPx}`;
            if (key === canvas.baseKey && canvas.baseX) return;
            canvas.baseKey = key;
            const base = root.baselinePoints(N);
            const bx = new Float64Array(N + 1), by = new Float64Array(N + 1);
            const nx = new Float64Array(N + 1), ny = new Float64Array(N + 1);
            for (let i = 0; i <= N; i++) { bx[i] = base[i].x; by[i] = base[i].y; }
            for (let i = 0; i <= N; i++) {
                const b = Math.max(0, i - 1), a = Math.min(N, i + 1);
                let x = -(by[a] - by[b]), y = bx[a] - bx[b];
                const len = Math.hypot(x, y) || 1;
                nx[i] = x / len; ny[i] = y / len;
            }
            canvas.baseX = bx; canvas.baseY = by; canvas.normX = nx; canvas.normY = ny;
        }
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const N = 160;
            const stroke = root.lineWidthPx;
            canvas.rebuildBase(N);
            const bx = canvas.baseX, by = canvas.baseY, nx = canvas.normX, ny = canvas.normY;
            const freq = Math.round(6 + (12 - 6) * canvas.bendNow);
            const amp = stroke * 0.6 * root.waveLevel;
            const phase = root.phase, k = freq * 2 * Math.PI / N;
            const split = Math.round(canvas.progressNow * N);

            const taper = 8;
            function waveAt(i) {
                if (i >= split) return 0;
                if (i >= split - taper) return (split - i) / taper;
                return 1;
            }
            function px(i) { return bx[i] + nx[i] * amp * waveAt(i) * Math.sin(k * i + phase); }
            function py(i) { return by[i] + ny[i] * amp * waveAt(i) * Math.sin(k * i + phase); }
            function strokeRun(from, to, colour) {
                if (to <= from) return;
                ctx.beginPath();
                ctx.moveTo(px(from), py(from));
                for (let i = from + 1; i <= to; i++) ctx.lineTo(px(i), py(i));
                ctx.strokeStyle = colour;
                ctx.lineWidth = stroke;
                ctx.lineCap = "round";
                ctx.lineJoin = "round";
                ctx.stroke();
            }
            strokeRun(split, N, canvas.trackColor);
            strokeRun(0, split, canvas.arcColor);

            if (canvas.bendNow < 1) {
                const at = Math.min(split, N);
                const half = 7;
                ctx.beginPath();
                ctx.globalAlpha = 1 - canvas.bendNow;
                ctx.moveTo(px(at) - nx[at] * half, py(at) - ny[at] * half);
                ctx.lineTo(px(at) + nx[at] * half, py(at) + ny[at] * half);
                ctx.strokeStyle = Appearance.colors.colPrimary;
                ctx.lineWidth = 4;
                ctx.lineCap = "round";
                ctx.stroke();
                ctx.globalAlpha = 1;
            }
        }
    }

    property var playItem: null
    readonly property bool seekAreaContainsMouse: seekArea.containsMouse
    readonly property bool hoveringPlay: seekArea.containsMouse && root.playItem
        && root.playItem.visible && (function () {
            const point = seekArea.mapToItem(root.playItem, seekArea.mouseX, seekArea.mouseY);
            return point.x >= 0 && point.y >= 0
                && point.x < root.playItem.width && point.y < root.playItem.height;
        })()

    MouseArea {
        id: seekArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: containsMouse
            && (root.strokeDistance(mouseX, mouseY) <= root.lineWidthPx * 2.5
                || root.hoveringPlay)
            ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: mouse => {
            if (root.strokeDistance(mouse.x, mouse.y) > root.lineWidthPx * 2.5) {
                mouse.accepted = false;
                return;
            }
            root.seekTo(mouse);
        }
        onPositionChanged: mouse => { if (pressed) root.seekTo(mouse); }
    }

    function seekTo(mouse) {
        let u;
        if (root.bend < 0.5) {
            u = Math.max(0, Math.min(1, (mouse.x - root.lineWidthPx) / (width - 2 * root.lineWidthPx)));
        } else {
            u = (Math.atan2(mouse.y - height / 2, mouse.x - width / 2) + Math.PI / 2) / (2 * Math.PI);
            if (u < 0) u += 1;
        }
        root.sought(u);
        const player = MprisController.activePlayer;
        if (player && player.canSeek)
            player.position = u * player.length;
    }
}
