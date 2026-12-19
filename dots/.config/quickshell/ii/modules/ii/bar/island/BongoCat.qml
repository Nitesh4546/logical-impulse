pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.modules.common

Item {
    id: root

    implicitWidth: 120
    implicitHeight: 74

    readonly property bool isPlaying: MprisController.isPlaying
    property string customSource: Config.options?.bar?.island?.customGifPath ?? ""
    readonly property string defaultSource: Quickshell.shellPath("assets/images/bongocat.gif")

    readonly property string effectiveSource: {
        if (customSource && customSource.trim() !== "") {
            const trimmed = customSource.trim();
            if (trimmed.startsWith("file://") || trimmed.startsWith("http://") || trimmed.startsWith("https://")) {
                return trimmed;
            }
            if (trimmed.startsWith("/")) {
                return "file://" + trimmed;
            }
            return Quickshell.shellPath(trimmed);
        }
        return defaultSource;
    }

    AnimatedImage {
        id: bongoGif
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        source: (status === AnimatedImage.Error && root.customSource !== "") ? root.defaultSource : root.effectiveSource
        smooth: true
        mipmap: true
        layer.enabled: !Appearance.disableEffects
        layer.smooth: !Appearance.disableEffects
        playing: root.visible && root.isPlaying
        paused: !root.visible || !root.isPlaying
    }
}
