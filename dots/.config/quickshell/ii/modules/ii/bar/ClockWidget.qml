import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell

Item {
    id: root
    property bool borderless: Config.options.bar.borderless
    property bool showDate: Config.options.bar.verbose
    readonly property bool isPills: Config.options?.bar?.style === "pills"
    implicitWidth: rowLayout.implicitWidth
    implicitHeight: isPills ? (Config.options?.bar?.pills?.height ?? Appearance.sizes.baseBarHeight) : Appearance.sizes.barHeight
    width: implicitWidth
    height: implicitHeight

    RowLayout {
        id: rowLayout
        anchors.centerIn: parent
        spacing: isPills ? 6 : 4

        StyledText {
            font.pixelSize: isPills ? Appearance.font.pixelSize.small : Appearance.font.pixelSize.large
            font.weight: Font.Normal
            color: isPills ? Appearance.colors.colOnLayer0 : Appearance.colors.colOnLayer1
            text: DateTime.time
        }

        StyledText {
            visible: root.showDate && !isPills
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer1
            text: "•"
        }

        StyledText {
            visible: root.showDate
            font.pixelSize: Appearance.font.pixelSize.small
            color: isPills ? Appearance.colors.colOnLayer0 : Appearance.colors.colOnLayer1
            text: isPills ? Qt.locale().toString(DateTime.clock.date, "ddd, d MMM") : DateTime.longDate
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: !Config.options.bar.tooltips.clickToShow
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.isPills && (Config.options?.bar?.island?.enable ?? false)) {
                GlobalStates.islandOpen = !GlobalStates.islandOpen;
            } else {
                GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
            }
        }

        ClockWidgetPopup {
            hoverTarget: root.isPills ? null : mouseArea
        }
    }
}
