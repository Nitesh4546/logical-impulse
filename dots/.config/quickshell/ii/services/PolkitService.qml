pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit

Singleton {
    id: root
    readonly property bool isAgentHost: Quickshell.env("QS_POLKIT_AGENT") === "1"
    readonly property string polkitEntryPath: Quickshell.shellPath("polkit.qml")

    property var agent: agentLoader.item ?? null
    property bool active: agentLoader.item?.isActive ?? false
    property var flow: agentLoader.item?.flow ?? null
    readonly property bool interactionAvailable: root.flow?.isResponseRequired ?? false
    property string cleanMessage: {
        if (!root.flow) return "";
        return root.flow.message.endsWith(".")
            ? root.flow.message.slice(0, -1)
            : root.flow.message
    }
    property string cleanPrompt: {
        const inputPrompt = root.flow?.inputPrompt.trim() ?? "";
        const cleanedInputPrompt = inputPrompt.endsWith(":") ? inputPrompt.slice(0, -1) : inputPrompt;
        const usePasswordChars = !root.flow?.responseVisible ?? true
        return cleanedInputPrompt || (usePasswordChars ? Translation.tr("Password") : Translation.tr("Input"))
    }

    function cancel() {
        if (root.flow) root.flow.cancelAuthenticationRequest()
    }

    function submit(string) {
        if (!root.flow || !root.interactionAvailable) return;
        root.flow.submit(string)
    }

    function ensureAgent() {
        if (root.isAgentHost) return;
        ensureAgentTimer.restart();
    }

    Loader {
        id: agentLoader
        active: root.isAgentHost
        sourceComponent: PolkitAgent {
            id: polkitAgent
        }
    }

    Timer {
        id: ensureAgentTimer
        interval: 600
        repeat: false
        onTriggered: {
            if (!root.isAgentHost) {
                ensureExternalAgentProc.running = false;
                ensureExternalAgentProc.running = true;
            }
        }
    }

    Process {
        id: ensureExternalAgentProc
        command: [
            "bash", "-c",
            "if ! pgrep -f 'quickshell/ii/polkit\\.qml' >/dev/null 2>&1; then setsid -f qs -n -p '" + root.polkitEntryPath.replace("file://", "") + "' >/dev/null 2>&1; fi"
        ]
    }
}
