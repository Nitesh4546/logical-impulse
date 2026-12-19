.pragma library

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/bundled/nandoroid-media/media_layouts.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

var SPANS = [
    { size: "3x2", cols: 3, rows: 2 },
    { size: "2x2", cols: 2, rows: 2 },
    { size: "2x1", cols: 2, rows: 1 },
    { size: "1x1", cols: 1, rows: 1 }
];

function entryFor(gridSize) {
    for (var i = 0; i < SPANS.length; i++)
        if (SPANS[i].size === gridSize) return SPANS[i];
    return SPANS[0];
}

function spanFor(gridSize) {
    var entry = entryFor(gridSize);
    return { cols: entry.cols, rows: entry.rows };
}
