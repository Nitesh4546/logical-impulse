import qs.modules.common
import qs.services
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
pragma Singleton
pragma ComponentBehavior: Bound

Singleton {
    id: root
    property bool barOpen: true
    property bool barShowing: true
    property bool cheatsheetOpen: false
    signal openCheatsheetTab(int tabIndex)
    property bool crosshairOpen: false
    property bool sidebarLeftOpen: false
    property bool sidebarLeftPinned: false
    property bool sidebarRightOpen: false
    property bool mediaControlsOpen: false
    property bool osdBrightnessOpen: false
    property bool osdVolumeOpen: false
    property bool oskOpen: false
    property bool overlayOpen: false
    property bool overviewOpen: false
    property bool overviewShowFull: false
    property bool regionSelectorOpen: false
    property bool searchOpen: false
    property bool screenLocked: false
    property bool screenLockContainsCharacters: false
    property bool screenUnlockFailed: false
    property bool screenTranslatorOpen: false
    property bool sessionOpen: false
    property bool superDown: false
    property bool superReleaseMightTrigger: true
    property bool wallpaperSelectorOpen: false
    property bool learningPathsOpen: false
    property bool layoutPickerOpen: false
    property bool workspaceShowNumbers: false
    property bool islandOpen: false
    property string currentIslandTab: ""
    property bool filePickerOpen: false
    property int openBarPopupCount: 0

    onIslandOpenChanged: {
        if (root.islandOpen) {
            if (!root.sidebarLeftPinned) root.sidebarLeftOpen = false;
            root.sidebarRightOpen = false;
            root.mediaControlsOpen = false;
        } else {
            root.currentIslandTab = "";
        }
    }

    onSidebarLeftOpenChanged: {
        if (root.sidebarLeftOpen) root.islandOpen = false;
    }

    onSidebarRightOpenChanged: {
        if (root.sidebarRightOpen) {
            root.islandOpen = false;
            Notifications.timeoutAll();
            Notifications.markAllRead();
        }
    }

    GlobalShortcut {
        name: "workspaceNumber"
        description: "Hold to show workspace numbers, release to show icons"

        onPressed: {
            root.superDown = true
        }
        onReleased: {
            root.superDown = false
        }
    }
}