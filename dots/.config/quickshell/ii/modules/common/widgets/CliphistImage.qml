import qs.modules.common
import qs.modules.common.widgets
import qs.services
import qs.modules.common.functions
import Qt5Compat.GraphicalEffects
import QtQuick
import Quickshell
import Quickshell.Io

Rectangle {
    id: root
    property string entry
    property real maxWidth
    property real maxHeight
    property bool blur: false
    property string blurText: "Image hidden"

    property string sourcePath: ""
    property string imageDecodePath: Directories.cliphistDecode
    property string imageDecodeFileName: `${entryNumber}`
    property string imageDecodeFilePath: `${imageDecodePath}/${imageDecodeFileName}`
    property string source: sourcePath ? sourcePath : ""

    property int entryNumber: {
        if (!root.entry)
            return 0;
        const match = root.entry.match(/^(\d+)\t/);
        return match ? parseInt(match[1]) : 0;
    }
    property int imageWidth: {
        if (root.entry) {
            const match = root.entry.match(/(\d+)x(\d+)/);
            if (match) return parseInt(match[1]);
        }
        return image.implicitWidth > 0 ? image.implicitWidth : 0;
    }
    property int imageHeight: {
        if (root.entry) {
            const match = root.entry.match(/(\d+)x(\d+)/);
            if (match) return parseInt(match[2]);
        }
        return image.implicitHeight > 0 ? image.implicitHeight : 0;
    }
    property real scale: {
        if (imageWidth <= 0 || imageHeight <= 0 || root.maxWidth <= 0 || root.maxHeight <= 0)
            return 1;
        return Math.min(root.maxWidth / imageWidth, root.maxHeight / imageHeight, 1);
    }

    color: Appearance.colors.colLayer1
    radius: Appearance.rounding.small
    implicitHeight: (imageHeight > 0 ? imageHeight * scale : 0)
    implicitWidth: (imageWidth > 0 ? imageWidth * scale : 0)

    function ensureDecoded() {
        if (root.sourcePath) {
            root.source = root.sourcePath;
            return;
        }
        if (root.entryNumber > 0 && root.entry) {
            root.source = "";
            decodeImageProcess.running = false;
            decodeImageProcess.running = true;
        }
    }

    Component.onCompleted: root.ensureDecoded()
    onEntryNumberChanged: root.ensureDecoded()
    onSourcePathChanged: root.ensureDecoded()

    Process {
        id: decodeImageProcess
        command: ["bash", "-c", `mkdir -p '${StringUtils.shellSingleQuoteEscape(root.imageDecodePath)}' && { [ -s '${StringUtils.shellSingleQuoteEscape(root.imageDecodeFilePath)}' ] || printf '%s' '${StringUtils.shellSingleQuoteEscape(root.entry)}' | ${Cliphist.cliphistBinary} decode > '${StringUtils.shellSingleQuoteEscape(root.imageDecodeFilePath)}'; }`]
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                root.source = root.imageDecodeFilePath;
            } else {
                console.error("[CliphistImage] Failed to decode image for entry:", root.entry);
                root.source = "";
            }
        }
    }

    Component.onDestruction: {
        if (!root.sourcePath && root.entryNumber > 0) {
            Quickshell.execDetached(["bash", "-c", `rm -f '${StringUtils.shellSingleQuoteEscape(root.imageDecodeFilePath)}'`]);
        }
    }

    layer.enabled: true
    layer.effect: OpacityMask {
        maskSource: Rectangle {
            width: image.width
            height: image.height
            radius: root.radius
        }
    }

    StyledImage {
        id: image
        anchors.fill: parent

        source: root.source ? Qt.resolvedUrl(root.source) : ""
        fillMode: Image.PreserveAspectFit
        antialiasing: true
        asynchronous: true
        sourceSize.width: root.maxWidth > 0 ? Math.round(root.maxWidth * 2) : undefined
        sourceSize.height: root.maxHeight > 0 ? Math.round(root.maxHeight * 2) : undefined

        width: root.imageWidth * root.scale
        height: root.imageHeight * root.scale
    }

    Loader {
        id: blurLoader
        active: root.blur
        anchors.fill: image
        sourceComponent: GaussianBlur {
            source: image
            radius: 35
            samples: radius * 2 + 1

            Rectangle {
                anchors.fill: parent
                color: ColorUtils.transparentize(Appearance.colors.colLayer0, 0.5)

                Column {
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    MaterialSymbol {
                        visible: width <= image.width
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "visibility_off"
                        font.pixelSize: 28
                    }
                    StyledText {
                        visible: width <= image.width
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.blurText
                        color: Appearance.colors.colOnSurface
                        font.pixelSize: Appearance.font.pixelSize.smallie
                    }
                }
            }
        }
    }
}
