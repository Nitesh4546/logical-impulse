pragma ComponentBehavior: Bound
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.panels.lock
import QtQuick
import Quickshell
import Quickshell.Hyprland

LockScreen {
    id: root

    // Monitor name -> workspace id to restore on unlock if changed externally
    property var savedWorkspaces: ({})

    lockSurface: LockSurface {
        context: root.context
    }

    Connections {
        target: GlobalStates
        function onScreenLockedChanged() {
            if (GlobalStates.screenLocked) {
                // When locking, record active workspace per monitor (ignoring special workspaces and <= 0).
                // Do not switch to a dummy workspace so Hyprland stays on the active workspace.
                var next = {}
                for (var i = 0; i < Quickshell.screens.length; ++i) {
                    var mon = Quickshell.screens[i].name
                    var mData = HyprlandData.monitors.find(m => m.name === mon)
                    var ws = mData?.activeWorkspace?.id
                    if (ws !== undefined && ws > 0) {
                        next[mon] = ws
                    }
                }
                root.savedWorkspaces = next
            } else {
                // On unlock: if (and only if) the focused workspace differs from the remembered one,
                // restore it immediately without delay. Do nothing if workspace is unchanged.
                for (var j = 0; j < Quickshell.screens.length; ++j) {
                    var monName = Quickshell.screens[j].name
                    var targetWs = root.savedWorkspaces[monName]
                    if (targetWs !== undefined && targetWs > 0) {
                        var monData = HyprlandData.monitors.find(m => m.name === monName)
                        var currentWs = monData?.activeWorkspace?.id
                        if (currentWs !== undefined && currentWs !== targetWs) {
                            if (Quickshell.screens.length > 1) {
                                Hyprland.dispatch(`hl.dsp.focus({monitor="${monName}"})`)
                            }
                            Hyprland.dispatch(`hl.dsp.focus({workspace=${targetWs}})`)
                        }
                    }
                }
            }
        }
    }

    // Push everything down (visual only; workspace switch is in Connections above)
    Variants {
        model: Quickshell.screens
        delegate: Scope {
            required property ShellScreen modelData
            property bool shouldPush: GlobalStates.screenLocked
            property string targetMonitorName: modelData.name
            property int verticalMovementDistance: modelData.height
            property int horizontalSqueeze: modelData.width * 0.2
        }
    }
}
