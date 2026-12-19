pragma Singleton

import qs
import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool active: false
    property bool busy: false
    property string ssid: "Hotspot"
    property string password: ""
    property int clientCount: 0
    property var connectedClients: []
    property var blockedDevices: []
    readonly property int blockedCount: blockedDevices.length
    property bool autoTurnOffIdle: true
    property int idleSeconds: 0
    property bool idleWarningSent: false
    readonly property int idleRemainingSeconds: Math.max(0, 600 - idleSeconds)

    property string scriptPath: FileUtils.trimFileProtocol(`${Directories.home}/.local/bin/wifi-hotspot`)
    property string lastError: ""
    property string lastMessage: ""
    property bool _refreshQueued: false
    readonly property bool refreshing: statusProc.running

    function load() {
        refresh();
    }

    function refresh() {
        if (root.busy) {
            root._refreshQueued = true;
            return;
        }
        if (statusProc.running) {
            root._refreshQueued = true;
            return;
        }
        statusProc.running = true;
    }

    function toggle() {
        if (root.busy || controlProc.running) return;
        root.busy = true;
        root.lastError = "";
        root.lastMessage = "";
        controlProc.command = [root.scriptPath, "toggle"];
        controlProc.running = true;
        controlTimeoutTimer.restart();
    }

    function start() {
        if (root.busy || controlProc.running) return;
        root.busy = true;
        root.lastError = "";
        root.lastMessage = "";
        controlProc.command = [root.scriptPath, "up"];
        controlProc.running = true;
        controlTimeoutTimer.restart();
    }

    function stop() {
        if (root.busy || controlProc.running) return;
        root.busy = true;
        root.lastError = "";
        root.lastMessage = "";
        controlProc.command = [root.scriptPath, "down"];
        controlProc.running = true;
        controlTimeoutTimer.restart();
    }

    function updateCredentials(newSsid, newPass, callback) {
        const trimmedSsid = (newSsid ?? "").trim();
        if (trimmedSsid.length === 0) {
            if (callback) callback(false, Translation.tr("SSID cannot be empty"));
            return;
        }
        if (!newPass || newPass.length < 8) {
            if (callback) callback(false, Translation.tr("Password must be at least 8 characters"));
            return;
        }
        if (updateCredsProc.running || root.busy) {
            if (callback) callback(false, Translation.tr("Another hotspot operation is in progress"));
            return;
        }

        root.lastError = "";
        updateCredsProc.pendingSsid = trimmedSsid;
        updateCredsProc.pendingPass = newPass;
        updateCredsProc.pendingCallback = callback;
        updateCredsProc.wasActive = root.active;
        if (root.active) {
            root.busy = true;
            updateCredsProc.command = [
                "bash", "-c",
                'set -e; nmcli connection modify Hotspot-ap0 802-11-wireless.ssid "$1" 802-11-wireless-security.psk "$2"; nmcli --wait 10 connection down Hotspot-ap0 >/dev/null 2>&1 || true; nmcli --wait 20 connection up Hotspot-ap0',
                "_", trimmedSsid, newPass
            ];
        } else {
            updateCredsProc.command = [
                "nmcli", "connection", "modify", "Hotspot-ap0",
                "802-11-wireless.ssid", trimmedSsid,
                "802-11-wireless-security.psk", newPass
            ];
        }
        updateCredsProc.running = true;
    }

    function disconnectClient(mac, callback) {
        if (!mac || actionProc.running) return;
        actionProc.pendingCallback = callback;
        actionProc.command = [root.scriptPath, "kick", mac];
        actionProc.running = true;
        actionTimeoutTimer.restart();
    }

    function blockClient(mac, name, callback) {
        if (!mac || actionProc.running) return;
        actionProc.pendingCallback = callback;
        actionProc.command = [root.scriptPath, "block", mac, name || mac];
        actionProc.running = true;
        actionTimeoutTimer.restart();
    }

    function unblockClient(mac, callback) {
        if (!mac || actionProc.running) return;
        actionProc.pendingCallback = callback;
        actionProc.command = [root.scriptPath, "unblock", mac];
        actionProc.running = true;
        actionTimeoutTimer.restart();
    }

    // Auto-turn-off timer: 10 minutes (600s), warning at 8 minutes (480s)
    Timer {
        id: idleTimer
        interval: 1000
        repeat: true
        running: root.active && root.autoTurnOffIdle && root.clientCount === 0
        onTriggered: {
            root.idleSeconds += 1;
            // 8 minutes = 480 seconds (warn 2 minutes before)
            if (root.idleSeconds >= 480 && !root.idleWarningSent) {
                root.idleWarningSent = true;
                Quickshell.execDetached([
                    "notify-send",
                    "-a", "Wi-Fi Hotspot",
                    "-u", "normal",
                    "-i", "wifi_tethering",
                    Translation.tr("Hotspot Inactivity Warning"),
                    Translation.tr("No devices connected. Hotspot will turn off in 2 minutes to save power.")
                ]);
            }
            // 10 minutes = 600 seconds
            if (root.idleSeconds >= 600) {
                root.idleSeconds = 0;
                root.idleWarningSent = false;
                Quickshell.execDetached([
                    "notify-send",
                    "-a", "Wi-Fi Hotspot",
                    "-u", "normal",
                    "-i", "wifi_tethering",
                    Translation.tr("Hotspot Auto-Off"),
                    Translation.tr("Hotspot was automatically turned off after 10 minutes of inactivity.")
                ]);
                root.stop();
            }
        }
    }

    onActiveChanged: {
        if (!root.active) {
            root.idleSeconds = 0;
            root.idleWarningSent = false;
            root.connectedClients = [];
            root.clientCount = 0;
        }
    }

    onClientCountChanged: {
        if (root.clientCount > 0) {
            root.idleSeconds = 0;
            root.idleWarningSent = false;
        }
    }

    Connections {
        target: GlobalStates
        function onSidebarRightOpenChanged() {
            if (GlobalStates.sidebarRightOpen) {
                root.refresh();
            }
        }
    }

    Timer {
        id: controlTimeoutTimer
        interval: 65000
        repeat: false
        onTriggered: {
            if (controlProc.running) {
                controlProc.running = false;
            }
            if (root.busy) {
                root.busy = false;
                root.lastError = Translation.tr("Hotspot operation timed out. Check authentication or Wi-Fi adapter state.");
                Quickshell.execDetached([
                    "notify-send",
                    "-a", "Wi-Fi Hotspot",
                    "-u", "critical",
                    "-i", "wifi_tethering",
                    Translation.tr("Hotspot Error"),
                    root.lastError
                ]);
                root.refresh();
            }
        }
    }

    Timer {
        id: actionTimeoutTimer
        interval: 65000
        repeat: false
        onTriggered: {
            if (actionProc.running) {
                actionProc.running = false;
                root.lastError = Translation.tr("Hotspot action timed out.");
                if (actionProc.pendingCallback) {
                    const cb = actionProc.pendingCallback;
                    actionProc.pendingCallback = null;
                    cb(false);
                }
                root.refresh();
            }
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: (GlobalStates.sidebarRightOpen || root.active) && !root.busy
        onTriggered: root.refresh()
    }

    Component.onCompleted: {
        root.refresh();
    }

    Process {
        id: statusProc
        command: ["bash", "-c", "active=0\nif timeout 3 nmcli -t -f NAME connection show --active 2>/dev/null | grep -Fxq 'Hotspot-ap0'; then active=1; fi\nssid=$(timeout 3 nmcli -s -g 802-11-wireless.ssid connection show Hotspot-ap0 2>/dev/null || true)\npsk=$(timeout 3 nmcli -s -g 802-11-wireless-security.psk connection show Hotspot-ap0 2>/dev/null || true)\nclients=\"[]\"\nif [ \"$active\" -eq 1 ]; then clients=$(timeout 2 \"$HOME/.local/bin/wifi-hotspot\" clients 2>/dev/null || echo '[]'); fi\nblocklist=$(timeout 2 \"$HOME/.local/bin/wifi-hotspot\" blocklist 2>/dev/null | tr -d '\\r\\n' || echo '[]')\necho \"ACTIVE=$active\"\necho \"SSID=$ssid\"\necho \"PSK=$psk\"\necho \"CLIENTS_JSON=$clients\"\necho \"BLOCKLIST_JSON=$blocklist\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                let parsedClients = null;
                let parsedBlocklist = null;
                let newActive = false;
                let newSsid = root.ssid;
                let newPsk = root.password;
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (line.startsWith("ACTIVE=")) {
                        newActive = (line.substring(7) === "1");
                    } else if (line.startsWith("SSID=")) {
                        const val = line.substring(5).trim();
                        if (val.length > 0) newSsid = val;
                    } else if (line.startsWith("PSK=")) {
                        const val = line.substring(4).trim();
                        if (val.length > 0) newPsk = val;
                    } else if (line.startsWith("CLIENTS_JSON=")) {
                        try {
                            const jsonStr = line.substring(13).trim();
                            parsedClients = JSON.parse(jsonStr);
                        } catch (e) {
                            console.warn("[HotspotService] Failed to parse clients JSON:", e);
                        }
                    } else if (line.startsWith("BLOCKLIST_JSON=")) {
                        try {
                            const jsonStr = line.substring(15).trim();
                            parsedBlocklist = JSON.parse(jsonStr);
                        } catch (e) {
                            console.warn("[HotspotService] Failed to parse blocklist JSON:", e);
                        }
                    }
                }
                if (parsedBlocklist === null) {
                    const blIdx = text.indexOf("BLOCKLIST_JSON=");
                    if (blIdx !== -1) {
                        try {
                            parsedBlocklist = JSON.parse(text.substring(blIdx + 15).trim());
                        } catch (e) {}
                    }
                }
                root.active = newActive;
                if (newSsid && newSsid.trim().length > 0) {
                    root.ssid = newSsid;
                }
                if (newPsk && newPsk.trim().length > 0) {
                    root.password = newPsk;
                }
                if (parsedClients !== null && Array.isArray(parsedClients)) {
                    root.connectedClients = parsedClients;
                    root.clientCount = parsedClients.length;
                } else if (!newActive) {
                    root.connectedClients = [];
                    root.clientCount = 0;
                }
                if (parsedBlocklist !== null && Array.isArray(parsedBlocklist)) {
                    root.blockedDevices = parsedBlocklist;
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (root._refreshQueued && !root.busy) {
                root._refreshQueued = false;
                statusProc.running = true;
            }
        }
    }

    Process {
        id: actionProc
        property var pendingCallback: null
        stderr: StdioCollector {
            onStreamFinished: {
                if (text) root.lastError = text.trim();
            }
        }
        onExited: (exitCode, exitStatus) => {
            actionTimeoutTimer.stop();
            root.refresh();
            if (pendingCallback) {
                const cb = pendingCallback;
                pendingCallback = null;
                cb(exitCode === 0);
            }
        }
    }

    Process {
        id: controlProc
        stdout: StdioCollector {
            onStreamFinished: {
                if (text) root.lastMessage = text.trim();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text) root.lastError = text.trim();
            }
        }
        onExited: (exitCode, exitStatus) => {
            controlTimeoutTimer.stop();
            root.busy = false;
            root.refresh();
            if (exitCode !== 0) {
                const errMsg = root.lastError || root.lastMessage || Translation.tr("Failed to toggle hotspot.");
                root.lastError = errMsg;
                Quickshell.execDetached([
                    "notify-send",
                    "-a", "Wi-Fi Hotspot",
                    "-u", "critical",
                    "-i", "wifi_tethering",
                    Translation.tr("Hotspot Error"),
                    errMsg
                ]);
            }
        }
    }

    Process {
        id: updateCredsProc
        property var pendingCallback: null
        property string pendingSsid: ""
        property string pendingPass: ""
        property bool wasActive: false
        stderr: StdioCollector {
            onStreamFinished: {
                if (text) root.lastError = text.trim();
            }
        }
        onExited: (exitCode, exitStatus) => {
            const success = (exitCode === 0);
            if (wasActive) {
                root.busy = false;
            }
            if (success) {
                if (pendingSsid.length > 0) root.ssid = pendingSsid;
                if (pendingPass.length > 0) root.password = pendingPass;
            }
            wasActive = false;
            pendingSsid = "";
            pendingPass = "";
            root.refresh();
            if (pendingCallback) {
                const cb = pendingCallback;
                pendingCallback = null;
                cb(success, success ? Translation.tr("Settings updated successfully") : (root.lastError || Translation.tr("Failed to update credentials")));
            }
        }
    }
}
