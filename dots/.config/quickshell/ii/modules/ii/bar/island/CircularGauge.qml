pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Layouts
import qs
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root

    property real value: 0.0 // 0.0 to 1.0
    property string centerValueText: "0%"
    property string centerLabelText: "Metric"
    property string satelliteValueText: ""
    property string satelliteLabelText: ""
    property real warmThreshold: 0.70
    property real critThreshold: 0.90
    property int implicitGaugeSize: 220
    property int arcLineWidth: 12

    implicitWidth: implicitGaugeSize
    implicitHeight: implicitGaugeSize

    readonly property color colNormal: Appearance.colors.colPrimary
    readonly property color colWarm: "#f59e0b"
    readonly property color colCrit: "#ef4444"

    property color gaugeColor: {
        if (root.value >= root.critThreshold) return colCrit;
        if (root.value >= root.warmThreshold) return colWarm;
        return colNormal;
    }

    Behavior on gaugeColor {
        ColorAnimation { duration: 300 }
    }

    readonly property real startAngle: 125
    readonly property real totalSpanAngle: 290
    readonly property real currentSpanAngle: Math.max(3, Math.min(root.totalSpanAngle, root.value * root.totalSpanAngle))

    property real animatedSpanAngle: currentSpanAngle
    Behavior on animatedSpanAngle {
        NumberAnimation {
            duration: 600
            easing.type: Easing.OutCubic
        }
    }

    readonly property real centerX: width / 2
    readonly property real centerY: height / 2
    readonly property real arcRadius: (root.implicitGaugeSize / 2) - root.arcLineWidth - 8

    // Arc Track & Value
    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        preferredRendererType: Shape.CurveRenderer

        // Background Track (Soft Pastel Arc)
        ShapePath {
            strokeColor: Appearance.colors.colPrimaryContainer
            strokeWidth: root.arcLineWidth
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathAngleArc {
                centerX: root.centerX
                centerY: root.centerY
                radiusX: root.arcRadius
                radiusY: root.arcRadius
                startAngle: root.startAngle
                sweepAngle: root.totalSpanAngle
            }
        }

        // Active Value Arc
        ShapePath {
            strokeColor: root.gaugeColor
            strokeWidth: root.arcLineWidth
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathAngleArc {
                centerX: root.centerX
                centerY: root.centerY
                radiusX: root.arcRadius
                radiusY: root.arcRadius
                startAngle: root.startAngle
                sweepAngle: root.animatedSpanAngle
            }
        }
    }

    // Center Information (Large Value over Metric Label)
    ColumnLayout {
        anchors.centerIn: parent
        spacing: 3

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: root.centerValueText
            font.pixelSize: 34
            font.weight: Font.Bold
            color: Appearance.colors.colOnLayer0
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: root.centerLabelText
            font.pixelSize: Appearance.font.pixelSize.normal
            font.weight: Font.Medium
            color: Appearance.colors.colSubtext
        }
    }

    // Satellite Readout on the Bottom-Right Arc Area
    ColumnLayout {
        anchors {
            right: parent.right
            bottom: parent.bottom
            bottomMargin: 14
            rightMargin: 8
        }
        spacing: 1
        visible: root.satelliteValueText !== ""

        StyledText {
            Layout.alignment: Qt.AlignRight
            text: root.satelliteValueText
            font.pixelSize: Appearance.font.pixelSize.small
            font.weight: Font.Bold
            color: Appearance.colors.colOnLayer0
        }

        StyledText {
            Layout.alignment: Qt.AlignRight
            text: root.satelliteLabelText
            font.pixelSize: Appearance.font.pixelSize.smaller
            font.weight: Font.Medium
            color: Appearance.colors.colSubtext
        }
    }
}
