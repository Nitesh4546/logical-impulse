.pragma library

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/bundled/nandoroid-media/cookie_layout.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

var CLOCK_FRAME = 230;
var CLOCK_BADGE = 64;
var BADGE_RATIO = CLOCK_BADGE / CLOCK_FRAME;

function frame(tileWidth, tileHeight, inset) {
    var size = Math.max(0, Math.min(tileWidth, tileHeight) - inset * 2);
    return {
        size: size,
        x: (tileWidth - size) / 2,
        y: (tileHeight - size) / 2
    };
}

function badgeSize(frameSize) {
    return Math.max(0, frameSize) * BADGE_RATIO;
}

function badgeOverlap(frameSize) {
    var badge = badgeSize(frameSize);
    var centreDistance = Math.SQRT2 * (frameSize - badge) / 2;
    return frameSize / 2 + badge / 2 - centreDistance;
}
