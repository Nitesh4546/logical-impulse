pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    required property string iconName
    required property string valueText
    required property string labelText
    property color accentColor: Appearance.colors.colPrimary

    Layout.fillWidth: true
    implicitHeight: cardRow.implicitHeight + 32
    radius: 16
    color: Appearance.colors.colLayer1
    border.width: 1
    border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.08)

    RowLayout {
        id: cardRow
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        Rectangle {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            Layout.alignment: Qt.AlignVCenter
            radius: 12
            color: ColorUtils.applyAlpha(root.accentColor, 0.14)

            MaterialSymbol {
                anchors.centerIn: parent
                text: root.iconName
                iconSize: 22
                color: root.accentColor
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.valueText
                font.pixelSize: 24
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
            }

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.labelText
                font.pixelSize: 12
                color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.72)
            }
        }
    }
}
