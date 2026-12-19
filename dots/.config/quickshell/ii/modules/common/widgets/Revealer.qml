import qs.modules.common
import QtQuick

/**
 * Recreation of GTK revealer. Expects one single child.
 */
Item {
    id: root
    property bool reveal
    property bool vertical: false
    clip: true

    readonly property real targetWidth: (children.length > 0 && children[0].implicitWidth > 0) ? children[0].implicitWidth : childrenRect.width
    readonly property real targetHeight: (children.length > 0 && children[0].implicitHeight > 0) ? children[0].implicitHeight : childrenRect.height

    implicitWidth: (reveal || vertical) ? targetWidth : 0
    implicitHeight: (reveal || !vertical) ? targetHeight : 0
    visible: reveal || (implicitWidth > 0 && !vertical) || (implicitHeight > 0 && vertical)

    Behavior on implicitWidth {
        enabled: !vertical
        animation: Appearance.animation.elementMoveEnter.numberAnimation.createObject(this)
    }
    Behavior on implicitHeight {
        enabled: vertical
        animation: Appearance.animation.elementMoveEnter.numberAnimation.createObject(this)
    }
}
