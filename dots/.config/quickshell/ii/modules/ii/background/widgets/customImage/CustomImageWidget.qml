pragma ComponentBehavior: Bound

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/bundled/custom-image/Widget.qml
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: GPL-3.0

import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.ii.background.widgets

AbstractBackgroundWidget {
    id: root

    configEntryName: "customImage"

    readonly property string imagePath: root.configEntry?.path ?? ""
    readonly property bool transparentBackground: root.configEntry?.transparentBackground ?? true
    readonly property bool animated: root.imagePath.toLowerCase().endsWith(".gif")
    readonly property string shapeName: root.configEntry?.shape ?? "Cookie4Sided"
    readonly property bool shapeless: root.shapeName === "None"
    readonly property real configSize: root.configEntry?.size ?? 200
    property real dragSize: -1
    readonly property real effectiveSize: dragSize > 0 ? dragSize : configSize
    property real widgetSize: effectiveSize
    property bool dropHover: false

    implicitWidth: effectiveSize
    implicitHeight: effectiveSize
    width: implicitWidth
    height: implicitHeight

    function getShape(name) {
        switch (name) {
            case "Circle":        return MaterialShape.Shape.Circle;
            case "Square":        return MaterialShape.Shape.Square;
            case "Slanted":       return MaterialShape.Shape.Slanted;
            case "Arch":          return MaterialShape.Shape.Arch;
            case "Fan":           return MaterialShape.Shape.Fan;
            case "Arrow":         return MaterialShape.Shape.Arrow;
            case "SemiCircle":    return MaterialShape.Shape.SemiCircle;
            case "Oval":          return MaterialShape.Shape.Oval;
            case "Pill":          return MaterialShape.Shape.Pill;
            case "Triangle":      return MaterialShape.Shape.Triangle;
            case "Diamond":       return MaterialShape.Shape.Diamond;
            case "ClamShell":     return MaterialShape.Shape.ClamShell;
            case "Pentagon":      return MaterialShape.Shape.Pentagon;
            case "Gem":           return MaterialShape.Shape.Gem;
            case "Sunny":         return MaterialShape.Shape.Sunny;
            case "VerySunny":     return MaterialShape.Shape.VerySunny;
            case "Cookie4Sided":  return MaterialShape.Shape.Cookie4Sided;
            case "Cookie6Sided":  return MaterialShape.Shape.Cookie6Sided;
            case "Cookie7Sided":  return MaterialShape.Shape.Cookie7Sided;
            case "Cookie9Sided":  return MaterialShape.Shape.Cookie9Sided;
            case "Cookie12Sided": return MaterialShape.Shape.Cookie12Sided;
            case "Ghostish":      return MaterialShape.Shape.Ghostish;
            case "Clover4Leaf":   return MaterialShape.Shape.Clover4Leaf;
            case "Clover8Leaf":   return MaterialShape.Shape.Clover8Leaf;
            case "Burst":         return MaterialShape.Shape.Burst;
            case "SoftBurst":     return MaterialShape.Shape.SoftBurst;
            case "Boom":          return MaterialShape.Shape.Boom;
            case "SoftBoom":      return MaterialShape.Shape.SoftBoom;
            case "Flower":        return MaterialShape.Shape.Flower;
            case "Puffy":         return MaterialShape.Shape.Puffy;
            case "PuffyDiamond":  return MaterialShape.Shape.PuffyDiamond;
            case "PixelCircle":   return MaterialShape.Shape.PixelCircle;
            case "PixelTriangle": return MaterialShape.Shape.PixelTriangle;
            case "Bun":           return MaterialShape.Shape.Bun;
            case "Heart":         return MaterialShape.Shape.Heart;
            default:              return MaterialShape.Shape.Cookie4Sided;
        }
    }

    StyledDropShadow {
        id: shapeShadow
        target: imageShape
        visible: !root.shapeless && (!root.transparentBackground || root.imagePath === "")
    }

    MaterialShape {
        id: imageShape
        anchors.fill: parent
        z: 0
        color: ((root.transparentBackground && root.imagePath !== "") || root.shapeless)
            ? "transparent" : Appearance.colors.colPrimaryContainer
        shape: root.getShape(root.shapeName)

        layer.enabled: !root.shapeless
        layer.smooth: true
        layer.effect: OpacityMask {
            maskSource: MaterialShape {
                width: imageShape.width
                height: imageShape.height
                shape: root.getShape(root.shapeName)
                color: "white"
            }
        }

        Image {
            anchors.fill: parent
            source: (root.imagePath !== "" && !root.animated)
                ? (root.imagePath.startsWith("/") ? ("file://" + root.imagePath) : root.imagePath)
                : ""
            fillMode: root.shapeless ? Image.PreserveAspectFit : Image.PreserveAspectCrop
            cache: true
            asynchronous: true
            antialiasing: true
            mipmap: true
            visible: root.imagePath !== "" && !root.animated
        }

        AnimatedImage {
            anchors.fill: parent
            source: (root.imagePath !== "" && root.animated)
                ? (root.imagePath.startsWith("/") ? ("file://" + root.imagePath) : root.imagePath)
                : ""
            fillMode: root.shapeless ? Image.PreserveAspectFit : Image.PreserveAspectCrop
            antialiasing: true
            visible: root.imagePath !== "" && root.animated
            playing: visible && !(GameMode.active && ((Config.options?.gameMode?.pauseBackground ?? true) || (Config.options?.gameMode?.disableAnimations ?? true)))
        }

        // Placeholder icon when no image path is set
        MaterialSymbol {
            anchors.centerIn: parent
            iconSize: root.widgetSize / 3
            text: root.dropHover ? "download" : "image"
            fill: root.dropHover ? 1 : 0
            color: root.dropHover
                ? Appearance.colors.colPrimary
                : Appearance.colors.colOnPrimaryContainer
            visible: root.imagePath === ""
            Behavior on color {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }
        }

        DropArea {
            anchors.fill: parent
            keys: ["text/uri-list"]
            onEntered: (drag) => {
                drag.accept(Qt.CopyAction);
                root.dropHover = true;
            }
            onExited: {
                root.dropHover = false;
            }
            onDropped: (drop) => {
                if (drop.hasUrls && drop.urls.length > 0) {
                    var cleanPath = drop.urls[0].toString().replace("file://", "");
                    var ext = cleanPath.split(".").pop().toLowerCase();
                    var accepted = ["png", "jpg", "jpeg", "webp", "avif", "bmp", "gif", "tiff", "tif"];
                    if (accepted.indexOf(ext) !== -1 && root.configEntry) {
                        root.configEntry.path = cleanPath;
                    }
                }
                root.dropHover = false;
            }
        }
    }

    // Resize Handle at bottom right
    Rectangle {
        id: resizeHandle
        width: 18
        height: 18
        radius: Appearance.rounding.unsharpenmore
        color: Appearance.colors.colOnPrimaryContainer
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: 6
        }
        opacity: (root.containsMouse || resizeArea.containsMouse || resizeArea.pressed) ? 0.6 : 0
        visible: opacity > 0 && root.draggable
        z: 10

        Behavior on opacity {
            NumberAnimation { duration: 150 }
        }

        MouseArea {
            id: resizeArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.SizeFDiagCursor
            preventStealing: true

            property real startSize: 0
            property real startX: 0
            property real startY: 0

            onPressed: (mouse) => {
                startSize = root.effectiveSize;
                var globalPos = mapToItem(null, mouse.x, mouse.y);
                startX = globalPos.x;
                startY = globalPos.y;
            }
            onPositionChanged: (mouse) => {
                if (!pressed) return;
                var globalPos = mapToItem(null, mouse.x, mouse.y);
                var delta = Math.max(globalPos.x - startX, globalPos.y - startY);
                root.dragSize = Math.max(80, Math.min(800, startSize + delta));
            }
            onReleased: {
                var finalSize = Math.round(root.effectiveSize);
                if (root.configEntry) {
                    root.configEntry.size = finalSize;
                }
                root.dragSize = -1;
            }
        }
    }
}
