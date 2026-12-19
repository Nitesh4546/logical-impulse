.pragma library

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/widgets/shapes/path-length.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

var DEFAULT_SAMPLES = 16;

function pointOnCubic(cubic, t) {
    const u = 1 - t;
    return {
        x: cubic.anchor0X * u * u * u
            + cubic.control0X * 3 * t * u * u
            + cubic.control1X * 3 * t * t * u
            + cubic.anchor1X * t * t * t,
        y: cubic.anchor0Y * u * u * u
            + cubic.control0Y * 3 * t * u * u
            + cubic.control1Y * 3 * t * t * u
            + cubic.anchor1Y * t * t * t
    };
}

function cubicLength(cubic, samples) {
    if (!cubic)
        return 0;
    const steps = Math.max(1, Math.round(samples > 0 ? samples : DEFAULT_SAMPLES));
    let length = 0;
    let previous = { x: cubic.anchor0X, y: cubic.anchor0Y };
    for (let step = 1; step <= steps; step++) {
        const point = pointOnCubic(cubic, step / steps);
        length += Math.hypot(point.x - previous.x, point.y - previous.y);
        previous = point;
    }
    return isFinite(length) ? length : 0;
}

function measureCubics(cubics, samples) {
    const count = cubics && typeof cubics.length === "number" ? cubics.length : 0;
    const lengths = [0];
    let total = 0;
    for (let i = 0; i < count; i++) {
        total += cubicLength(cubics[i], samples);
        lengths.push(total);
    }
    return { total: total, lengths: lengths };
}

function dashForProgress(total, progress) {
    const length = isFinite(total) && total > 0 ? total : 0;
    const fraction = isFinite(progress) ? Math.max(0, Math.min(1, progress)) : 0;
    return [length * fraction, length];
}

function dashInPenWidths(total, progress, lineWidth) {
    const width = isFinite(lineWidth) && lineWidth > 0 ? lineWidth : 1;
    return dashForProgress(total, progress).map(value => value / width);
}
