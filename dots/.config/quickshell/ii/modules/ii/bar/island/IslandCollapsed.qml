pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root

    property bool vertical: Config.options.bar.vertical
    readonly property real effectivePillHeight: Config.options?.bar?.pills?.height ?? (vertical ? Appearance.sizes.baseVerticalBarWidth : Appearance.sizes.baseBarHeight)
    implicitHeight: vertical ? Math.max(70, stateLayout.implicitHeight + 8) : effectivePillHeight
    implicitWidth: vertical ? effectivePillHeight : Math.max(80, stateLayout.implicitWidth + 8)

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Appearance.animation.elementMoveFast.duration
            easing.type: Appearance.animation.elementMoveFast.type
            easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
        }
    }
    Behavior on implicitHeight {
        NumberAnimation {
            duration: Appearance.animation.elementMoveFast.duration
            easing.type: Appearance.animation.elementMoveFast.type
            easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
        }
    }

    GridLayout {
        id: stateLayout
        anchors.centerIn: parent
        columns: root.vertical ? 1 : 2
        rowSpacing: 0
        columnSpacing: 6

        StyledText {
            Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            text: DateTime.time
            font.pixelSize: Appearance.font.pixelSize.small
            font.weight: Font.Normal
            color: Appearance.colors.colOnLayer0
        }

        StyledText {
            Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            text: root.vertical ? DateTime.shortDate : Qt.locale().toString(DateTime.clock.date, "ddd, d MMM")
            font.pixelSize: Appearance.font.pixelSize.smaller
            font.weight: Font.Normal
            color: Appearance.colors.colOnLayer0
        }
    }
}
