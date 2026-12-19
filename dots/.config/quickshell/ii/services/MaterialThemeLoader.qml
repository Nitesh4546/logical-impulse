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

    function applyColors(fileContent) {
        if (!fileContent || fileContent.trim().length === 0) return;
        try {
            const json = JSON.parse(fileContent);
            for (const key in json) {
                if (json.hasOwnProperty(key)) {
                    // Convert snake_case to CamelCase
                    const camelCaseKey = key.replace(/_([a-z])/g, (g) => g[1].toUpperCase());
                    const m3Key = `m3${camelCaseKey}`;
                    Appearance.m3colors[m3Key] = json[key];
                }
            }
            const bgColor = json.background ? Qt.color(json.background) : Appearance.m3colors.m3background;
            Appearance.m3colors.darkmode = (bgColor.hslLightness < 0.5);
            root.lastThemedWallpaper = Config.options?.background?.wallpaperPath ?? "";
        } catch (e) {
            console.warn("[MaterialThemeLoader] Failed to parse colors.json:", e);
        }
    }

    property string lastThemedWallpaper: ""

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

    function setMode(dark: bool) {
        Appearance.m3colors.darkmode = dark;

        const autoTheme = Config.options?.appearance?.autoTheme;
        const useThemeWallpapers = autoTheme?.themeWallpapers ?? false;
        const targetWall = dark ? (autoTheme?.darkWallpaper ?? "") : (autoTheme?.lightWallpaper ?? "");
        const modeStr = dark ? "dark" : "light";
        const cleanWall = FileUtils.trimFileProtocol((targetWall ?? "").trim());

        if (useThemeWallpapers && cleanWall.length > 0) {
            Quickshell.execDetached(["bash", "-c", `${Directories.wallpaperSwitchScriptPath} --mode ${modeStr} --image "${cleanWall}"`]);
        } else {
            Quickshell.execDetached(["bash", "-c", `${Directories.wallpaperSwitchScriptPath} --mode ${modeStr} --noswitch`]);
        }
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
