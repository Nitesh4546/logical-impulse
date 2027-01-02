pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
import qs.services
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

/**
 * Automatically reloads generated material colors.
 * It is necessary to run reapplyTheme() on startup because Singletons are lazily loaded.
 */
Singleton {
    id: root
    property string filePath: Directories.generatedMaterialThemePath

    function reapplyTheme() {
        themeFileView.reload()
    }

    property string lastThemedWallpaper: ""
    property string _lastColorsContent: ""
    property int _pendingMode: -1 // -1 none, 0 light, 1 dark

    function applyColors(fileContent) {
        if (!fileContent || fileContent.trim().length === 0) return;
        if (fileContent === root._lastColorsContent) return;
        try {
            const json = JSON.parse(fileContent);
            const bgColor = json.background ? Qt.color(json.background) : Appearance.m3colors.m3background;
            const parsedDark = (bgColor.hslLightness < 0.5);

            // If we're waiting for a mode switch, skip stale opposite-mode writes
            if (root._pendingMode !== -1 && (parsedDark ? 1 : 0) !== root._pendingMode) {
                return;
            }

            root._lastColorsContent = fileContent;
            for (const key in json) {
                if (json.hasOwnProperty(key)) {
                    const camelCaseKey = key.replace(/_([a-z])/g, (g) => g[1].toUpperCase());
                    const m3Key = `m3${camelCaseKey}`;
                    Appearance.m3colors[m3Key] = json[key];
                }
            }
            Appearance.m3colors.darkmode = parsedDark;
            root.lastThemedWallpaper = Config.options?.background?.wallpaperPath ?? "";
            if (root._pendingMode !== -1 && (parsedDark ? 1 : 0) === root._pendingMode) {
                root._pendingMode = -1;
                modeReloadTimer.attempts = 0;
                modeReloadTimer.stop();
            }
        } catch (e) {
            console.warn("[MaterialThemeLoader] Failed to parse colors.json:", e);
        }
    }

    function resetFilePathNextTime() {
        resetFilePathNextWallpaperChange.enabled = true
    }

    Connections {
        id: resetFilePathNextWallpaperChange
        enabled: false
        target: Config.options.background
        function onWallpaperPathChanged() {
            root.filePath = ""
            root.filePath = Directories.generatedMaterialThemePath
            resetFilePathNextWallpaperChange.enabled = false

            const currentWall = Config.options?.background?.wallpaperPath ?? "";
            if (Config.options?.appearance?.wallpaperTheming?.enableAppsAndShell &&
                currentWall.length > 0 && currentWall !== root.lastThemedWallpaper) {
                root.lastThemedWallpaper = currentWall;
                Quickshell.execDetached(["bash", "-c", `${Directories.wallpaperSwitchScriptPath} --noswitch`]);
            }
        }
    }

    Timer {
        id: delayedFileRead
        interval: Config.options?.hacks?.arbitraryRaceConditionDelay ?? 100
        repeat: false
        running: false
        onTriggered: {
            root.applyColors(themeFileView.text())
        }
    }

	FileView { 
        id: themeFileView
        path: Qt.resolvedUrl(root.filePath)
        watchChanges: true
        onFileChanged: {
            this.reload()
            delayedFileRead.start()
        }
        onLoadedChanged: {
            const fileContent = themeFileView.text()
            root.applyColors(fileContent)
        }
        onLoadFailed: root.resetFilePathNextTime();
    }

    Timer {
        id: modeReloadTimer
        property int attempts: 0
        interval: 250
        repeat: true
        running: false
        onTriggered: {
            attempts += 1;
            themeFileView.reload();
            root.applyColors(themeFileView.text());
            if (attempts >= 20) {
                attempts = 0;
                root._pendingMode = -1;
                stop();
            }
        }
    }

    function isDefaultWallpaperPath(p) {
        const cur = String(p ?? "").trim();
        return cur === ""
            || cur.endsWith("/default_wallpaper.png")
            || cur.endsWith("/assets/images/dark.png")
            || cur.endsWith("/assets/images/light.png");
    }

    function setMode(dark: bool, wallpaperOverride) {
        root._pendingMode = dark ? 1 : 0;
        Appearance.m3colors.darkmode = dark;

        const autoTheme = Config.options?.appearance?.autoTheme;
        const useThemeWallpapers = autoTheme?.themeWallpapers ?? false;
        const targetWall = dark ? (autoTheme?.darkWallpaper ?? "") : (autoTheme?.lightWallpaper ?? "");
        const modeStr = dark ? "dark" : "light";
        const cleanWall = FileUtils.trimFileProtocol((targetWall ?? "").trim());
        const currentWall = (Config.options?.background?.wallpaperPath ?? "").trim();
        const defaultTarget = dark ? FirstRunExperience.defaultDarkWallpaperPath : FirstRunExperience.defaultLightWallpaperPath;

        if (wallpaperOverride === "default" || (useThemeWallpapers && cleanWall.length === 0) || root.isDefaultWallpaperPath(currentWall)) {
            Quickshell.execDetached([Directories.wallpaperSwitchScriptPath, "--mode", modeStr, "--image", defaultTarget]);
        } else if (useThemeWallpapers && cleanWall.length > 0) {
            Quickshell.execDetached(["bash", "-c", `${Directories.wallpaperSwitchScriptPath} --mode ${modeStr} --image "${cleanWall}"`]);
        } else {
            Quickshell.execDetached(["bash", "-c", `${Directories.wallpaperSwitchScriptPath} --mode ${modeStr} --noswitch`]);
        }

        modeReloadTimer.attempts = 0;
        modeReloadTimer.restart();
    }

    function toggleLightDark() {
        const currentlyDark = Appearance.m3colors.darkmode;
        root.setMode(!currentlyDark);
    }

    // Auto theme scheduling
    readonly property bool autoThemeEnabled: Config.options?.appearance?.autoTheme?.enable ?? false
    readonly property int lightHour: Config.options?.appearance?.autoTheme?.lightHour ?? 7
    readonly property int lightMinute: Config.options?.appearance?.autoTheme?.lightMinute ?? 0
    readonly property int darkHour: Config.options?.appearance?.autoTheme?.darkHour ?? 19
    readonly property int darkMinute: Config.options?.appearance?.autoTheme?.darkMinute ?? 0

    readonly property int clockHour: DateTime.clock.hours
    readonly property int clockMinute: DateTime.clock.minutes

    property string lastScheduledMode: ""

    function isLightTime(t, from, to) {
        if (from < to) {
            return (t >= from && t < to);
        } else if (from > to) {
            return (t >= from || t < to);
        } else {
            return true;
        }
    }

    function checkSchedule(force = false) {
        if (!root.autoThemeEnabled) return;

        const t = root.clockHour * 60 + root.clockMinute;
        const from = root.lightHour * 60 + root.lightMinute;
        const to = root.darkHour * 60 + root.darkMinute;

        if (from === to) return;

        const targetMode = root.isLightTime(t, from, to) ? "light" : "dark";

        if (force || root.lastScheduledMode !== targetMode) {
            root.lastScheduledMode = targetMode;
            const shouldBeDark = (targetMode === "dark");
            root.setMode(shouldBeDark);
        }
    }

    onClockMinuteChanged: {
        root.checkSchedule(false);
    }

    onAutoThemeEnabledChanged: {
        if (root.autoThemeEnabled) {
            root.checkSchedule(true);
        } else {
            root.lastScheduledMode = "";
        }
    }

    onLightHourChanged: if (root.autoThemeEnabled) root.checkSchedule(true)
    onLightMinuteChanged: if (root.autoThemeEnabled) root.checkSchedule(true)
    onDarkHourChanged: if (root.autoThemeEnabled) root.checkSchedule(true)
    onDarkMinuteChanged: if (root.autoThemeEnabled) root.checkSchedule(true)

    Timer {
        id: startupTimer
        interval: 500
        running: true
        repeat: false
        onTriggered: {
            if (root.autoThemeEnabled) {
                root.checkSchedule(true);
            }
        }
    }

    GlobalShortcut {
        name: "toggleLightDark"
        description: "Toggles between dark theme and light theme"

        onPressed: {
            root.toggleLightDark();
        }
    }

    IpcHandler {
        target: "theme"

        function toggleLightDark(): void {
            root.toggleLightDark();
        }

        function setDark(dark: bool): void {
            root.setMode(dark);
        }
    }
}
