pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common

Item {
    id: root

    required property Item capsuleCard
    property bool vertical: false

    anchors.fill: parent
    z: 1.5 // Between capsuleCard background (z: 1) and contents (z: 2)
    clip: true

    readonly property var pulseConfig: Config.options?.bar?.island?.pulse ?? ({})
    readonly property real intensity: pulseConfig?.intensity ?? 60
    readonly property real baseIntensity: (intensity / 100.0)
    readonly property bool reduceMotion: pulseConfig?.reduceMotion ?? false

    // State detections
    readonly property bool isMediaPlaying: MprisController.isPlaying && (pulseConfig?.triggers?.media ?? true)
    readonly property bool isRecording: (GlobalStates.recording ?? false) && (pulseConfig?.triggers?.recording ?? true)
    readonly property bool isTimerRunning: TimerService.pomodoroRunning && (pulseConfig?.triggers?.timer ?? true)
    readonly property bool isPanelOpen: GlobalStates.islandOpen

    // Cava gating: strictly active only when media is playing, island panel is closed, and innerWave is enabled
    readonly property bool needCava: isMediaPlaying && !isPanelOpen && (pulseConfig?.innerWave ?? true) && (pulseConfig?.enable ?? false)

    onNeedCavaChanged: {
        if (needCava) {
            CavaService.refCount++;
        } else {
            CavaService.refCount = Math.max(0, CavaService.refCount - 1);
        }
    }

    Component.onCompleted: {
        if (needCava) {
            CavaService.refCount++;
        }
    }

    Component.onDestruction: {
        if (needCava) {
            CavaService.refCount = Math.max(0, CavaService.refCount - 1);
        }
    }

    // Audio level calculation from CavaService
    readonly property real audioLevel: {
        if (!needCava || CavaService.values.length === 0) return 0.0;
        const vals = CavaService.values;
        const count = Math.min(16, vals.length);
        let sum = 0;
        for (let i = 0; i < count; ++i) sum += vals[i];
        const avg = sum / count;
        return Math.min(1.0, Math.max(0.0, avg / 700.0));
    }

    // Smooth entry/exit opacity
    opacity: isPanelOpen ? 0.0 : 1.0
    Behavior on opacity {
        NumberAnimation { duration: Appearance.animation.elementMoveFast.duration }
    }

    // 1. One-shot pulse glow for notifications / preview
    Rectangle {
        id: oneShotGlow
        anchors.fill: parent
        radius: root.capsuleCard ? root.capsuleCard.radius : 20
        color: Appearance.colors.colPrimary
        opacity: 0.0
    }

    SequentialAnimation {
        id: oneShotPulseAnim
        NumberAnimation {
            target: oneShotGlow
            property: "opacity"
            from: 0.0
            to: 0.32 * root.baseIntensity
            duration: 160
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: oneShotGlow
            property: "opacity"
            to: 0.08 * root.baseIntensity
            duration: 140
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: oneShotGlow
            property: "opacity"
            to: 0.28 * root.baseIntensity
            duration: 160
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: oneShotGlow
            property: "opacity"
            to: 0.0
            duration: 320
            easing.type: Easing.InOutQuad
        }
    }

    // Subtle scale bump on island pill card
    SequentialAnimation {
        id: scaleBumpAnim
        running: false
        NumberAnimation {
            target: root.capsuleCard
            property: "scale"
            to: 1.032
            duration: 130
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root.capsuleCard
            property: "scale"
            to: 1.0
            duration: 200
            easing.type: Easing.InOutQuad
        }
    }

    function triggerPulse(colorVal) {
        if (!pulseConfig?.enable || !(pulseConfig?.innerWave ?? true)) return;
        if (colorVal) oneShotGlow.color = colorVal;
        console.log("[IslandPulse] Inner wave pulse triggered with color:", colorVal);
        oneShotPulseAnim.restart();
        if (!root.reduceMotion) scaleBumpAnim.restart();
    }

    Connections {
        target: GlobalStates
        function onIslandPulse(triggerType, pulseColor) {
            root.triggerPulse(pulseColor);
        }
    }

    // 2. Continuous Recording breathing glow (Red)
    Rectangle {
        id: recordingGlow
        anchors.fill: parent
        radius: root.capsuleCard ? root.capsuleCard.radius : 20
        color: Appearance.colors.colError
        visible: root.isRecording && !root.isPanelOpen
        opacity: 0.0

        SequentialAnimation on opacity {
            running: recordingGlow.visible && !Appearance.disableAnimations
            loops: Animation.Infinite
            NumberAnimation {
                to: 0.30 * root.baseIntensity
                duration: 900
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                to: 0.06 * root.baseIntensity
                duration: 900
                easing.type: Easing.InOutSine
            }
        }
    }

    // 3. Continuous Timer breathing glow (Tertiary)
    Rectangle {
        id: timerGlow
        anchors.fill: parent
        radius: root.capsuleCard ? root.capsuleCard.radius : 20
        color: Appearance.colors.colTertiary
        visible: root.isTimerRunning && !root.isRecording && !root.isPanelOpen
        opacity: 0.0

        SequentialAnimation on opacity {
            running: timerGlow.visible && !Appearance.disableAnimations
            loops: Animation.Infinite
            NumberAnimation {
                to: 0.25 * root.baseIntensity
                duration: 1200
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                to: 0.05 * root.baseIntensity
                duration: 1200
                easing.type: Easing.InOutSine
            }
        }
    }

    // 4. Media Audio-Reactive Wave
    Rectangle {
        id: mediaWaveGlow
        anchors.fill: parent
        radius: root.capsuleCard ? root.capsuleCard.radius : 20
        color: Appearance.colors.colPrimary
        visible: root.isMediaPlaying && !root.isRecording && !root.isTimerRunning && !root.isPanelOpen
        opacity: Math.max(0.04, root.audioLevel * 0.28 * root.baseIntensity)

        Behavior on opacity {
            NumberAnimation { duration: 80 }
        }
    }
}

