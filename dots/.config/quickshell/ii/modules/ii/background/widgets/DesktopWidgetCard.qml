// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/widgets/WidgetCard.qml
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: GPL-3.0

import QtQuick
import Qt5Compat.GraphicalEffects
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

Item {
    id: root

    property color tint: Appearance.colors.colLayer1Base
    property real radius: Appearance.rounding.large
    property bool shadowEnabled: true
    property bool clipContent: false

    default property alias data: contentItem.data

    StyledDropShadow {
        id: cardShadow
        target: cardRect
        visible: root.shadowEnabled
    }

    Rectangle {
        id: cardRect
        anchors.fill: parent
        radius: root.radius
        color: ColorUtils.transparentize(root.tint, Appearance.backgroundTransparency)
        border.width: 0

        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }
    }

    Item {
        id: contentItem
        anchors.fill: parent
        clip: root.clipContent
        layer.enabled: root.clipContent
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: contentItem.width
                height: contentItem.height
                radius: root.radius
            }
        }
    }
}

