pragma Singleton
pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Simple polled resource usage service with RAM, Swap, and CPU usage.
 */
Singleton {
    id: root
	property real memoryTotal: 1
	property real memoryFree: 0
	property real memoryUsed: memoryTotal - memoryFree
    property real memoryUsedPercentage: memoryUsed / memoryTotal
    property real swapTotal: 1
	property real swapFree: 0
	property real swapUsed: swapTotal - swapFree
    property real swapUsedPercentage: swapTotal > 0 ? (swapUsed / swapTotal) : 0
    property real cpuUsage: 0
    property var previousCpuStats

    // Disk usage monitoring (opt-in; polls only when diskMonitoringRequests > 0)
    property int diskMonitoringRequests: 0
    property real diskTotal: 1
    property real diskUsed: 0
    property real diskUsedPercentage: diskTotal > 0 ? (diskUsed / diskTotal) : 0

    // Hardware Sensors (CPU/GPU Temp & Load)
    property int cpuTemp: 45
    property int gpuTemp: cpuTemp // iGPU package temp
    property real gpuUsage: 0
    property string gpuActFreq: "-- MHz"
    property var _prevRc6: null
    property real _prevRc6Time: 0

    readonly property bool activelyViewedInGameMode: (GlobalStates.islandOpen ?? false) || (GlobalStates.overlayOpen ?? false) || (GlobalStates.superDown ?? false)
    readonly property bool pausedByGameMode: GameMode.active && (Config.options?.gameMode?.pauseServices ?? true) && !activelyViewedInGameMode
    readonly property bool activeUsageMonitored: (GlobalStates.overlayOpen ?? false) || (GlobalStates.islandOpen ?? false)

    property string maxAvailableMemoryString: kbToGbString(ResourceUsage.memoryTotal)
    property string maxAvailableSwapString: kbToGbString(ResourceUsage.swapTotal)
    property string maxAvailableCpuString: "--"

    readonly property int historyLength: Config?.options.resources.historyLength ?? 60
    property list<real> cpuUsageHistory: []
    property list<real> memoryUsageHistory: []
    property list<real> swapUsageHistory: []

    function kbToGbString(kb) {
        return (kb / (1024 * 1024)).toFixed(1) + " GB";
    }

    property var _memHistory: []
    property var _swapHistory: []
    property var _cpuHistory: []

    function updateMemoryUsageHistory() {
        _memHistory.push(memoryUsedPercentage)
        if (_memHistory.length > historyLength) {
            _memHistory.shift()
        }
        if (root.activeUsageMonitored) {
            memoryUsageHistory = _memHistory.slice(0)
        }
    }
    function updateSwapUsageHistory() {
        _swapHistory.push(swapUsedPercentage)
        if (_swapHistory.length > historyLength) {
            _swapHistory.shift()
        }
        if (root.activeUsageMonitored) {
            swapUsageHistory = _swapHistory.slice(0)
        }
    }
    function updateCpuUsageHistory() {
        _cpuHistory.push(cpuUsage)
        if (_cpuHistory.length > historyLength) {
            _cpuHistory.shift()
        }
        if (root.activeUsageMonitored) {
            cpuUsageHistory = _cpuHistory.slice(0)
        }
    }
    function updateHistories() {
        updateMemoryUsageHistory()
        updateSwapUsageHistory()
        updateCpuUsageHistory()
    }

    function syncHistories() {
        if (root.activeUsageMonitored) {
            memoryUsageHistory = root._memHistory.slice(0)
            swapUsageHistory = root._swapHistory.slice(0)
            cpuUsageHistory = root._cpuHistory.slice(0)
        }
    }

    Connections {
        target: GlobalStates
        function onOverlayOpenChanged() { root.syncHistories(); }
        function onIslandOpenChanged() {
            root.syncHistories();
            if (GlobalStates.islandOpen) {
                root.diskMonitoringRequests++;
            } else {
                root.diskMonitoringRequests = Math.max(0, root.diskMonitoringRequests - 1);
            }
        }
    }

    function refreshSample() {
        // Reload files
        fileMeminfo.reload()
        fileStat.reload()

        // Parse memory and swap usage
        const textMeminfo = fileMeminfo.text()
        memoryTotal = Number(textMeminfo.match(/MemTotal: *(\d+)/)?.[1] ?? 1)
        memoryFree = Number(textMeminfo.match(/MemAvailable: *(\d+)/)?.[1] ?? 0)
        swapTotal = Number(textMeminfo.match(/SwapTotal: *(\d+)/)?.[1] ?? 1)
        swapFree = Number(textMeminfo.match(/SwapFree: *(\d+)/)?.[1] ?? 0)

        // Parse CPU usage
        const textStat = fileStat.text()
        const cpuLine = textStat.match(/^cpu\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)/)
        if (cpuLine) {
            const stats = cpuLine.slice(1).map(Number)
            const total = stats.reduce((a, b) => a + b, 0)
            const idle = stats[3]

            if (previousCpuStats) {
                const totalDiff = total - previousCpuStats.total
                const idleDiff = idle - previousCpuStats.idle
                cpuUsage = totalDiff > 0 ? (1 - idleDiff / totalDiff) : 0
            }

            previousCpuStats = { total, idle }
        }

        if (root.activeUsageMonitored) {
            fileCpuTemp.reload()
            const rawTemp = parseInt(fileCpuTemp.text().trim())
            if (!isNaN(rawTemp) && rawTemp > 0) {
                root.cpuTemp = Math.round(rawTemp / 1000)
                root.gpuTemp = root.cpuTemp
            }

            fileGpuActFreq.reload()
            fileGpuMaxFreq.reload()
            const actF = parseInt(fileGpuActFreq.text().trim())
            const maxF = parseInt(fileGpuMaxFreq.text().trim())
            if (!isNaN(actF)) {
                root.gpuActFreq = actF + " MHz"
            }

            fileGpuRc6.reload()
            const rc6 = parseInt(fileGpuRc6.text().trim())
            const now = Date.now()
            if (!isNaN(rc6) && root._prevRc6 !== null && now > root._prevRc6Time) {
                const dt = now - root._prevRc6Time
                const drc6 = rc6 - root._prevRc6
                if (dt > 0) {
                    const idleFrac = Math.max(0, Math.min(1, drc6 / dt))
                    root.gpuUsage = Math.max(0, Math.min(1, 1.0 - idleFrac))
                }
            } else if (!isNaN(actF) && !isNaN(maxF) && maxF > 0) {
                root.gpuUsage = Math.min(1, actF / maxF)
            }
            root._prevRc6 = !isNaN(rc6) ? rc6 : null
            root._prevRc6Time = now
        }

        root.updateHistories()
        root._lastSampleTime = Date.now()
    }

    property real _lastSampleTime: 0

    function _triggerImmediateRefresh() {
        const hadStaleCpuStats = !root.previousCpuStats || (Date.now() - root._lastSampleTime > 5000);
        if (hadStaleCpuStats) {
            // Take a baseline sample first, then a quick follow-up so cpuUsage isn't stale/0 after pause.
            root.previousCpuStats = null;
        }
        root.refreshSample();
        if (hadStaleCpuStats) {
            quickCpuFollowupTimer.restart();
        }
        if (root.diskMonitoringRequests > 0 && !diskProc.running) {
            diskProc.running = true;
        }
    }

    onPausedByGameModeChanged: {
        if (!root.pausedByGameMode) {
            root._triggerImmediateRefresh();
        }
    }

    Component.onCompleted: {
        root.refreshSample();
    }

    Timer {
        id: quickCpuFollowupTimer
        interval: 250
        repeat: false
        onTriggered: root.refreshSample()
    }

    Connections {
        target: GameMode
        function onExited() {
            root._triggerImmediateRefresh();
        }
    }

	Timer {
		interval: Config.options?.resources?.updateInterval ?? 3000
        triggeredOnStart: false
        running: !root.pausedByGameMode
        repeat: true
		onTriggered: {
            root.refreshSample()
            interval = Config.options?.resources?.updateInterval ?? 3000
        }
	}

	FileView { id: fileMeminfo; path: "/proc/meminfo"; watchChanges: false }
    FileView { id: fileStat; path: "/proc/stat"; watchChanges: false }
    FileView { id: fileCpuTemp; path: "/sys/class/hwmon/hwmon5/temp1_input"; watchChanges: false }
    FileView { id: fileGpuActFreq; path: "/sys/class/drm/card1/gt_act_freq_mhz"; watchChanges: false }
    FileView { id: fileGpuMaxFreq; path: "/sys/class/drm/card1/gt_max_freq_mhz"; watchChanges: false }
    FileView { id: fileGpuRc6; path: "/sys/class/drm/card1/gt/gt0/rc6_residency_ms"; watchChanges: false }

    FileView {
        id: fileCpuMaxFreq
        path: "/sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq"
        watchChanges: false
        onLoaded: {
            const rawKHz = parseFloat(fileCpuMaxFreq.text().trim());
            if (!isNaN(rawKHz) && rawKHz > 0) {
                root.maxAvailableCpuString = (rawKHz / 1000000).toFixed(0) + " GHz"
            } else {
                findCpuMaxFreqProc.running = true;
            }
        }
        onLoadFailed: {
            findCpuMaxFreqProc.running = true;
        }
    }

    Process {
        id: findCpuMaxFreqProc
        environment: ({
            LANG: "C",
            LC_ALL: "C"
        })
        command: ["bash", "-c", "lscpu | grep 'CPU max MHz' | awk '{print $4}'"]
        running: false
        stdout: StdioCollector {
            id: outputCollector
            onStreamFinished: {
                root.maxAvailableCpuString = (parseFloat(outputCollector.text) / 1000).toFixed(0) + " GHz"
            }
        }
    }

    Timer {
        id: diskTimer
        interval: 30000
        running: root.diskMonitoringRequests > 0 && !root.pausedByGameMode
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!diskProc.running) diskProc.running = true;
        }
    }

    Process {
        id: diskProc
        command: ["bash", "-c", "df -k / | awk 'NR==2{print $2,$3}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split(/\s+/);
                if (parts.length >= 2) {
                    const total = Number(parts[0]);
                    const used = Number(parts[1]);
                    if (!isNaN(total) && total > 0 && !isNaN(used)) {
                        root.diskTotal = total;
                        root.diskUsed = used;
                    }
                }
            }
        }
    }
}
