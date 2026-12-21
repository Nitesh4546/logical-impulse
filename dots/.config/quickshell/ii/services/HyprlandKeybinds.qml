pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

/**
 * A service that provides access to Hyprland keybinds.
 * Uses the `get_keybinds.py` script to parse comments in config files in a certain format and convert to JSON.
 */
Singleton {
    id: root
    property var rawKeybinds: []
    property var keybinds: []
    property var keybindCategories: []
    property string activeLayout: "dwindle"

    readonly property var defaultExtraKeybinds: [
        {
            modmask: 64,
            key: "Space",
            description: "App: Wispr Flow"
        }
    ]

    readonly property var extraKeybinds: {
        const custom = Config.options?.cheatsheet?.extraKeybinds;
        if (custom && Array.isArray(custom)) {
            return custom;
        }
        return defaultExtraKeybinds;
    }

    onExtraKeybindsChanged: updateCombinedKeybinds()
    onActiveLayoutChanged: updateCombinedKeybinds()

    function getLayoutKeybinds() {
        if (root.activeLayout === "monocle") {
            return [
                { modmask: 8, key: "Tab", description: "Window: Cycle next window" },
                { modmask: 9, key: "Tab", description: "Window: Cycle previous window" }
            ];
        }
        if (root.activeLayout === "scrolling") {
            return [
                { modmask: 68, key: ";", description: "Scrolling: Shrink column width" },
                { modmask: 68, key: "'", description: "Scrolling: Expand column width" }
            ];
        }
        return [];
    }

    function updateCombinedKeybinds() {
        const extra = root.extraKeybinds || [];
        const layoutBinds = root.getLayoutKeybinds();
        const combined = (root.rawKeybinds || []).concat(extra).concat(layoutBinds);
        root.keybinds = combined;

        var groups = [];
        for (var i = 0; i < combined.length; i++) {
            var bind = combined[i].description;
            if (!bind) continue;
            var group = bind.substring(0, bind.indexOf(":"));
            if (!groups.includes(group) && group.length > 0) {
                groups.push(group);
            }
        }
        root.keybindCategories = groups;
    }

    function refreshActiveLayout() {
        getActiveLayout.running = false;
        getActiveLayout.running = true;
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name == "configreloaded") {
                getKeybinds.running = true;
                root.refreshActiveLayout();
            } else if (event.name == "workspace" || event.name == "workspacev2" || event.name == "focusedmon" || event.name == "focusedmonv2") {
                root.refreshActiveLayout();
            }
        }
    }

    Process {
        id: getActiveLayout
        running: true
        command: ["hyprctl", "activeworkspace", "-j"]
        stdout: StdioCollector {
            id: activeLayoutOut
            onStreamFinished: {
                try {
                    const data = JSON.parse(activeLayoutOut.text);
                    const layout = String(data.tiledLayout ?? "dwindle").toLowerCase();
                    if (root.activeLayout !== layout) {
                        root.activeLayout = layout;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: getKeybinds
        running: true
        command: ["hyprctl", "binds", "-j"]
        
        stdout: StdioCollector {
            id: keybindsOut
            onStreamFinished: {
                try {
                    root.rawKeybinds = JSON.parse(keybindsOut.text) || [];
                    root.updateCombinedKeybinds();
                } catch (e) {
                    console.error("[CheatsheetKeybinds] Error parsing keybinds:", e);
                }
            }
        }
    }
}

