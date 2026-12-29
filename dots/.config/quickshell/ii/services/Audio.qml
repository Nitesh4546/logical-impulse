pragma Singleton
pragma ComponentBehavior: Bound
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Io

/**
 * A nice wrapper for default Pipewire audio sink and source.
 */
Singleton {
    id: root

    // Misc props
    property bool ready: Pipewire.defaultAudioSink?.ready ?? false
    property PwNode sink: Pipewire.defaultAudioSink
    property PwNode source: Pipewire.defaultAudioSource
    readonly property real hardMaxValue: 2.00 // People keep joking about setting volume to 5172% so...
    property string audioTheme: Config.options.sounds.theme
    property real value: sink?.audio.volume ?? 0

    // Per-device volume memory
    property var deviceVolumes: ({})
    property bool deviceVolumesLoaded: false
    property string currentDeviceKey: ""
    property bool restoringVolume: false

    function getDeviceKey(node) {
        if (!node) return "";
        const btAddress = node.properties?.["api.bluez5.address"];
        if (btAddress) return "bt_" + btAddress.toUpperCase();

        if (node.name && node.name.startsWith("bluez_")) {
            const match = node.name.match(/([0-9A-Fa-f]{2}[_:][0-9A-Fa-f]{2}[_:][0-9A-Fa-f]{2}[_:][0-9A-Fa-f]{2}[_:][0-9A-Fa-f]{2}[_:][0-9A-Fa-f]{2})/);
            if (match) {
                return "bt_" + match[1].replace(/_/g, ":").toUpperCase();
            }
        }

        const devName = node.properties?.["device.name"];
        if (devName && devName.startsWith("bluez_card")) {
            const match = devName.match(/([0-9A-Fa-f]{2}[_:][0-9A-Fa-f]{2}[_:][0-9A-Fa-f]{2}[_:][0-9A-Fa-f]{2}[_:][0-9A-Fa-f]{2}[_:][0-9A-Fa-f]{2})/);
            if (match) {
                return "bt_" + match[1].replace(/_/g, ":").toUpperCase();
            }
            return "bt_" + devName;
        }

        if (node.name) return node.name;
        return node.description || "";
    }

    FileView {
        id: volumeFileView
        path: Qt.resolvedUrl("file://" + Directories.deviceVolumesPath)
        watchChanges: true
        onLoaded: {
            try {
                const text = volumeFileView.text();
                if (text && text.trim().length > 0) {
                    root.deviceVolumes = JSON.parse(text);
                } else {
                    root.deviceVolumes = {};
                }
            } catch (e) {
                console.warn("[Audio] Failed to parse device_volumes.json:", e);
                root.deviceVolumes = {};
            }
            root.deviceVolumesLoaded = true;
            if (root.sink && root.sink.ready) {
                root.restoreDeviceVolume(root.sink);
            }
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                root.deviceVolumes = {};
                root.deviceVolumesLoaded = true;
                volumeFileView.setText(JSON.stringify(root.deviceVolumes));
            }
        }
    }

    Timer {
        id: saveVolumeTimer
        interval: 500
        repeat: false
        onTriggered: {
            if (root.deviceVolumesLoaded) {
                volumeFileView.setText(JSON.stringify(root.deviceVolumes, null, 2));
            }
        }
    }

    Timer {
        id: restoreGuardTimer
        interval: 400
        repeat: false
        onTriggered: {
            root.restoringVolume = false;
        }
    }

    Timer {
        id: connectEnforceTimer
        interval: 2000
        repeat: false
    }

    function restoreDeviceVolume(node) {
        if (!node || !node.audio || !root.deviceVolumesLoaded) return;
        const key = getDeviceKey(node);
        if (!key) return;

        root.currentDeviceKey = key;
        const isBt = key.startsWith("bt_") || (node.properties?.["device.api"] === "bluez5") || (node.name && node.name.startsWith("bluez_"));
        const savedVol = root.deviceVolumes[key];

        if (savedVol !== undefined && savedVol !== null && !isNaN(savedVol)) {
            const targetVol = Math.max(0, Math.min(root.hardMaxValue, Number(savedVol)));
            if (Math.abs(node.audio.volume - targetVol) > 0.005) {
                root.restoringVolume = true;
                node.audio.volume = targetVol;
                restoreGuardTimer.restart();
            }
        } else if (isBt) {
            // New Bluetooth device connected for the first time without saved volume:
            // Default to safe 30% volume instead of 100%
            const currentVol = node.audio.volume;
            const safeVol = currentVol > 0.40 ? 0.30 : currentVol;
            if (Math.abs(currentVol - safeVol) > 0.005) {
                root.restoringVolume = true;
                node.audio.volume = safeVol;
                restoreGuardTimer.restart();
            }
            root.deviceVolumes[key] = safeVol;
            saveVolumeTimer.restart();
        } else {
            root.deviceVolumes[key] = node.audio.volume;
            saveVolumeTimer.restart();
        }
    }

    onSinkChanged: {
        if (sink) {
            connectEnforceTimer.restart();
            if (sink.ready) {
                restoreDeviceVolume(sink);
            }
        }
    }

    Connections {
        target: sink
        function onReadyChanged() {
            if (sink && sink.ready) {
                root.restoreDeviceVolume(sink);
            }
        }
    }

    Connections {
        target: Pipewire.nodes
        function onValuesChanged() {
            if (root.sink && root.sink.ready) {
                const key = root.getDeviceKey(root.sink);
                if (key !== root.currentDeviceKey) {
                    connectEnforceTimer.restart();
                    root.restoreDeviceVolume(root.sink);
                }
            }
        }
    }
    
    function friendlyDeviceName(node) {
        return (node.nickname || node.description || Translation.tr("Unknown"));
    }
    function appNodeDisplayName(node) {
        return (node.properties["application.name"] || node.description || node.name)
    }

    // Lists
    function correctType(node, isSink) {
        return (node.isSink === isSink) && node.audio
    }
    function appNodes(isSink) {
        return Pipewire.nodes.values.filter((node) => { // Should be list<PwNode> but it breaks ScriptModel
            return root.correctType(node, isSink) && node.isStream
        })
    }
    function devices(isSink) {
        return Pipewire.nodes.values.filter(node => {
            return root.correctType(node, isSink) && !node.isStream
        })
    }
    readonly property list<var> outputAppNodes: root.appNodes(true)
    readonly property list<var> inputAppNodes: root.appNodes(false)
    readonly property list<var> outputDevices: root.devices(true)
    readonly property list<var> inputDevices: root.devices(false)

    // Signals
    signal sinkProtectionTriggered(string reason);

    // Controls
    function toggleMute() {
        Audio.sink.audio.muted = !Audio.sink.audio.muted
    }

    function toggleMicMute() {
        Audio.source.audio.muted = !Audio.source.audio.muted
    }

    function incrementVolume() {
        const currentVolume = Audio.value;
        const step = currentVolume < 0.1 ? 0.01 : 0.02 || 0.2;
        Audio.sink.audio.volume = Math.min(1, Audio.sink.audio.volume + step);
    }
    
    function decrementVolume() {
        const currentVolume = Audio.value;
        const step = currentVolume < 0.1 ? 0.01 : 0.02 || 0.2;
        Audio.sink.audio.volume -= step;
    }

    function setDefaultSink(node) {
        Pipewire.preferredDefaultAudioSink = node;
    }

    function setDefaultSource(node) {
        Pipewire.preferredDefaultAudioSource = node;
    }

    // Internals
    PwObjectTracker {
        objects: [sink, source]
    }

    Connections { // Per-device volume tracking & protection against sudden volume changes
        target: root.sink?.audio ?? null
        property bool lastReady: false
        property real lastVolume: 0
        function onVolumeChanged() {
            if (!root.sink || !root.sink.audio) return;
            const newVolume = root.sink.audio.volume;
            // when resuming from suspend, we should not write volume to avoid pipewire volume reset issues
            if (isNaN(newVolume) || newVolume === undefined || newVolume === null) {
                lastReady = false;
                lastVolume = 0;
                return;
            }

            const key = root.getDeviceKey(sink);
            const isBt = key.startsWith("bt_") || (sink.properties?.["device.api"] === "bluez5") || (sink.name && sink.name.startsWith("bluez_"));

            // If we are currently restoring saved volume, ignore this change event
            if (root.restoringVolume) {
                lastVolume = newVolume;
                return;
            }

            // Connect glitch protection: If within 2 seconds of connecting, a Bluetooth device
            // suddenly spikes to 1.00 (100%) while we had a different saved volume, suppress it!
            if (connectEnforceTimer.running && isBt && key) {
                const saved = root.deviceVolumes[key];
                if (saved !== undefined && Math.abs(saved - 1.0) > 0.05 && Math.abs(newVolume - 1.0) < 0.005) {
                    root.restoringVolume = true;
                    sink.audio.volume = saved;
                    restoreGuardTimer.restart();
                    return;
                }
            }

            // Save user's volume setting for this device
            if (key) {
                root.deviceVolumes[key] = newVolume;
                saveVolumeTimer.restart();
            }

            if (!Config.options.audio.protection.enable) return;
            if (!lastReady) {
                lastVolume = newVolume;
                lastReady = true;
                return;
            }
            const maxAllowedIncrease = Config.options.audio.protection.maxAllowedIncrease / 100; 
            const maxAllowed = Config.options.audio.protection.maxAllowed / 100;

            if (newVolume - lastVolume > maxAllowedIncrease) {
                sink.audio.volume = lastVolume;
                root.sinkProtectionTriggered(Translation.tr("Illegal increment"));
            } else if (newVolume > maxAllowed || newVolume > root.hardMaxValue) {
                root.sinkProtectionTriggered(Translation.tr("Exceeded max allowed"));
                sink.audio.volume = Math.min(lastVolume, maxAllowed);
            }
            lastVolume = sink.audio.volume;
        }
    }

    function playSystemSound(soundName) {
        const ogaPath = `/usr/share/sounds/${root.audioTheme}/stereo/${soundName}.oga`;
        const oggPath = `/usr/share/sounds/${root.audioTheme}/stereo/${soundName}.ogg`;

        // Try playing .oga first
        let command = [
            "ffplay",
            "-nodisp",
            "-autoexit",
            ogaPath
        ];
        Quickshell.execDetached(command);

        // Also try playing .ogg (ffplay will just fail silently if file doesn't exist)
        command = [
            "ffplay",
            "-nodisp",
            "-autoexit",
            oggPath
        ];
        Quickshell.execDetached(command);
    }
}
