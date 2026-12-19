pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item {
    id: root

    // Configuration bound directly to the desktop System Monitor widget
    readonly property bool showCpu: Config.options?.background?.widgets?.systemMonitor?.showCpu ?? true
    readonly property bool showRam: Config.options?.background?.widgets?.systemMonitor?.showRam ?? true
    readonly property bool showDisk: Config.options?.background?.widgets?.systemMonitor?.showDisk ?? true
    readonly property bool showSwap: Config.options?.background?.widgets?.systemMonitor?.showSwap ?? false
    readonly property bool showBattery: (Config.options?.background?.widgets?.systemMonitor?.showBattery ?? false) && Battery.available

    readonly property string shapeCpu: Config.options?.background?.widgets?.systemMonitor?.shapeCpu ?? Config.options?.background?.widgets?.systemMonitor?.shape ?? "Gem"
    readonly property string shapeRam: Config.options?.background?.widgets?.systemMonitor?.shapeRam ?? Config.options?.background?.widgets?.systemMonitor?.shape ?? "Cookie4Sided"
    readonly property string shapeDisk: Config.options?.background?.widgets?.systemMonitor?.shapeDisk ?? Config.options?.background?.widgets?.systemMonitor?.shape ?? "Cookie12Sided"
    readonly property string shapeSwap: Config.options?.background?.widgets?.systemMonitor?.shapeSwap ?? Config.options?.background?.widgets?.systemMonitor?.shape ?? "Clover4Leaf"
    readonly property string shapeBattery: Config.options?.background?.widgets?.systemMonitor?.shapeBattery ?? Config.options?.background?.widgets?.systemMonitor?.shape ?? "Cookie12Sided"

    readonly property bool waveAnimationEnabled: Config.options?.background?.widgets?.systemMonitor?.waveAnimation ?? true
    readonly property string waveIntensity: Config.options?.background?.widgets?.systemMonitor?.waveIntensity ?? "moderate"

    // Active metrics list
    readonly property var activeMetrics: {
        const list = [];
        if (showCpu) list.push("cpu");
        if (showRam) list.push("ram");
        if (showSwap) list.push("swap");
        if (showDisk) list.push("disk");
        if (showBattery) list.push("battery");
        if (list.length === 0) return ["cpu", "ram"];
        return list;
    }

    // UI state for inline customization
    property bool customizeOpen: false
    property string selectedTarget: "all" // "all", "cpu", "ram", "swap", "disk", "battery"

    readonly property var shapeList: [
        { name: "Clover4Leaf", displayName: Translation.tr("Clover"), icon: "energy_program_saving", shape: MaterialShape.Shape.Clover4Leaf },
        { name: "Cookie4Sided", displayName: Translation.tr("Cookie 4"), icon: "cookie", shape: MaterialShape.Shape.Cookie4Sided },
        { name: "Cookie12Sided", displayName: Translation.tr("Cookie 12"), icon: "cookie", shape: MaterialShape.Shape.Cookie12Sided },
        { name: "Circle", displayName: Translation.tr("Circle"), icon: "circle", shape: MaterialShape.Shape.Circle },
        { name: "Heart", displayName: Translation.tr("Heart"), icon: "favorite", shape: MaterialShape.Shape.Heart },
        { name: "Gem", displayName: Translation.tr("Gem"), icon: "diamond", shape: MaterialShape.Shape.Gem },
        { name: "Flower", displayName: Translation.tr("Flower"), icon: "local_florist", shape: MaterialShape.Shape.Flower },
        { name: "Sunny", displayName: Translation.tr("Sunny"), icon: "wb_sunny", shape: MaterialShape.Shape.Sunny },
        { name: "Square", displayName: Translation.tr("Square"), icon: "square", shape: MaterialShape.Shape.Square },
        { name: "Diamond", displayName: Translation.tr("Diamond"), icon: "change_history", shape: MaterialShape.Shape.Diamond },
        { name: "Pill", displayName: Translation.tr("Pill"), icon: "pill", shape: MaterialShape.Shape.Pill },
        { name: "Triangle", displayName: Translation.tr("Triangle"), icon: "play_arrow", shape: MaterialShape.Shape.Triangle },
        { name: "SoftBoom", displayName: Translation.tr("Soft Boom"), icon: "flare", shape: MaterialShape.Shape.SoftBoom }
    ]

    readonly property var waveProfile: {
        switch (root.waveIntensity) {
        case "subtle":
            return {
                frontAmp: 3.2,
                backAmp: 4.2,
                frontDuration: 3000,
                backDuration: 4200,
                frontStroke: 1.6,
                backStroke: 1.2,
                frontHighlightAlpha: 0.65,
                backHighlightAlpha: 0.35,
                backWaveAlpha: 0.55
            };
        case "intense":
            return {
                frontAmp: 7.0,
                backAmp: 8.5,
                frontDuration: 1500,
                backDuration: 2200,
                frontStroke: 2.4,
                backStroke: 2.0,
                frontHighlightAlpha: 0.95,
                backHighlightAlpha: 0.55,
                backWaveAlpha: 0.80
            };
        case "moderate":
        default:
            return {
                frontAmp: 4.8,
                backAmp: 6.0,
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

    implicitWidth: 860
    implicitHeight: 460

    Component.onCompleted: {
        ResourceUsage.diskMonitoringRequests++;
    }
    Component.onDestruction: {
        ResourceUsage.diskMonitoringRequests = Math.max(0, ResourceUsage.diskMonitoringRequests - 1);
    }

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
            case "SoftBoom":      return MaterialShape.Shape.SoftBoom;
            default:              return defaultShape;
        }
    }

    function cycleMetricShape(cardKey) {
        if (!Config.options?.background?.widgets?.systemMonitor) return;
        const mon = Config.options.background.widgets.systemMonitor;
        const propName = cardKey === "cpu" ? "shapeCpu" :
                         cardKey === "ram" ? "shapeRam" :
                         cardKey === "swap" ? "shapeSwap" :
                         cardKey === "disk" ? "shapeDisk" :
                         cardKey === "battery" ? "shapeBattery" : "shapeCpu";
        const currentVal = mon[propName] ?? "Clover4Leaf";
        const currentIndex = root.shapeList.findIndex(item => item.name === currentVal);
        const nextIndex = (currentIndex + 1) % root.shapeList.length;
        mon[propName] = root.shapeList[nextIndex].name;
    }

    function cycleAllShapes() {
        if (!Config.options?.background?.widgets?.systemMonitor) return;
        const mon = Config.options.background.widgets.systemMonitor;
        const currentVal = mon.shapeCpu ?? "Clover4Leaf";
        const currentIndex = root.shapeList.findIndex(item => item.name === currentVal);
        const nextIndex = (currentIndex + 1) % root.shapeList.length;
        const nextShape = root.shapeList[nextIndex].name;
        mon.shapeCpu = nextShape;
        mon.shapeRam = nextShape;
        mon.shapeDisk = nextShape;
        mon.shapeSwap = nextShape;
        mon.shapeBattery = nextShape;
    }

    function setShape(target, shapeName) {
        if (!Config.options?.background?.widgets?.systemMonitor) return;
        const mon = Config.options.background.widgets.systemMonitor;
        if (target === "all") {
            mon.shapeCpu = shapeName;
            mon.shapeRam = shapeName;
            mon.shapeDisk = shapeName;
            mon.shapeSwap = shapeName;
            mon.shapeBattery = shapeName;
        } else if (target === "cpu") {
            mon.shapeCpu = shapeName;
        } else if (target === "ram") {
            mon.shapeRam = shapeName;
        } else if (target === "disk") {
            mon.shapeDisk = shapeName;
        } else if (target === "swap") {
            mon.shapeSwap = shapeName;
        } else if (target === "battery") {
            mon.shapeBattery = shapeName;
        }
    }

    function toggleMetric(metric) {
        if (!Config.options?.background?.widgets?.systemMonitor) return;
        const mon = Config.options.background.widgets.systemMonitor;
        if (metric === "cpu") mon.showCpu = !root.showCpu;
        else if (metric === "ram") mon.showRam = !root.showRam;
        else if (metric === "disk") mon.showDisk = !root.showDisk;
        else if (metric === "swap") mon.showSwap = !root.showSwap;
        else if (metric === "battery") mon.showBattery = !root.showBattery;
    }

    function isShapeActive(target, name) {
        if (target === "all") {
            return root.shapeCpu === name && root.shapeRam === name && root.shapeDisk === name && root.shapeSwap === name;
        } else if (target === "cpu") {
            return root.shapeCpu === name;
        } else if (target === "ram") {
            return root.shapeRam === name;
        } else if (target === "disk") {
            return root.shapeDisk === name;
        } else if (target === "swap") {
            return root.shapeSwap === name;
        } else if (target === "battery") {
            return root.shapeBattery === name;
        }
        return false;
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
        },
        {
            tint: ColorUtils.mix(Appearance.colors.colPrimaryContainer, Appearance.colors.colTertiaryContainer, 0.5),
            accent: ColorUtils.mix(Appearance.colors.colPrimary, Appearance.colors.colTertiary, 0.5),
            onAccent: Appearance.colors.colOnPrimary,
            onContainer: Appearance.colors.colOnPrimaryContainer
        },
        {
            tint: Appearance.colors.colSecondaryContainer,
            accent: Appearance.colors.colSecondary,
            onAccent: Appearance.colors.colOnSecondary,
            onContainer: Appearance.colors.colOnSecondaryContainer
        }
    ]

    // Reusable chip for settings
    component FilterChip: Rectangle {
        id: chip
        required property string text
        required property bool active
        property string icon: ""
        signal clicked()

        implicitWidth: chipRow.implicitWidth + 20
        implicitHeight: 30
        radius: 15
        color: active ? Appearance.colors.colPrimary : (chipArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2)
        border.width: 1
        border.color: active ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

        Behavior on color { ColorAnimation { duration: 150 } }

        RowLayout {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6

            MaterialSymbol {
                visible: chip.icon !== ""
                text: chip.icon
                iconSize: 14
                color: chip.active ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
            }

            StyledText {
                text: chip.text
                font.pixelSize: Appearance.font.pixelSize.smaller
                font.weight: chip.active ? Font.Bold : Font.Medium
                color: chip.active ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
            }
        }

        MouseArea {
            id: chipArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    // Reusable shape chip
    component ShapeChip: Rectangle {
        id: sChip
        required property string shapeName
        required property string label
        required property int shapeEnum
        required property bool isSelected
        signal selected()

        implicitWidth: sRow.implicitWidth + 18
        implicitHeight: 32
        radius: 16
        color: isSelected ? Appearance.colors.colPrimary : (sArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2)
        border.width: 1
        border.color: isSelected ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

        Behavior on color { ColorAnimation { duration: 150 } }

        RowLayout {
            id: sRow
            anchors.centerIn: parent
            spacing: 6

            MaterialShape {
                width: 16
                height: 16
                shape: sChip.shapeEnum
                color: sChip.isSelected ? Appearance.colors.colOnPrimary : Appearance.colors.colPrimary
            }

            StyledText {
                text: sChip.label
                font.pixelSize: Appearance.font.pixelSize.smaller
                font.weight: sChip.isSelected ? Font.Bold : Font.Normal
                color: sChip.isSelected ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
            }
        }

        MouseArea {
            id: sArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: sChip.selected()
        }
    }

    component MetricCard: Rectangle {
        id: card
        required property string cardKey
        required property real level
        required property string shapeName
        required property int defaultShape
        required property string icon
        required property string label
        required property string detailText
        required property int paletteIndex

        readonly property real safeLevel: isNaN(card.level) ? 0.0 : Math.min(1.0, Math.max(0.0, card.level))
        readonly property var defaultPalette: ({
            tint: Appearance.colors.colPrimaryContainer,
            accent: Appearance.colors.colPrimary,
            onAccent: Appearance.colors.colOnPrimary,
            onContainer: Appearance.colors.colOnPrimaryContainer
        })
        readonly property var roles: (root.palettes && root.palettes.length > 0)
            ? root.palettes[(card.paletteIndex >= 0 ? card.paletteIndex : 0) % root.palettes.length]
            : defaultPalette
        readonly property int resolvedShape: root.resolveShape(card.shapeName, card.defaultShape)

        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: Appearance.rounding.normal
        color: Appearance.colors.colLayer1
        border.width: 1
        border.color: Appearance.colors.colLayer0Border

        // Wave animation parameters
        readonly property bool waveRunning: root.waveAnimationEnabled && !Appearance.disableAnimations
            && card.safeLevel > 0.005
            && card.safeLevel < 0.995

        readonly property real waveFade: {
            if (!root.waveAnimationEnabled) return 0.0;
            if (card.safeLevel <= 0.005 || card.safeLevel >= 0.995) return 0.0;
            if (card.safeLevel < 0.02) return (card.safeLevel - 0.005) / 0.015;
            if (card.safeLevel > 0.98) return (0.995 - card.safeLevel) / 0.015;
            return 1.0;
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            Item { Layout.fillHeight: true }

            // Liquid Shape Container with Wave Animation
            Item {
                id: visual
                Layout.alignment: Qt.AlignHCenter
                width: 76
                height: 76

                Item {
                    id: shapeMaskSource
                    width: visual.width
                    height: visual.height
                    visible: false

                    MaterialShape {
                        anchors.fill: parent
                        shape: card.resolvedShape
                        color: "white"
                    }
                }

                Item {
                    id: shapeContainer
                    anchors.fill: parent
                    layer.enabled: true
                    layer.smooth: true
                    layer.effect: OpacityMask {
                        maskSource: shapeMaskSource
                    }

                    // Background unfilled shape tint
                    MaterialShape {
                        anchors.fill: parent
                        shape: card.resolvedShape
                        color: ColorUtils.applyAlpha(card.roles.accent, 0.16)
                    }

                    // Liquid level container
                    Item {
                        id: liquidArea
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                        }
                        height: card.safeLevel <= 0.005 ? 0 : Math.max(4.0, Math.min(parent.height, parent.height * card.safeLevel))

                        Behavior on height {
                            NumberAnimation { duration: 350; easing.type: Easing.OutCubic }
                        }

                        // Solid base liquid
                        Rectangle {
                            anchors {
                                left: parent.left
                                right: parent.right
                                bottom: parent.bottom
                                top: parent.top
                                topMargin: root.waveAnimationEnabled ? Math.min(parent.height, card.waveFade * root.waveProfile.frontAmp) : 0
                            }
                            color: card.roles.accent
                        }

                        // Back Wave
                        Shape {
                            id: backWave
                            x: 0
                            y: 0
                            width: 120
                            height: 45
                            opacity: root.waveProfile.backWaveAlpha * card.waveFade
                            visible: root.waveAnimationEnabled && opacity > 0

                            readonly property real cY: root.waveProfile.backAmp

                            NumberAnimation on x {
                                from: 0
                                to: -24
                                duration: root.waveProfile.backDuration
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
                                PathQuad { x: 108; y: 0; controlX: 102; controlY: -backWave.cY }
                                PathQuad { x: 120; y: 0; controlX: 114; controlY: backWave.cY }

                                PathLine { x: 120; y: 45 }
                                PathLine { x: 0; y: 45 }
                                PathLine { x: 0; y: 0 }
                            }
                        }

                        // Front Wave
                        Shape {
                            id: frontWave
                            x: -24
                            y: 0
                            width: 120
                            height: 45
                            opacity: card.waveFade
                            visible: root.waveAnimationEnabled && opacity > 0

                            readonly property real cY: root.waveProfile.frontAmp

                            NumberAnimation on x {
                                from: -24
                                to: 0
                                duration: root.waveProfile.frontDuration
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
                                PathQuad { x: 108; y: 0; controlX: 102; controlY: -frontWave.cY }
                                PathQuad { x: 120; y: 0; controlX: 114; controlY: frontWave.cY }

                                PathLine { x: 120; y: 45 }
                                PathLine { x: 0; y: 45 }
                                PathLine { x: 0; y: 0 }
                            }

                            ShapePath {
                                strokeWidth: root.waveProfile.frontStroke
                                strokeColor: ColorUtils.applyAlpha(card.roles.onAccent, root.waveProfile.frontHighlightAlpha * card.waveFade)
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
                                PathQuad { x: 108; y: 0; controlX: 102; controlY: -frontWave.cY }
                                PathQuad { x: 120; y: 0; controlX: 114; controlY: frontWave.cY }
                            }
                        }
                    }
                }

                // Center Icon inside Shape
                MaterialSymbol {
                    anchors.centerIn: parent
                    text: card.icon
                    iconSize: 30
                    fill: 1
                    color: card.safeLevel > 0.55 ? card.roles.onAccent : card.roles.accent

                    Behavior on color {
                        ColorAnimation { duration: 200 }
                    }
                }

                // Hover badge for shape cycling
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    width: 20
                    height: 20
                    radius: 10
                    color: Appearance.colors.colLayer2
                    opacity: visualMouseArea.containsMouse ? 0.9 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "change_circle"
                        iconSize: 13
                        color: Appearance.colors.colOnLayer2
                    }
                }

                // MouseArea to cycle shape on click or customize on right-click
                MouseArea {
                    id: visualMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            root.selectedTarget = card.cardKey;
                            root.customizeOpen = true;
                        } else {
                            root.cycleMetricShape(card.cardKey);
                        }
                    }
                }
            }

            // Percentage
            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: `${Math.round(card.safeLevel * 100)}%`
                font.pixelSize: Appearance.font.pixelSize.huge * 1.15
                font.weight: Font.Black
                color: Appearance.colors.colOnLayer1
            }

            // Metric Label
            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: card.label
                font.pixelSize: Appearance.font.pixelSize.large
                font.weight: Font.Bold
                color: Appearance.colors.colOnLayer1
            }

            // Detail Subtext (temp, GiB, etc.)
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: detailLabel.implicitWidth + 16
                implicitHeight: 26
                radius: 13
                color: Appearance.colors.colLayer2

                StyledText {
                    id: detailLabel
                    anchors.centerIn: parent
                    text: card.detailText
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: Font.Medium
                    color: Appearance.colors.colSubtext
                    elide: Text.ElideRight
                }
            }

            Item { Layout.fillHeight: true }
        }
    }

    // Main Content: Header Bar + Metric Cards
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // Top Header Row with quick controls
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            spacing: 8

            MaterialSymbol {
                text: "monitoring"
                iconSize: 20
                color: Appearance.colors.colPrimary
            }

            StyledText {
                text: Translation.tr("System Resources")
                font.pixelSize: Appearance.font.pixelSize.medium
                font.weight: Font.Bold
                color: Appearance.colors.colOnLayer0
            }

            Item { Layout.fillWidth: true }

            // Quick shape cycle button
            Rectangle {
                id: cycleBtn
                implicitWidth: cycleRow.implicitWidth + 16
                implicitHeight: 32
                radius: 16
                color: cycleMouseArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2
                border.width: 1
                border.color: Appearance.colors.colLayer0Border

                Behavior on color { ColorAnimation { duration: 150 } }

                RowLayout {
                    id: cycleRow
                    anchors.centerIn: parent
                    spacing: 6

                    MaterialSymbol {
                        text: "change_circle"
                        iconSize: 16
                        color: Appearance.colors.colOnLayer2
                    }

                    StyledText {
                        text: Translation.tr("Cycle Shape")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: Font.Medium
                        color: Appearance.colors.colOnLayer2
                    }
                }

                MouseArea {
                    id: cycleMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cycleAllShapes()
                }
            }

            // Customize button (opens inline configuration panel)
            Rectangle {
                id: customBtn
                implicitWidth: customRow.implicitWidth + 16
                implicitHeight: 32
                radius: 16
                color: root.customizeOpen ? Appearance.colors.colPrimary : (customMouseArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2)
                border.width: 1
                border.color: Appearance.colors.colLayer0Border

                Behavior on color { ColorAnimation { duration: 150 } }

                RowLayout {
                    id: customRow
                    anchors.centerIn: parent
                    spacing: 6

                    MaterialSymbol {
                        text: "tune"
                        iconSize: 16
                        color: root.customizeOpen ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
                    }

                    StyledText {
                        text: Translation.tr("Customize")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: Font.DemiBold
                        color: root.customizeOpen ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
                    }
                }

                MouseArea {
                    id: customMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.customizeOpen = !root.customizeOpen
                }
            }
        }

        // Active Metric Cards filling the space
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            // 1. CPU
            MetricCard {
                cardKey: "cpu"
                visible: root.activeMetrics.includes("cpu")
                Layout.fillWidth: visible
                level: ResourceUsage.cpuUsage
                shapeName: root.shapeCpu
                defaultShape: MaterialShape.Shape.Gem
                icon: "planner_review"
                label: Translation.tr("CPU")
                detailText: `${ResourceUsage.cpuTemp}°C • ${ResourceUsage.maxAvailableCpuString}`
                paletteIndex: 0
            }

            // 2. RAM
            MetricCard {
                cardKey: "ram"
                visible: root.activeMetrics.includes("ram")
                Layout.fillWidth: visible
                level: ResourceUsage.memoryUsedPercentage
                shapeName: root.shapeRam
                defaultShape: MaterialShape.Shape.Cookie4Sided
                icon: "memory"
                label: Translation.tr("RAM")
                detailText: `${(ResourceUsage.memoryUsed / 1024 / 1024).toFixed(1)} / ${(ResourceUsage.memoryTotal / 1024 / 1024).toFixed(1)} GiB`
                paletteIndex: 1
            }

            // 3. Swap
            MetricCard {
                cardKey: "swap"
                visible: root.activeMetrics.includes("swap")
                Layout.fillWidth: visible
                level: ResourceUsage.swapUsedPercentage
                shapeName: root.shapeSwap
                defaultShape: MaterialShape.Shape.Clover4Leaf
                icon: "swap_horiz"
                label: Translation.tr("Swap")
                detailText: ResourceUsage.swapTotal > 0 ? `${(ResourceUsage.swapUsed / 1024 / 1024).toFixed(1)} / ${(ResourceUsage.swapTotal / 1024 / 1024).toFixed(1)} GiB` : Translation.tr("Disabled")
                paletteIndex: 2
            }

            // 4. Disk
            MetricCard {
                cardKey: "disk"
                visible: root.activeMetrics.includes("disk")
                Layout.fillWidth: visible
                level: ResourceUsage.diskUsedPercentage
                shapeName: root.shapeDisk
                defaultShape: MaterialShape.Shape.Cookie12Sided
                icon: "storage"
                label: Translation.tr("Disk")
                detailText: `${Math.round(ResourceUsage.diskUsed / 1024 / 1024)} / ${Math.round(ResourceUsage.diskTotal / 1024 / 1024)} GiB`
                paletteIndex: 3
            }

            // 5. Battery
            MetricCard {
                cardKey: "battery"
                visible: root.activeMetrics.includes("battery")
                Layout.fillWidth: visible
                level: (Battery.percentage ?? 100) / 100.0
                shapeName: root.shapeBattery
                defaultShape: MaterialShape.Shape.Cookie12Sided
                icon: Battery.isCharging ? "battery_charging_full" : "battery_full"
                label: Translation.tr("Battery")
                detailText: Battery.isPluggedIn ? (Battery.isCharging ? Translation.tr("Charging") : Translation.tr("Full")) : `${Math.round(Battery.percentage)}%`
                paletteIndex: 4
            }
        }
    }

    // Semi-transparent backdrop for Customize Modal
    Rectangle {
        id: overlayBackdrop
        anchors.fill: parent
        color: ColorUtils.applyAlpha(Appearance.colors.colLayer0Base, 0.85)
        opacity: root.customizeOpen ? 1.0 : 0.0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200 } }

        MouseArea {
            anchors.fill: parent
            onClicked: root.customizeOpen = false
        }
    }

    // Inline Configuration Modal Card
    Rectangle {
        id: customizeCard
        anchors.centerIn: parent
        width: Math.min(parent.width - 24, 760)
        height: Math.min(parent.height - 20, 440)
        radius: Appearance.rounding.windowRounding
        color: Appearance.colors.colLayer1Base
        border.width: 1
        border.color: Appearance.colors.colLayer0Border
        opacity: root.customizeOpen ? 1.0 : 0.0
        scale: root.customizeOpen ? 1.0 : 0.95
        visible: opacity > 0

        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        StyledRectangularShadow {
            target: customizeCard
            opacity: customizeCard.opacity
        }

        MouseArea {
            anchors.fill: parent
            onPressed: event => event.accepted = true
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // Header Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                MaterialSymbol {
                    text: "tune"
                    iconSize: 22
                    color: Appearance.colors.colPrimary
                }

                ColumnLayout {
                    spacing: 2
                    StyledText {
                        text: Translation.tr("Resource Monitor Configuration")
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.weight: Font.Bold
                        color: Appearance.colors.colOnLayer1
                    }
                    StyledText {
                        text: Translation.tr("Shared with the desktop widget in real time")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                    }
                }

                Item { Layout.fillWidth: true }

                // Close Button
                Rectangle {
                    width: 30
                    height: 30
                    radius: 15
                    color: closeArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "close"
                        iconSize: 18
                        color: Appearance.colors.colOnLayer2
                    }

                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.customizeOpen = false
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Appearance.colors.colLayer0Border
            }

            // 1. Displayed Resources Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                StyledText {
                    text: Translation.tr("Metrics:")
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colSubtext
                    Layout.preferredWidth: 64
                }

                FilterChip {
                    text: Translation.tr("CPU")
                    icon: "planner_review"
                    active: root.showCpu
                    onClicked: root.toggleMetric("cpu")
                }

                FilterChip {
                    text: Translation.tr("RAM")
                    icon: "memory"
                    active: root.showRam
                    onClicked: root.toggleMetric("ram")
                }

                FilterChip {
                    text: Translation.tr("Swap")
                    icon: "swap_horiz"
                    active: root.showSwap
                    onClicked: root.toggleMetric("swap")
                }

                FilterChip {
                    text: Translation.tr("Disk")
                    icon: "storage"
                    active: root.showDisk
                    onClicked: root.toggleMetric("disk")
                }

                FilterChip {
                    visible: Battery.available
                    text: Translation.tr("Battery")
                    icon: "battery_charging_full"
                    active: root.showBattery
                    onClicked: root.toggleMetric("battery")
                }

                Item { Layout.fillWidth: true }
            }

            // 2. Target Metric Selector for Shapes
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                StyledText {
                    text: Translation.tr("Shape for:")
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colSubtext
                    Layout.preferredWidth: 64
                }

                FilterChip {
                    text: Translation.tr("All Metrics")
                    active: root.selectedTarget === "all"
                    onClicked: root.selectedTarget = "all"
                }

                FilterChip {
                    text: Translation.tr("CPU")
                    active: root.selectedTarget === "cpu"
                    onClicked: root.selectedTarget = "cpu"
                }

                FilterChip {
                    text: Translation.tr("RAM")
                    active: root.selectedTarget === "ram"
                    onClicked: root.selectedTarget = "ram"
                }

                FilterChip {
                    text: Translation.tr("Swap")
                    active: root.selectedTarget === "swap"
                    onClicked: root.selectedTarget = "swap"
                }

                FilterChip {
                    text: Translation.tr("Disk")
                    active: root.selectedTarget === "disk"
                    onClicked: root.selectedTarget = "disk"
                }

                FilterChip {
                    visible: Battery.available
                    text: Translation.tr("Battery")
                    active: root.selectedTarget === "battery"
                    onClicked: root.selectedTarget = "battery"
                }

                Item { Layout.fillWidth: true }
            }

            // 3. Shape Selection Grid
            Flow {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: root.shapeList
                    delegate: ShapeChip {
                        required property var modelData
                        shapeName: modelData.name
                        label: modelData.displayName
                        shapeEnum: modelData.shape
                        isSelected: root.isShapeActive(root.selectedTarget, modelData.name)
                        onSelected: root.setShape(root.selectedTarget, modelData.name)
                    }
                }
            }

            // 4. Wave Animation Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                StyledText {
                    text: Translation.tr("Wave Fill:")
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colSubtext
                    Layout.preferredWidth: 64
                }

                FilterChip {
                    text: Translation.tr("Animate Waves")
                    icon: "waves"
                    active: root.waveAnimationEnabled
                    onClicked: {
                        if (Config.options?.background?.widgets?.systemMonitor) {
                            Config.options.background.widgets.systemMonitor.waveAnimation = !root.waveAnimationEnabled;
                        }
                    }
                }

                Item { width: 12 }

                StyledText {
                    text: Translation.tr("Intensity:")
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colSubtext
                }

                FilterChip {
                    text: Translation.tr("Subtle")
                    active: root.waveIntensity === "subtle"
                    onClicked: {
                        if (Config.options?.background?.widgets?.systemMonitor) {
                            Config.options.background.widgets.systemMonitor.waveIntensity = "subtle";
                        }
                    }
                }

                FilterChip {
                    text: Translation.tr("Moderate")
                    active: root.waveIntensity === "moderate"
                    onClicked: {
                        if (Config.options?.background?.widgets?.systemMonitor) {
                            Config.options.background.widgets.systemMonitor.waveIntensity = "moderate";
                        }
                    }
                }

                FilterChip {
                    text: Translation.tr("Intense")
                    active: root.waveIntensity === "intense"
                    onClicked: {
                        if (Config.options?.background?.widgets?.systemMonitor) {
                            Config.options.background.widgets.systemMonitor.waveIntensity = "intense";
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }

            Item { Layout.fillHeight: true }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Appearance.colors.colLayer0Border
            }

            // Bottom Actions Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                // Open in Full Settings
                Rectangle {
                    implicitWidth: fullSettingsRow.implicitWidth + 20
                    implicitHeight: 34
                    radius: 17
                    color: fullSettingsArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2
                    border.width: 1
                    border.color: Appearance.colors.colLayer0Border

                    RowLayout {
                        id: fullSettingsRow
                        anchors.centerIn: parent
                        spacing: 6

                        MaterialSymbol {
                            text: "open_in_new"
                            iconSize: 15
                            color: Appearance.colors.colOnLayer2
                        }

                        StyledText {
                            text: Translation.tr("Open Full Settings")
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            font.weight: Font.Medium
                            color: Appearance.colors.colOnLayer2
                        }
                    }

                    MouseArea {
                        id: fullSettingsArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Quickshell.execDetached(["qs", "-p", Quickshell.shellPath("settings.qml")]);
                            root.customizeOpen = false;
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Done Button
                Rectangle {
                    implicitWidth: 84
                    implicitHeight: 34
                    radius: 17
                    color: doneArea.containsMouse ? ColorUtils.mix(Appearance.colors.colPrimary, Appearance.colors.colOnPrimary, 0.15) : Appearance.colors.colPrimary

                    StyledText {
                        anchors.centerIn: parent
                        text: Translation.tr("Done")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: Font.Bold
                        color: Appearance.colors.colOnPrimary
                    }

                    MouseArea {
                        id: doneArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.customizeOpen = false
                    }
                }
            }
        }
    }
}
