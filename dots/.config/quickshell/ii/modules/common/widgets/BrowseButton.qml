pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

RippleButton {
    id: root
    property string materialIcon: "folder_open"
    property string buttonLabel: Translation.tr("Browse...")

    implicitHeight: 34
    implicitWidth: contentRow.implicitWidth + 24
    buttonRadius: Appearance.rounding.full
    colBackground: Appearance.colors.colPrimary
    colBackgroundHover: Appearance.colors.colPrimaryHover
    colRipple: Appearance.colors.colPrimaryActive

    contentItem: Item {}

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        MaterialSymbol {
            text: root.materialIcon.length > 0 ? root.materialIcon : (root.icon.name ? root.icon.name : "folder_open")
            iconSize: 16
            color: Appearance.colors.colOnPrimary
        }

        StyledText {
            text: (root.buttonText && root.buttonText.length > 0) ? root.buttonText : root.buttonLabel
            font.weight: Font.DemiBold
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colOnPrimary
        }
    }
}
