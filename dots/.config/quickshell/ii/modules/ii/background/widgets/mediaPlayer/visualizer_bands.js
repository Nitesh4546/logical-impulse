.pragma library

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/widgets/visualizer_bands.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

function toLobes(values, lobes, maxValue) {
    const result = [];
    if (lobes <= 0)
        return result;

    const scale = maxValue > 0 ? maxValue : 1;
    const count = values ? values.length : 0;
    for (let lobe = 0; lobe < lobes; lobe++) {
        if (count === 0) {
            result.push(0);
            continue;
        }
        const start = Math.floor(lobe * count / lobes);
        const end = Math.floor((lobe + 1) * count / lobes);
        let sum = 0;
        let samples = 0;
        for (let i = start; i < end && i < count; i++) {
            sum += values[i];
            samples++;
        }
        const value = samples > 0 ? sum / samples : values[Math.min(start, count - 1)];
        result.push(clamp01(value / scale));
    }
    return result;
}

var ATTACK = 0.55;
var DECAY = 0.12;
var SETTLE_EPSILON = 0.001;
var LOBES = 12;

function envelope(current, target, attack, decay) {
    const from = isFinite(current) ? current : 0;
    const to = isFinite(target) ? target : 0;
    return from + (to - from) * (to > from ? attack : decay);
}

function clamp01(value) {
    if (!isFinite(value))
        return 0;
    return Math.max(0, Math.min(1, value));
}
