.pragma library

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/widgets/weather_shapes.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

.import "../../../../common/widgets/shapes/material-shapes.js" as MaterialShapes
.import "../../../../common/widgets/shapes/shapes/rounded-polygon.js" as RoundedPolygon
.import "../../../../common/widgets/shapes/shapes/corner-rounding.js" as CornerRounding
.import "../../../../common/widgets/shapes/shapes/shape_morph.js" as ShapeMorph

var PANEL_ASPECT = 76 / 108;
var PANEL_ROUNDING = 30 / 108;
var LEAF_ROUNDING = 16 / 50;

var _container = ShapeMorph.container(function (name) {
    if (name === "ghostish") {
        return MaterialShapes.getGhostish()
            .transformed(function (x, y) { return { x: x - 0.5, y: y - 0.5 }; });
    }
    if (name === "panel") {
        return RoundedPolygon.RoundedPolygon.rectangle(
            PANEL_ASPECT, 1, new CornerRounding.CornerRounding(PANEL_ROUNDING));
    }
    return RoundedPolygon.RoundedPolygon.rectangle(
        1, 1, new CornerRounding.CornerRounding(LEAF_ROUNDING));
});

function shapeOf(name) { return _container.shapeOf(name); }
function containerAt(fromName, toName, t) { return _container.at(fromName, toName, t); }
