pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root
    spacing: 0

    property string accentRole: Config.options.background.widgets.clock.digital.accent ?? "primary"
    property var textHorizontalAlignment: Text.AlignHCenter

    readonly property color colToneA: {
        if (root.accentRole === "secondary") return Appearance.colors.colSecondary;
        if (root.accentRole === "tertiary") return Appearance.colors.colTertiary;
        return Appearance.colors.colPrimary;
    }

    readonly property color colToneB: {
        if (root.accentRole === "secondary") return Appearance.colors.colSecondaryContainer;
        if (root.accentRole === "tertiary") return Appearance.colors.colTertiaryContainer;
        return Appearance.colors.colPrimaryContainer;
    }

    readonly property real fontSize: Config.options.background.widgets.clock.digital.font.size ?? 90

    readonly property font digitFont: Qt.font({
        family: Config.options.background.widgets.clock.digital.font.family ?? "Google Sans Flex",
        pixelSize: root.fontSize,
        weight: 1000,
        bold: true,
        variableAxes: ({
            "wght": 1000,
            "ROND": 100,
            "wdth": 100
        })
    })

    TextMetrics {
        id: digitMetrics
        font: root.digitFont
        text: "8"
    }

    readonly property real cellWidth: Math.max(digitMetrics.width, Math.round(root.fontSize * 0.65))
    readonly property real cellHeight: Math.round(root.fontSize * 0.8)

    readonly property string timeFormat: Config.options?.time?.format ?? "hh:mm"
    readonly property bool hasAmPm: /ap|a/i.test(timeFormat)
    readonly property bool padHour: /hh|HH/.test(timeFormat)

    readonly property string formattedHour: {
        const d = DateTime.clock.date;
        let h = d.getHours();
        if (hasAmPm) {
            h = h % 12 || 12;
        }
        return h.toString().padStart(2, "0");
    }
    readonly property string formattedMinute: DateTime.clock.date.getMinutes().toString().padStart(2, "0")

    readonly property string digitH0: formattedHour.length > 1 ? formattedHour[0] : ""
    readonly property string digitH1: formattedHour.length > 1 ? formattedHour[1] : formattedHour[0]
    readonly property string digitM0: formattedMinute[0]
    readonly property string digitM1: formattedMinute[1]

    component DigitCell: Item {
        id: cellRoot
        required property string digit
        required property color digitColor

        width: root.cellWidth
        height: root.cellHeight
        clip: false

        StyledText {
            id: digitText
            width: parent.width
            height: parent.height
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: cellRoot.digit
            color: cellRoot.digitColor
            font: root.digitFont
            animateChange: Config.options.background.widgets.clock.digital.animateChange
            visible: text !== ""
        }
    }

    Item {
        id: digitGridContainer
        implicitWidth: root.cellWidth * 2
        implicitHeight: root.cellHeight * 2
        Layout.alignment: root.textHorizontalAlignment === Text.AlignLeft ? Qt.AlignLeft : (root.textHorizontalAlignment === Text.AlignRight ? Qt.AlignRight : Qt.AlignHCenter)

        StyledDropShadow {
            target: digitGrid
            radius: 6
            color: ColorUtils.applyAlpha(Appearance.colors.colShadow, 0.35)
        }

        Item {
            id: digitGrid
            anchors.fill: parent

            // Row 0: Hours
            // Top-left: Tone A
            DigitCell {
                x: 0
                y: 0
                digit: root.digitH0
                digitColor: root.colToneA
            }

            // Top-right: Tone B
            DigitCell {
                x: root.cellWidth
                y: 0
                digit: root.digitH1
                digitColor: root.colToneB
            }

            // Row 1: Minutes
            // Bottom-left: Tone B
            DigitCell {
                x: 0
                y: root.cellHeight
                digit: root.digitM0
                digitColor: root.colToneB
            }

            // Bottom-right: Tone A
            DigitCell {
                x: root.cellWidth
                y: root.cellHeight
                digit: root.digitM1
                digitColor: root.colToneA
            }
        }
    }

    // Date
    StyledText {
        visible: Config.options.background.widgets.clock.digital.showDate
        text: DateTime.longDate
        color: root.colToneA
        font {
            family: Config.options.background.widgets.clock.digital.font.family ?? "Google Sans Flex"
            pixelSize: Math.round(root.fontSize * 0.22)
            weight: Font.Medium
        }
        Layout.alignment: root.textHorizontalAlignment === Text.AlignLeft ? Qt.AlignLeft : (root.textHorizontalAlignment === Text.AlignRight ? Qt.AlignRight : Qt.AlignHCenter)
        horizontalAlignment: root.textHorizontalAlignment
        Layout.topMargin: 4
    }

    // Quote
    StyledText {
        visible: Config.options.background.widgets.clock.quote.enable && Config.options.background.widgets.clock.quote.text.length > 0
        font.pixelSize: Appearance.font.pixelSize.normal
        text: Config.options.background.widgets.clock.quote.text
        animateChange: false
        color: root.colToneB
        Layout.alignment: root.textHorizontalAlignment === Text.AlignLeft ? Qt.AlignLeft : (root.textHorizontalAlignment === Text.AlignRight ? Qt.AlignRight : Qt.AlignHCenter)
        horizontalAlignment: root.textHorizontalAlignment
    }
}
