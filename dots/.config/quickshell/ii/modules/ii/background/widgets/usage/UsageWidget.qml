pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.ii.background.widgets

AbstractBackgroundWidget {
    id: root

    configEntryName: "usage"

    // Combined width of 2 resource widgets (132px each) plus 12px gap = 276px
    readonly property real resourceCardWidth: 132
    readonly property real resourceCardSpacing: 12
    implicitWidth: (2 * resourceCardWidth) + resourceCardSpacing

    // Height of clock widget in digital mode (matches StackedDigitalClock)
    readonly property real digitalClockHeight: {
        const fontSize = Config.options?.background?.widgets?.clock?.digital?.font?.size ?? 90;
        let h = Math.round(fontSize * 0.8) * 2;
        if (Config.options?.background?.widgets?.clock?.digital?.showDate ?? false) {
            h += Math.round(fontSize * 0.22) + 8;
        }
        if ((Config.options?.background?.widgets?.clock?.quote?.enable ?? false)
            && ((Config.options?.background?.widgets?.clock?.quote?.text ?? "").length > 0)) {
            h += (Appearance?.font.pixelSize.normal ?? 16) + 6;
        }
        return h;
    }

    implicitHeight: root.compact ? root.digitalClockHeight : (contentCol.implicitHeight + 28)
    width: implicitWidth
    height: implicitHeight

    Behavior on implicitWidth {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    Behavior on implicitHeight {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    Behavior on width {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    Behavior on height {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    readonly property bool compact: Config.options.background.widgets.usage.compact ?? false
    readonly property bool trackingPaused: UsageTracker.runtimePaused
    readonly property bool trackingEnabled: Config.options?.usage?.enable ?? true

    visible: opacity > 0 && trackingEnabled

    readonly property string shapeName: root.configEntry?.shape ?? Config.options.background.widgets.usage.shape ?? "Cookie4Sided"
    readonly property int resolvedShape: resolveShape(shapeName, MaterialShape.Shape.Cookie4Sided)

    function resolveShape(name, defaultShape) {
        if (!name || name === "default" || name === "Mixed") {
            return defaultShape;
        }
        switch (name) {
            case "Cookie4Sided":  return MaterialShape.Shape.Cookie4Sided;
            case "Cookie12Sided": return MaterialShape.Shape.Cookie12Sided;
            case "Circle":        return MaterialShape.Shape.Circle;
            case "Heart":         return MaterialShape.Shape.Heart;
            case "Gem":           return MaterialShape.Shape.Gem;
            case "Clover4Leaf":   return MaterialShape.Shape.Clover4Leaf;
            case "Flower":        return MaterialShape.Shape.Flower;
            case "Sunny":         return MaterialShape.Shape.Sunny;
            case "Square":        return MaterialShape.Shape.Square;
            case "Diamond":       return MaterialShape.Shape.Diamond;
            case "Pill":          return MaterialShape.Shape.Pill;
            case "Triangle":      return MaterialShape.Shape.Triangle;
            default:              return defaultShape;
        }
    }

    readonly property var roles: ({
        tint: Appearance.colors.colPrimaryContainer,
        accent: Appearance.colors.colPrimary,
        onAccent: Appearance.colors.colOnPrimary,
        onContainer: Appearance.colors.colOnPrimaryContainer
    })

    readonly property var colorPalette: [
        Appearance.colors.colPrimary,
        Appearance.colors.colSecondary,
        Appearance.colors.colTertiary,
        ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.7),
        ColorUtils.applyAlpha(Appearance.colors.colSecondary, 0.7)
    ]

    property real pressX: 0
    property real pressY: 0

    cursorShape: (draggable && containsPress) ? Qt.ClosedHandCursor : Qt.PointingHandCursor

    onPressed: (mouse) => {
        root.pressX = mouse.x;
        root.pressY = mouse.y;
    }

    onReleased: (mouse) => {
        root.targetX = root.x;
        root.targetY = root.y;
        if (root.configEntry) {
            root.configEntry.x = root.targetX;
            root.configEntry.y = root.targetY;
        }

        const dx = Math.abs(mouse.x - root.pressX);
        const dy = Math.abs(mouse.y - root.pressY);
        if (dx < 6 && dy < 6) {
            UsageTracker.openUsageSettings();
        }
    }

    DesktopWidgetCard {
        id: card
        anchors.fill: parent
        radius: Appearance.rounding.large
        tint: root.roles.tint

        ColumnLayout {
            id: contentCol
            anchors {
                fill: parent
                margins: 14
            }
            spacing: root.compact ? 0 : 12

            // Header row
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Item {
                    id: headerVisual
                    width: 38
                    height: 38
                    Layout.alignment: Qt.AlignVCenter

                    MaterialShape {
                        anchors.fill: parent
                        shape: root.resolvedShape
                        color: ColorUtils.applyAlpha(root.roles.accent, 0.18)
                    }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "bar_chart"
                        iconSize: 18
                        color: root.roles.accent
                    }
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.fillWidth: true
                    spacing: 0

                    RowLayout {
                        spacing: 6

                        StyledText {
                            text: Translation.tr("Screen time")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Bold
                            color: root.roles.onContainer
                        }

                        // Paused icon
                        Item {
                            visible: root.trackingPaused
                            implicitWidth: pausedIcon.implicitWidth
                            implicitHeight: pausedIcon.implicitHeight
                            Layout.alignment: Qt.AlignVCenter

                            MaterialSymbol {
                                id: pausedIcon
                                text: "pause_circle"
                                iconSize: Appearance.font.pixelSize.small
                                color: Appearance.colors.colTertiary
                            }
                        }
                    }

                    StyledText {
                        text: Translation.tr("App usage tracker")
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        color: root.roles.onContainer
                        opacity: 0.65
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: todayLabel.implicitWidth + 14
                    implicitHeight: todayLabel.implicitHeight + 6
                    radius: Appearance.rounding.pill
                    color: ColorUtils.applyAlpha(root.roles.accent, 0.12)

                    StyledText {
                        id: todayLabel
                        anchors.centerIn: parent
                        text: Translation.tr("Today")
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        font.weight: Font.Medium
                        color: root.roles.onContainer
                        opacity: 0.85
                    }
                }
            }

            // Flexible vertical spacer in compact mode so header stays top and stats stay bottom
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.compact
            }

            // Empty state (when totalSec === 0)
            ColumnLayout {
                visible: UsageTracker.todayTotalSec === 0
                Layout.fillWidth: true
                Layout.fillHeight: root.compact
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                Layout.topMargin: root.compact ? 0 : 6
                Layout.bottomMargin: root.compact ? 0 : 6
                spacing: 6

                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    text: "hourglass_empty"
                    iconSize: 26
                    color: root.roles.accent
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: Translation.tr("No usage recorded yet today")
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: root.roles.onContainer
                    opacity: 0.7
                }
            }

            // Normal state (totalSec > 0)
            ColumnLayout {
                visible: UsageTracker.todayTotalSec > 0
                Layout.fillWidth: true
                spacing: root.compact ? 0 : 12

                // Big total + 7-day sparkline
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        text: UsageTracker.formatDuration(UsageTracker.todayTotalSec)
                        font.pixelSize: Appearance.font.pixelSize.huge
                        font.weight: Font.Bold
                        color: root.roles.onContainer
                    }

                    Item { Layout.fillWidth: true }

                    // Mini 7-day sparkline
                    RowLayout {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 4

                        Repeater {
                            model: UsageTracker.last7DaysList
                            delegate: Item {
                                required property var modelData
                                required property int index

                                implicitWidth: 6
                                implicitHeight: 28

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 6
                                    height: {
                                        const maxSec = Math.max(UsageTracker.last7DaysMaxSec, 1);
                                        const val = modelData.totalSec || 0;
                                        if (val <= 0) return 4;
                                        return Math.max(5, Math.round((val / maxSec) * 26));
                                    }
                                    radius: Appearance.rounding.pill
                                    color: {
                                        if (modelData.isToday) return root.roles.accent;
                                        if (modelData.totalSec > 0) return ColorUtils.applyAlpha(root.roles.accent, 0.45);
                                        return ColorUtils.applyAlpha(root.roles.accent, 0.15);
                                    }
                                }
                            }
                        }
                    }
                }

                // Split horizontal bar (hidden in compact mode)
                Item {
                    visible: !root.compact
                    Layout.fillWidth: true
                    implicitHeight: 8

                    Rectangle {
                        anchors.fill: parent
                        radius: Appearance.rounding.pill
                        color: ColorUtils.applyAlpha(root.roles.accent, 0.15)
                        clip: true

                        Row {
                            anchors.fill: parent
                            spacing: 0

                            Repeater {
                                model: {
                                    const top = UsageTracker.todayTopApps || [];
                                    return top.slice(0, 5);
                                }
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index

                                    height: parent.height
                                    width: {
                                        const total = UsageTracker.todayTotalSec;
                                        if (total <= 0 || !modelData.seconds) return 0;
                                        return Math.max(3, Math.round((modelData.seconds / total) * parent.width));
                                    }
                                    color: root.colorPalette[index % root.colorPalette.length]
                                }
                            }
                        }
                    }
                }

                // Top 3 apps list (hidden in compact mode)
                ColumnLayout {
                    visible: !root.compact
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: {
                            const top = UsageTracker.todayTopApps || [];
                            return top.slice(0, 3);
                        }
                        delegate: RowLayout {
                            required property var modelData
                            required property int index

                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                Layout.alignment: Qt.AlignVCenter
                                width: 8
                                height: 8
                                radius: Appearance.rounding.pill
                                color: root.colorPalette[index % root.colorPalette.length]
                            }

                            AppIcon {
                                Layout.alignment: Qt.AlignVCenter
                                implicitSize: 20
                                animated: false
                                source: Quickshell.iconPath(modelData.icon, true)
                            }

                            StyledText {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                text: modelData.name
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.Medium
                                color: root.roles.onContainer
                                elide: Text.ElideRight
                            }

                            StyledText {
                                Layout.alignment: Qt.AlignVCenter
                                text: UsageTracker.formatDuration(modelData.seconds)
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.weight: Font.Medium
                                color: root.roles.onContainer
                                opacity: 0.75
                            }
                        }
                    }
                }
            }
        }
    }
}
