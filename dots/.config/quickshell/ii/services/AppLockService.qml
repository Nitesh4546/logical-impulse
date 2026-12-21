pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common

Singleton {
    id: root

    property bool pluginLoaded: false
    property bool passwordConfigured: false
    property bool busy: false
    property string lastError: ""
    property string lastMessage: ""

    readonly property string pluginPath: `${Quickshell.env("HOME")}/.local/lib/hypr-appguard/hypr-appguard.so`
    readonly property string promptPath: `${Quickshell.env("HOME")}/.local/bin/applock-prompt`
    readonly property string setpassPath: `${Quickshell.env("HOME")}/.local/bin/applock-setpass`
    readonly property string configPath: `${Quickshell.env("HOME")}/.config/hypr/applock.conf`

    function toHyprColor(hexColor) {
        const s = String(hexColor ?? "").trim().replace(/^#/, "");
        if (/^[0-9a-fA-F]{6}$/.test(s))
            return "0xFF" + s.toUpperCase();
        if (/^[0-9a-fA-F]{8}$/.test(s))
            return "0x" + s.toUpperCase();
        return "0xFF201F21";
    }

    function effectiveLockColorHex() {
        if (Config.options.appLock.syncThemeColor) {
            const c = Appearance.m3colors.m3surfaceContainer;
            if (c) return Qt.color(c).toString();
        }
        const manual = String(Config.options.appLock.lockColor ?? "").trim();
        return manual.length > 0 ? manual : "#201f21";
    }

    function refreshStatus() {
        if (!statusProc.running) {
            statusProc.running = true;
        }
    }

    function loadPlugin() {
        Quickshell.execDetached(["hyprctl", "plugin", "load", root.pluginPath]);
        refreshTimer.restart();
    }

    function lockActiveWindow() {
        Quickshell.execDetached(["hyprctl", "eval", "if hl.plugin and hl.plugin.applock then hl.plugin.applock.lock() end"]);
    }

    function luaEscape(s) {
        return String(s ?? "")
            .replace(/\\/g, "\\\\")
            .replace(/"/g, '\\"')
            .replace(/\n/g, "\\n")
            .replace(/\r/g, "");
    }

    function applyConfigToHyprland() {
        if (!root.pluginLoaded) return;
        const colorVal = root.toHyprColor(root.effectiveLockColorHex());
        const lockText = root.luaEscape(Config.options.appLock.lockText ?? "Locked — Click to unlock");
        const autoClasses = root.luaEscape(String(Config.options.appLock.autoLockClasses ?? "").trim());
        const timeoutMins = Config.options.appLock.autoLockEnabled
            ? Math.max(0, Math.round(Config.options.appLock.inactivityTimeout ?? 10))
            : 0;
        const promptBin = root.luaEscape(root.promptPath);
        const debugFlag = Config.options.appLock.debug ? "true" : "false";

        const luaExpr = `hl.config({ plugin = { applock = { lock_color = ${colorVal}, lock_text = "${lockText}", auto_lock_classes = "${autoClasses}", inactivity_timeout = ${timeoutMins}, prompt_binary = "${promptBin}", debug = ${debugFlag} } } })`;
        Quickshell.execDetached(["hyprctl", "eval", luaExpr]);
    }

    property var _sudoCallback: null
    property var _setPassCallback: null
    property var _removePassCallback: null

    function verifySudo(sudoPassword, callback) {
        root.lastError = "";
        root.busy = true;
        root._sudoCallback = callback;
        sudoProc.sudoPass = String(sudoPassword ?? "");
        sudoProc.running = false;
        sudoProc.running = true;
    }

    function setPassword(newPassword, callback) {
        root.lastError = "";
        root.lastMessage = "";
        root.busy = true;
        root._setPassCallback = callback;
        setPassProc.newPass = String(newPassword ?? "");
        setPassProc.running = false;
        setPassProc.running = true;
    }

    function removePassword(callback) {
        root.lastError = "";
        root.lastMessage = "";
        root.busy = true;
        root._removePassCallback = callback;
        removePassProc.running = false;
        removePassProc.running = true;
    }

    Timer {
        id: refreshTimer
        interval: 600
        repeat: false
        onTriggered: {
            root.refreshStatus();
            syncDelayTimer.restart();
        }
    }

    Timer {
        id: syncDelayTimer
        interval: 250
        repeat: false
        onTriggered: root.applyConfigToHyprland()
    }

    Process {
        id: statusProc
        command: [
            "bash", "-c",
            `loaded=0; hyprctl plugin list 2>/dev/null | grep -q "hypr-appguard" && loaded=1; pw=0; [ -s "$HOME/.config/hypr/applock.conf" ] && grep -q "^password_hash" "$HOME/.config/hypr/applock.conf" && pw=1; echo "$loaded:$pw"`
        ]
        stdout: StdioCollector {
            id: statusOut
            onStreamFinished: {
                const raw = String(statusOut.text ?? "").trim();
                const parts = raw.split(":");
                const wasLoaded = root.pluginLoaded;
                root.pluginLoaded = (parts[0] === "1");
                root.passwordConfigured = (parts[1] === "1");
                if (root.pluginLoaded && !wasLoaded) {
                    root.applyConfigToHyprland();
                }
            }
        }
    }

    Process {
        id: sudoProc
        property string sudoPass: ""
        command: ["bash", "-c", "sudo -k && sudo -S -p '' -v"]
        stdinEnabled: true
        onStarted: {
            sudoProc.write(sudoProc.sudoPass + "\n");
            sudoProc.sudoPass = "";
        }
        onExited: (exitCode) => {
            root.busy = false;
            const ok = (exitCode === 0);
            if (!ok) root.lastError = Translation.tr("Incorrect sudo password.");
            const cb = root._sudoCallback;
            root._sudoCallback = null;
            if (cb) cb(ok);
        }
    }

    Process {
        id: setPassProc
        property string newPass: ""
        command: [root.setpassPath, "--stdin"]
        stdinEnabled: true
        onStarted: {
            setPassProc.write(setPassProc.newPass + "\n");
            setPassProc.newPass = "";
        }
        stderr: StdioCollector {
            id: setPassErr
        }
        onExited: (exitCode) => {
            root.busy = false;
            const ok = (exitCode === 0);
            if (ok) {
                root.passwordConfigured = true;
                root.lastMessage = Translation.tr("AppGuard password saved.");
            } else {
                root.lastError = String(setPassErr.text ?? "").trim() || Translation.tr("Failed to set password.");
            }
            const cb = root._setPassCallback;
            root._setPassCallback = null;
            if (cb) cb(ok, root.lastError);
        }
    }

    Process {
        id: removePassProc
        command: ["rm", "-f", root.configPath]
        onExited: (exitCode) => {
            root.busy = false;
            const ok = (exitCode === 0);
            if (ok) {
                root.passwordConfigured = false;
                root.lastMessage = Translation.tr("AppGuard password removed.");
            } else {
                root.lastError = Translation.tr("Failed to remove password.");
            }
            const cb = root._removePassCallback;
            root._removePassCallback = null;
            if (cb) cb(ok);
        }
    }

    Connections {
        target: Config.options.appLock
        function onAutoLockEnabledChanged() { root.applyConfigToHyprland(); }
        function onInactivityTimeoutChanged() { root.applyConfigToHyprland(); }
        function onAutoLockClassesChanged() { root.applyConfigToHyprland(); }
        function onLockTextChanged() { root.applyConfigToHyprland(); }
        function onSyncThemeColorChanged() { root.applyConfigToHyprland(); }
        function onLockColorChanged() { root.applyConfigToHyprland(); }
        function onDebugChanged() { root.applyConfigToHyprland(); }
    }

    Connections {
        target: Appearance.m3colors
        function onM3surfaceContainerChanged() {
            if (Config.options.appLock.syncThemeColor) {
                root.applyConfigToHyprland();
            }
        }
    }

    Component.onCompleted: {
        root.refreshStatus();
    }
}
