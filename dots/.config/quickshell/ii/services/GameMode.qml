pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.models.hyprland

/**
 * Single source of truth for Game Mode state and actions.
 */
Singleton {
    id: root

    readonly property list<string> hyprlandKeys: [
        "animations:enabled",
        "decoration:shadow:enabled",
        "decoration:blur:enabled",
        "general:gaps_in",
        "general:gaps_out",
        "general:border_size",
        "decoration:rounding",
        "general:allow_tearing"
    ]

    signal exited()

    property bool _overridesIndicateActive: false
    property bool _hasPendingState: false
    property bool _pendingState: false
    property bool _prevActive: false
    property bool _videoPausedByUs: false

    // Derive directly from animations:enabled (HyprlandConfigOption), seeded from shellOverrides on frame 0
    readonly property bool active: _hasPendingState
        ? _pendingState
        : (animationsEnabledOpt.value !== undefined ? !animationsEnabledOpt.value : _overridesIndicateActive)

    readonly property bool shouldPauseVideo: active && (Config.options?.gameMode?.pauseBackground ?? true)

    HyprlandConfigOption {
        id: animationsEnabledOpt
        key: "animations:enabled"
        onValueChanged: {
            if (value !== undefined) {
                root._hasPendingState = false;
                HyprlandConfig.gameMode = !value;
            }
        }
    }

    // Synchronous frame-0 read so Quickshell restarts with game mode ON apply overrides on the very first frame.
    FileView {
        id: initialOverridesView
        path: HyprlandConfig.shellOverridesPath
        blockLoading: true
    }

    function _syncInitialOverrides() {
        const text = initialOverridesView.text() ?? "";
        const re = /animations\s*=\s*\{\s*enabled\s*=\s*(0|false|1|true)\s*\}/g;
        let match;
        let lastVal = null;
        while ((match = re.exec(text)) !== null) {
            lastVal = match[1];
        }
        if (lastVal !== null) {
            const disabled = (lastVal === "0" || lastVal === "false");
            root._overridesIndicateActive = disabled;
            HyprlandConfig.gameMode = disabled;
        }
    }

    function _signalVideoWallpaper(sig) {
        const user = (Quickshell.env("USER") || "").trim();
        if (user.length > 0) {
            Quickshell.execDetached(["pkill", sig, "-u", user, "-x", "mpvpaper"]);
        } else {
            Quickshell.execDetached(["pkill", sig, "-x", "mpvpaper"]);
        }
    }

    function _syncVideoWallpaperPause() {
        if (root.shouldPauseVideo && !root._videoPausedByUs) {
            root._videoPausedByUs = true;
            root._signalVideoWallpaper("-STOP");
        } else if (!root.shouldPauseVideo && root._videoPausedByUs) {
            root._videoPausedByUs = false;
            root._signalVideoWallpaper("-CONT");
        }
    }

    function enable() {
        root._pendingState = true;
        root._hasPendingState = true;
        HyprlandConfig.setMany({
            "animations:enabled": 0,
            "decoration:shadow:enabled": 0,
            "decoration:blur:enabled": 0,
            "general:gaps_in": 0,
            "general:gaps_out": 0,
            "general:border_size": 1,
            "decoration:rounding": 0,
            "general:allow_tearing": 1
        });
    }

    function disable() {
        root._pendingState = false;
        root._hasPendingState = true;
        HyprlandConfig.resetMany(root.hyprlandKeys);
    }

    function toggle() {
        if (root.active) {
            root.disable();
        } else {
            root.enable();
        }
    }

    onActiveChanged: {
        if (root._prevActive && !root.active) {
            Qt.callLater(() => {
                if (!root.active) root.exited();
            });
        }
        root._prevActive = root.active;
        root._syncVideoWallpaperPause();
    }

    onShouldPauseVideoChanged: root._syncVideoWallpaperPause()

    Component.onCompleted: {
        root._syncInitialOverrides();
        root._prevActive = root.active;
        root._syncVideoWallpaperPause();
    }
}
