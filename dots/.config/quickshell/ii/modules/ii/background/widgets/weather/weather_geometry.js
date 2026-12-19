.pragma library

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/widgets/weather_geometry.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

function _rect(x, y, w, h) { return { x: x, y: y, width: w, height: h }; }

var TOP_BAND = 124;
var SIDE_MARGIN = 20;
var FORECAST_GAP = 10;

// Temperature: the big number. Size rides the span.
function temperatureRect(span, width, height, scale) {
    if (span === "1x1") return { x: 16 * scale, y: 10 * scale, size: 44 * scale };
    if (span === "2x1") return { x: 20 * scale, y: 8 * scale, size: 44 * scale };
    if (span === "3x2") return { x: 20 * scale, y: 22 * scale, size: 56 * scale };
    return { x: 20 * scale, y: 16 * scale, size: 48 * scale };
}

// Condition: under the temperature at the small spans, the second column's
// headline at 3x1 and 3x2.
function conditionRect(span, width, height, scale) {
    if (span === "1x1") return { x: 16 * scale, y: 64 * scale, w: 58 * scale };
    if (span === "2x1") return { x: 20 * scale, y: 62 * scale, w: 140 * scale };
    if (span === "3x2") return { x: 148 * scale, y: 34 * scale, w: 150 * scale };
    return { x: 148 * scale, y: 28 * scale, w: 150 * scale };
}

// The glyph container - three shapes, one element.
function glyphRect(span, width, height, scale) {
    if (span === "1x1") return {
        x: width - 44 * scale, y: height - 44 * scale,
        width: 50 * scale, height: 50 * scale,
        rotation: -22, icon: 28 * scale, shape: "leaf"
    };
    if (span === "2x1") return {
        x: width - 76 * scale, y: 0,
        width: 76 * scale, height: height,
        rotation: 0, icon: 36 * scale, shape: "panel"
    };
    if (span === "3x2") return {
        x: width - (16 + 84) * scale, y: (TOP_BAND * scale - 84 * scale) / 2,
        width: 84 * scale, height: 84 * scale,
        rotation: 0, icon: 48 * scale, shape: "ghostish"
    };
    return {
        x: width - (16 + 72) * scale, y: (height - 72 * scale) / 2,
        width: 72 * scale, height: 72 * scale,
        rotation: 0, icon: 42 * scale, shape: "ghostish"
    };
}

function highLowRect(span, width, height, scale) {
    if (span === "3x1") return { x: 20 * scale, y: 74 * scale };
    if (span === "3x2") return { x: 20 * scale, y: 90 * scale };
    return null;
}

function pillsRect(span, width, height, scale) {
    if (span === "3x1") return { x: 148 * scale, y: 60 * scale };
    if (span === "3x2") return { x: 148 * scale, y: 76 * scale };
    return null;
}

function columnDividerRect(span, width, height, scale) {
    if (span === "3x1") return { x: 132 * scale, y: 16 * scale, height: 76 * scale };
    if (span === "3x2") return { x: 132 * scale, y: 20 * scale, height: 84 * scale };
    return null;
}

function sunArcRect(span, width, height, scale) {
    if (span === "1x1") return null;
    if (span === "3x2") {
        var seam = bandDividerRect(span, width, height, scale).y;
        return { horizonY: seam, apexRise: seam * 0.62 };
    }
    return { horizonY: height * 0.74, apexRise: height * 0.42 };
}

function bandDividerRect(span, width, height, scale) {
    if (span !== "3x2") return null;
    return _rect(SIDE_MARGIN * scale, (TOP_BAND - 4) * scale,
                 width - 2 * SIDE_MARGIN * scale, 1);
}

function forecastStripRect(span, width, height, scale) {
    if (span !== "3x2") return null;
    return _rect(SIDE_MARGIN * scale, (TOP_BAND + 16) * scale,
                 width - 2 * SIDE_MARGIN * scale, 68 * scale);
}

function forecastCardRect(index, count, stripWidth, stripHeight, scale) {
    if (!(count > 0) || index < 0 || index >= count) return null;
    var gap = FORECAST_GAP * scale;
    var cardWidth = (stripWidth - gap * (count - 1)) / count;
    return _rect(index * (cardWidth + gap), 0, cardWidth, stripHeight);
}
