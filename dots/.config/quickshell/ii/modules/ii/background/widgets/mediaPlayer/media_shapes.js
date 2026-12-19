.pragma library

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/bundled/nandoroid-media/media_shapes.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

.import "../../../../common/widgets/shapes/shapes/rounded-polygon.js" as RoundedPolygon
.import "../../../../common/widgets/shapes/shapes/corner-rounding.js" as CornerRounding
.import "../../../../common/widgets/shapes/shapes/morph.js" as MorphLib
.import "../../../../common/widgets/shapes/shapes/shape_morph.js" as ShapeMorph

var PILL_ASPECT = 192 / 66;

var _capsule = null;
function capsule() {
    if (_capsule === null)
        _capsule = RoundedPolygon.RoundedPolygon.rectangle(
            PILL_ASPECT, 1, new CornerRounding.CornerRounding(0.5));
    return _capsule;
}

var _cookieRaw = null;
function cookieRaw() {
    if (_cookieRaw === null)
        _cookieRaw = liveCookieRaw([], 12);
    return _cookieRaw;
}

var _bodyMorph = null;
function bodyMorph() {
    if (_bodyMorph === null)
        _bodyMorph = new MorphLib.Morph(capsule(), cookieRaw());
    return _bodyMorph;
}

function bodyAt(t) {
    var clamped = Math.max(0, Math.min(1, t));
    if (clamped >= 0.999)
        return ShapeMorph.pinned(bodyMorph().asCubics(1));
    return ShapeMorph.bounded(bodyMorph().asCubics(clamped));
}

var _ringMorph = null;
function ringMorph() {
    if (_ringMorph === null)
        _ringMorph = new MorphLib.Morph(
            RoundedPolygon.RoundedPolygon.circle(12, 0.5), cookieRaw());
    return _ringMorph;
}

function ringAt(t) {
    return ringMorph().asCubics(Math.max(0, Math.min(1, t)));
}

var _ringMeasureT = null;
var _ringMeasured = null;
function ringMeasuredAt(t, measureCubics) {
    var clamped = Math.max(0, Math.min(1, t));
    if (_ringMeasureT === clamped && _ringMeasured !== null) return _ringMeasured;
    var cubics = ringAt(clamped);
    _ringMeasureT = clamped;
    _ringMeasured = { cubics: cubics, measure: measureCubics(cubics) };
    return _ringMeasured;
}

function liveCookieRaw(levels, lobes) {
    var count = lobes || 12;
    var radii = [];
    for (var i = 0; i < count; i++) {
        var level = i < levels.length ? Math.max(0, Math.min(1, levels[i])) : 0;
        radii.push((0.8 + level * 0.14) * 0.5);
    }
    var cos30 = Math.cos(Math.PI / 6), sin30 = Math.sin(Math.PI / 6);
    return RoundedPolygon.RoundedPolygon.starPerLobe(
        count, 0.5, radii, new CornerRounding.CornerRounding(0.25))
        .transformed(function (x, y) {
            return { x: x * cos30 - y * sin30, y: x * sin30 + y * cos30 };
        });
}
