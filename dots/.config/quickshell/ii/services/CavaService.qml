// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/services/CavaService.qml
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: GPL-3.0

pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.services
import qs.modules.common
import qs.modules.common.functions

Singleton {
    id: root

    readonly property int barCount: 50
    readonly property real maxValue: 1000

    property int refCount: 0
    readonly property bool active: root.refCount > 0 && MprisController.isPlaying

    property var values: []

    Process {
        id: cavaProc
        running: root.active
        command: ["cava", "-p", `${FileUtils.trimFileProtocol(Directories.scriptPath)}/cava/raw_output_config.txt`]
        onRunningChanged: {
            if (!cavaProc.running) root.values = [];
        }
        stdout: SplitParser {
            onRead: data => {
                root.values = data.split(";").map(p => parseFloat(p.trim())).filter(p => !isNaN(p));
            }
        }
    }
}
