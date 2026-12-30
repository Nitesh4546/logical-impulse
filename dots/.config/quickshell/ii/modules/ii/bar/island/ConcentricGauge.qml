pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item {
    id: root

    // Remaining fraction 0.0..1.0 (e.g. 0.72 = 72% left)
    property real outerValue: 0.0
    property real innerValue: 0.0
    property bool hasOuterData: false
    property bool hasInnerData: false
    property bool isPlaceholder: true

    property int gaugeSize: 164
    property int outerWidth: 11
    property int innerWidth: 9
    property int ringGap: 7

    function distinctWeeklyColor(primaryCol, tertiaryCol) {
        const p = Qt.color(primaryCol);
        const t = Qt.color(tertiaryCol);
        const dh = Math.abs(p.hslHue - t.hslHue);
        const hueDist = Math.min(dh, 1.0 - dh);
        const satTooLow = t.hslSaturation < 0.22;
        if (hueDist < 0.14 || satTooLow) {
            const shiftedHue = (Math.max(0, p.hslHue) + 0.30) % 1.0;
            const shiftedSat = Math.max(0.55, p.hslSaturation);
            const shiftedLight = Math.max(0.58, Math.min(0.76, p.hslLightness));
            return Qt.hsla(shiftedHue, shiftedSat, shiftedLight, 1.0);
        }
        return t;
    }

    property color outerAccent: Appearance.colors.colPrimary // 5h limit (wallpaper primary)
    property color innerAccent: distinctWeeklyColor(Appearance.colors.colPrimary, Appearance.m3colors.m3tertiary ?? Appearance.colors.colSecondary) // Weekly limit (distinct wallpaper accent)

    readonly property color colWarm: "#f59e0b"
    readonly property color colCrit: "#ef4444"

    function colorForRemaining(val, baseColor, hasData) {
        if (root.isPlaceholder || !hasData) return ColorUtils.transparentize(Appearance.colors.colOutlineVariant, 0.55);
        if (val <= 0.15) return root.colCrit;
        if (val <= 0.35) return root.colWarm;
        return baseColor;
    }

    property color outerColor: colorForRemaining(root.outerValue, root.outerAccent, root.hasOuterData)
    property color innerColor: colorForRemaining(root.innerValue, root.innerAccent, root.hasInnerData)

    implicitWidth: gaugeSize
    implicitHeight: gaugeSize

    readonly property real startAngle: -90
    readonly property real fullSweep: 360

    readonly property real targetOuterSweep: (root.isPlaceholder || !root.hasOuterData)
        ? 0
        : Math.max(4, Math.min(360, root.outerValue * 360))
    readonly property real targetInnerSweep: (root.isPlaceholder || !root.hasInnerData)
        ? 0
        : Math.max(4, Math.min(360, root.innerValue * 360))

    property bool _revealed: false
    property real animatedOuterSweep: _revealed ? targetOuterSweep : 0
    property real animatedInnerSweep: _revealed ? targetInnerSweep : 0

    Timer {
        id: revealTimer
        interval: 20
        repeat: false
        onTriggered: root._revealed = true
    }

    onVisibleChanged: {
        if (visible) {
            root._revealed = false;
            revealTimer.restart();
        } else {
            root._revealed = false;
        }
    }

    Component.onCompleted: {
        if (visible) revealTimer.restart();
    }

    Behavior on animatedOuterSweep {
        NumberAnimation { duration: 600; easing.type: Easing.OutCubic }
    }
    Behavior on animatedInnerSweep {
        NumberAnimation { duration: 650; easing.type: Easing.OutCubic }
    }
    Behavior on outerColor { ColorAnimation { duration: 250 } }
    Behavior on innerColor { ColorAnimation { duration: 250 } }

    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real outerRadius: (gaugeSize / 2) - (outerWidth / 2) - 4
    readonly property real innerRadius: outerRadius - (outerWidth / 2) - ringGap - (innerWidth / 2)

    Shape {
        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        preferredRendererType: Shape.CurveRenderer

        // Outer track (5-hour window)
        ShapePath {
            strokeColor: root.isPlaceholder
                ? ColorUtils.transparentize(Appearance.colors.colOutlineVariant, 0.72)
                : ColorUtils.transparentize(root.outerAccent, 0.80)
            strokeWidth: root.outerWidth
            capStyle: ShapePath.RoundCap
            strokeStyle: root.isPlaceholder ? ShapePath.DashLine : ShapePath.SolidLine
            dashPattern: [3, 4]
            fillColor: "transparent"

            PathAngleArc {
                centerX: root.cx
                centerY: root.cy
                radiusX: root.outerRadius
                radiusY: root.outerRadius
                startAngle: root.startAngle
                sweepAngle: 359.9
            }
        }

        // Outer value arc (5-hour remaining)
        ShapePath {
            strokeColor: root.animatedOuterSweep > 0.5 ? root.outerColor : "transparent"
            strokeWidth: root.outerWidth
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathAngleArc {
                centerX: root.cx
                centerY: root.cy
                radiusX: root.outerRadius
                radiusY: root.outerRadius
                startAngle: root.startAngle
                sweepAngle: root.animatedOuterSweep
            }
        }

        // Inner track (Weekly window)
        ShapePath {
            strokeColor: root.isPlaceholder
                ? ColorUtils.transparentize(Appearance.colors.colOutlineVariant, 0.78)
                : ColorUtils.transparentize(root.innerAccent, 0.80)
            strokeWidth: root.innerWidth
            capStyle: ShapePath.RoundCap
            strokeStyle: root.isPlaceholder ? ShapePath.DashLine : ShapePath.SolidLine
            dashPattern: [2.5, 4]
            fillColor: "transparent"

            PathAngleArc {
                centerX: root.cx
                centerY: root.cy
                radiusX: root.innerRadius
                radiusY: root.innerRadius
                startAngle: root.startAngle
                sweepAngle: 359.9
            }
        }

        // Inner value arc (Weekly remaining)
        ShapePath {
            strokeColor: root.animatedInnerSweep > 0.5 ? root.innerColor : "transparent"
            strokeWidth: root.innerWidth
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"

            PathAngleArc {
                centerX: root.cx
                centerY: root.cy
                radiusX: root.innerRadius
                radiusY: root.innerRadius
                startAngle: root.startAngle
                sweepAngle: root.animatedInnerSweep
            }
        }
    }

    // Center readout
    ColumnLayout {
        visible: !root.isPlaceholder
        anchors.centerIn: parent
        spacing: 1

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: (!root.isPlaceholder && root.hasOuterData)
                ? `${Math.round(root.outerValue * 100)}%`
                : "—"
            font.pixelSize: 28
            font.weight: Font.Bold
            color: (!root.isPlaceholder && root.hasOuterData)
                ? Appearance.colors.colOnLayer1
                : Appearance.colors.colSubtext
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            text: (!root.isPlaceholder && root.hasOuterData)
                ? Translation.tr("5h left")
                : Translation.tr("No data")
            font.pixelSize: Appearance.font.pixelSize.smaller
            font.weight: Font.Medium
            color: Appearance.colors.colSubtext
        }
    }
}
