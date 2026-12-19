import qs.modules.common
import qs.modules.common.widgets
import QtQuick

RippleButton {
    id: button

    required default property Item content
    property bool extraActiveCondition: false

    buttonRadius: Appearance.rounding.full
    implicitHeight: Math.max(content.implicitHeight, 26)
    implicitWidth: implicitHeight
    contentItem: content

}
