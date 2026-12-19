// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/functions/cavaBands.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: GPL-3.0

.pragma library

// Reshaping the cava spectrum for a consumer that wants a different number of
// bars, or a 0..1 level instead of the raw range.
//
// The band count and the value range are the producer's, not a preference:
// CavaService launches cava with scripts/cava/raw_output_config.txt, which asks
// for a fixed number of bars in a fixed ascii range. A widget that wants 20
// dots or one bar per 12 pixels of monitor resamples that array - it does not
// redeclare the count and hope the two numbers stay equal, which is exactly how
// CavaService's own `barCount: 32` ended up disagreeing with the 50 bars the
// process emits.

function _zeros(count) {
    const out = [];
    for (let i = 0; i < count; i++) out.push(0);
    return out;
}

// `values` mapped onto exactly `targetCount` bands.
//
// Upsampling interpolates between neighbouring bands so a wide bar row reads as
// a curve rather than a staircase. Downsampling averages every source band that
// falls in an output band instead of picking one index out of the range: a
// nearest-index pick silently drops a peak sitting between two picked indices,
// which is the difference between a spectrum that moves and one that looks
// half-dead at low bar counts.
function resample(values, targetCount) {
    const target = Math.floor(targetCount);
    if (!(target > 0)) return [];

    const src = values || [];
    const n = src.length;
    if (n === 0) return _zeros(target);
    if (n === target) return src.slice();

    const out = [];
    if (n === 1 || target === 1) {
        let total = 0;
        for (let i = 0; i < n; i++) total += src[i];
        const mean = total / n;
        for (let i = 0; i < target; i++) out.push(n === 1 ? src[0] : mean);
        return out;
    }

    if (target > n) {
        for (let i = 0; i < target; i++) {
            const pos = (i * (n - 1)) / (target - 1);
            const low = Math.floor(pos);
            const high = Math.min(n - 1, low + 1);
            const mix = pos - low;
            out.push((src[low] * (1 - mix)) + (src[high] * mix));
        }
        return out;
    }

    for (let i = 0; i < target; i++) {
        const from = Math.floor((i * n) / target);
        const to = Math.max(from + 1, Math.floor(((i + 1) * n) / target));
        let sum = 0;
        for (let j = from; j < to; j++) sum += src[j];
        out.push(sum / (to - from));
    }
    return out;
}

// `values` as levels in 0..1 against the producer's range, clamped: cava's
// autosens can overshoot its own maximum, and a bar taller than its container
// draws outside it.
function normalize(values, maxValue) {
    const src = values || [];
    if (!(maxValue > 0)) return _zeros(src.length);

    const out = [];
    for (let i = 0; i < src.length; i++) {
        const level = src[i] / maxValue;
        out.push(level < 0 ? 0 : (level > 1 ? 1 : level));
    }
    return out;
}

// The whole job in one call: the raw spectrum as `targetCount` levels in 0..1.
function bands(values, targetCount, maxValue) {
    return normalize(resample(values, targetCount), maxValue);
}

