.pragma library

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/functions/media_art.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

function youtubeId(url) {
    const m = String(url || "").match(/(?:[?&]v=|youtu\.be\/|\/shorts\/|\/embed\/)([A-Za-z0-9_-]{11})/);
    return m ? m[1] : "";
}

function resolve(artUrl, metadata) {
    if (artUrl && String(artUrl).length > 0)
        return artUrl;
    const url = metadata ? (metadata["xesam:url"] || "") : "";
    const id = youtubeId(url);
    return id ? ("https://i.ytimg.com/vi/" + id + "/hqdefault.jpg") : "";
}
