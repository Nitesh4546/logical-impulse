pragma ComponentBehavior: Bound

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/bundled/visualizer/Widget.qml
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: GPL-3.0

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import "../../../../common/functions/cavaBands.js" as CavaBands

Item {
    id: root

    // Monitor information passed from Background.qml
    property real screenWidth: Screen.width
    property real screenHeight: Screen.height
    property string screenName: ""

    // Reference to Hyprland monitor to detect special workspace
    readonly property var monitor: Hyprland.monitorFor(root.screenName ? Quickshell.screens.find(s => s.name === root.screenName) : null)
    readonly property bool behindSpecial: monitor?.specialWorkspace != null && (monitor?.specialWorkspace?.id !== 0)

    // Visualizer is visible on the desktop only when not locked and not behind a special workspace
    visible: !root.behindSpecial && !GlobalStates.screenLocked

    // Consumers hold a claim on CavaService only while visible and allowed in game mode
    CavaRef {
        active: root.visible && (!GameMode.active || (Config.options?.gameMode?.showVisualizer ?? false) || !(Config.options?.gameMode?.pauseBackground ?? true))
    }

    readonly property var configEntry: Config.options.background.widgets.visualizer
    property real barWidth: configEntry?.barWidth ?? 4
    property real barSpacing: configEntry?.barSpacing ?? 4
    property real maxBarHeight: configEntry?.maxBarHeight ?? 180
    readonly property real maxVisualizerValue: CavaService.maxValue
    property real smoothingFactor: 0.35

    implicitWidth: Math.max(1, root.screenWidth)
    implicitHeight: root.maxBarHeight + 20
    width: implicitWidth
    height: implicitHeight

    readonly property list<real> points: CavaService.values
    readonly property int barCount: Math.max(1, Math.floor(root.screenWidth / (barWidth + barSpacing)))
    property var displayed: []

    // 32-step color palette by intensity from PrimaryContainer to Primary
    readonly property var palette: {
        const hi = Appearance.colors.colPrimary;
        const lo = Appearance.colors.colPrimaryContainer;
        const out = [];
        for (let i = 0; i < 32; i++) {
            const t = i / 31;
            out.push(Qt.rgba(hi.r * t + lo.r * (1 - t), hi.g * t + lo.g * (1 - t), hi.b * t + lo.b * (1 - t), 1));
        }
        return out;
    }

    readonly property var smoothedPoints: {
        let count = barCount;
        let mapped = CavaBands.resample(root.points, count);

        let smoothed = new Array(count);
        let sW = 0.2;
        for (let j = 0; j < count; j++) {
            let p = mapped[Math.max(0, j - 1)];
            let n = mapped[Math.min(count - 1, j + 1)];
            smoothed[j] = (p * sW) + (mapped[j] * (1.0 - 2 * sW)) + (n * sW);
        }
        return smoothed;
    }

    property real activityOpacity: 0
    Behavior on activityOpacity {
        NumberAnimation { duration: 500; easing.type: Easing.OutCubic }
    }

    Timer {
        id: silenceTimer
        interval: 1000
        onTriggered: root.activityOpacity = 0
    }

    onPointsChanged: {
        if (points.some(p => p > 0)) {
            root.activityOpacity = 1.0;
            silenceTimer.restart();
        }
        const target = root.smoothedPoints;
        const count = target.length;
        const prev = root.displayed;
        const next = new Array(count);
        const k = root.smoothingFactor;
        for (let j = 0; j < count; j++) {
            const was = prev[j] ?? 0;
            next[j] = was + (target[j] - was) * k;
        }
        root.displayed = next;
    }

    Row {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: root.barSpacing
        opacity: root.activityOpacity

        Behavior on opacity {
            NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
        }

        Repeater {
            model: root.barCount
            Rectangle {
                required property int index
                width: root.barWidth
                property real pointValue: {
                    const v = root.displayed[index] ?? 0;
                    if (v <= 0) return root.barWidth;
                    // Continuous compression: strictly preserves all individual spike tips without any flat tabletop clipping
                    const ratio = v / root.maxVisualizerValue;
                    const compressed = ratio / (1.0 + 0.25 * ratio);
                    return Math.max(root.barWidth, compressed * (root.maxBarHeight * 0.95));
                }
                height: pointValue
                topLeftRadius: root.barWidth / 2
                topRightRadius: root.barWidth / 2
                anchors.bottom: parent.bottom

                color: root.palette[Math.min(root.palette.length - 1,
                    Math.round((pointValue / root.maxBarHeight) * (root.palette.length - 1)))]
            }
        }
    }
}
