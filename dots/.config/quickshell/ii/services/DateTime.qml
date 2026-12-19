pragma Singleton
pragma ComponentBehavior: Bound
import qs
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * A nice wrapper for date and time strings.
 */
Singleton {
    id: root
    readonly property bool pausedByGameMode: GameMode.active && (Config.options?.gameMode?.pauseServices ?? true)
    property var clock: SystemClock {
        id: clock
        precision: {
            if (GlobalStates.screenLocked || (!root.pausedByGameMode && Config.options.time.secondPrecision))
                return SystemClock.Seconds;
            return SystemClock.Minutes;
        }
    }
    property string time: Qt.locale().toString(clock.date, Config.options?.time.format ?? "hh:mm")
    property string shortDate: Qt.locale().toString(clock.date, Config.options?.time.shortDateFormat ?? "dd/MM")
    property string date: Qt.locale().toString(clock.date, Config.options?.time.dateWithYearFormat ?? "dd/MM/yyyy")
    property string longDate: Qt.locale().toString(clock.date, Config.options?.time.dateFormat ?? "dddd, dd/MM")
    property string collapsedCalendarFormat: Qt.locale().toString(clock.date, "dddd, MMMM dd")
    property string uptime: "0h, 0m"

    function updateUptime() {
        fileUptime.reload();
        const textUptime = fileUptime.text();
        const uptimeSeconds = Number(textUptime.split(" ")[0] ?? 0);

        // Convert seconds to days, hours, and minutes
        const days = Math.floor(uptimeSeconds / 86400);
        const hours = Math.floor((uptimeSeconds % 86400) / 3600);
        const minutes = Math.floor((uptimeSeconds % 3600) / 60);

        // Build the formatted uptime string
        let formatted = "";
        if (days > 0)
            formatted += `${days}d`;
        if (hours > 0)
            formatted += `${formatted ? ", " : ""}${hours}h`;
        if (minutes > 0 || !formatted)
            formatted += `${formatted ? ", " : ""}${minutes}m`;
        uptime = formatted;
    }

    Connections {
        target: GlobalStates
        function onSidebarRightOpenChanged() {
            if (GlobalStates.sidebarRightOpen) {
                root.updateUptime();
            }
        }
        function onIslandOpenChanged() {
            if (GlobalStates.islandOpen) {
                root.updateUptime();
            }
        }
    }

    Connections {
        target: GameMode
        function onExited() {
            if (GlobalStates.sidebarRightOpen || GlobalStates.islandOpen) {
                root.updateUptime();
            }
        }
    }

    Timer {
        interval: 60000
        running: (GlobalStates.sidebarRightOpen || GlobalStates.islandOpen) && !root.pausedByGameMode
        repeat: true
        triggeredOnStart: false
        onTriggered: root.updateUptime()
    }

    FileView {
        id: fileUptime

        path: "/proc/uptime"
        watchChanges: false
    }
}
