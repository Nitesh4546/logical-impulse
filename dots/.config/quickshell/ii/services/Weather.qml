pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick
import QtPositioning

import qs.modules.common
import "../modules/common/functions/weatherForecast.js" as WeatherForecast

Singleton {
    id: root
    readonly property string provider: "wttr"
    readonly property bool pausedByGameMode: GameMode.active && (Config.options?.gameMode?.pauseServices ?? true)
    // Fetch interval in ms
    readonly property int fetchInterval: (Config.options?.bar?.weather?.fetchInterval ?? 10) * 60 * 1000
    readonly property string city: Config.options?.bar?.weather?.city ?? ""
    readonly property bool useUSCS: Config.options?.bar?.weather?.useUSCS ?? false
    property bool gpsActive: Config.options?.bar?.weather?.enableGPS ?? true

    property bool locating: false
    property string lastDetectedLocation: ""
    property string locationStatus: ""
    property bool isError: false

    onUseUSCSChanged: {
        root.getData();
    }
    onCityChanged: {
        root.getData();
    }
    onGpsActiveChanged: {
        if (gpsActive) {
            root.detectLocation();
        } else {
            root.getData();
        }
    }

    property var location: ({
        valid: false,
        lat: 0,
        lon: 0,
        long: 0
    })

    property var forecast: []

    property var data: ({
        uv: 0,
        humidity: 0,
        sunrise: 0,
        sunset: 0,
        windDir: 0,
        wCode: 0,
        city: "",
        wind: "",
        precip: "",
        visib: "",
        press: "",
        temp: "",
        tempFeelsLike: "",
        tempHigh: "",
        tempLow: "",
        description: "",
        lastRefresh: "",
    })

    function refineData(data) {
        let temp = {};
        temp.description = data?.current?.weatherDesc?.[0]?.value || "";
        temp.uv = data?.current?.uvIndex || 0;
        temp.humidity = (data?.current?.humidity || 0) + "%";
        temp.sunrise = data?.astronomy?.sunrise || "0.0";
        temp.sunset = data?.astronomy?.sunset || "0.0";
        temp.windDir = data?.current?.winddir16Point || "N";
        temp.wCode = data?.current?.weatherCode || "113";
        temp.city = data?.location?.areaName[0]?.value || "City";
        temp.temp = "";
        temp.tempFeelsLike = "";
        temp.tempHigh = "";
        temp.tempLow = "";
        if (root.useUSCS) {
            temp.wind = (data?.current?.windspeedMiles || 0) + " mph";
            temp.precip = (data?.current?.precipInches || 0) + " in";
            temp.visib = (data?.current?.visibilityMiles || 0) + " m";
            temp.press = (data?.current?.pressureInches || 0) + " psi";
            temp.temp += (data?.current?.temp_F || 0);
            temp.tempFeelsLike += (data?.current?.FeelsLikeF || 0);
            temp.temp += "°F";
            temp.tempFeelsLike += "°F";
            temp.tempHigh = Math.round(Number(data?.today?.maxtempF || 0)) + "°F";
            temp.tempLow = Math.round(Number(data?.today?.mintempF || 0)) + "°F";
        } else {
            temp.wind = (data?.current?.windspeedKmph || 0) + " km/h";
            temp.precip = (data?.current?.precipMM || 0) + " mm";
            temp.visib = (data?.current?.visibility || 0) + " km";
            temp.press = (data?.current?.pressure || 0) + " hPa";
            temp.temp += (data?.current?.temp_C || 0);
            temp.tempFeelsLike += (data?.current?.FeelsLikeC || 0);
            temp.temp += "°C";
            temp.tempFeelsLike += "°C";
            temp.tempHigh = Math.round(Number(data?.today?.maxtempC || 0)) + "°C";
            temp.tempLow = Math.round(Number(data?.today?.mintempC || 0)) + "°C";
        }
        temp.lastRefresh = DateTime.time + " • " + DateTime.date;
        root.data = temp;
        root.forecast = WeatherForecast.dailyFromWttr(data?.weather, root.useUSCS);
    }

    function getData() {
        let target = "";
        if (root.gpsActive && root.location.valid && root.location.lat) {
            target = `/${root.location.lat},${root.location.lon || root.location.long}`;
        } else if (root.city && root.city.trim().length > 0) {
            target = `/${formatCityName(root.city)}`;
        }

        const command = `curl -sL "wttr.in${target}?format=j1" | jq '{current: .current_condition[0], location: .nearest_area[0], astronomy: .weather[0].astronomy[0], today: .weather[0], weather: .weather}'`;
        fetcher.command = ["bash", "-c", command];
        fetcher.running = true;
    }

    function formatCityName(cityName) {
        return (cityName || "").trim().split(/\s+/).join('+');
    }

    function detectLocation() {
        if (root.locating) return;
        root.locating = true;
        root.locationStatus = Translation.tr("Detecting location...");
        root.isError = false;
        locatorProc.running = true;
    }

    function useCurrentLocation() {
        if (Config.options?.bar?.weather) {
            Config.options.bar.weather.enableGPS = true;
        }
        root.gpsActive = true;
        root.detectLocation();
    }

    function setManualLocation(cityName) {
        const trimmed = (cityName || "").trim();
        if (Config.options?.bar?.weather) {
            Config.options.bar.weather.enableGPS = false;
            Config.options.bar.weather.city = trimmed;
        }
        root.gpsActive = false;
        root.locationStatus = trimmed ? Translation.tr("Location set: %1").arg(trimmed) : "";
        root.isError = false;
        root.getData();
    }

    function refresh() {
        root.getData();
    }

    Component.onCompleted: {
        if (root.pausedByGameMode) return;
        if (root.gpsActive) {
            if (positionSource.valid) {
                positionSource.start();
            } else {
                root.detectLocation();
            }
        } else {
            root.getData();
        }
    }

    Process {
        id: locatorProc
        command: [
            Directories.scriptPath + "/weather/get_location.py"
        ]
        onExited: (exitCode) => {
            root.locating = false;
            if (exitCode !== 0 && !root.location.valid) {
                root.locationStatus = Translation.tr("Location detection failed");
                root.isError = true;
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text.trim());
                    if (res && res.success) {
                        root.location.lat = res.lat;
                        root.location.lon = res.lon;
                        root.location.long = res.lon;
                        root.location.valid = true;

                        let displayLoc = res.city;
                        if (res.region) displayLoc += `, ${res.region}`;
                        if (res.country) displayLoc += `, ${res.country}`;
                        root.lastDetectedLocation = displayLoc;
                        root.locationStatus = Translation.tr("Detected: %1").arg(displayLoc);
                        root.isError = false;

                        if (Config.options?.bar?.weather) {
                            Config.options.bar.weather.enableGPS = true;
                            if (res.city) {
                                Config.options.bar.weather.city = res.city;
                            }
                        }
                        root.getData();
                    } else {
                        root.locationStatus = res.error || Translation.tr("Location detection failed");
                        root.isError = true;
                    }
                } catch (e) {
                    root.locationStatus = Translation.tr("Error parsing location");
                    root.isError = true;
                }
            }
        }
    }

    Process {
        id: fetcher
        command: ["bash", "-c", ""]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.length === 0)
                    return;
                try {
                    const parsedData = JSON.parse(text);
                    root.refineData(parsedData);
                } catch (e) {
                    console.error(`[WeatherService] ${e.message}`);
                }
            }
        }
    }

    PositionSource {
        id: positionSource
        active: root.gpsActive && !root.pausedByGameMode
        updateInterval: root.fetchInterval

        onPositionChanged: {
            if (position.latitudeValid && position.longitudeValid) {
                root.location.lat = position.coordinate.latitude;
                root.location.lon = position.coordinate.longitude;
                root.location.long = position.coordinate.longitude;
                root.location.valid = true;
                root.getData();
            }
        }

        onValidityChanged: {
            if (!positionSource.valid && root.gpsActive && !root.location.valid) {
                positionSource.stop();
                root.detectLocation();
            }
        }
    }

    Connections {
        target: GameMode
        function onExited() {
            root.getData();
        }
    }

    Timer {
        running: !root.pausedByGameMode
        repeat: true
        interval: Math.max(60000, root.fetchInterval)
        onTriggered: root.getData()
    }
}
