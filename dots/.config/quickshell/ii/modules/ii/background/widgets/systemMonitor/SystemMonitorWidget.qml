pragma ComponentBehavior: Bound

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/widgets/DesktopSystemMonitorWidget.qml
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.ii.background.widgets

AbstractBackgroundWidget {
    id: widgetRoot

    configEntryName: "systemMonitor"

    readonly property bool isVertical: widgetRoot.configEntry?.vertical ?? false
    readonly property bool showCpu: widgetRoot.configEntry?.showCpu ?? true
    readonly property bool showRam: widgetRoot.configEntry?.showRam ?? true
    readonly property bool showDisk: widgetRoot.configEntry?.showDisk ?? true
    readonly property bool showSwap: widgetRoot.configEntry?.showSwap ?? false
    readonly property bool showBattery: (widgetRoot.configEntry?.showBattery ?? false) && Battery.available
    readonly property string shapeCpu: widgetRoot.configEntry?.shapeCpu ?? widgetRoot.configEntry?.shape ?? "Gem"
    readonly property string shapeRam: widgetRoot.configEntry?.shapeRam ?? widgetRoot.configEntry?.shape ?? "Cookie4Sided"
    readonly property string shapeDisk: widgetRoot.configEntry?.shapeDisk ?? widgetRoot.configEntry?.shape ?? "Cookie12Sided"
    readonly property string shapeSwap: widgetRoot.configEntry?.shapeSwap ?? widgetRoot.configEntry?.shape ?? "Clover4Leaf"
    readonly property string shapeBattery: widgetRoot.configEntry?.shapeBattery ?? widgetRoot.configEntry?.shape ?? "Cookie12Sided"
    readonly property bool waveAnimationEnabled: Config.options.background.widgets.systemMonitor.waveAnimation ?? true
    readonly property string waveIntensity: Config.options.background.widgets.systemMonitor.waveIntensity ?? "moderate"

    readonly property var activeMetrics: {
        const list = [];
        if (showCpu) list.push("cpu");
        if (showRam) list.push("ram");
        if (showDisk) list.push("disk");
        if (showSwap) list.push("swap");
        if (showBattery) list.push("battery");
        return list;
    }
    readonly property int cardCount: activeMetrics.length

    readonly property real cardWidth: 132
    readonly property real cardHeight: 108
    readonly property real cardSpacing: 12

    implicitWidth: cardCount === 0 ? 0 : (isVertical ? cardWidth : (cardCount * cardWidth + (cardCount - 1) * cardSpacing))
    implicitHeight: cardCount === 0 ? 0 : (isVertical ? (cardCount * cardHeight + (cardCount - 1) * cardSpacing) : cardHeight)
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

    // Shape resolver: maps name to MaterialShape.Shape enum
    function resolveShape(shapeName, defaultShape) {
        if (!shapeName || shapeName === "default" || shapeName === "Mixed") {
            return defaultShape;
        }
        switch (shapeName) {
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

    // Disk usage monitoring request lifecycle
    readonly property bool needsDisk: widgetRoot.showDisk
    onNeedsDiskChanged: {
        if (needsDisk) ResourceUsage.diskMonitoringRequests++;
        else ResourceUsage.diskMonitoringRequests--;
    }
    Component.onCompleted: {
        if (needsDisk) ResourceUsage.diskMonitoringRequests++;
    }
    Component.onDestruction: {
        if (needsDisk) ResourceUsage.diskMonitoringRequests--;
    }

    readonly property var palettes: [
        {
            tint: Appearance.colors.colPrimaryContainer,
            accent: Appearance.colors.colPrimary,
            onAccent: Appearance.colors.colOnPrimary,
            onContainer: Appearance.colors.colOnPrimaryContainer
        },
        {
            tint: Appearance.colors.colSecondaryContainer,
            accent: Appearance.colors.colSecondary,
            onAccent: Appearance.colors.colOnSecondary,
            onContainer: Appearance.colors.colOnSecondaryContainer
        },
        {
            tint: Appearance.colors.colTertiaryContainer,
            accent: Appearance.colors.colTertiary,
            onAccent: Appearance.colors.colOnTertiary,
            onContainer: Appearance.colors.colOnTertiaryContainer
        }
    ]

    component MetricCard: DesktopWidgetCard {
        id: card
        required property string cardKey
        required property real level
        required property string shapeName
        required property int defaultShape
        required property string icon
        required property string label

        readonly property int visibleIndex: widgetRoot.activeMetrics.indexOf(cardKey)
        visible: visibleIndex >= 0

        readonly property var roles: widgetRoot.palettes[card.visibleIndex >= 0 ? (card.visibleIndex % widgetRoot.palettes.length) : 0]

        width: widgetRoot.cardWidth
        height: widgetRoot.cardHeight
        radius: Appearance.rounding.large
        tint: card.roles.tint

        x: visibleIndex >= 0 ? (widgetRoot.isVertical ? 0 : (visibleIndex * (widgetRoot.cardWidth + widgetRoot.cardSpacing))) : 0
        y: visibleIndex >= 0 ? (widgetRoot.isVertical ? (visibleIndex * (widgetRoot.cardHeight + widgetRoot.cardSpacing)) : 0) : 0
        Behavior on x {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }
        Behavior on y {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }

        readonly property int resolvedShape: widgetRoot.resolveShape(card.shapeName, card.defaultShape)

        readonly property bool waveAnimation: widgetRoot.waveAnimationEnabled
        readonly property string intensity: widgetRoot.waveIntensity

        // Intensity profile parameters: subtle, moderate, intense
        readonly property var waveProfile: {
            switch (intensity) {
            case "subtle":
                return {
                    frontAmp: 1.8,
                    backAmp: 2.4,
                    frontDuration: 3000,
                    backDuration: 4200,
                    frontStroke: 1.4,
                    backStroke: 1.0,
                    frontHighlightAlpha: 0.65,
                    backHighlightAlpha: 0.35,
                    backWaveAlpha: 0.55
                };
            case "intense":
                return {
                    frontAmp: 4.2,
                    backAmp: 5.2,
                    frontDuration: 1500,
                    backDuration: 2200,
                    frontStroke: 2.2,
                    backStroke: 1.8,
                    frontHighlightAlpha: 0.95,
                    backHighlightAlpha: 0.55,
                    backWaveAlpha: 0.80
                };
            case "moderate":
            default:
                return {
                    frontAmp: 2.8,
                    backAmp: 3.6,
                    frontDuration: 2200,
                    backDuration: 3200,
                    frontStroke: 1.8,
                    backStroke: 1.5,
                    frontHighlightAlpha: 0.85,
                    backHighlightAlpha: 0.45,
                    backWaveAlpha: 0.70
                };
            }
        }

        readonly property bool waveRunning: widgetRoot.waveAnimationEnabled && !(GameMode.active && ((Config.options?.gameMode?.pauseBackground ?? true) || (Config.options?.gameMode?.disableAnimations ?? true)))
            && card.level > 0.005
            && card.level < 0.995

        readonly property real waveFade: {
            if (!widgetRoot.waveAnimationEnabled) return 0.0;
            if (card.level <= 0.005 || card.level >= 0.995) return 0.0;
            if (card.level < 0.02) return (card.level - 0.005) / 0.015;
            if (card.level > 0.98) return (0.995 - card.level) / 0.015;
            return 1.0;
        }

        Item {
            id: visual
            width: 38
            height: 38
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: 12
            }

            Item {
                id: shapeContainer
                anchors.fill: parent
                layer.enabled: true
                layer.smooth: true
                layer.effect: OpacityMask {
                    maskSource: MaterialShape {
                        width: visual.width
                        height: visual.height
                        shape: card.resolvedShape
                        color: "white"
                    }
                }

                // Unfilled shape background tint
                MaterialShape {
                    anchors.fill: parent
                    shape: card.resolvedShape
                    color: ColorUtils.applyAlpha(card.roles.accent, 0.15)
                }

                // Liquid fill
                Item {
                    id: liquidArea
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: card.level <= 0.005 ? 0 : Math.max(card.waveProfile.frontAmp + 1.2, Math.min(parent.height, parent.height * card.level))

                    Behavior on height {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }

                    // Solid liquid body
                    Rectangle {
                        id: solidBody
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                            top: parent.top
                            topMargin: widgetRoot.waveAnimationEnabled ? Math.min(parent.height, card.waveFade * card.waveProfile.frontAmp) : 0
                        }
                        color: card.roles.accent
                    }

                    // Back wave (smooth tint layer with subtle crest line)
                    Shape {
                        id: backWave
                        x: 0
                        y: 0
                        width: 96
                        height: 45
                        opacity: card.waveProfile.backWaveAlpha * card.waveFade
                        visible: opacity > 0

                        readonly property real cY: card.waveProfile.backAmp * 2

                        NumberAnimation on x {
                            from: 0
                            to: -24
                            duration: card.waveProfile.backDuration
                            loops: Animation.Infinite
                            running: card.waveRunning
                        }

                        ShapePath {
                            strokeWidth: 0
                            strokeColor: "transparent"
                            fillColor: card.roles.tint
                            startX: 0
                            startY: 0

                            PathQuad { x: 12; y: 0; controlX: 6; controlY: -backWave.cY }
                            PathQuad { x: 24; y: 0; controlX: 18; controlY: backWave.cY }
                            PathQuad { x: 36; y: 0; controlX: 30; controlY: -backWave.cY }
                            PathQuad { x: 48; y: 0; controlX: 42; controlY: backWave.cY }
                            PathQuad { x: 60; y: 0; controlX: 54; controlY: -backWave.cY }
                            PathQuad { x: 72; y: 0; controlX: 66; controlY: backWave.cY }
                            PathQuad { x: 84; y: 0; controlX: 78; controlY: -backWave.cY }
                            PathQuad { x: 96; y: 0; controlX: 90; controlY: backWave.cY }

                            PathLine { x: 96; y: 45 }
                            PathLine { x: 0; y: 45 }
                            PathLine { x: 0; y: 0 }
                        }

                        ShapePath {
                            strokeWidth: card.waveProfile.backStroke
                            strokeColor: ColorUtils.applyAlpha(card.roles.onAccent, card.waveProfile.backHighlightAlpha * card.waveFade)
                            fillColor: "transparent"
                            startX: 0
                            startY: 0

                            PathQuad { x: 12; y: 0; controlX: 6; controlY: -backWave.cY }
                            PathQuad { x: 24; y: 0; controlX: 18; controlY: backWave.cY }
                            PathQuad { x: 36; y: 0; controlX: 30; controlY: -backWave.cY }
                            PathQuad { x: 48; y: 0; controlX: 42; controlY: backWave.cY }
                            PathQuad { x: 60; y: 0; controlX: 54; controlY: -backWave.cY }
                            PathQuad { x: 72; y: 0; controlX: 66; controlY: backWave.cY }
                            PathQuad { x: 84; y: 0; controlX: 78; controlY: -backWave.cY }
                            PathQuad { x: 96; y: 0; controlX: 90; controlY: backWave.cY }
                        }
                    }

                    // Front wave (accent layer with prominent crest highlight line)
                    Shape {
                        id: frontWave
                        x: -24
                        y: 0
                        width: 96
                        height: 45
                        opacity: card.waveFade
                        visible: opacity > 0

                        readonly property real cY: card.waveProfile.frontAmp * 2

                        NumberAnimation on x {
                            from: -24
                            to: 0
                            duration: card.waveProfile.frontDuration
                            loops: Animation.Infinite
                            running: card.waveRunning
                        }

                        ShapePath {
                            strokeWidth: 0
                            strokeColor: "transparent"
                            fillColor: card.roles.accent
                            startX: 0
                            startY: 0

                            PathQuad { x: 12; y: 0; controlX: 6; controlY: -frontWave.cY }
                            PathQuad { x: 24; y: 0; controlX: 18; controlY: frontWave.cY }
                            PathQuad { x: 36; y: 0; controlX: 30; controlY: -frontWave.cY }
                            PathQuad { x: 48; y: 0; controlX: 42; controlY: frontWave.cY }
                            PathQuad { x: 60; y: 0; controlX: 54; controlY: -frontWave.cY }
                            PathQuad { x: 72; y: 0; controlX: 66; controlY: frontWave.cY }
                            PathQuad { x: 84; y: 0; controlX: 78; controlY: -frontWave.cY }
                            PathQuad { x: 96; y: 0; controlX: 90; controlY: frontWave.cY }

                            PathLine { x: 96; y: 45 }
                            PathLine { x: 0; y: 45 }
                            PathLine { x: 0; y: 0 }
                        }

                        ShapePath {
                            strokeWidth: card.waveProfile.frontStroke
                            strokeColor: ColorUtils.applyAlpha(card.roles.onAccent, card.waveProfile.frontHighlightAlpha * card.waveFade)
                            fillColor: "transparent"
                            startX: 0
                            startY: 0

                            PathQuad { x: 12; y: 0; controlX: 6; controlY: -frontWave.cY }
                            PathQuad { x: 24; y: 0; controlX: 18; controlY: frontWave.cY }
                            PathQuad { x: 36; y: 0; controlX: 30; controlY: -frontWave.cY }
                            PathQuad { x: 48; y: 0; controlX: 42; controlY: frontWave.cY }
                            PathQuad { x: 60; y: 0; controlX: 54; controlY: -frontWave.cY }
                            PathQuad { x: 72; y: 0; controlX: 66; controlY: frontWave.cY }
                            PathQuad { x: 84; y: 0; controlX: 78; controlY: -frontWave.cY }
                            PathQuad { x: 96; y: 0; controlX: 90; controlY: frontWave.cY }
                        }
                    }
                }
            }

            MaterialSymbol {
                anchors.centerIn: parent
                text: card.icon
                iconSize: 16
                color: card.level > 0.55 ? card.roles.onAccent : card.roles.accent
            }
        }

        ColumnLayout {
            spacing: -2
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
                bottomMargin: 10
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Math.round(card.level * 100) + "%"
                font.pixelSize: Appearance.font.pixelSize.normal
                font.weight: Font.Bold
                color: card.roles.onContainer
            }
            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: card.label
                font.pixelSize: Appearance.font.pixelSize.smallest
                color: card.roles.onContainer
                opacity: 0.6
            }
        }
    }

    MetricCard {
        id: cpuCard
        cardKey: "cpu"
        level: ResourceUsage.cpuUsage
        shapeName: widgetRoot.shapeCpu
        defaultShape: MaterialShape.Shape.Gem
        icon: "planner_review"
        label: Translation.tr("CPU")
    }

    MetricCard {
        id: ramCard
        cardKey: "ram"
        level: ResourceUsage.memoryUsedPercentage
        shapeName: widgetRoot.shapeRam
        defaultShape: MaterialShape.Shape.Cookie4Sided
        icon: "memory"
        label: Translation.tr("RAM")
    }

    MetricCard {
        id: diskCard
        cardKey: "disk"
        level: ResourceUsage.diskUsedPercentage
        shapeName: widgetRoot.shapeDisk
        defaultShape: MaterialShape.Shape.Cookie12Sided
        icon: "storage"
        label: Translation.tr("Disk")
    }

    MetricCard {
        id: swapCard
        cardKey: "swap"
        level: ResourceUsage.swapUsedPercentage
        shapeName: widgetRoot.shapeSwap
        defaultShape: MaterialShape.Shape.Clover4Leaf
        icon: "swap_horiz"
        label: Translation.tr("Swap")
    }

    MetricCard {
        id: batteryCard
        cardKey: "battery"
        level: Battery.percentage
        shapeName: widgetRoot.shapeBattery
        defaultShape: MaterialShape.Shape.Cookie12Sided
        icon: Battery.isCharging ? "battery_charging_full" : "battery_full"
        label: Translation.tr("Battery")
    }

    // Orientation toggle handle (visible on hover)
    Rectangle {
        id: toggleHandle
        z: 10
        width: 28
        height: 28
        radius: 10
        color: Appearance.m3colors.darkmode ? Appearance.colors.colOnTertiaryContainer : Appearance.colors.colSecondaryContainer
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: 6
        }
        opacity: (widgetRoot.containsMouse || toggleArea.containsMouse) ? 0.9 : 0
        visible: widgetRoot.cardCount > 0 && opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: 150 }
        }

        MaterialSymbol {
            anchors.centerIn: parent
            text: "screen_rotation"
            iconSize: 15
            color: Appearance.m3colors.darkmode ? Appearance.colors.colTertiaryContainer : Appearance.colors.colOnSecondaryContainer
        }

        MouseArea {
            id: toggleArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            preventStealing: true
            onClicked: {
                if (widgetRoot.configEntry) {
                    widgetRoot.configEntry.vertical = !widgetRoot.isVertical;
                }
            }
        }
    }
}
