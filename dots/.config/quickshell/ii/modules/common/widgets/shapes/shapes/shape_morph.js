.pragma library

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/widgets/shapes/shape_morph.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

.import "./morph.js" as MorphLib

function bounded(cubics) {
    var minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
    for (var i = 0; i < cubics.length; i++) {
        var c = cubics[i];
        var xs = [c.anchor0X, c.control0X, c.control1X, c.anchor1X];
        var ys = [c.anchor0Y, c.control0Y, c.control1Y, c.anchor1Y];
        for (var j = 0; j < 4; j++) {
            if (xs[j] < minX) minX = xs[j];
            if (xs[j] > maxX) maxX = xs[j];
            if (ys[j] < minY) minY = ys[j];
            if (ys[j] > maxY) maxY = ys[j];
        }
    }
    return { cubics: cubics, minX: minX, minY: minY, maxX: maxX, maxY: maxY };
}

function pinned(cubics, halfWidth, halfHeight) {
    var x = halfWidth === undefined ? 0.5 : halfWidth;
    var y = halfHeight === undefined ? 0.5 : halfHeight;
    return { cubics: cubics, minX: -x, minY: -y, maxX: x, maxY: y };
}

function container(resolve) {
    var shapes = {};
    var morphs = {};

    function shapeOf(name) {
        if (shapes[name] === undefined) shapes[name] = resolve(name);
        return shapes[name];
    }

    function at(fromName, toName, t) {
        var clamped = Math.max(0, Math.min(1, t));
        if (fromName === toName || clamped >= 0.999)
            return bounded(shapeOf(toName).cubics);
        var key = fromName + ">" + toName;
        if (morphs[key] === undefined)
            morphs[key] = new MorphLib.Morph(shapeOf(fromName), shapeOf(toName));
        return bounded(morphs[key].asCubics(clamped));
    }

    return { shapeOf: shapeOf, at: at };
}
