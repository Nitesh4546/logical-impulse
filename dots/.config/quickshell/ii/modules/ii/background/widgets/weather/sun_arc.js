.pragma library

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/widgets/sun_arc.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

var NIGHT_MARGIN = 0.22;
var TAIL_FLATTEN = 0.35;

function minutesFromClock(text) {
    if (typeof text !== "string") return -1;
    var match = text.match(/^\s*(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([AaPp][Mm])?\s*$/);
    if (!match) return -1;
    var hours = Number(match[1]);
    var minutes = Number(match[2]);
    if (minutes > 59) return -1;
    var meridiem = match[4] ? match[4].toLowerCase() : "";
    if (meridiem === "am") {
        if (hours > 12) return -1;
        if (hours === 12) hours = 0;
    } else if (meridiem === "pm") {
        if (hours > 12) return -1;
        if (hours !== 12) hours += 12;
    } else if (hours > 23) {
        return -1;
    }
    return hours * 60 + minutes;
}

function dayProgress(nowMinutes, sunriseText, sunsetText) {
    var rise = minutesFromClock(sunriseText);
    var set = minutesFromClock(sunsetText);
    if (rise < 0 || set < 0 || set <= rise) return null;
    var t = (nowMinutes - rise) / (set - rise);
    return Math.max(0, Math.min(1, t));
}

function isDaylight(nowMinutes, sunriseText, sunsetText) {
    var rise = minutesFromClock(sunriseText);
    var set = minutesFromClock(sunsetText);
    if (rise < 0 || set < 0 || set <= rise) return false;
    return nowMinutes >= rise && nowMinutes <= set;
}

function windowFor(margin) {
    var m = margin > 0 ? margin : 0.001;
    var total = 1 + 2 * m;
    return { uRise: m / total, uSet: (m + 1) / total };
}

function phaseAt(u, window) {
    return (u - window.uRise) / (window.uSet - window.uRise);
}

function heightAt(phase, rise, tailFlatten) {
    var raw = Math.sin(phase * Math.PI) * rise;
    if (phase >= 0 && phase <= 1) return raw;
    var flatten = tailFlatten === undefined ? TAIL_FLATTEN : tailFlatten;
    var into = Math.min(1, (phase < 0 ? -phase : phase - 1) / 0.5);
    var eased = 0.5 - 0.5 * Math.cos(into * Math.PI);
    return raw * (1 - (1 - flatten) * eased);
}

function curveY(u, window, horizonY, apexRise, tailFlatten) {
    return horizonY - heightAt(phaseAt(u, window), apexRise, tailFlatten);
}

function sunU(nowMinutes, sunriseText, sunsetText, window) {
    var rise = minutesFromClock(sunriseText);
    var set = minutesFromClock(sunsetText);
    if (rise < 0 || set < 0 || set <= rise) return null;
    var phase = (nowMinutes - rise) / (set - rise);
    var u = window.uRise + phase * (window.uSet - window.uRise);
    return Math.max(0, Math.min(1, u));
}
