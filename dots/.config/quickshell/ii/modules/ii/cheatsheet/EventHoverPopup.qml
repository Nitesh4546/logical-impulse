import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

ToolTip {
    id: tp
    property var eventItem: null
    property string timeLabel: ""

    readonly property color accentColor: (tp.eventItem && tp.eventItem.color)
        ? Qt.color(tp.eventItem.color)
        : Appearance.colors.colPrimary
    readonly property string descriptionText: (tp.eventItem && (tp.eventItem.description || tp.eventItem.notes))
        ? String(tp.eventItem.description || tp.eventItem.notes).trim()
        : ""
    readonly property string locationText: (tp.eventItem && tp.eventItem.location)
        ? String(tp.eventItem.location).trim()
        : ""

    delay: 180
    timeout: 0
    padding: 10
    verticalPadding: 10
    horizontalPadding: 12

    background: Rectangle {
        radius: Appearance.rounding.small
        color: {
            const c = Qt.color(Appearance.m3colors.m3surfaceContainerHigh ?? Appearance.m3colors.m3surfaceContainer);
            return Qt.rgba(c.r, c.g, c.b, 1.0);
        }
        border.width: 1
        border.color: ColorUtils.transparentize(tp.accentColor, 0.35)
    }

    contentItem: ColumnLayout {
        spacing: 6

        RowLayout {
            Layout.maximumWidth: 260
            spacing: 8

            MaterialSymbol {
                text: "event"
                iconSize: 16
                color: tp.accentColor
            }

            StyledText {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: tp.eventItem ? (tp.eventItem.title || tp.eventItem.name || Translation.tr("Event")) : ""
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
            }
        }

        RowLayout {
            visible: tp.timeLabel.length > 0 || tp.locationText.length > 0
            spacing: 6

            Rectangle {
                visible: tp.timeLabel.length > 0
                radius: Appearance.rounding.full
                color: Appearance.colors.colLayer2
                implicitHeight: 18
                implicitWidth: timeTxt.implicitWidth + 10

                StyledText {
                    id: timeTxt
                    anchors.centerIn: parent
                    text: tp.timeLabel
                    font.pixelSize: 10
                    color: Appearance.colors.colOnLayer2
                }
            }

            StyledText {
                visible: tp.locationText.length > 0
                Layout.maximumWidth: 160
                elide: Text.ElideRight
                text: tp.locationText
                font.pixelSize: 10
                color: Appearance.colors.colSubtext
            }
        }

        StyledText {
            visible: tp.descriptionText.length > 0
            Layout.maximumWidth: 260
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideRight
            text: tp.descriptionText
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
        }

        StyledText {
            text: Translation.tr("Click to view details")
            font.pixelSize: 10
            color: Appearance.colors.colSubtext
            opacity: 0.75
        }
    }
}
