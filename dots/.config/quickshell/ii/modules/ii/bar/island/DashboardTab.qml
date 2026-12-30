pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.sidebarRight.calendar
import "../../sidebarRight/calendar"
import "../../background/widgets/weather/weather_glyphs.js" as WeatherGlyphs

Item {
    id: root

    readonly property string avatarPath: Config.options?.bar?.island?.dashboard?.avatarPath ?? ""
    readonly property real userCardFontSize: Config.options?.bar?.island?.dashboard?.userCardFontSize ?? Appearance.font.pixelSize.normal
    readonly property string avatarShapeName: Config.options?.bar?.island?.dashboard?.avatarShape ?? Config.options?.bar?.island?.defaultShape ?? "SoftBoom"

    implicitWidth: 860
    implicitHeight: 500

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

    function cleanTempNum(val) {
        if (val === undefined || val === null || val === "") return "";
        const m = val.toString().match(/-?\d+/);
        return m ? m[0] : "";
    }

    function resolveWeatherSymbol(wCode, description) {
        const desc = (description || "").toLowerCase();
        const code = Number(wCode);
        const night = Icons.isNight();

        if (code === 113 || desc.includes("sunny") || desc.includes("clear")) {
            return night ? "bedtime" : "wb_sunny";
        }
        if (code === 116 || desc.includes("partly cloudy")) {
            return night ? "nights_stay" : "partly_cloudy_day";
        }
        if (code === 119 || code === 122 || desc.includes("overcast") || desc.includes("cloud")) {
            return "cloud";
        }
        if (code === 143 || code === 248 || code === 260 || desc.includes("fog") || desc.includes("mist") || desc.includes("haze")) {
            return "foggy";
        }
        if (code === 200 || code === 386 || code === 389 || code === 392 || desc.includes("thunder")) {
            return "thunderstorm";
        }
        if (desc.includes("snow") || desc.includes("blizzard") || desc.includes("ice") || desc.includes("sleet")) {
            return "cloudy_snowing";
        }
        if (desc.includes("rain") || desc.includes("drizzle") || desc.includes("shower")) {
            return "rainy";
        }
        return night ? "bedtime" : "wb_sunny";
    }

    function resolveWeatherColor(symbol) {
        if (symbol === "wb_sunny") return "#F59E0B";
        if (symbol === "bedtime" || symbol === "nights_stay") return "#A78BFA";
        if (symbol === "rainy") return "#38BDF8";
        if (symbol === "thunderstorm") return "#C084FC";
        if (symbol === "cloudy_snowing") return "#BAE6FD";
        if (symbol === "cloud" || symbol === "foggy") return Appearance.colors.colSubtext;
        return Appearance.colors.colPrimary;
    }

    function resolveWeatherShape(symbol) {
        if (symbol === "wb_sunny") return MaterialShape.Shape.Sunny;
        if (symbol === "bedtime" || symbol === "nights_stay") return MaterialShape.Shape.SemiCircle;
        if (symbol === "rainy") return MaterialShape.Shape.Flower;
        if (symbol === "thunderstorm") return MaterialShape.Shape.SoftBurst;
        if (symbol === "cloudy_snowing") return MaterialShape.Shape.Cookie6Sided;
        if (symbol === "cloud" || symbol === "foggy") return MaterialShape.Shape.Puffy;
        return MaterialShape.Shape.Sunny;
    }

    // Live Network Traffic monitoring via /proc/net/dev
    property string downSpeedStr: "0.0 KB/s"
    property string upSpeedStr: "0.0 KB/s"
    property string activeInterfaceName: "Wi-Fi"
    property real prevRxBytes: 0
    property real prevTxBytes: 0
    property real prevNetTime: 0

    function formatSpeed(bps) {
        if (isNaN(bps) || bps < 0) return "0.0 KB/s";
        if (bps < 1024) return `${bps.toFixed(0)} B/s`;
        if (bps < 1024 * 1024) return `${(bps / 1024).toFixed(1)} KB/s`;
        return `${(bps / (1024 * 1024)).toFixed(1)} MB/s`;
    }

    function updateNetSpeed() {
        fileNetDev.reload();
        const txt = fileNetDev.text();
        if (!txt) return;

        const lines = txt.split("\n");
        let totalRx = 0;
        let totalTx = 0;
        let detectedIface = "";

        for (let i = 2; i < lines.length; i++) {
            const line = lines[i].trim();
            if (!line) continue;
            const match = line.match(/^([a-zA-Z0-9_\-]+):\s*(\d+)\s+\d+\s+\d+\s+\d+\s+\d+\s+\d+\s+\d+\s+\d+\s+(\d+)/);
            if (match) {
                const iface = match[1];
                if (iface === "lo" || iface.startsWith("docker") || iface.startsWith("virbr") || iface.startsWith("br-") || iface.startsWith("veth")) {
                    continue;
                }
                const rx = Number(match[2]);
                const tx = Number(match[3]);
                if (!isNaN(rx) && !isNaN(tx)) {
                    totalRx += rx;
                    totalTx += tx;
                    if (!detectedIface && (iface.startsWith("w") || iface.startsWith("e"))) {
                        detectedIface = iface;
                    }
                }
            }
        }

        if (detectedIface) root.activeInterfaceName = detectedIface;

        const now = Date.now();
        if (root.prevNetTime > 0 && root.prevRxBytes > 0) {
            const timeDiffSec = (now - root.prevNetTime) / 1000;
            if (timeDiffSec > 0.4) {
                const rxRate = Math.max(0, (totalRx - root.prevRxBytes) / timeDiffSec);
                const txRate = Math.max(0, (totalTx - root.prevTxBytes) / timeDiffSec);
                root.downSpeedStr = root.formatSpeed(rxRate);
                root.upSpeedStr = root.formatSpeed(txRate);
            }
        }
        root.prevRxBytes = totalRx;
        root.prevTxBytes = totalTx;
        root.prevNetTime = now;
    }

    FileView {
        id: fileNetDev
        path: "/proc/net/dev"
        watchChanges: false
    }

    Timer {
        id: netSpeedTimer
        interval: 1000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateNetSpeed()
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 8

        // Left Column (Row 1: Weather + User Card; Row 2: Stacked Date + Calendar + Resource Bars)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // Row 1: Weather Tile & User Card
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 120
                Layout.maximumHeight: 120
                Layout.fillHeight: false
                spacing: 8

                // 1. Weather Tile
                Rectangle {
                    id: weatherTile
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer1
                    border.width: 1
                    border.color: Appearance.colors.colLayer0Border

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 12

                        // Weather Icon Badge Container
                        Item {
                            implicitWidth: 62
                            implicitHeight: 62
                            Layout.alignment: Qt.AlignVCenter

                            MaterialShape {
                                id: weatherShape
                                anchors.centerIn: parent
                                implicitSize: 58
                                shape: root.resolveWeatherShape(weatherSymbol.text)
                                color: Appearance.colors.colPrimaryContainer
                            }

                            MaterialSymbol {
                                id: weatherSymbol
                                anchors.centerIn: parent
                                text: root.resolveWeatherSymbol(Weather.data.wCode, Weather.data.description)
                                iconSize: 28
                                color: Appearance.colors.colOnPrimaryContainer
                            }
                        }

                        // Weather Information Column
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 3

                            // Row 1: Location & Condition
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                MaterialSymbol {
                                    text: "location_on"
                                    iconSize: 13
                                    color: Appearance.colors.colSubtext
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                StyledText {
                                    text: Weather.data.city || Translation.tr("Weather")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    font.weight: Font.Medium
                                    color: Appearance.colors.colSubtext
                                    elide: Text.ElideRight
                                    Layout.maximumWidth: 100
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                StyledText {
                                    text: "•"
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colSubtext
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                StyledText {
                                    text: Weather.data.description || Translation.tr("Clear")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnLayer1
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                }
                            }

                            // Row 2: Current Temp + High/Low
                            RowLayout {
                                spacing: 10
                                Layout.alignment: Qt.AlignLeft

                                StyledText {
                                    text: {
                                        const num = root.cleanTempNum(Weather.data.temp);
                                        return (num !== "" ? num : "15") + "°";
                                    }
                                    font.pixelSize: Appearance.font.pixelSize.huge
                                    font.weight: Font.Bold
                                    color: Appearance.colors.colOnLayer1
                                }

                                RowLayout {
                                    visible: Weather.data.tempHigh !== "" || Weather.data.tempLow !== ""
                                    spacing: 6
                                    Layout.alignment: Qt.AlignVCenter

                                    Rectangle {
                                        implicitHeight: 22
                                        implicitWidth: rangeRow.implicitWidth + 12
                                        radius: 11
                                        color: Appearance.colors.colLayer2
                                        border.width: 1
                                        border.color: Appearance.colors.colLayer0Border

                                        RowLayout {
                                            id: rangeRow
                                            anchors.centerIn: parent
                                            spacing: 4

                                            MaterialSymbol {
                                                text: "arrow_upward"
                                                iconSize: 11
                                                color: Appearance.colors.colPrimary
                                            }
                                            StyledText {
                                                text: (root.cleanTempNum(Weather.data.tempHigh) || "--") + "°"
                                                font.pixelSize: Appearance.font.pixelSize.smallest
                                                font.weight: Font.DemiBold
                                                color: Appearance.colors.colOnLayer1
                                            }

                                            StyledText {
                                                text: "·"
                                                font.pixelSize: Appearance.font.pixelSize.smallest
                                                color: Appearance.colors.colSubtext
                                            }

                                            MaterialSymbol {
                                                text: "arrow_downward"
                                                iconSize: 11
                                                color: Appearance.colors.colSubtext
                                            }
                                            StyledText {
                                                text: (root.cleanTempNum(Weather.data.tempLow) || "--") + "°"
                                                font.pixelSize: Appearance.font.pixelSize.smallest
                                                font.weight: Font.DemiBold
                                                color: Appearance.colors.colSubtext
                                            }
                                        }
                                    }
                                }
                            }

                            // Row 3: Humidity & Wind Chips
                            RowLayout {
                                spacing: 12

                                RowLayout {
                                    spacing: 3
                                    MaterialSymbol {
                                        text: "water_drop"
                                        iconSize: 13
                                        color: Appearance.colors.colPrimary
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                    StyledText {
                                        text: Weather.data.humidity || "--"
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        color: Appearance.colors.colSubtext
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                }

                                RowLayout {
                                    spacing: 3
                                    MaterialSymbol {
                                        text: "air"
                                        iconSize: 13
                                        color: Appearance.colors.colPrimary
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                    StyledText {
                                        text: Weather.data.wind || "--"
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        color: Appearance.colors.colSubtext
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                }
                            }
                        }
                    }
                }

                // 2. User Card Tile
                Rectangle {
                    id: userCardTile
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer1
                    border.width: 1
                    border.color: Appearance.colors.colLayer0Border

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 12

                        // Avatar
                        Item {
                            implicitWidth: 62
                            implicitHeight: 62
                            Layout.alignment: Qt.AlignVCenter

                            // Default Material Shape Avatar
                            Item {
                                anchors.fill: parent
                                visible: customAvatarImg.status !== Image.Ready

                                MaterialShape {
                                    anchors.centerIn: parent
                                    implicitSize: 58
                                    shape: root.resolveShape(root.avatarShapeName, MaterialShape.Shape.SoftBoom)
                                    color: Appearance.colors.colPrimaryContainer
                                }

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "person"
                                    iconSize: 28
                                    color: Appearance.colors.colOnPrimaryContainer
                                }
                            }

                            // Custom Avatar Image if provided
                            Item {
                                anchors.fill: parent
                                visible: customAvatarImg.status === Image.Ready

                                Image {
                                    id: customAvatarImg
                                    anchors.fill: parent
                                    asynchronous: true
                                    fillMode: Image.PreserveAspectCrop
                                    source: root.avatarPath !== "" ? (root.avatarPath.startsWith("file://") || root.avatarPath.startsWith("/") ? ("file://" + root.avatarPath.replace("file://", "")) : "") : ""

                                    layer.enabled: true
                                    layer.effect: OpacityMask {
                                        maskSource: Rectangle {
                                            width: customAvatarImg.width
                                            height: customAvatarImg.height
                                            radius: width / 2
                                        }
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 5

                            RowLayout {
                                spacing: 8
                                MaterialSymbol {
                                    text: "navigation"
                                    iconSize: Math.round(root.userCardFontSize * 1.25)
                                    color: Appearance.colors.colPrimary
                                }
                                StyledText {
                                    text: SystemInfo.distroName ? `: ${SystemInfo.distroName}` : ": Arch Linux"
                                    font.pixelSize: root.userCardFontSize
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnLayer1
                                }
                            }

                            RowLayout {
                                spacing: 8
                                MaterialSymbol {
                                    text: "dock_to_bottom"
                                    iconSize: Math.round(root.userCardFontSize * 1.25)
                                    color: Appearance.colors.colSecondary
                                }
                                StyledText {
                                    text: SystemInfo.desktopEnvironment ? `: ${SystemInfo.desktopEnvironment}` : ": Hyprland"
                                    font.pixelSize: root.userCardFontSize
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnLayer1
                                }
                            }

                            RowLayout {
                                spacing: 8
                                MaterialSymbol {
                                    text: "timer"
                                    iconSize: Math.round(root.userCardFontSize * 1.25)
                                    color: Appearance.colors.colTertiary
                                }
                                StyledText {
                                    text: `: up ${DateTime.uptime}`
                                    font.pixelSize: root.userCardFontSize
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnLayer1
                                }
                            }
                        }
                    }
                }
            }

            // Row 2: Stacked Date Tile + Reused Calendar + Resource Bars
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                // 3. Stacked Date Tile
                Rectangle {
                    id: dateTile
                    Layout.preferredWidth: 105
                    Layout.fillHeight: true
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer1
                    border.width: 1
                    border.color: Appearance.colors.colLayer0Border

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 0

                        StyledText {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatDateTime(DateTime.clock.date, Config.options?.time.format?.includes("h") ? "hh" : "HH")
                            font.pixelSize: 42
                            font.weight: Font.Black
                            color: Appearance.colors.colPrimary
                        }

                        // Gap between hour and minute halved (17px)
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            width: 1
                            height: 17
                        }

                        StyledText {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatDateTime(DateTime.clock.date, "mm")
                            font.pixelSize: 42
                            font.weight: Font.Black
                            color: Appearance.colors.colSecondary
                        }

                        Item { height: 8 }

                        StyledText {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatDateTime(DateTime.clock.date, "ddd, d")
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            font.weight: Font.DemiBold
                            color: Appearance.colors.colSubtext
                        }
                    }
                }

                // 4. Month Calendar Tile (Direct reuse of CalendarWidget!)
                Rectangle {
                    id: calendarTile
                    Layout.preferredWidth: 325
                    Layout.fillHeight: true
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer1
                    border.width: 1
                    border.color: Appearance.colors.colLayer0Border
                    clip: true

                    CalendarWidget {
                        anchors.centerIn: parent
                        entered: true
                        navReady: true
                    }
                }

                // 5. Resource Bars Tile (4 Vertical Bars: CPU, RAM, Swap, Disk)
                Rectangle {
                    id: resourcesTile
                    Layout.preferredWidth: 168
                    Layout.fillHeight: true
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer1
                    border.width: 1
                    border.color: Appearance.colors.colLayer0Border

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        // CPU Bar
                        ColumnLayout {
                            Layout.preferredWidth: 32
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                width: 12
                                height: 160
                                radius: 6
                                color: Appearance.colors.colPrimaryContainer
                                clip: true

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: Math.round(parent.height * Math.min(1.0, ResourceUsage.cpuUsage))
                                    radius: 6
                                    color: (ResourceUsage.cpuUsage >= 0.85) ? Appearance.colors.colError : Appearance.colors.colPrimary
                                    Behavior on height { NumberAnimation { duration: 300 } }
                                }
                            }
                            MaterialSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                text: "planner_review"
                                iconSize: 20
                                color: (ResourceUsage.cpuUsage >= 0.85) ? Appearance.colors.colError : Appearance.colors.colPrimary
                            }
                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: 32
                                implicitHeight: 18
                                StyledText {
                                    anchors.centerIn: parent
                                    text: `${Math.round(ResourceUsage.cpuUsage * 100)}%`
                                    font.pixelSize: Appearance.font.pixelSize.smaller * 0.85
                                    font.weight: Font.Bold
                                    color: Appearance.colors.colOnLayer1
                                }
                            }
                        }

                        // RAM Bar
                        ColumnLayout {
                            Layout.preferredWidth: 32
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                width: 12
                                height: 160
                                radius: 6
                                color: Appearance.colors.colSecondaryContainer
                                clip: true

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: Math.round(parent.height * Math.min(1.0, ResourceUsage.memoryUsedPercentage))
                                    radius: 6
                                    color: (ResourceUsage.memoryUsedPercentage > 0.95) ? Appearance.colors.colError : Appearance.colors.colSecondary
                                    Behavior on height { NumberAnimation { duration: 300 } }
                                }
                            }
                            MaterialSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                text: "memory"
                                iconSize: 20
                                color: (ResourceUsage.memoryUsedPercentage > 0.95) ? Appearance.colors.colError : Appearance.colors.colSecondary
                            }
                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: 32
                                implicitHeight: 18
                                StyledText {
                                    anchors.centerIn: parent
                                    text: `${Math.round(ResourceUsage.memoryUsedPercentage * 100)}%`
                                    font.pixelSize: Appearance.font.pixelSize.smaller * 0.85
                                    font.weight: Font.Bold
                                    color: Appearance.colors.colOnLayer1
                                }
                            }
                        }

                        // Swap Bar
                        ColumnLayout {
                            Layout.preferredWidth: 32
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                width: 12
                                height: 160
                                radius: 6
                                color: Appearance.colors.colTertiaryContainer
                                clip: true

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: Math.round(parent.height * Math.min(1.0, ResourceUsage.swapUsedPercentage))
                                    radius: 6
                                    color: (ResourceUsage.swapUsedPercentage >= 0.85) ? Appearance.colors.colError : Appearance.colors.colTertiary
                                    Behavior on height { NumberAnimation { duration: 300 } }
                                }
                            }
                            MaterialSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                text: "swap_horiz"
                                iconSize: 20
                                color: (ResourceUsage.swapUsedPercentage >= 0.85) ? Appearance.colors.colError : Appearance.colors.colTertiary
                            }
                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: 32
                                implicitHeight: 18
                                StyledText {
                                    anchors.centerIn: parent
                                    text: `${Math.round(ResourceUsage.swapUsedPercentage * 100)}%`
                                    font.pixelSize: Appearance.font.pixelSize.smaller * 0.85
                                    font.weight: Font.Bold
                                    color: Appearance.colors.colOnLayer1
                                }
                            }
                        }

                        // Disk Bar
                        ColumnLayout {
                            Layout.preferredWidth: 32
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                width: 12
                                height: 160
                                radius: 6
                                color: ColorUtils.mix(Appearance.colors.colPrimaryContainer, Appearance.colors.colTertiaryContainer, 0.5)
                                clip: true

                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: Math.round(parent.height * Math.min(1.0, ResourceUsage.diskUsedPercentage))
                                    radius: 6
                                    color: (ResourceUsage.diskUsedPercentage >= 0.85) ? Appearance.colors.colError : ColorUtils.mix(Appearance.colors.colPrimary, Appearance.colors.colTertiary, 0.5)
                                    Behavior on height { NumberAnimation { duration: 300 } }
                                }
                            }
                            MaterialSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                text: "storage"
                                iconSize: 20
                                color: (ResourceUsage.diskUsedPercentage >= 0.85) ? Appearance.colors.colError : ColorUtils.mix(Appearance.colors.colPrimary, Appearance.colors.colTertiary, 0.5)
                            }
                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: 32
                                implicitHeight: 18
                                StyledText {
                                    anchors.centerIn: parent
                                    text: `${Math.round(ResourceUsage.diskUsedPercentage * 100)}%`
                                    font.pixelSize: Appearance.font.pixelSize.smaller * 0.85
                                    font.weight: Font.Bold
                                    color: Appearance.colors.colOnLayer1
                                }
                            }
                        }
                    }
                }
            }
        }

        // Right Column: Top Live Internet Speed + Bottom Media Player
        ColumnLayout {
            Layout.preferredWidth: 235
            Layout.fillHeight: true
            spacing: 8

            // 1. Top Box: Live Internet Speed (Download & Upload)
            Rectangle {
                id: netSpeedTile
                Layout.fillWidth: true
                Layout.preferredHeight: 155
                radius: Appearance.rounding.normal
                color: Appearance.colors.colLayer1
                border.width: 1
                border.color: Appearance.colors.colLayer0Border

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    // Header row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        MaterialSymbol {
                            text: "speed"
                            iconSize: 20
                            color: Appearance.colors.colPrimary
                        }

                        StyledText {
                            text: Translation.tr("Network Speed")
                            font.pixelSize: Appearance.font.pixelSize.normal
                            font.weight: Font.Bold
                            color: Appearance.colors.colOnLayer1
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            id: netConnectivityDot
                            width: 10
                            height: 10
                            radius: 5
                            readonly property bool isConnected: Network.ethernet || (Network.wifi && Network.wifiStatus === "connected")
                            readonly property bool isConnecting: !isConnected && Network.wifiStatus === "connecting"
                            color: isConnected ? "#22c55e" : (isConnecting ? "#eab308" : "#ef4444")

                            MouseArea {
                                id: netDotHover
                                anchors.fill: parent
                                anchors.margins: -4
                                hoverEnabled: true
                            }

                            StyledToolTip {
                                alternativeVisibleCondition: netDotHover.containsMouse
                                text: netConnectivityDot.isConnected
                                    ? Translation.tr("Connected")
                                    : (netConnectivityDot.isConnecting
                                        ? Translation.tr("Connecting")
                                        : Translation.tr("Disconnected"))
                            }
                        }
                    }

                    // Download row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            width: 32
                            height: 32
                            radius: 16
                            color: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.15)
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "arrow_downward"
                                iconSize: 18
                                color: Appearance.colors.colPrimary
                            }
                        }

                        ColumnLayout {
                            spacing: 1
                            StyledText {
                                text: Translation.tr("Download")
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                color: Appearance.colors.colSubtext
                            }
                            StyledText {
                                text: root.downSpeedStr
                                font.pixelSize: Appearance.font.pixelSize.normal
                                font.weight: Font.Bold
                                color: Appearance.colors.colOnLayer1
                            }
                        }
                    }

                    // Upload row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            width: 32
                            height: 32
                            radius: 16
                            color: ColorUtils.applyAlpha(Appearance.colors.colSecondary, 0.15)
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "arrow_upward"
                                iconSize: 18
                                color: Appearance.colors.colSecondary
                            }
                        }

                        ColumnLayout {
                            spacing: 1
                            StyledText {
                                text: Translation.tr("Upload")
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                color: Appearance.colors.colSubtext
                            }
                            StyledText {
                                text: root.upSpeedStr
                                font.pixelSize: Appearance.font.pixelSize.normal
                                font.weight: Font.Bold
                                color: Appearance.colors.colOnLayer1
                            }
                        }
                    }
                }
            }

            // 2. Bottom Box: Media Player (Half Size)
            Rectangle {
                id: mediaTile
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Appearance.rounding.normal
                color: Appearance.colors.colLayer1
                border.width: 1
                border.color: Appearance.colors.colLayer0Border
                clip: true

                readonly property var activePlayer: MprisController.activePlayer
                readonly property bool hasMedia: activePlayer !== null && activePlayer !== undefined

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 6

                    // Compact Circular Album Art
                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 72
                        Layout.preferredHeight: 72

                        Rectangle {
                            anchors.fill: parent
                            radius: 36
                            color: Appearance.colors.colLayer2

                            Item {
                                id: dashAlbumClip
                                anchors.fill: parent
                                layer.enabled: true
                                layer.effect: OpacityMask {
                                    maskSource: Rectangle {
                                        width: dashAlbumClip.width
                                        height: dashAlbumClip.height
                                        radius: width / 2
                                    }
                                }

                                Image {
                                    id: dashAlbumImg
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectCrop
                                    source: mediaTile.hasMedia ? (mediaTile.activePlayer?.trackArtUrl ?? "") : ""
                                    visible: status === Image.Ready
                                }

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    visible: !dashAlbumImg.visible
                                    text: "album"
                                    iconSize: 38
                                    color: Appearance.colors.colSubtext
                                    opacity: 0.5
                                }
                            }
                        }

                        Rectangle {
                            anchors {
                                right: parent.right
                                bottom: parent.bottom
                                margins: 2
                            }
                            width: 12
                            height: 12
                            radius: 6
                            color: MprisController.isPlaying ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                            border.width: 2
                            border.color: Appearance.colors.colLayer1
                        }
                    }

                    // Track Info
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 2

                        StyledText {
                            Layout.fillWidth: true
                            Layout.maximumWidth: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: mediaTile.hasMedia ? (StringUtils.cleanMusicTitle(mediaTile.activePlayer?.trackTitle) || Translation.tr("Playing")) : Translation.tr("No media playing")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.Bold
                            color: Appearance.colors.colOnLayer1
                            maximumLineCount: 1
                            elide: Text.ElideRight
                        }

                        StyledText {
                            visible: mediaTile.hasMedia && !!(mediaTile.activePlayer?.trackArtist || mediaTile.activePlayer?.trackAlbum)
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: mediaTile.activePlayer?.trackArtist || mediaTile.activePlayer?.trackAlbum || ""
                            font.pixelSize: Appearance.font.pixelSize.smaller * 0.9
                            color: Appearance.colors.colSubtext
                            elide: Text.ElideRight
                        }
                    }

                    // Transport Controls
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 10
                        spacing: 12

                        ButtonMouseArea {
                            implicitWidth: 34
                            implicitHeight: 34
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mediaTile.activePlayer?.previous()
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "skip_previous"
                                iconSize: Appearance.font.pixelSize.normal
                                color: parent.hovered ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer1
                            }
                        }

                        ButtonMouseArea {
                            implicitWidth: 40
                            implicitHeight: 40
                            cursorShape: Qt.PointingHandCursor
                            onClicked: MprisController.togglePlaying()
                            Rectangle {
                                anchors.fill: parent
                                radius: 20
                                color: parent.hovered ? Appearance.colors.colPrimaryHover : Appearance.colors.colPrimary
                            }
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: MprisController.isPlaying ? "pause" : "play_arrow"
                                iconSize: Appearance.font.pixelSize.large
                                color: Appearance.colors.colOnPrimary
                            }
                        }

                        ButtonMouseArea {
                            implicitWidth: 34
                            implicitHeight: 34
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mediaTile.activePlayer?.next()
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "skip_next"
                                iconSize: Appearance.font.pixelSize.normal
                                color: parent.hovered ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer1
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Bongo Cat GIF at the bottom!
                    BongoCat {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 104
                        implicitHeight: 64
                    }
                }
            }
        }
    }
}
