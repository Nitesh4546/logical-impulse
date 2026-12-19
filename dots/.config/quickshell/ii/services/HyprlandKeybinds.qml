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

    readonly property var defaultExtraKeybinds: []

    readonly property var extraKeybinds: {
        const custom = Config.options?.cheatsheet?.extraKeybinds;
        if (custom && Array.isArray(custom)) {
            return custom;
        }
        return defaultExtraKeybinds;
    }

    onExtraKeybindsChanged: updateCombinedKeybinds()

    function updateCombinedKeybinds() {
        const extra = root.extraKeybinds || [];
        const combined = (root.rawKeybinds || []).concat(extra);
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

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name == "configreloaded") {
                getKeybinds.running = true
            }
        }
    }

    Process {
        id: getKeybinds
        running: true
        command: ["hyprctl", "binds", "-j"]
        
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.rawKeybinds = JSON.parse(text) || [];
                    root.updateCombinedKeybinds();
                } catch (e) {
                    console.error("[CheatsheetKeybinds] Error parsing keybinds:", e);
                }
            }
        }
    }
}

