pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import Quickshell.Services.Mpris
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item {
    id: root

    implicitWidth: 700
    implicitHeight: 400

    readonly property bool hasMedia: MprisController.activePlayer !== null && (MprisController.activePlayer?.trackTitle?.length > 0 || MprisController.isPlaying)
    readonly property var activePlayer: MprisController.activePlayer

    function formatTime(seconds, forceHours = false) {
        if (!seconds || isNaN(seconds) || seconds < 0) return forceHours ? "0:00:00" : "0:00";
        const totalSec = Math.floor(seconds);
        const h = Math.floor(totalSec / 3600);
        const m = Math.floor((totalSec % 3600) / 60);
        const s = totalSec % 60;
        const padS = s < 10 ? '0' + s : s;
        if (h > 0 || forceHours) {
            const padM = m < 10 ? '0' + m : m;
            return `${h}:${padM}:${padS}`;
        }
        return `${m}:${padS}`;
    }

    // Empty state when nothing is playing
    Item {
        anchors.fill: parent
        visible: !root.hasMedia

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 12

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                width: 90
                height: 90
                radius: 45
                color: Appearance.colors.colLayer1
                border.width: 1
                border.color: Appearance.colors.colLayer0Border

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "music_off"
                    iconSize: 44
                    color: Appearance.colors.colSubtext
                }
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Translation.tr("No media playing")
                font.pixelSize: Appearance.font.pixelSize.large
                font.weight: Font.Bold
                color: Appearance.colors.colOnLayer0
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Translation.tr("Start playing music or video to see controls and visualizer")
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
            }
        }
    }

    // Active Media State
    RowLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 28
        visible: root.hasMedia

        // Left Side: Album Art + Radial Ring Visualizer
        Item {
            id: visualizerContainer
            Layout.preferredWidth: 230
            Layout.preferredHeight: 230
            Layout.alignment: Qt.AlignVCenter

            readonly property int barCount: 36
            readonly property bool visualizing: root.visible && MprisController.isPlaying
            property var levels: []
            property bool settlingLevels: false
            property real wavePhase: 0

            CavaRef {
                id: cavaClaim
                active: root.visible && (MprisController.isPlaying || (root.activePlayer && root.activePlayer.playbackState === MprisPlaybackState.Playing))
            }

            readonly property real avgLevel: {
                if (!levels || levels.length === 0) return 0;
                let sum = 0;
                for (let i = 0; i < levels.length; i++) sum += levels[i];
                return sum / levels.length;
            }

            function toLobes(values, lobes, maxValue) {
                const result = [];
                if (lobes <= 0) return result;
                const scale = maxValue > 0 ? maxValue : 1000;
                const count = values ? values.length : 0;
                for (let lobe = 0; lobe < lobes; lobe++) {
                    if (count === 0) {
                        result.push(0);
                        continue;
                    }
                    const start = Math.floor(lobe * count / lobes);
                    const end = Math.floor((lobe + 1) * count / lobes);
                    let sum = 0;
                    let samples = 0;
                    for (let i = start; i < end && i < count; i++) {
                        sum += values[i];
                        samples++;
                    }
                    const value = samples > 0 ? sum / samples : values[Math.min(start, count - 1)];
                    result.push(Math.max(0, Math.min(1.0, value / scale)));
                }
                return result;
            }

            function envelope(current, target, attack, decay) {
                const from = isFinite(current) ? current : 0;
                const to = isFinite(target) ? target : 0;
                return from + (to - from) * (to > from ? attack : decay);
            }

            function stepLevels() {
                const isPlaying = MprisController.isPlaying;
                if (isPlaying) {
                    visualizerContainer.wavePhase = (visualizerContainer.wavePhase + 0.08) % (Math.PI * 200);
                }
                const count = visualizerContainer.barCount;
                const half = Math.floor(count / 2);
                const cavaVals = (visualizerContainer.visualizing && CavaService.values) ? CavaService.values : [];
                const targets = visualizerContainer.toLobes(cavaVals, half, CavaService.maxValue);

                const next = [];
                let moved = false;
                const phase = visualizerContainer.wavePhase;

                for (let i = 0; i < count; i++) {
                    const lobeIdx = i < half ? i : (count - 1 - i);
                    const cavaLvl = (targets && lobeIdx < targets.length) ? targets[lobeIdx] : 0;

                    let targetLvl = 0;
                    if (isPlaying) {
                        // Organic traveling pulse wave and beat dynamics
                        const angle = (i / count) * 2 * Math.PI;
                        const w1 = Math.sin(angle * 2.0 + phase);
                        const w2 = Math.cos(angle * 3.0 - phase * 1.3);
                        const beat = Math.abs(Math.sin(phase * 1.6));
                        const waveComponent = 0.20 + 0.35 * (w1 * 0.5 + 0.5) + 0.20 * (w2 * 0.5 + 0.5) + 0.15 * beat;

                        // Modulated by live cava audio frequency spectrum
                        targetLvl = Math.max(cavaLvl * 1.6, waveComponent * 0.7 + cavaLvl * 0.7);
                        targetLvl = Math.min(1.0, Math.max(0, targetLvl));
                    }

                    const current = i < visualizerContainer.levels.length ? visualizerContainer.levels[i] : 0;
                    const level = visualizerContainer.envelope(current, targetLvl, 0.65, 0.14);
                    const settled = Math.abs(targetLvl - level) <= 0.002 ? targetLvl : level;
                    if (Math.abs(settled - current) > 0.001) moved = true;
                    next.push(settled);
                }

                visualizerContainer.settlingLevels = moved || isPlaying;
                visualizerContainer.levels = next;
                ringCanvas.requestPaint();
            }

            onVisualizingChanged: visualizerContainer.settlingLevels = true

            Timer {
                interval: 16
                repeat: true
                running: root.visible && (MprisController.isPlaying || visualizerContainer.settlingLevels)
                onTriggered: visualizerContainer.stepLevels()
            }

            // Radial Ring Visualizer Canvas
            Canvas {
                id: ringCanvas
                anchors.fill: parent
                Component.onCompleted: requestPaint()
                Connections {
                    target: root
                    function onVisibleChanged() {
                        if (root.visible) ringCanvas.requestPaint();
                    }
                }

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    const cx = width / 2;
                    const cy = height / 2;
                    const baseRadius = 74;
                    const maxBarHeight = 36;
                    const count = visualizerContainer.barCount;
                    const levels = visualizerContainer.levels;
                    const isPlaying = MprisController.isPlaying;

                    // Subtle background track ring around the disc
                    ctx.beginPath();
                    ctx.arc(cx, cy, baseRadius + 2, 0, Math.PI * 2);
                    ctx.strokeStyle = ColorUtils.applyAlpha(Appearance.colors.colPrimary, isPlaying ? 0.22 : 0.10);
                    ctx.lineWidth = 1.5;
                    ctx.stroke();

                    ctx.lineWidth = 4.2;
                    ctx.lineCap = "round";

                    for (let i = 0; i < count; i++) {
                        const lvl = (levels && i < levels.length) ? (levels[i] || 0) : 0;
                        const angle = (i / count) * 2 * Math.PI - Math.PI / 2;
                        const barLen = Math.max(6, lvl * maxBarHeight);

                        const rInner = baseRadius + 4;
                        const rOuter = rInner + barLen;

                        const cosA = Math.cos(angle);
                        const sinA = Math.sin(angle);

                        const x1 = cx + rInner * cosA;
                        const y1 = cy + rInner * sinA;
                        const x2 = cx + rOuter * cosA;
                        const y2 = cy + rOuter * sinA;

                        if (isPlaying) {
                            const t = Math.max(0, Math.min(1, lvl));
                            const colHi = Appearance.colors.colPrimary;
                            const colLo = Appearance.colors.colPrimaryContainer;
                            ctx.strokeStyle = Qt.rgba(
                                colHi.r * t + colLo.r * (1 - t),
                                colHi.g * t + colLo.g * (1 - t),
                                colHi.b * t + colLo.b * (1 - t),
                                0.55 + 0.45 * t
                            );
                        } else {
                            ctx.strokeStyle = ColorUtils.applyAlpha(Appearance.colors.colSubtext, 0.35);
                        }

                        ctx.beginPath();
                        ctx.moveTo(x1, y1);
                        ctx.lineTo(x2, y2);
                        ctx.stroke();
                    }
                }
            }

            // Circular Album Art Disc (with beat pulse scale)
            Rectangle {
                id: albumArtDisc
                anchors.centerIn: parent
                width: 140
                height: 140
                radius: 70
                scale: 1.0 + (MprisController.isPlaying ? (0.025 * Math.abs(Math.sin(visualizerContainer.wavePhase * 1.6)) + Math.min(0.045, visualizerContainer.avgLevel * 0.10)) : 0)
                Behavior on scale {
                    NumberAnimation { duration: 60 }
                }
                color: Appearance.colors.colLayer2
                border.width: 2
                border.color: MprisController.isPlaying ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border
                Behavior on border.color {
                    ColorAnimation { duration: 200 }
                }
                clip: true

                Item {
                    id: albumArtClip
                    anchors.fill: parent
                    anchors.margins: albumArtDisc.border.width
                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: albumArtClip.width
                            height: albumArtClip.height
                            radius: width / 2
                        }
                    }

                    Image {
                        id: albumArtImg
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        source: root.activePlayer?.trackArtUrl ?? ""
                        visible: status === Image.Ready
                    }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        visible: !albumArtImg.visible
                        text: "album"
                        iconSize: 72
                        color: Appearance.colors.colSubtext
                    }
                }
            }
        }

        // Right Side: Details, Player Chip, Slider & Controls
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 12

            // Top Row: Player Chip
            RowLayout {
                Layout.fillWidth: true

                ButtonMouseArea {
                    id: playerChip
                    implicitWidth: chipRow.implicitWidth + 18
                    implicitHeight: 28
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const players = MprisController.players;
                        if (players.length > 1) {
                            const curIdx = players.indexOf(root.activePlayer);
                            MprisController.activePlayer = players[(curIdx + 1) % players.length];
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Appearance.rounding.full
                        color: playerChip.hovered ? Appearance.colors.colSecondaryContainerHover : Appearance.colors.colSecondaryContainer
                        border.width: 1
                        border.color: Appearance.colors.colLayer0Border

                        RowLayout {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 5

                            MaterialSymbol {
                                text: "graphic_eq"
                                iconSize: Appearance.font.pixelSize.smaller
                                color: Appearance.m3colors.m3onSecondaryContainer
                            }

                            StyledText {
                                text: root.activePlayer?.identity || Translation.tr("Media Player")
                                font.pixelSize: Appearance.font.pixelSize.smaller * 0.95
                                font.weight: Font.Medium
                                color: Appearance.m3colors.m3onSecondaryContainer
                            }

                            MaterialSymbol {
                                visible: MprisController.players.length > 1
                                text: "swap_horiz"
                                iconSize: Appearance.font.pixelSize.smaller * 0.9
                                color: Appearance.m3colors.m3onSecondaryContainer
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }

            // Track Title, Artist, Album
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                StyledText {
                    Layout.fillWidth: true
                    text: StringUtils.cleanMusicTitle(root.activePlayer?.trackTitle) || Translation.tr("Unknown Title")
                    font.pixelSize: Appearance.font.pixelSize.large * 1.15
                    font.weight: Font.Bold
                    color: Appearance.colors.colOnLayer0
                    maximumLineCount: 1
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.activePlayer?.trackArtist || Translation.tr("Unknown Artist")
                    font.pixelSize: Appearance.font.pixelSize.normal
                    color: Appearance.colors.colSubtext
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    visible: (root.activePlayer?.trackAlbum ?? "") !== ""
                    text: root.activePlayer?.trackAlbum || ""
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                    opacity: 0.8
                    elide: Text.ElideRight
                }
            }

            // Seekable Progress Slider
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                Item {
                    id: progressTrack
                    Layout.fillWidth: true
                    height: 16

                    readonly property real curPos: root.activePlayer?.position ?? 0
                    readonly property real trackLen: Math.max(1, root.activePlayer?.length ?? 1)
                    readonly property real progressFrac: Math.max(0, Math.min(1, curPos / trackLen))

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width
                        height: 5
                        radius: 2.5
                        color: Appearance.colors.colLayer2

                        Rectangle {
                            height: parent.height
                            width: parent.width * progressTrack.progressFrac
                            radius: 2.5
                            color: Appearance.colors.colPrimary
                        }
                    }

                    // Seek thumb
                    Rectangle {
                        y: (parent.height - height) / 2
                        x: Math.min(parent.width - width, Math.max(0, parent.width * progressTrack.progressFrac - width / 2))
                        width: 12
                        height: 12
                        radius: 6
                        color: Appearance.colors.colPrimary
                        visible: seekMouseArea.hovered || seekMouseArea.pressed
                    }

                    MouseArea {
                        id: seekMouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (root.activePlayer && root.activePlayer.canSeek && progressTrack.trackLen > 0) {
                                const targetSec = (mouse.x / width) * progressTrack.trackLen;
                                root.activePlayer.position = targetSec;
                            }
                        }
                    }
                }

                // Time labels
                RowLayout {
                    Layout.fillWidth: true
                    readonly property bool showHours: (root.activePlayer?.length ?? 0) >= 3600 || (root.activePlayer?.position ?? 0) >= 3600
                    StyledText {
                        text: root.formatTime(root.activePlayer?.position, parent.showHours)
                        font.pixelSize: Appearance.font.pixelSize.smaller * 0.9
                        color: Appearance.colors.colSubtext
                    }
                    Item { Layout.fillWidth: true }
                    StyledText {
                        text: root.formatTime(root.activePlayer?.length, parent.showHours)
                        font.pixelSize: Appearance.font.pixelSize.smaller * 0.9
                        color: Appearance.colors.colSubtext
                    }
                }
            }

            // Transport Controls
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Item { Layout.fillWidth: true }

                // Shuffle
                ButtonMouseArea {
                    implicitWidth: 38
                    implicitHeight: 38
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.activePlayer?.shuffle !== undefined)
                            root.activePlayer.shuffle = !root.activePlayer.shuffle;
                    }
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "shuffle"
                        iconSize: Appearance.font.pixelSize.normal
                        color: (root.activePlayer?.shuffle ?? false) ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                    }
                }

                // Previous
                ButtonMouseArea {
                    implicitWidth: 42
                    implicitHeight: 42
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activePlayer?.previous()
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "skip_previous"
                        iconSize: Appearance.font.pixelSize.large
                        color: parent.hovered ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer0
                    }
                }

                // Play / Pause
                ButtonMouseArea {
                    implicitWidth: 54
                    implicitHeight: 54
                    cursorShape: Qt.PointingHandCursor
                    onClicked: MprisController.togglePlaying()

                    Rectangle {
                        anchors.fill: parent
                        radius: 27
                        color: parent.hovered ? Appearance.colors.colPrimaryHover : Appearance.colors.colPrimary
                    }
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: MprisController.isPlaying ? "pause" : "play_arrow"
                        iconSize: Appearance.font.pixelSize.huge * 0.8
                        color: Appearance.colors.colOnPrimary
                    }
                }

                // Next
                ButtonMouseArea {
                    implicitWidth: 42
                    implicitHeight: 42
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activePlayer?.next()
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "skip_next"
                        iconSize: Appearance.font.pixelSize.large
                        color: parent.hovered ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer0
                    }
                }

                // Loop
                ButtonMouseArea {
                    implicitWidth: 38
                    implicitHeight: 38
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.activePlayer?.loopStatus !== undefined) {
                            const nextStatus = root.activePlayer.loopStatus === "None" ? "Track" : (root.activePlayer.loopStatus === "Track" ? "Playlist" : "None");
                            root.activePlayer.loopStatus = nextStatus;
                        }
                    }
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: (root.activePlayer?.loopStatus === "Track") ? "repeat_one" : "repeat"
                        iconSize: Appearance.font.pixelSize.normal
                        color: (root.activePlayer?.loopStatus && root.activePlayer.loopStatus !== "None") ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                    }
                }

                Item { Layout.fillWidth: true }
            }
        }

        // Right side: Bongo Cat
        BongoCat {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 140
            Layout.preferredHeight: 80
        }
    }
}
