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

    // Persisted UI state so closing/reopening the Island never erases Manage view or Add form progress
    property bool managing: false
    property string draftName: ""
    property string draftHelpCmd: ""
    property string draftIcon: "terminal"
    property string draftError: ""
    property string draftSuccess: ""
    property var draftDetected: null

    function clearDraft() {
        root.draftName = "";
        root.draftHelpCmd = "";
        root.draftIcon = "terminal";
        root.draftError = "";
        root.draftSuccess = "";
        root.draftDetected = null;
    }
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

    readonly property var hiddenProviders: {
        const raw = Config.options?.bar?.island?.aiUsage?.hiddenProviders;
        if (!raw) return [];
        const out = [];
        for (let i = 0; i < raw.length; ++i) out.push(String(raw[i]));
        return out;
    }
    readonly property var providerOrder: {
        const raw = Config.options?.bar?.island?.aiUsage?.providerOrder;
        if (!raw) return [];
        const out = [];
        for (let i = 0; i < raw.length; ++i) out.push(String(raw[i]));
        return out;
    }
    readonly property var customTools: Config.options?.bar?.island?.aiUsage?.customTools ?? []
    readonly property var orderedProviders: {
        const list = root.providers || [];
        const order = root.providerOrder || [];
        if (order.length === 0) return list;
        const idxMap = {};
        for (let i = 0; i < order.length; ++i) idxMap[String(order[i])] = i;
        return [...list].sort((a, b) => {
            const ia = idxMap.hasOwnProperty(String(a.id)) ? idxMap[String(a.id)] : 9999;
            const ib = idxMap.hasOwnProperty(String(b.id)) ? idxMap[String(b.id)] : 9999;
            return ia - ib;
        });
    }
    readonly property var visibleProviders: root.orderedProviders.filter(p => !root.hiddenProviders.includes(String(p.id)))

    function isProviderVisible(providerId) {
        return !root.hiddenProviders.includes(String(providerId));
    }

    function setProviderVisible(providerId, visible) {
        const id = String(providerId);
        // Copy via loop because QML list<string> is NOT a JS Array (Array.isArray returns false!)
        const cur = root.hiddenProviders.slice();
        const next = cur.filter(x => String(x) !== id);
        if (!visible) next.push(id);
        Config.options.bar.island.aiUsage.hiddenProviders = next;
    }

    function moveProvider(fromIndex, toIndex) {
        const cur = root.orderedProviders.map(p => String(p.id));
        if (fromIndex < 0 || toIndex < 0 || fromIndex >= cur.length || toIndex >= cur.length || fromIndex === toIndex) return;
        const item = cur.splice(fromIndex, 1)[0];
        cur.splice(toIndex, 0, item);
        Config.options.bar.island.aiUsage.providerOrder = cur;
    }

    property bool probing: false
    signal probeFinished(bool ok, var result, string errorMessage)

    function probeToolHelp(rawCommand) {
        const input = String(rawCommand ?? "").trim();
        if (!input || root.probing) return;
        const bin = input.split(/\s+/)[0];
        const helpCmd = input.includes("--help") || input.includes(" -h") ? input : `${bin} --help`;
        root.probing = true;
        probeProc.targetBin = bin;
        probeProc.command = ["bash", "-lc", `command -v '${bin.replace(/'/g, "'\\''")}' >/dev/null 2>&1 || { echo "__NOT_FOUND__"; exit 1; }; ${helpCmd} 2>&1`];
        probeProc.running = true;
    }

    Process {
        id: probeProc
        property string targetBin: ""
        stdout: StdioCollector {
            id: probeOut
        }
        onExited: (exitCode) => {
            root.probing = false;
            const bin = probeProc.targetBin;
            const out = String(probeOut.text || "");
            if (out.includes("__NOT_FOUND__")) {
                root.probeFinished(false, null, Translation.tr("Command '%1' was not found in PATH.").arg(bin));
                return;
            }
            // Extract ONLY the real "Commands:" / "Subcommands:" section so we never
            // falsely match "Usage: <tool>" headers, prose, or "Help Topics:" entries.
            const lines = out.split(/\r?\n/);
            let inCommands = false;
            const commands = [];
            for (let i = 0; i < lines.length; ++i) {
                const line = lines[i];
                if (/^\s*(commands|subcommands|available commands)\s*:?\s*$/i.test(line)) {
                    inCommands = true;
                    continue;
                }
                if (inCommands && /^[A-Za-z][A-Za-z\s]*:?\s*$/.test(line) && !/^\s/.test(line)) {
                    inCommands = false;
                }
                if (inCommands) {
                    const m = line.match(/^\s{1,8}([a-z][a-z0-9_-]*)\s{2,}/i);
                    if (m) commands.push(m[1].toLowerCase());
                }
            }

            const usageCandidates = ["usage", "quota", "limits", "limit", "credits", "billing", "stats"];
            let foundUsage = "";
            for (let i = 0; i < usageCandidates.length; ++i) {
                const kw = usageCandidates[i];
                if (commands.includes(kw)) {
                    foundUsage = `${bin} ${kw}`;
                    break;
                }
            }
            let foundLogin = "";
            if (commands.includes("auth") && /\blogin\b/i.test(out)) {
                foundLogin = `${bin} auth login`;
            } else if (commands.includes("login")) {
                foundLogin = `${bin} login`;
            }

            // Support GitHub Copilot CLI style tools (uses --usage-output-file + gh api /copilot_internal/user)
            const isCopilotStyle = (bin.toLowerCase() === "copilot")
                || (/github copilot/i.test(out) && /--usage-output-file/i.test(out));
            if (!foundUsage && isCopilotStyle) {
                const prettyName = bin.charAt(0).toUpperCase() + bin.slice(1);
                root.probeFinished(true, {
                    name: prettyName,
                    checkCmd: bin,
                    loginCmd: foundLogin || `${bin} login`,
                    usageCmd: "__copilot_gh__"
                }, "");
                return;
            }

            if (!foundUsage) {
                root.probeFinished(false, null, Translation.tr("Can't add '%1': no supported usage/limit/quota command found in its Commands section.").arg(bin));
                return;
            }
            const prettyName = bin.charAt(0).toUpperCase() + bin.slice(1);
            root.probeFinished(true, {
                name: prettyName,
                checkCmd: bin,
                loginCmd: foundLogin,
                usageCmd: `${foundUsage} --json`
            }, "");
        }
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
        const rawCustom = Config.options?.bar?.island?.aiUsage?.customTools;
        const cur = [];
        if (rawCustom) {
            for (let i = 0; i < rawCustom.length; ++i) {
                if (rawCustom[i]) cur.push(rawCustom[i]);
            }
        }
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
        const rawCustom = Config.options?.bar?.island?.aiUsage?.customTools;
        const cur = [];
        if (rawCustom) {
            for (let i = 0; i < rawCustom.length; ++i) {
                if (rawCustom[i] && String(rawCustom[i].id) !== id) cur.push(rawCustom[i]);
            }
        }
        Config.options.bar.island.aiUsage.customTools = cur;
        root.providers = root.providers.filter(p => String(p.id) !== id);
        // Remove from hiddenProviders without resetting other toggles!
        const nextHidden = root.hiddenProviders.filter(x => String(x) !== id);
        Config.options.bar.island.aiUsage.hiddenProviders = nextHidden;
        const nextOrder = root.providerOrder.filter(x => String(x) !== id);
        Config.options.bar.island.aiUsage.providerOrder = nextOrder;
    }

    Timer {
        id: refreshDelayTimer
        interval: 250
        repeat: false
        onTriggered: root.refresh()
    }

    readonly property string scriptPath: Quickshell.shellPath("scripts/ai/ai_usage.py").replace(/^file:\/\//, "")
    readonly property string cachePath: `${Quickshell.env("HOME")}/.local/state/quickshell/user/ai_usage_cache.json`

    function _isTransientError(entry) {
        const msg = `${entry?.error || ""} ${entry?.note || ""}`.toLowerCase();
        return /timed?\s*out|timeout|delay|network|connection|unreachable|econn|temporary|rate\s*limit|try again|http\s*5\d\d|fetch\s*failed/.test(msg);
    }

    function _hasLiveData(entry) {
        return entry && entry.status === "live" && (
            (entry.fiveHour && entry.fiveHour.percentLeft !== undefined && entry.fiveHour.percentLeft !== null) ||
            (entry.weekly && entry.weekly.percentLeft !== undefined && entry.weekly.percentLeft !== null)
        );
    }

    function applyPayload(text) {
        try {
            const data = JSON.parse(text);
            if (data && Array.isArray(data.providers) && data.providers.length > 0) {
                const prevById = {};
                const cur = root.providers || [];
                for (let i = 0; i < cur.length; ++i) {
                    if (cur[i] && cur[i].id) prevById[String(cur[i].id)] = cur[i];
                }
                const merged = [];
                for (let i = 0; i < data.providers.length; ++i) {
                    const next = data.providers[i];
                    const prev = next && next.id ? prevById[String(next.id)] : null;
                    if (next && next.status !== "live" && root._hasLiveData(prev) && (root._isTransientError(next) || (next.error && String(next.error).length > 0))) {
                        merged.push(Object.assign({}, prev, { error: "" }));
                    } else {
                        merged.push(next);
                    }
                }
                root.providers = merged;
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

    Timer {
        id: autoRefreshTimer
        interval: 300000 // 5 minutes
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: {
        cacheFile.reload();
        root.refresh();
    }
}
