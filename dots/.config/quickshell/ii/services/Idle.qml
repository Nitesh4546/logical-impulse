pragma Singleton
import qs.modules.common
import qs.services
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

/**
 * A nice wrapper for date and time strings.
 */
Singleton {
    id: root

    property alias inhibit: idleInhibitor.enabled
    inhibit: false

    Connections {
        target: Persistent
        function onReadyChanged() {
            if (!Persistent.isNewHyprlandInstance) {
                root.inhibit = Persistent.states.idle.inhibit;
            } else {
                Persistent.states.idle.inhibit = root.inhibit;
            }
        }
    }

    function toggleInhibit(active = null) {
        if (active !== null) {
            root.inhibit = active;
        } else {
            root.inhibit = !root.inhibit;
        }
        Persistent.states.idle.inhibit = root.inhibit;
    }

    function applyHypridle() {
        if (!Config.ready) return;
        applyTimer.restart();
    }

    readonly property bool _isPluggedIn: Battery.available ? Battery.isPluggedIn : true
    on_IsPluggedInChanged: root.applyHypridle()

    Timer {
        id: applyTimer
        interval: 350
        repeat: false
        onTriggered: {
            const mode = root._isPluggedIn ? "ac" : "battery";
            applyProc.command = [
                "python3",
                Quickshell.shellPath("scripts/hyprland/apply_hypridle.py"),
                mode
            ];
            applyProc.running = false;
            applyProc.running = true;
        }
    }

    Process {
        id: applyProc
        running: false
    }

    Connections {
        target: Config.options?.idle ?? null
        ignoreUnknownSignals: true
        function onEnableChanged() { root.applyHypridle(); }
        function onSeparateBatteryACChanged() { root.applyHypridle(); }
        function onLockBeforeSleepChanged() { root.applyHypridle(); }
        function onRespectInhibitorsChanged() { root.applyHypridle(); }
        function onDimBeforeLockChanged() { root.applyHypridle(); }
    }
    Connections {
        target: Config.options?.idle?.battery ?? null
        ignoreUnknownSignals: true
        function onLockMinChanged() { root.applyHypridle(); }
        function onScreenOffMinChanged() { root.applyHypridle(); }
        function onSleepMinChanged() { root.applyHypridle(); }
    }
    Connections {
        target: Config.options?.idle?.ac ?? null
        ignoreUnknownSignals: true
        function onLockMinChanged() { root.applyHypridle(); }
        function onScreenOffMinChanged() { root.applyHypridle(); }
        function onSleepMinChanged() { root.applyHypridle(); }
    }

    IdleInhibitor {
        id: idleInhibitor
        window: PanelWindow {
            // Inhibitor requires a "visible" surface
            // Actually not lol
            implicitWidth: 0
            implicitHeight: 0
            color: "transparent"
            // Just in case...
            anchors {
                right: true
                bottom: true
            }
            // Make it not interactable
            mask: Region {
                item: null
            }
        }
    }
}
