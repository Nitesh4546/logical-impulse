pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item {
    id: root
    property bool vertical: false
    property string mode: "both" // "both" | "pomodoro" | "stopwatch"

    readonly property bool pomodoroActive: (mode === "both" || mode === "pomodoro") && (
        TimerService.pomodoroRunning || (
            (Persistent.states?.timer?.pomodoro?.pausedSecondsLeft ?? 0) > 0 &&
            (Persistent.states?.timer?.pomodoro?.phaseDuration ?? 0) > 0
        )
    )
    readonly property bool stopwatchActive: (mode === "both" || mode === "stopwatch") && (
        TimerService.stopwatchRunning || TimerService.stopwatchTime > 0
    )
    readonly property bool active: pomodoroActive || stopwatchActive

    function formatSeconds(totalSec) {
        const s = Math.max(0, Math.floor(totalSec));
        const hrs = Math.floor(s / 3600);
        const mins = Math.floor((s % 3600) / 60);
        const secs = s % 60;
        const pad = n => String(n).padStart(2, "0");
        return hrs > 0 ? `${hrs}:${pad(mins)}:${pad(secs)}` : `${pad(mins)}:${pad(secs)}`;
    }

    readonly property string pomodoroText: formatSeconds(TimerService.pomodoroSecondsLeft)
    readonly property string stopwatchText: formatSeconds(Math.floor(TimerService.stopwatchTime / 100))
    readonly property int counterFontSize: root.vertical ? Appearance.font.pixelSize.smaller : Appearance.font.pixelSize.small

    TextMetrics {
        id: pomWidthMetrics
        font.family: Appearance.font.family.monospace
        font.pixelSize: root.counterFontSize
        font.weight: Font.Medium
        text: TimerService.pomodoroSecondsLeft >= 3600 ? "00:00:00" : "00:00"
    }

    TextMetrics {
        id: swWidthMetrics
        font.family: Appearance.font.family.monospace
        font.pixelSize: root.counterFontSize
        font.weight: Font.Medium
        text: TimerService.stopwatchTime >= 360000 ? "00:00:00" : "00:00"
    }

    readonly property real pomTextWidth: Math.ceil(pomWidthMetrics.advanceWidth) + 2
    readonly property real swTextWidth: Math.ceil(swWidthMetrics.advanceWidth) + 2

    visible: active
    implicitWidth: active ? contentGrid.implicitWidth : 0
    implicitHeight: active ? contentGrid.implicitHeight : 0
    width: implicitWidth
    height: implicitHeight

    GridLayout {
        id: contentGrid
        anchors.centerIn: parent
        columns: root.vertical ? 1 : 2
        rowSpacing: 4
        columnSpacing: 6

        // Pomodoro countdown chip
        Rectangle {
            id: pomodoroChip
            visible: root.pomodoroActive
            Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            implicitWidth: root.vertical ? Math.max(30, pomCol.implicitWidth + 4) : (pomRow.implicitWidth + 14)
            implicitHeight: root.vertical ? (pomCol.implicitHeight + 6) : 26
            radius: Appearance.rounding.full
            color: {
                const base = TimerService.pomodoroBreak
                    ? Appearance.colors.colSecondaryContainer
                    : Appearance.colors.colPrimaryContainer;
                return pomMouse.containsMouse ? ColorUtils.blend(base, Appearance.colors.colOnLayer0, 0.88) : base;
            }
            opacity: TimerService.pomodoroRunning ? 1.0 : 0.72

            RowLayout {
                id: pomRow
                visible: !root.vertical
                anchors.centerIn: parent
                spacing: 4

                MaterialSymbol {
                    text: TimerService.pomodoroRunning
                        ? (TimerService.pomodoroBreak ? "coffee" : "timer")
                        : "pause"
                    iconSize: Appearance.font.pixelSize.normal
                    color: TimerService.pomodoroBreak
                        ? Appearance.colors.colOnSecondaryContainer
                        : Appearance.colors.colOnPrimaryContainer
                }

                StyledText {
                    text: root.pomodoroText
                    Layout.preferredWidth: root.pomTextWidth
                    horizontalAlignment: Text.AlignHCenter
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: root.counterFontSize
                    font.weight: Font.Medium
                    color: TimerService.pomodoroBreak
                        ? Appearance.colors.colOnSecondaryContainer
                        : Appearance.colors.colOnPrimaryContainer
                }
            }

            ColumnLayout {
                id: pomCol
                visible: root.vertical
                anchors.centerIn: parent
                spacing: 1

                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    text: TimerService.pomodoroRunning
                        ? (TimerService.pomodoroBreak ? "coffee" : "timer")
                        : "pause"
                    iconSize: Appearance.font.pixelSize.small
                    color: TimerService.pomodoroBreak
                        ? Appearance.colors.colOnSecondaryContainer
                        : Appearance.colors.colOnPrimaryContainer
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: root.pomTextWidth
                    horizontalAlignment: Text.AlignHCenter
                    text: root.pomodoroText
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: root.counterFontSize
                    font.weight: Font.Medium
                    color: TimerService.pomodoroBreak
                        ? Appearance.colors.colOnSecondaryContainer
                        : Appearance.colors.colOnPrimaryContainer
                }
            }

            MouseArea {
                id: pomMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        TimerService.resetPomodoro();
                    } else {
                        TimerService.togglePomodoro();
                    }
                }
            }

            PopupToolTip {
                visible: pomMouse.containsMouse
                text: (TimerService.pomodoroLongBreak
                    ? Translation.tr("Pomodoro (Long break)")
                    : TimerService.pomodoroBreak
                        ? Translation.tr("Pomodoro (Break)")
                        : Translation.tr("Pomodoro (Focus)"))
                    + (TimerService.pomodoroRunning ? "" : ` · ${Translation.tr("Paused")}`)
                    + `\n${Translation.tr("Left-click: Pause/Resume · Right-click: Reset")}`
            }
        }

        // Stopwatch counter chip
        Rectangle {
            id: stopwatchChip
            visible: root.stopwatchActive
            Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
            implicitWidth: root.vertical ? Math.max(30, swCol.implicitWidth + 4) : (swRow.implicitWidth + 14)
            implicitHeight: root.vertical ? (swCol.implicitHeight + 6) : 26
            radius: Appearance.rounding.full
            color: swMouse.containsMouse
                ? ColorUtils.blend(Appearance.colors.colTertiaryContainer, Appearance.colors.colOnLayer0, 0.88)
                : Appearance.colors.colTertiaryContainer
            opacity: TimerService.stopwatchRunning ? 1.0 : 0.72

            RowLayout {
                id: swRow
                visible: !root.vertical
                anchors.centerIn: parent
                spacing: 4

                MaterialSymbol {
                    text: TimerService.stopwatchRunning ? "watch" : "pause"
                    iconSize: Appearance.font.pixelSize.normal
                    color: Appearance.colors.colOnTertiaryContainer
                }

                StyledText {
                    text: root.stopwatchText
                    Layout.preferredWidth: root.swTextWidth
                    horizontalAlignment: Text.AlignHCenter
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: root.counterFontSize
                    font.weight: Font.Medium
                    color: Appearance.colors.colOnTertiaryContainer
                }
            }

            ColumnLayout {
                id: swCol
                visible: root.vertical
                anchors.centerIn: parent
                spacing: 1

                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    text: TimerService.stopwatchRunning ? "watch" : "pause"
                    iconSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnTertiaryContainer
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: root.swTextWidth
                    horizontalAlignment: Text.AlignHCenter
                    text: root.stopwatchText
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: root.counterFontSize
                    font.weight: Font.Medium
                    color: Appearance.colors.colOnTertiaryContainer
                }
            }

            MouseArea {
                id: swMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        TimerService.stopwatchReset();
                    } else {
                        TimerService.toggleStopwatch();
                    }
                }
            }

            PopupToolTip {
                visible: swMouse.containsMouse
                text: Translation.tr("Stopwatch")
                    + (TimerService.stopwatchRunning ? "" : ` · ${Translation.tr("Paused")}`)
                    + `\n${Translation.tr("Left-click: Pause/Resume · Right-click: Reset")}`
            }
        }
    }
}
