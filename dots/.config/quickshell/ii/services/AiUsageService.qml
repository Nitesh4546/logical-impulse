pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.modules.common

Singleton {
    id: root

    property bool loading: false
    property string lastUpdated: ""
    property var providers: [
        {
            id: "claude",
            name: "Claude Code",
            installed: false,
            configured: false,
            authType: "none",
            status: "placeholder",
            plan: "",
            fiveHour: null,
            weekly: null,
            note: "Sign in with Claude Code to track limits",
            error: ""
        },
        {
            id: "codex",
            name: "Codex",
            installed: false,
            configured: false,
            authType: "none",
            status: "placeholder",
            plan: "",
            fiveHour: null,
            weekly: null,
            note: "Sign in with Codex to track limits",
            error: ""
        },
        {
            id: "antigravity",
            name: "Antigravity",
            installed: false,
            configured: false,
            authType: "none",
            status: "placeholder",
            plan: "",
            fiveHour: null,
            weekly: null,
            note: "Sign in to Antigravity to connect",
            error: ""
        }
    ]

    readonly property var hiddenProviders: Config.options?.bar?.island?.aiUsage?.hiddenProviders ?? []
    readonly property var customTools: Config.options?.bar?.island?.aiUsage?.customTools ?? []
    readonly property var visibleProviders: root.providers.filter(p => !root.hiddenProviders.includes(String(p.id)))

    function isProviderVisible(providerId) {
        return !root.hiddenProviders.includes(String(providerId));
    }

    function setProviderVisible(providerId, visible) {
        const id = String(providerId);
        const cur = Array.isArray(Config.options.bar.island.aiUsage.hiddenProviders)
            ? [...Config.options.bar.island.aiUsage.hiddenProviders]
            : [];
        const next = cur.filter(x => String(x) !== id);
        if (!visible) next.push(id);
        Config.options.bar.island.aiUsage.hiddenProviders = next;
    }

    function addCustomTool(spec) {
        const name = String(spec.name ?? "").trim();
        const checkCmd = String(spec.checkCmd ?? "").trim();
        if (!name || !checkCmd) return false;
        const baseId = "custom-" + name.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
        const id = baseId.length > 7 ? baseId : ("custom-" + Date.now().toString(36));
        const tool = {
            id: id,
            name: name,
            icon: String(spec.icon ?? "terminal").trim() || "terminal",
            checkCmd: checkCmd,
            loginCmd: String(spec.loginCmd ?? "").trim(),
            usageCmd: String(spec.usageCmd ?? "").trim()
        };
        const cur = Array.isArray(Config.options.bar.island.aiUsage.customTools)
            ? [...Config.options.bar.island.aiUsage.customTools]
            : [];
        const idx = cur.findIndex(t => t && t.id === id);
        if (idx >= 0) cur[idx] = tool;
        else cur.push(tool);
        Config.options.bar.island.aiUsage.customTools = cur;
        root.setProviderVisible(id, true);
        // Optimistically add placeholder card right away before refresh finishes
        const nextProviders = [...root.providers.filter(p => p.id !== id), {
            id: id,
            name: name,
            icon: tool.icon,
            isCustom: true,
            checkCmd: tool.checkCmd,
            loginCmd: tool.loginCmd,
            installed: false,
            configured: false,
            authType: "none",
            status: "placeholder",
            plan: "",
            fiveHour: null,
            weekly: null,
            note: "Checking status…",
            error: ""
        }];
        root.providers = nextProviders;
        refreshDelayTimer.restart();
        return true;
    }

    function removeCustomTool(providerId) {
        const id = String(providerId);
        const cur = Array.isArray(Config.options.bar.island.aiUsage.customTools)
            ? Config.options.bar.island.aiUsage.customTools.filter(t => t && String(t.id) !== id)
            : [];
        Config.options.bar.island.aiUsage.customTools = cur;
        root.providers = root.providers.filter(p => String(p.id) !== id);
        root.setProviderVisible(id, true);
    }

    Timer {
        id: refreshDelayTimer
        interval: 250
        repeat: false
        onTriggered: root.refresh()
    }

    readonly property string scriptPath: Quickshell.shellPath("scripts/ai/ai_usage.py").replace(/^file:\/\//, "")
    readonly property string cachePath: `${Quickshell.env("HOME")}/.local/state/quickshell/user/ai_usage_cache.json`

    function applyPayload(text) {
        try {
            const data = JSON.parse(text);
            if (data && Array.isArray(data.providers) && data.providers.length > 0) {
                root.providers = data.providers;
            }
            if (data && data.updatedAt) {
                root.lastUpdated = String(data.updatedAt);
            }
        } catch (e) {
            console.warn("[AiUsageService] Failed to parse usage JSON:", e);
        }
    }

    FileView {
        id: cacheFile
        path: Qt.resolvedUrl(root.cachePath)
        onLoaded: {
            const txt = cacheFile.text();
            if (txt && txt.trim().length > 0) {
                root.applyPayload(txt);
            }
        }
    }

    function refresh() {
        if (fetchProc.running) return;
        root.loading = true;
        fetchProc.running = true;
    }

    function openInTerminal(shellCmd) {
        const rawTerm = String(Config.options?.apps?.terminal || "kitty").trim();
        const parts = rawTerm.split(/\s+/).filter(p => p.length > 0);
        const cmd = parts.concat(["-e", "bash", "-lc", shellCmd]);
        GlobalStates.islandOpen = false;
        Quickshell.execDetached(cmd);
    }

    function signInOrSetup(providerId) {
        if (providerId === "claude") {
            const p = root.providers.find(x => x.id === "claude");
            if (p && p.installed) {
                root.openInTerminal("claude login || claude; echo; read -n 1 -s -r -p 'Press any key to close...'");
            } else {
                root.openInTerminal("echo 'Install Claude Code:'; echo '  npm install -g @anthropic-ai/claude-code'; echo 'Then run:'; echo '  claude login'; echo; read -n 1 -s -r -p 'Press any key to close...'");
            }
        } else if (providerId === "codex") {
            const p = root.providers.find(x => x.id === "codex");
            if (p && p.installed) {
                root.openInTerminal("codex login; echo; read -n 1 -s -r -p 'Press any key to close...'");
            } else {
                root.openInTerminal("echo 'Install Codex CLI:'; echo '  npm install -g @openai/codex'; echo 'Then run:'; echo '  codex login'; echo; read -n 1 -s -r -p 'Press any key to close...'");
            }
        } else if (providerId === "antigravity") {
            const p = root.providers.find(x => x.id === "antigravity");
            if (p && p.installed) {
                root.openInTerminal("agy login; echo; read -n 1 -s -r -p 'Press any key to close...'");
            } else {
                root.openInTerminal("echo 'Install Antigravity to connect your account.'; echo; read -n 1 -s -r -p 'Press any key to close...'");
            }
        } else {
            const p = root.providers.find(x => x.id === providerId);
            if (!p) return;
            const runCmd = String(p.loginCmd || p.checkCmd || "").trim();
            if (p.installed && runCmd.length > 0) {
                root.openInTerminal(`${runCmd}; echo; read -n 1 -s -r -p 'Press any key to close...'`);
            } else {
                const label = String(p.name || providerId);
                root.openInTerminal(`echo 'Set up ${label}:'; echo '  Install command: ${String(p.checkCmd || "").replace(/'/g, "")}'; echo; read -n 1 -s -r -p 'Press any key to close...'`);
            }
        }
    }

    function formatResetCountdown(isoStr) {
        if (!isoStr || isoStr.length === 0) return "";
        const target = Date.parse(isoStr);
        if (isNaN(target)) return "";
        const diffSec = Math.max(0, Math.floor((target - Date.now()) / 1000));
        if (diffSec <= 0) return Translation.tr("resetting…");
        const days = Math.floor(diffSec / 86400);
        const hrs = Math.floor((diffSec % 86400) / 3600);
        const mins = Math.floor((diffSec % 3600) / 60);
        if (days > 0) return `${days}d ${hrs}h`;
        if (hrs > 0) return `${hrs}h ${mins}m`;
        return `${mins}m`;
    }

    function formatLastUpdated(isoStr) {
        if (!isoStr || isoStr.length === 0) return "";
        const d = new Date(isoStr);
        if (isNaN(d.getTime())) return "";
        const hh = d.getHours().toString().padStart(2, "0");
        const mm = d.getMinutes().toString().padStart(2, "0");
        return `${hh}:${mm}`;
    }

    Process {
        id: fetchProc
        command: ["python3", root.scriptPath]
        stdout: StdioCollector {
            id: fetchOut
            onStreamFinished: {
                root.loading = false;
                root.applyPayload(fetchOut.text);
            }
        }
        onExited: (exitCode) => {
            if (exitCode !== 0) {
                root.loading = false;
            }
        }
    }

    Component.onCompleted: {
        cacheFile.reload();
        root.refresh();
    }
}
