pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

/**
 * Provides access to some Hyprland data not available in Quickshell.Hyprland.
 */
Singleton {
    id: root
    property var windowList: []
    property var addresses: []
    property var windowByAddress: ({})
    property var workspaces: []
    property var workspaceIds: []
    property var workspaceById: ({})
    property var activeWorkspace: null
    property var monitors: []
    property var layers: ({})

    // Tracks floating pinned windows temporarily moved into an active special workspace
    // so they remain above it and fully interactable in Hyprland.
    property var _pinnedSpecialOrigins: ({})
    property bool _syncingPinnedSpecial: false

    readonly property var specialWorkspaceByMonitorName: {
        const out = {};
        for (const mon of Hyprland.monitors.values) {
            out[mon.name] = (mon.specialWorkspace?.name ?? "") !== "";
        }
        return out;
    }

    // Convenient stuff

    function toplevelsForWorkspace(workspace) {
        return ToplevelManager.toplevels.values.filter(toplevel => {
            const address = `0x${toplevel.HyprlandToplevel?.address}`;
            var win = HyprlandData.windowByAddress[address];
            return win?.workspace?.id === workspace;
        })
    }

    function hyprlandClientsForWorkspace(workspace) {
        return root.windowList.filter(win => win.workspace.id === workspace);
    }

    function clientForToplevel(toplevel) {
        if (!toplevel || !toplevel.HyprlandToplevel) {
            return null;
        }
        const address = `0x${toplevel?.HyprlandToplevel?.address}`;
        return root.windowByAddress[address];
    }

    // Internals

    function updateWindowList() {
        getClients.running = true;
    }

    function updateLayers() {
        getLayers.running = true;
    }

    function updateMonitors() {
        getMonitors.running = true;
    }

    function updateWorkspaces() {
        getWorkspaces.running = true;
        getActiveWorkspace.running = true;
    }

    function updateAll() {
        updateWindowList();
        updateMonitors();
        updateLayers();
        updateWorkspaces();
    }

    function biggestWindowForWorkspace(workspaceId) {
        const windowsInThisWorkspace = HyprlandData.windowList.filter(w => w.workspace.id == workspaceId);
        return windowsInThisWorkspace.reduce((maxWin, win) => {
            const maxArea = (maxWin?.size?.[0] ?? 0) * (maxWin?.size?.[1] ?? 0);
            const winArea = (win?.size?.[0] ?? 0) * (win?.size?.[1] ?? 0);
            return winArea > maxArea ? win : maxWin;
        }, null);
    }

    Component.onCompleted: {
        updateAll();
    }

    function _hasPinnedFloatingOrTracked() {
        if (Object.keys(root._pinnedSpecialOrigins).length > 0) return true;
        if (!Array.isArray(root.windowList)) return false;
        for (let i = 0; i < root.windowList.length; ++i) {
            const w = root.windowList[i];
            if (w && w.floating && w.pinned) return true;
        }
        return false;
    }

    function _syncPinnedWindowsForSpecialWorkspaces() {
        if (root._syncingPinnedSpecial) return;
        const mons = root.monitors;
        const wins = root.windowList;
        if (!Array.isArray(mons) || !Array.isArray(wins)) return;

        const monById = {};
        const monByName = {};
        for (let i = 0; i < mons.length; ++i) {
            const m = mons[i];
            if (!m) continue;
            monById[m.id] = m;
            monByName[m.name] = m;
        }

        const nextOrigins = Object.assign({}, root._pinnedSpecialOrigins);
        const ops = [];

        // 1. Move any floating pinned window into the open special workspace on its monitor
        for (let i = 0; i < wins.length; ++i) {
            const w = wins[i];
            if (!w || !w.floating || !w.pinned || !w.address) continue;
            const mon = monById[w.monitor];
            if (!mon) continue;
            const specialName = (mon.specialWorkspace && mon.specialWorkspace.name) ? String(mon.specialWorkspace.name) : "";
            const winWsName = (w.workspace && w.workspace.name) ? String(w.workspace.name) : "";
            if (specialName.length > 0 && winWsName !== specialName) {
                const originWsId = (w.workspace && w.workspace.id >= 1)
                    ? w.workspace.id
                    : ((mon.activeWorkspace && mon.activeWorkspace.id >= 1) ? mon.activeWorkspace.id : 1);
                if (!nextOrigins[w.address]) {
                    nextOrigins[w.address] = {
                        originWsId: originWsId,
                        specialWs: specialName,
                        monitorName: mon.name
                    };
                } else {
                    nextOrigins[w.address] = Object.assign({}, nextOrigins[w.address], {
                        specialWs: specialName,
                        monitorName: mon.name
                    });
                }
                ops.push({ addr: w.address, ws: specialName });
            }
        }

        // 2. Restore tracked pinned windows when their special workspace closes (or drop if closed/tiled)
        const trackedAddrs = Object.keys(nextOrigins);
        for (let i = 0; i < trackedAddrs.length; ++i) {
            const addr = trackedAddrs[i];
            const entry = nextOrigins[addr];
            const w = root.windowByAddress[addr];
            if (!w || !w.floating) {
                delete nextOrigins[addr];
                continue;
            }
            const mon = monById[w.monitor] || monByName[entry.monitorName];
            if (!mon) {
                delete nextOrigins[addr];
                continue;
            }
            const specialName = (mon.specialWorkspace && mon.specialWorkspace.name) ? String(mon.specialWorkspace.name) : "";
            const winWsName = (w.workspace && w.workspace.name) ? String(w.workspace.name) : "";
            if (specialName.length === 0 && winWsName.startsWith("special:")) {
                const targetWs = (mon.activeWorkspace && mon.activeWorkspace.id >= 1) ? mon.activeWorkspace.id : entry.originWsId;
                ops.push({ addr: addr, ws: String(targetWs) });
                delete nextOrigins[addr];
            } else if (!w.pinned && winWsName === entry.specialWs) {
                // User manually unpinned while inside the special workspace — keep tracking only while pinned
                delete nextOrigins[addr];
            }
        }

        root._pinnedSpecialOrigins = nextOrigins;
        if (ops.length === 0) return;

        // For each window:
        // 1. If currently pinned, unpin first so Hyprland accepts moving it to/from a special workspace.
        // 2. Move it to target ws with follow = false.
        // 3. Re-pin it so it stays pinned and above any maximized window (fullscreen: 1).
        // 4. Raise z-order to top.
        let script = "";
        for (let i = 0; i < ops.length; ++i) {
            const a = ops[i].addr;
            const ws = ops[i].ws;
            script += `if [ "$(hyprctl clients -j | jq -r --arg a "${a}" '.[] | select(.address == $a) | .pinned')" = "true" ]; then `;
            script += `hyprctl dispatch 'hl.dsp.window.pin({ window = "address:${a}" })' >/dev/null; fi; `;
            script += `hyprctl dispatch 'hl.dsp.window.move({ workspace = "${ws}", follow = false, window = "address:${a}" })' >/dev/null; `;
            script += `sleep 0.05; `;
            script += `if [ "$(hyprctl clients -j | jq -r --arg a "${a}" '.[] | select(.address == $a) | .pinned')" = "false" ]; then `;
            script += `hyprctl dispatch 'hl.dsp.window.pin({ window = "address:${a}" })' >/dev/null; fi; `;
            script += `hyprctl dispatch 'hl.dsp.window.alter_zorder({ mode = "top", window = "address:${a}" })' >/dev/null; `;
        }

        root._syncingPinnedSpecial = true;
        pinnedSpecialMoveProc.command = ["bash", "-lc", script];
        pinnedSpecialMoveProc.running = true;
    }

    Process {
        id: pinnedSpecialMoveProc
        onExited: (exitCode) => {
            pinnedSpecialUnlockTimer.restart();
        }
    }

    Timer {
        id: pinnedSpecialSyncTimer
        interval: 60
        repeat: false
        onTriggered: root._syncPinnedWindowsForSpecialWorkspaces()
    }

    Timer {
        id: pinnedSpecialUnlockTimer
        interval: 150
        repeat: false
        onTriggered: {
            root._syncingPinnedSpecial = false;
            root.updateAll();
        }
    }

    Timer {
        id: eventDebounceTimer
        interval: 40
        repeat: false
        onTriggered: root.updateAll()
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (["openlayer", "closelayer", "screencast"].includes(event.name)) return;
            eventDebounceTimer.restart();
        }
    }

    Process {
        id: getClients
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            id: clientsCollector
            onStreamFinished: {
                root.windowList = JSON.parse(clientsCollector.text)
                let tempWinByAddress = {};
                for (var i = 0; i < root.windowList.length; ++i) {
                    var win = root.windowList[i];
                    tempWinByAddress[win.address] = win;
                }
                root.windowByAddress = tempWinByAddress;
                root.addresses = root.windowList.map(win => win.address);
                if (root._hasPinnedFloatingOrTracked()) {
                    pinnedSpecialSyncTimer.restart();
                }
            }
        }
    }

    Process {
        id: getMonitors
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            id: monitorsCollector
            onStreamFinished: {
                root.monitors = JSON.parse(monitorsCollector.text);
                if (root._hasPinnedFloatingOrTracked()) {
                    pinnedSpecialSyncTimer.restart();
                }
            }
        }
    }

    Process {
        id: getLayers
        command: ["hyprctl", "layers", "-j"]
        stdout: StdioCollector {
            id: layersCollector
            onStreamFinished: {
                root.layers = JSON.parse(layersCollector.text);
            }
        }
    }

    Process {
        id: getWorkspaces
        command: ["hyprctl", "workspaces", "-j"]
        stdout: StdioCollector {
            id: workspacesCollector
            onStreamFinished: {
                var rawWorkspaces = JSON.parse(workspacesCollector.text);
                // Filter out invalid workspace ids (e.g. lock-screen temp workspace 2147483647 - N)
                root.workspaces = rawWorkspaces.filter(ws => ws.id >= 1 && ws.id <= 100);
                let tempWorkspaceById = {};
                for (var i = 0; i < root.workspaces.length; ++i) {
                    var ws = root.workspaces[i];
                    tempWorkspaceById[ws.id] = ws;
                }
                root.workspaceById = tempWorkspaceById;
                root.workspaceIds = root.workspaces.map(ws => ws.id);
            }
        }
    }

    Process {
        id: getActiveWorkspace
        command: ["hyprctl", "activeworkspace", "-j"]
        stdout: StdioCollector {
            id: activeWorkspaceCollector
            onStreamFinished: {
                root.activeWorkspace = JSON.parse(activeWorkspaceCollector.text);
            }
        }
    }
}
