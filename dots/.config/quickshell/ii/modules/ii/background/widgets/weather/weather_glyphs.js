.pragma library

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/widgets/weather_glyphs.js
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

function glyphFor(provider, code, night) {
    return provider === "owm" ? _owm(code, night) : _wwo(code, night);
}

function _owm(code, night) {
    var id = Number(code);
    if (id === 800) return night ? "clear_night" : "clear_day";
    if (id === 801) return night ? "partly_cloudy_night" : "partly_cloudy_day";
    if (id >= 200 && id < 300) return "strong_thunderstorms";
    if (id >= 300 && id < 600) return "heavy_rain";
    if (id >= 600 && id < 700) return "heavy_snow";
    if (id >= 700 && id < 800) return "haze_fog_dust_smoke";
    return "cloudy";
}

var _DAY_NIGHT = {
    113: "clear",
    116: "partly_cloudy",
    119: "mostly_cloudy",
    176: "scattered_showers",
    179: "scattered_snow_showers",
    200: "isolated_scattered_thunderstorms",
    353: "scattered_showers",
    368: "scattered_snow_showers",
    386: "isolated_scattered_thunderstorms",
    392: "isolated_scattered_thunderstorms"
};

var _FIXED = {
    122: "cloudy",
    143: "haze_fog_dust_smoke",
    182: "mixed_rain_snow",
    185: "icy",
    227: "blowing_snow",
    230: "blizzard",
    248: "haze_fog_dust_smoke",
    260: "haze_fog_dust_smoke",
    263: "drizzle",
    266: "drizzle",
    281: "icy",
    284: "icy",
    293: "showers_rain",
    296: "showers_rain",
    299: "showers_rain",
    302: "showers_rain",
    305: "heavy_rain",
    308: "heavy_rain",
    311: "icy",
    314: "icy",
    317: "sleet_hail",
    320: "sleet_hail",
    323: "flurries",
    326: "flurries",
    329: "showers_snow",
    332: "showers_snow",
    335: "heavy_snow",
    338: "heavy_snow",
    350: "sleet_hail",
    356: "showers_rain",
    359: "heavy_rain",
    362: "mixed_rain_snow",
    365: "mixed_rain_snow",
    371: "showers_snow",
    374: "sleet_hail",
    377: "sleet_hail",
    389: "strong_thunderstorms",
    395: "strong_thunderstorms"
};

function _wwo(code, night) {
    var key = String(Number(code));
    if (_DAY_NIGHT.hasOwnProperty(key))
        return _DAY_NIGHT[key] + (night ? "_night" : "_day");
    if (_FIXED.hasOwnProperty(key))
        return _FIXED[key];
    return "cloudy";
}
