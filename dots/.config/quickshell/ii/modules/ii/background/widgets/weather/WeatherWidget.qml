// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/widgets/DesktopWeatherWidget.qml
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import qs
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import qs.modules.ii.background.widgets
import "weather_geometry.js" as Geometry
import "weather_glyphs.js" as WeatherGlyphs
import "weather_shapes.js" as WeatherShapes
import "sun_arc.js" as SunArc
import "../../../../common/functions/weatherForecast.js" as WeatherForecast

AbstractBackgroundWidget {
    id: root

    configEntryName: "weather"

    property string sizeMode: (root.configEntry && root.configEntry.sizeMode) ? root.configEntry.sizeMode : "3x1"
    property bool showHighLow: root.configEntry ? (root.configEntry.showHighLow ?? true) : true

    readonly property real baseWidth: 132
    readonly property real baseHeight: 108
    readonly property real gap: 12
    readonly property real width1x1: baseWidth
    readonly property real width2x1: (baseWidth * 2) + gap
    readonly property real width3x1: (baseWidth * 3) + (gap * 2)
    readonly property real height2Rows: (baseHeight * 2) + gap

    implicitHeight: sizeMode === "3x2" ? height2Rows : baseHeight
    implicitWidth: {
        if (sizeMode === "1x1") return width1x1;
        if (sizeMode === "2x1") return width2x1;
        return width3x1;
    }
    width: implicitWidth
    height: implicitHeight

    Behavior on implicitWidth { SpanTravel {} }
    Behavior on implicitHeight { SpanTravel {} }
    Behavior on width { SpanTravel {} }
    Behavior on height { SpanTravel {} }

    readonly property real spanW: {
        if (sizeMode === "1x1") return width1x1;
        if (sizeMode === "2x1") return width2x1;
        return width3x1;
    }
    readonly property real spanH: {
        if (sizeMode === "3x2") return height2Rows;
        return baseHeight;
    }
    readonly property var tempSlot: Geometry.temperatureRect(root.sizeMode, root.spanW, root.spanH, 1)
    readonly property var conditionSlot: Geometry.conditionRect(root.sizeMode, root.spanW, root.spanH, 1)
    readonly property var glyphSlot: Geometry.glyphRect(root.sizeMode, root.spanW, root.spanH, 1)

    readonly property string bandSpan: root.sizeMode === "3x2" ? "3x2" : "3x1"
    readonly property real bandH: root.bandSpan === "3x2" ? root.height2Rows : root.baseHeight
    readonly property var highLowSlot: Geometry.highLowRect(root.bandSpan, root.width3x1, root.bandH, 1)
    readonly property var pillsSlot: Geometry.pillsRect(root.bandSpan, root.width3x1, root.bandH, 1)
    readonly property var columnRuleSlot: Geometry.columnDividerRect(root.bandSpan, root.width3x1, root.bandH, 1)

    readonly property bool showsForecast: Geometry.forecastStripRect(root.sizeMode, root.spanW, root.spanH, 1) !== null
    readonly property var stripSlot: Geometry.forecastStripRect("3x2", root.width3x1, root.height2Rows, 1)
    readonly property var bandRuleSlot: Geometry.bandDividerRect("3x2", root.width3x1, root.height2Rows, 1)

    readonly property bool showsSunArc: Geometry.sunArcRect(root.sizeMode, root.spanW, root.spanH, 1) !== null
    readonly property string arcSpan: root.sizeMode === "1x1" ? "2x1" : root.sizeMode
    readonly property var sunArcSlot: Geometry.sunArcRect(root.arcSpan, root.spanW, root.spanH, 1)

    // Data source seam (defaults to Weather service, can be overridden by harness)
    property var weatherSource: Weather

    readonly property var forecastDays: weatherSource.forecast || []
    readonly property string todayIso: {
        weatherSource.forecast;
        return WeatherForecast.localIsoDate(new Date());
    }

    readonly property string weatherIconsDir: Qt.resolvedUrl(Quickshell.shellPath("assets/icons/google-weather"))
    readonly property color contentColor: Appearance.m3colors.m3onSurface
    readonly property var weatherData: weatherSource.data || ({})
    readonly property string temperature: (weatherData.temp || "--").replace(/[^0-9+\-.]/g, "")
    readonly property string feelsLike: (weatherData.tempFeelsLike || "--").replace(/[^0-9+\-.]/g, "")
    readonly property string highTemperature: (weatherData.tempHigh || "--").replace(/[^0-9+\-.]/g, "")
    readonly property string lowTemperature: (weatherData.tempLow || "--").replace(/[^0-9+\-.]/g, "")
    readonly property string condition: weatherData.description || "Unknown"
    readonly property string humidity: weatherData.humidity || "--"
    readonly property string wind: weatherData.wind || "--"
    readonly property string weatherIcon: WeatherGlyphs.glyphFor(
        weatherSource.provider ?? "wttr", root.weatherData.wCode, Icons.isNight())

    DesktopWidgetCard {
        id: card
        anchors.fill: parent
        clipContent: true

        // ---- Sun arc canvas (background) ----
        Rectangle {
            id: sunArcMask
            anchors.fill: parent
            radius: card.radius
            color: "black"
            visible: false
            layer.enabled: true
            layer.smooth: true
            layer.samples: 4
        }

        Canvas {
            id: sunArc
            objectName: "weatherSunArc"
            anchors.fill: parent
            opacity: root.showsSunArc ? 0.32 : 0
            Behavior on opacity { SpanFade {} }
            visible: opacity > 0
            z: 0
            layer.enabled: visible
            layer.smooth: true
            layer.samples: 4
            layer.effect: OpacityMask {
                maskSource: sunArcMask
            }

            readonly property real nightMargin: SunArc.NIGHT_MARGIN
            readonly property real tailFlatten: SunArc.TAIL_FLATTEN
            readonly property var window: SunArc.windowFor(sunArc.nightMargin)

            property real horizonY: root.sunArcSlot.horizonY
            Behavior on horizonY { SpanTravel {} }
            property real apexRise: root.sunArcSlot.apexRise
            Behavior on apexRise { SpanTravel {} }

            property int nowMinutes: 0
            function refreshNow() {
                const now = new Date();
                sunArc.nowMinutes = now.getHours() * 60 + now.getMinutes();
            }
            Component.onCompleted: sunArc.refreshNow()
            onVisibleChanged: if (visible) { sunArc.refreshNow(); sunArc.requestPaint(); }

            Timer {
                interval: 60000
                repeat: true
                running: sunArc.visible && root.visible && !GlobalStates.screenLocked && !(GameMode.active && (Config.options?.gameMode?.pauseBackground ?? true))
                onTriggered: sunArc.refreshNow()
            }

            readonly property string sunriseText: root.weatherData.sunrise ?? "0"
            readonly property string sunsetText: root.weatherData.sunset ?? "0"
            readonly property var sunPosition: SunArc.sunU(
                sunArc.nowMinutes, sunArc.sunriseText, sunArc.sunsetText, sunArc.window)
            readonly property bool daylight: SunArc.isDaylight(
                sunArc.nowMinutes, sunArc.sunriseText, sunArc.sunsetText)
            readonly property color inkColor: root.contentColor

            onNowMinutesChanged: requestPaint()
            onSunriseTextChanged: requestPaint()
            onSunsetTextChanged: requestPaint()
            onInkColorChanged: requestPaint()
            onHorizonYChanged: requestPaint()
            onApexRiseChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.clearRect(0, 0, width, height);
                if (width < 2 || height < 2) return;

                const step = Math.max(1.5, width / 120);
                const yAt = u => SunArc.curveY(u, sunArc.window,
                    sunArc.horizonY, sunArc.apexRise, sunArc.tailFlatten);

                const strokeRange = (from, to, alpha) => {
                    if (to - from < 0.0005) return;
                    ctx.globalAlpha = alpha;
                    ctx.beginPath();
                    let first = true;
                    for (let x = from * width; x <= to * width + 0.001; x += step) {
                        const u = Math.min(to, x / width);
                        const y = yAt(u);
                        first ? ctx.moveTo(u * width, y) : ctx.lineTo(u * width, y);
                        first = false;
                    }
                    const endY = yAt(to);
                    ctx.lineTo(to * width, endY);
                    ctx.stroke();
                };

                ctx.strokeStyle = sunArc.inkColor;
                ctx.lineWidth = 1.5;
                ctx.lineCap = "round";

                strokeRange(0, sunArc.window.uRise, 0.35);
                strokeRange(sunArc.window.uRise, sunArc.window.uSet, 1);
                strokeRange(sunArc.window.uSet, 1, 0.35);
                ctx.globalAlpha = 1;
            }
        }

        // Sun marker on arc
        MaterialSymbol {
            objectName: "weatherSunMarker"
            readonly property real u: sunArc.sunPosition ?? 0
            readonly property real markerSize: Math.max(12, Math.min(18, sunArc.height * 0.15))
            width: markerSize
            height: markerSize
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            x: Math.max(16, Math.min(sunArc.width - 16 - width, sunArc.width * u - width / 2))
            y: SunArc.curveY(u, sunArc.window, sunArc.horizonY,
                sunArc.apexRise, sunArc.tailFlatten) - height / 2
            Behavior on x { SpanTravel {} }
            Behavior on y { SpanTravel {} }
            text: sunArc.daylight ? "sunny" : "bedtime"
            iconSize: markerSize
            fill: 1
            color: root.contentColor
            opacity: {
                if (sunArc.sunPosition === null || !root.showsSunArc) return 0;
                if (sunArc.daylight) return 0.8;
                // Below the horizon (twilight transition):
                // Fade out as it descends along the tail into the night
                if (u > sunArc.window.uSet) {
                    var progress = (u - sunArc.window.uSet) / Math.max(0.001, 1.0 - sunArc.window.uSet);
                    return Math.max(0, 0.8 * (1.0 - progress));
                } else if (u < sunArc.window.uRise) {
                    var progress = (sunArc.window.uRise - u) / Math.max(0.001, sunArc.window.uRise);
                    return Math.max(0, 0.8 * (1.0 - progress));
                }
                return 0;
            }
            Behavior on opacity { SpanFade {} }
            visible: opacity > 0 && sunArc.visible
            z: 0
        }

        // ---- Glyph container (morphing shape) ----
        Item {
            id: glyph
            objectName: "weatherGlyph"
            x: root.glyphSlot.x
            y: root.glyphSlot.y
            width: root.glyphSlot.width
            height: root.glyphSlot.height
            rotation: root.glyphSlot.rotation
            Behavior on x { SpanTravel {} }
            Behavior on y { SpanTravel {} }
            Behavior on width { SpanTravel {} }
            Behavior on height { SpanTravel {} }
            Behavior on rotation { SpanTravel {} }
            z: 1

            Canvas {
                id: glyphCanvas
                anchors.fill: parent

                property string shownShape: root.glyphSlot.shape
                property string fromShape: root.glyphSlot.shape
                property real morphT: 1
                Behavior on morphT { id: morphGate; SpanTravel {} }
                readonly property string targetShape: root.glyphSlot.shape
                onTargetShapeChanged: {
                    glyphCanvas.fromShape = glyphCanvas.shownShape;
                    glyphCanvas.shownShape = glyphCanvas.targetShape;
                    morphGate.enabled = false;
                    morphT = 0;
                    morphGate.enabled = true;
                    morphT = 1;
                }
                readonly property color fillColor: Appearance.colors.colPrimary

                onMorphTChanged: requestPaint()
                onFillColorChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onAvailableChanged: if (available) requestPaint()

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const shape = WeatherShapes.containerAt(
                        glyphCanvas.fromShape, glyphCanvas.shownShape, glyphCanvas.morphT);
                    if (!shape || !shape.cubics || shape.cubics.length === 0) return;
                    const spanX = Math.max(0.001, shape.maxX - shape.minX);
                    const spanY = Math.max(0.001, shape.maxY - shape.minY);
                    const s = Math.min(width / spanX, height / spanY);
                    ctx.save();
                    ctx.translate(width / 2 - (shape.minX + spanX / 2) * s,
                                  height / 2 - (shape.minY + spanY / 2) * s);
                    ctx.scale(s, s);
                    ctx.beginPath();
                    ctx.moveTo(shape.cubics[0].anchor0X, shape.cubics[0].anchor0Y);
                    for (const cubic of shape.cubics)
                        ctx.bezierCurveTo(cubic.control0X, cubic.control0Y,
                            cubic.control1X, cubic.control1Y, cubic.anchor1X, cubic.anchor1Y);
                    ctx.closePath();
                    ctx.fillStyle = glyphCanvas.fillColor;
                    ctx.fill();
                    ctx.restore();
                }
            }

            CustomIcon {
                anchors.centerIn: parent
                source: root.weatherIcon
                iconFolder: root.weatherIconsDir
                width: root.glyphSlot.icon
                height: root.glyphSlot.icon
                Behavior on width { SpanTravel {} }
                Behavior on height { SpanTravel {} }
                colorize: true
                color: Appearance.colors.colOnPrimary
                rotation: -glyph.rotation
            }
        }

        // ---- Temperature ----
        StyledText {
            objectName: "weatherTemp"
            x: root.tempSlot.x
            y: root.tempSlot.y
            Behavior on x { SpanTravel {} }
            Behavior on y { SpanTravel {} }
            text: root.temperature + "°"
            font.pixelSize: Math.round(root.tempSlot.size)
            Behavior on font.pixelSize { SpanTravel {} }
            font.weight: Font.Bold
            color: Appearance.colors.colPrimary
            z: 2
        }

        // ---- Condition text ----
        StyledText {
            objectName: "weatherCondition"
            x: root.conditionSlot.x
            y: root.conditionSlot.y
            width: root.conditionSlot.w
            Behavior on x { SpanTravel {} }
            Behavior on y { SpanTravel {} }
            Behavior on width { SpanTravel {} }
            text: root.condition
            font.pixelSize: root.sizeMode === "1x1" ? Appearance.font.pixelSize.smallest
                : root.sizeMode === "2x1" ? Appearance.font.pixelSize.normal
                : Appearance.font.pixelSize.large
            Behavior on font.pixelSize { SpanTravel {} }
            font.weight: root.sizeMode === "1x1" ? Font.Medium : Font.DemiBold
            Behavior on font.weight { SpanTravel {} }
            color: root.contentColor
            opacity: root.sizeMode === "1x1" ? 0.8 : 1
            Behavior on opacity { SpanFade {} }
            elide: root.sizeMode === "1x1" ? Text.ElideNone : Text.ElideRight
            wrapMode: root.sizeMode === "1x1" ? Text.WordWrap : Text.NoWrap
            maximumLineCount: root.sizeMode === "1x1" ? 2 : 1
            z: 2
        }

        // ---- Feels like (2x1 only) ----
        StyledText {
            x: 20
            y: 84
            text: `Feels like ${root.feelsLike}°`
            font.pixelSize: Appearance.font.pixelSize.smallest
            color: root.contentColor
            opacity: root.sizeMode === "2x1" ? 0.6 : 0
            Behavior on opacity { SpanFade {} }
            visible: opacity > 0
            z: 2
        }

        // ---- High / Low ----
        StyledText {
            objectName: "weatherHighLow"
            x: root.highLowSlot ? root.highLowSlot.x : 0
            y: root.highLowSlot ? root.highLowSlot.y : 0
            Behavior on x { SpanTravel {} }
            Behavior on y { SpanTravel {} }
            text: `High ${root.highTemperature}° · Low ${root.lowTemperature}°`
            font.pixelSize: Appearance.font.pixelSize.smallest
            color: root.contentColor
            opacity: (root.showHighLow && (root.sizeMode === "3x1" || root.sizeMode === "3x2")) ? 0.6 : 0
            Behavior on opacity { SpanFade {} }
            visible: opacity > 0
            z: 2
        }

        // ---- Column divider (3x1 and 3x2) ----
        Rectangle {
            objectName: "weatherColumnRule"
            x: root.columnRuleSlot ? root.columnRuleSlot.x : 0
            y: root.columnRuleSlot ? root.columnRuleSlot.y : 0
            width: 1
            height: root.columnRuleSlot ? root.columnRuleSlot.height : 0
            Behavior on y { SpanTravel {} }
            Behavior on height { SpanTravel {} }
            color: root.contentColor
            opacity: root.sizeMode === "3x1" || root.sizeMode === "3x2" ? 0.15 : 0
            Behavior on opacity { SpanFade {} }
            visible: opacity > 0
            z: 1
        }

        // ---- Humidity and wind pills (3x1 and 3x2) ----
        RowLayout {
            objectName: "weatherPills"
            x: root.pillsSlot ? root.pillsSlot.x : 0
            y: root.pillsSlot ? root.pillsSlot.y : 0
            Behavior on y { SpanTravel {} }
            spacing: 8
            opacity: root.sizeMode === "3x1" || root.sizeMode === "3x2" ? 1 : 0
            Behavior on opacity { SpanFade {} }
            visible: opacity > 0
            z: 2

            Repeater {
                model: [
                    { icon: "humidity_mid", value: root.humidity },
                    { icon: "air", value: root.wind }
                ]
                Rectangle {
                    required property var modelData
                    Layout.preferredHeight: 22
                    implicitWidth: pillRow.implicitWidth + 16
                    radius: 11
                    color: Appearance.m3colors.darkmode ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)
                    RowLayout {
                        id: pillRow
                        anchors.centerIn: parent
                        spacing: 4
                        MaterialSymbol {
                            iconSize: 14
                            text: parent.parent.modelData.icon
                            color: Appearance.colors.colPrimary
                        }
                        StyledText {
                            text: parent.parent.modelData.value
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            font.weight: Font.DemiBold
                            color: root.contentColor
                        }
                    }
                }
            }
        }

        // ---- Band divider (3x2 only) ----
        Rectangle {
            objectName: "weatherBandRule"
            x: root.bandRuleSlot ? root.bandRuleSlot.x : 0
            y: root.bandRuleSlot ? root.bandRuleSlot.y : 0
            width: root.bandRuleSlot ? root.bandRuleSlot.width : 0
            height: 1
            color: root.contentColor
            opacity: root.showsForecast && root.forecastDays.length > 0 ? 0.15 : 0
            Behavior on opacity { SpanFade {} }
            visible: opacity > 0
            z: 1
        }

        // ---- Day-by-day forecast (3x2 only) ----
        Item {
            id: forecastStrip
            objectName: "weatherForecast"
            x: root.stripSlot ? root.stripSlot.x : 0
            y: root.stripSlot ? root.stripSlot.y : 0
            width: root.stripSlot ? root.stripSlot.width : 0
            height: root.stripSlot ? root.stripSlot.height : 0
            opacity: root.showsForecast && root.forecastDays.length > 0 ? 1 : 0
            Behavior on opacity { SpanFade {} }
            visible: opacity > 0
            z: 2

            Repeater {
                model: root.showsForecast || forecastStrip.opacity > 0 ? root.forecastDays : []

                Item {
                    id: dayCard
                    required property int index
                    required property var modelData

                    readonly property var slot: Geometry.forecastCardRect(
                        dayCard.index, root.forecastDays.length,
                        forecastStrip.width, forecastStrip.height, 1)
                    x: dayCard.slot ? dayCard.slot.x : 0
                    width: dayCard.slot ? dayCard.slot.width : 0
                    height: forecastStrip.height

                    Rectangle {
                        anchors.fill: parent
                        radius: Appearance.rounding.small
                        color: Appearance.m3colors.darkmode ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 2

                        StyledText {
                            Layout.alignment: Qt.AlignHCenter
                            text: WeatherForecast.isToday(dayCard.modelData.date, root.todayIso)
                                ? "Today" : WeatherForecast.shortDayName(dayCard.modelData.date, Qt.locale())
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            font.weight: Font.DemiBold
                            color: root.contentColor
                            opacity: 0.8
                        }

                        CustomIcon {
                            Layout.alignment: Qt.AlignHCenter
                            source: WeatherGlyphs.glyphFor(root.weatherSource.provider ?? "wttr", dayCard.modelData.wCode, false)
                            iconFolder: root.weatherIconsDir
                            width: 26
                            height: 26
                            colorize: true
                            color: Appearance.colors.colPrimary
                        }

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 4

                            StyledText {
                                text: dayCard.modelData.high === null ? "—" : `${dayCard.modelData.high}°`
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                font.weight: Font.DemiBold
                                color: root.contentColor
                            }
                            StyledText {
                                text: dayCard.modelData.low === null ? "—" : `${dayCard.modelData.low}°`
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                color: root.contentColor
                                opacity: 0.6
                            }
                        }
                    }
                }
            }
        }
    }
}
