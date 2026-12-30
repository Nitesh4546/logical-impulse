pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item {
    id: root

    property int padding: 18
    property int draggingProviderIndex: -1
    property int dragTargetIndex: -1
    readonly property bool isDraggingAny: root.draggingProviderIndex !== -1
    property real dragOffsetY: 0
    property real dragCurrentY: 0
    readonly property int rowHeight: 46
    readonly property int rowSpacing: 6
    readonly property int rowStride: rowHeight + rowSpacing
    readonly property bool isManaging: AiUsageService.managing

    readonly property var customIconChoices: ["terminal", "code", "smart_toy", "auto_awesome", "bolt", "neurology", "rocket_launch"]

    Connections {
        target: AiUsageService
        function onProbeFinished(ok, result, errorMessage) {
            if (ok && result) {
                AiUsageService.draftDetected = result;
                if (AiUsageService.draftName.trim().length === 0 && result.name) {
                    AiUsageService.draftName = result.name;
                }
                AiUsageService.draftError = "";
                AiUsageService.draftSuccess = Translation.tr("Supported! Found '%1' — click Add to save.").arg(result.usageCmd || result.checkCmd);
            } else {
                AiUsageService.draftDetected = null;
                AiUsageService.draftSuccess = "";
                AiUsageService.draftError = errorMessage || Translation.tr("Can't add this tool.");
            }
        }
    }

    readonly property color outerRingColor: Appearance.colors.colPrimary
    readonly property color innerRingColor: {
        const p = Qt.color(Appearance.colors.colPrimary);
        const t = Qt.color(Appearance.m3colors.m3tertiary ?? Appearance.colors.colSecondary);
        const dh = Math.abs(p.hslHue - t.hslHue);
        const hueDist = Math.min(dh, 1.0 - dh);
        if (hueDist < 0.14 || t.hslSaturation < 0.22) {
            return Qt.hsla((Math.max(0, p.hslHue) + 0.30) % 1.0, Math.max(0.55, p.hslSaturation), Math.max(0.58, Math.min(0.76, p.hslLightness)), 1.0);
        }
        return t;
    }

    function iconForProvider(modelData) {
        if (modelData.icon && String(modelData.icon).length > 0) return String(modelData.icon);
        const id = String(modelData.id || "");
        if (id === "claude") return "neurology";
        if (id === "codex") return "code";
        if (id === "antigravity") return "rocket_launch";
        return "terminal";
    }

    function submitCustomTool() {
        const name = AiUsageService.draftName.trim();
        const helpCmd = AiUsageService.draftHelpCmd.trim();
        if (!name || !helpCmd) {
            AiUsageService.draftSuccess = "";
            AiUsageService.draftError = Translation.tr("Enter both a name and help command (e.g. opencode --help).");
            return;
        }
        const detected = AiUsageService.draftDetected;
        if (!detected || !detected.checkCmd) {
            AiUsageService.draftError = "";
            AiUsageService.draftSuccess = "";
            AiUsageService.probeToolHelp(helpCmd);
            return;
        }
        AiUsageService.addCustomTool({
            name: name,
            checkCmd: detected.checkCmd,
            loginCmd: detected.loginCmd || "",
            usageCmd: detected.usageCmd || "",
            icon: AiUsageService.draftIcon
        });
        AiUsageService.clearDraft();
    }

    Component.onCompleted: {
        AiUsageService.refresh();
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.padding
        spacing: 14

        // Header Row
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            MaterialSymbol {
                text: "auto_awesome"
                iconSize: 20
                color: Appearance.colors.colPrimary
            }

            StyledText {
                text: root.isManaging ? Translation.tr("Manage AI Tools") : Translation.tr("AI Usage Limits")
                font.pixelSize: Appearance.font.pixelSize.larger
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer0
            }

            StyledText {
                visible: !root.isManaging && AiUsageService.lastUpdated.length > 0
                text: Translation.tr("· Updated %1").arg(AiUsageService.formatLastUpdated(AiUsageService.lastUpdated))
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
            }

            Item { Layout.fillWidth: true }

            // Legend pills (compact)
            RowLayout {
                visible: !root.isManaging
                spacing: 10
                Layout.rightMargin: 6

                RowLayout {
                    spacing: 5
                    Rectangle {
                        width: 10; height: 10; radius: 5
                        color: root.outerRingColor
                    }
                    StyledText {
                        text: Translation.tr("5h limit")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                    }
                }

                RowLayout {
                    spacing: 5
                    Rectangle {
                        width: 10; height: 10; radius: 5
                        color: root.innerRingColor
                    }
                    StyledText {
                        text: Translation.tr("Weekly")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                    }
                }
            }

            // Manage / Add custom tool button
            RippleButtonWithIcon {
                implicitHeight: 32
                buttonRadius: Appearance.rounding.full
                materialIcon: root.isManaging ? "arrow_back" : "tune"
                mainText: root.isManaging ? Translation.tr("Done") : Translation.tr("Manage")
                colBackground: root.isManaging ? Appearance.colors.colPrimaryContainer : Appearance.colors.colLayer2
                colBackgroundHover: root.isManaging ? Appearance.colors.colPrimaryContainerHover : Appearance.colors.colLayer2Hover
                onClicked: {
                    AiUsageService.managing = !AiUsageService.managing;
                }
            }
        }

        // Empty state when all tools are hidden
        Item {
            visible: !root.isManaging && AiUsageService.visibleProviders.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 10

                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    text: "visibility_off"
                    iconSize: 38
                    color: Appearance.colors.colSubtext
                    opacity: 0.7
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: Translation.tr("No AI tools selected")
                    font.pixelSize: Appearance.font.pixelSize.normal
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colOnLayer1
                }

                RippleButtonWithIcon {
                    Layout.alignment: Qt.AlignHCenter
                    buttonRadius: Appearance.rounding.full
                    materialIcon: "tune"
                    mainText: Translation.tr("Manage tools")
                    colBackground: Appearance.colors.colPrimaryContainer
                    colBackgroundHover: Appearance.colors.colPrimaryContainerHover
                    onClicked: AiUsageService.managing = true
                }
            }
        }

        // Provider Cards View — Concentric Rings when <= 4 visible tools
        Flickable {
            id: cardsFlick
            visible: !root.isManaging && AiUsageService.visibleProviders.length > 0 && AiUsageService.visibleProviders.length <= 4
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: cardsRow.width
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.horizontal: ScrollBar {
                policy: AiUsageService.visibleProviders.length > 3 ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
            }

            readonly property int visibleCount: AiUsageService.visibleProviders.length
            readonly property real cardGap: 14
            readonly property real cardWidth: visibleCount <= 3
                ? (width - cardGap * Math.max(0, visibleCount - 1)) / Math.max(1, visibleCount)
                : 240

            Row {
                id: cardsRow
                height: cardsFlick.height
                spacing: cardsFlick.cardGap
                width: Math.max(cardsFlick.width, cardsFlick.visibleCount * cardsFlick.cardWidth + Math.max(0, cardsFlick.visibleCount - 1) * cardsFlick.cardGap)

                Repeater {
                    model: AiUsageService.visibleProviders

                    delegate: Rectangle {
                        id: card
                        required property var modelData

                        readonly property bool isLive: modelData.status === "live"
                        readonly property bool hasFive: Boolean(modelData.fiveHour && modelData.fiveHour.percentLeft !== undefined && modelData.fiveHour.percentLeft !== null)
                        readonly property bool hasWeek: Boolean(modelData.weekly && modelData.weekly.percentLeft !== undefined && modelData.weekly.percentLeft !== null)
                        readonly property real fiveFrac: hasFive ? (Number(modelData.fiveHour.percentLeft) / 100.0) : 0
                        readonly property real weekFrac: hasWeek ? (Number(modelData.weekly.percentLeft) / 100.0) : 0
                        readonly property string statusText: {
                            if (card.isLive) return modelData.plan ? modelData.plan : Translation.tr("Live");
                            if (modelData.configured) return Translation.tr("Connected");
                            if (modelData.installed) return Translation.tr("Not signed in");
                            return Translation.tr("Not set up");
                        }

                        width: cardsFlick.cardWidth
                        height: cardsRow.height
                        radius: Appearance.rounding.normal
                        color: Appearance.colors.colLayer1
                        border.width: 1
                        border.color: Appearance.colors.colLayer0Border

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 10

                            // Provider header
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    width: 30; height: 30; radius: 9
                                    color: card.isLive
                                        ? Appearance.colors.colPrimaryContainer
                                        : Appearance.colors.colLayer2

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: root.iconForProvider(card.modelData)
                                        iconSize: 17
                                        color: card.isLive
                                            ? Appearance.colors.colOnPrimaryContainer
                                            : Appearance.colors.colSubtext
                                    }
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: card.modelData.name
                                    font.pixelSize: Appearance.font.pixelSize.normal
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnLayer1
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    radius: Appearance.rounding.full
                                    color: card.isLive
                                        ? Appearance.colors.colPrimaryContainer
                                        : Appearance.colors.colLayer2
                                    implicitHeight: 22
                                    implicitWidth: pillTxt.implicitWidth + 14

                                    StyledText {
                                        id: pillTxt
                                        anchors.centerIn: parent
                                        text: card.statusText
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: card.isLive
                                            ? Appearance.colors.colOnPrimaryContainer
                                            : Appearance.colors.colSubtext
                                    }
                                }
                            }

                            // Concentric Ring Gauge
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                ConcentricGauge {
                                    anchors.centerIn: parent
                                    gaugeSize: 168
                                    outerValue: card.fiveFrac
                                    innerValue: card.weekFrac
                                    hasOuterData: card.hasFive
                                    hasInnerData: card.hasWeek
                                    isPlaceholder: !card.isLive
                                }

                                RippleButton {
                                    visible: !card.isLive
                                    anchors.centerIn: parent
                                    implicitHeight: 34
                                    implicitWidth: ringActionRow.implicitWidth + 24
                                    padding: 0
                                    buttonRadius: Appearance.rounding.full
                                    colBackground: Appearance.colors.colPrimaryContainer
                                    colBackgroundHover: Appearance.colors.colPrimaryContainerHover
                                    onClicked: AiUsageService.signInOrSetup(card.modelData.id)

                                    contentItem: Item {
                                        anchors.fill: parent
                                        Row {
                                            id: ringActionRow
                                            anchors.centerIn: parent
                                            spacing: 6
                                            MaterialSymbol {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: card.modelData.installed ? "login" : "download"
                                                iconSize: 16
                                                color: Appearance.colors.colOnPrimaryContainer
                                            }
                                            StyledText {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: card.modelData.configured
                                                    ? (card.modelData.isCustom ? Translation.tr("Launch") : Translation.tr("Manage"))
                                                    : (card.modelData.installed ? Translation.tr("Sign in") : Translation.tr("Set up"))
                                                font.pixelSize: Appearance.font.pixelSize.small
                                                font.weight: Font.Medium
                                                color: Appearance.colors.colOnPrimaryContainer
                                            }
                                        }
                                    }
                                }
                            }

                            // Window breakdown / placeholder note
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                RowLayout {
                                    visible: card.isLive
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Rectangle { width: 7; height: 7; radius: 4; color: root.outerRingColor }
                                    StyledText {
                                        text: card.hasFive
                                            ? Translation.tr("5h: %1% left").arg(Math.round(Number(card.modelData.fiveHour.percentLeft)))
                                            : Translation.tr("5h: —")
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        color: Appearance.colors.colOnLayer1
                                    }
                                    Item { Layout.fillWidth: true }
                                    StyledText {
                                        text: card.hasFive && card.modelData.fiveHour.resetsAt
                                            ? Translation.tr("resets %1").arg(AiUsageService.formatResetCountdown(card.modelData.fiveHour.resetsAt))
                                            : ""
                                        font.pixelSize: 11
                                        color: Appearance.colors.colSubtext
                                    }
                                }

                                RowLayout {
                                    visible: card.isLive
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Rectangle { width: 7; height: 7; radius: 4; color: root.innerRingColor }
                                    StyledText {
                                        text: card.hasWeek
                                            ? Translation.tr("Weekly: %1% left").arg(Math.round(Number(card.modelData.weekly.percentLeft)))
                                            : Translation.tr("Weekly: —")
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        color: Appearance.colors.colOnLayer1
                                    }
                                    Item { Layout.fillWidth: true }
                                    StyledText {
                                        text: card.hasWeek && card.modelData.weekly.resetsAt
                                            ? Translation.tr("resets %1").arg(AiUsageService.formatResetCountdown(card.modelData.weekly.resetsAt))
                                            : ""
                                        font.pixelSize: 11
                                        color: Appearance.colors.colSubtext
                                    }
                                }

                                StyledText {
                                    visible: !card.isLive
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: card.modelData.error && card.modelData.error.length > 0
                                        ? Appearance.colors.colError
                                        : Appearance.colors.colSubtext
                                    text: card.modelData.error && card.modelData.error.length > 0
                                        ? card.modelData.error
                                        : (card.modelData.note || Translation.tr("Placeholder gauge — sign in to view live limits"))
                                }
                            }
                        }
                    }
                }
            }
        }

        // Linear Progress Bar Scrollable Grid View when > 4 visible tools
        Flickable {
            id: linearGridFlick
            visible: !root.isManaging && AiUsageService.visibleProviders.length > 4
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: linearGrid.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: StyledScrollBar {}

            GridLayout {
                id: linearGrid
                width: linearGridFlick.width
                columns: 2
                columnSpacing: 12
                rowSpacing: 12

                Repeater {
                    model: AiUsageService.visibleProviders

                    delegate: Rectangle {
                        id: linearCard
                        required property var modelData
                        readonly property bool isLive: modelData.status === "live"
                        readonly property bool hasFive: Boolean(modelData.fiveHour && modelData.fiveHour.percentLeft !== undefined && modelData.fiveHour.percentLeft !== null)
                        readonly property bool hasWeek: Boolean(modelData.weekly && modelData.weekly.percentLeft !== undefined && modelData.weekly.percentLeft !== null)
                        readonly property real fivePct: hasFive ? Math.max(0, Math.min(100, Number(modelData.fiveHour.percentLeft))) : 0
                        readonly property real weekPct: hasWeek ? Math.max(0, Math.min(100, Number(modelData.weekly.percentLeft))) : 0
                        readonly property string statusText: {
                            if (linearCard.isLive) return modelData.plan ? modelData.plan : Translation.tr("Live");
                            if (modelData.configured) return Translation.tr("Connected");
                            if (modelData.installed) return Translation.tr("Not signed in");
                            return Translation.tr("Not set up");
                        }

                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        implicitHeight: linearCardCol.implicitHeight + 24
                        radius: Appearance.rounding.normal
                        color: Appearance.colors.colLayer1
                        border.width: 1
                        border.color: Appearance.colors.colLayer0Border

                        ColumnLayout {
                            id: linearCardCol
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            // Header
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    width: 26; height: 26; radius: 8
                                    color: linearCard.isLive
                                        ? Appearance.colors.colPrimaryContainer
                                        : Appearance.colors.colLayer2

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: root.iconForProvider(linearCard.modelData)
                                        iconSize: 15
                                        color: linearCard.isLive
                                            ? Appearance.colors.colOnPrimaryContainer
                                            : Appearance.colors.colSubtext
                                    }
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: linearCard.modelData.name
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnLayer1
                                }

                                Rectangle {
                                    radius: Appearance.rounding.full
                                    color: linearCard.isLive
                                        ? Appearance.colors.colPrimaryContainer
                                        : Appearance.colors.colLayer2
                                    implicitHeight: 20
                                    implicitWidth: lpPillTxt.implicitWidth + 12

                                    StyledText {
                                        id: lpPillTxt
                                        anchors.centerIn: parent
                                        text: linearCard.statusText
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                        color: linearCard.isLive
                                            ? Appearance.colors.colOnPrimaryContainer
                                            : Appearance.colors.colSubtext
                                    }
                                }
                            }

                            // Linear bars area (dimmed with centered action button when not live)
                            Item {
                                Layout.fillWidth: true
                                implicitHeight: linearBarsCol.implicitHeight

                                ColumnLayout {
                                    id: linearBarsCol
                                    anchors.fill: parent
                                    spacing: 8
                                    opacity: linearCard.isLive ? 1.0 : 0.35

                                    // 5h linear bar
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3

                                        RowLayout {
                                            Layout.fillWidth: true
                                            StyledText {
                                                text: Translation.tr("5h limit")
                                                font.pixelSize: 11
                                                color: Appearance.colors.colSubtext
                                            }
                                            Item { Layout.fillWidth: true }
                                            StyledText {
                                                text: linearCard.hasFive ? `${Math.round(linearCard.fivePct)}%` : "--"
                                                font.pixelSize: 11
                                                font.family: Appearance.font.family.monospace
                                                font.weight: Font.DemiBold
                                                color: linearCard.hasFive ? root.outerRingColor : Appearance.colors.colSubtext
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 6
                                            radius: 3
                                            color: Appearance.colors.colLayer2

                                            Rectangle {
                                                height: parent.height
                                                width: linearCard.hasFive ? parent.width * (linearCard.fivePct / 100) : 0
                                                radius: 3
                                                color: root.outerRingColor
                                                Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                                            }
                                        }
                                    }

                                    // Weekly linear bar
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3

                                        RowLayout {
                                            Layout.fillWidth: true
                                            StyledText {
                                                text: Translation.tr("Weekly")
                                                font.pixelSize: 11
                                                color: Appearance.colors.colSubtext
                                            }
                                            Item { Layout.fillWidth: true }
                                            StyledText {
                                                text: linearCard.hasWeek ? `${Math.round(linearCard.weekPct)}%` : "--"
                                                font.pixelSize: 11
                                                font.family: Appearance.font.family.monospace
                                                font.weight: Font.DemiBold
                                                color: linearCard.hasWeek ? root.innerRingColor : Appearance.colors.colSubtext
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 6
                                            radius: 3
                                            color: Appearance.colors.colLayer2

                                            Rectangle {
                                                height: parent.height
                                                width: linearCard.hasWeek ? parent.width * (linearCard.weekPct / 100) : 0
                                                radius: 3
                                                color: root.innerRingColor
                                                Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                                            }
                                        }
                                    }
                                }

                                RippleButton {
                                    visible: !linearCard.isLive
                                    anchors.centerIn: parent
                                    implicitHeight: 30
                                    implicitWidth: linearActionRow.implicitWidth + 20
                                    padding: 0
                                    buttonRadius: Appearance.rounding.full
                                    colBackground: Appearance.colors.colPrimaryContainer
                                    colBackgroundHover: Appearance.colors.colPrimaryContainerHover
                                    onClicked: AiUsageService.signInOrSetup(linearCard.modelData.id)

                                    contentItem: Item {
                                        anchors.fill: parent
                                        Row {
                                            id: linearActionRow
                                            anchors.centerIn: parent
                                            spacing: 5
                                            MaterialSymbol {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: linearCard.modelData.installed ? "login" : "download"
                                                iconSize: 15
                                                color: Appearance.colors.colOnPrimaryContainer
                                            }
                                            StyledText {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: linearCard.modelData.configured
                                                    ? (linearCard.modelData.isCustom ? Translation.tr("Launch") : Translation.tr("Manage"))
                                                    : (linearCard.modelData.installed ? Translation.tr("Sign in") : Translation.tr("Set up"))
                                                font.pixelSize: Appearance.font.pixelSize.smaller
                                                font.weight: Font.Medium
                                                color: Appearance.colors.colOnPrimaryContainer
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Manage & Add Custom Tool View
        RowLayout {
            visible: root.isManaging
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 14

            // Left: Show / Hide toggles
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 380
                radius: Appearance.rounding.normal
                color: Appearance.colors.colLayer1
                border.width: 1
                border.color: Appearance.colors.colLayer0Border

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 10

                    StyledText {
                        text: Translation.tr("Visible in AI tab")
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colOnLayer1
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: toggleListCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        ScrollBar.vertical: StyledScrollBar {}

                        Item {
                            id: toggleListCol
                            width: parent.width
                            implicitHeight: Math.max(0, AiUsageService.orderedProviders.length * root.rowStride - root.rowSpacing)
                            height: implicitHeight

                            Repeater {
                                model: AiUsageService.orderedProviders

                                delegate: Rectangle {
                                    id: toggleRow
                                    required property var modelData
                                    required property int index
                                    readonly property bool isShown: AiUsageService.isProviderVisible(modelData.id)
                                    readonly property bool isDragging: root.draggingProviderIndex === index
                                    readonly property int visualIndex: {
                                        if (!root.isDraggingAny || toggleRow.isDragging) return index;
                                        const from = root.draggingProviderIndex;
                                        const to = root.dragTargetIndex;
                                        if (from < to && index > from && index <= to) return index - 1;
                                        if (from > to && index >= to && index < from) return index + 1;
                                        return index;
                                    }

                                    width: toggleListCol.width
                                    height: root.rowHeight
                                    y: isDragging ? root.dragCurrentY : (visualIndex * root.rowStride)
                                    radius: Appearance.rounding.small
                                    color: isDragging ? Appearance.colors.colPrimaryContainer : Appearance.colors.colLayer2
                                    scale: isDragging ? 1.02 : 1.0
                                    opacity: isDragging ? 0.96 : 1.0
                                    z: isDragging ? 10 : 1

                                    Behavior on y {
                                        enabled: !toggleRow.isDragging
                                        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on scale {
                                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on color {
                                        ColorAnimation { duration: 120 }
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 12
                                        spacing: 8

                                        // Drag handle for reordering AI tools up/down
                                        Item {
                                            Layout.preferredWidth: 20
                                            Layout.preferredHeight: 32
                                            Layout.alignment: Qt.AlignVCenter

                                            MaterialSymbol {
                                                anchors.centerIn: parent
                                                text: "drag_indicator"
                                                iconSize: 18
                                                color: dragHandleArea.containsMouse || toggleRow.isDragging
                                                    ? Appearance.colors.colPrimary
                                                    : Appearance.colors.colSubtext
                                            }

                                            MouseArea {
                                                id: dragHandleArea
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                                preventStealing: true
                                                onPressed: mouse => {
                                                    root.draggingProviderIndex = toggleRow.index;
                                                    root.dragTargetIndex = toggleRow.index;
                                                    const posY = mapToItem(toggleListCol, 0, mouse.y).y;
                                                    root.dragOffsetY = posY - (toggleRow.index * root.rowStride);
                                                    root.dragCurrentY = toggleRow.index * root.rowStride;
                                                }
                                                onPositionChanged: mouse => {
                                                    if (root.draggingProviderIndex !== toggleRow.index) return;
                                                    const posY = mapToItem(toggleListCol, 0, mouse.y).y;
                                                    const maxY = Math.max(0, (AiUsageService.orderedProviders.length - 1) * root.rowStride);
                                                    root.dragCurrentY = Math.max(0, Math.min(maxY, posY - root.dragOffsetY));
                                                    root.dragTargetIndex = Math.max(0, Math.min(AiUsageService.orderedProviders.length - 1, Math.round(root.dragCurrentY / root.rowStride)));
                                                }
                                                onReleased: {
                                                    const from = root.draggingProviderIndex;
                                                    const to = root.dragTargetIndex;
                                                    root.draggingProviderIndex = -1;
                                                    root.dragTargetIndex = -1;
                                                    if (from !== -1 && to !== -1 && from !== to) {
                                                        AiUsageService.moveProvider(from, to);
                                                    }
                                                }
                                                onCanceled: {
                                                    root.draggingProviderIndex = -1;
                                                    root.dragTargetIndex = -1;
                                                }
                                            }
                                        }

                                        Item {
                                            Layout.preferredWidth: 24
                                            Layout.preferredHeight: 24
                                            Layout.alignment: Qt.AlignVCenter

                                            MaterialSymbol {
                                                anchors.centerIn: parent
                                                text: root.iconForProvider(toggleRow.modelData)
                                                iconSize: 18
                                                color: toggleRow.isShown
                                                    ? Appearance.colors.colPrimary
                                                    : Appearance.colors.colSubtext
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.alignment: Qt.AlignVCenter
                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 0
                                            spacing: 1

                                            StyledText {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: toggleRow.modelData.name
                                                font.pixelSize: Appearance.font.pixelSize.small
                                                font.weight: Font.Medium
                                                color: Appearance.colors.colOnLayer2
                                            }

                                            StyledText {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: toggleRow.modelData.isCustom
                                                    ? (Translation.tr("Custom · ") + (toggleRow.modelData.checkCmd || ""))
                                                    : Translation.tr("Built-in")
                                                font.pixelSize: 11
                                                color: Appearance.colors.colSubtext
                                            }
                                        }

                                        RippleButton {
                                            visible: Boolean(toggleRow.modelData.isCustom)
                                            Layout.alignment: Qt.AlignVCenter
                                            Layout.preferredWidth: 28
                                            Layout.preferredHeight: 28
                                            implicitWidth: 28
                                            implicitHeight: 28
                                            padding: 0
                                            buttonRadius: Appearance.rounding.full
                                            colBackground: "transparent"
                                            colBackgroundHover: Appearance.colors.colErrorContainer
                                            onClicked: AiUsageService.removeCustomTool(toggleRow.modelData.id)
                                            contentItem: Item {
                                                anchors.fill: parent
                                                MaterialSymbol {
                                                    anchors.centerIn: parent
                                                    text: "delete"
                                                    iconSize: 16
                                                    color: Appearance.colors.colSubtext
                                                }
                                            }
                                            StyledToolTip {
                                                text: Translation.tr("Remove custom tool")
                                            }
                                        }

                                        StyledSwitch {
                                            Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                            checked: toggleRow.isShown
                                            onToggled: AiUsageService.setProviderVisible(toggleRow.modelData.id, checked)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Right: Add Custom Tool form
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 420
                radius: Appearance.rounding.normal
                color: Appearance.colors.colLayer1
                border.width: 1
                border.color: Appearance.colors.colLayer0Border

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 10

                    StyledText {
                        text: Translation.tr("Add custom tool")
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colOnLayer1
                    }

                    // Simplified Add custom tool form: Name + Help command (+ Detect) + Icon + Add
                    MaterialTextField {
                        id: customNameField
                        Layout.fillWidth: true
                        topPadding: 10
                        bottomPadding: 10
                        text: AiUsageService.draftName
                        onTextChanged: if (AiUsageService.draftName !== text) AiUsageService.draftName = text
                        placeholderText: Translation.tr("Name (e.g. OpenCode)")
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        MaterialTextField {
                            id: autoDetectField
                            Layout.fillWidth: true
                            topPadding: 10
                            bottomPadding: 10
                            text: AiUsageService.draftHelpCmd
                            onTextChanged: {
                                if (AiUsageService.draftHelpCmd !== text) {
                                    AiUsageService.draftHelpCmd = text;
                                    AiUsageService.draftDetected = null;
                                    AiUsageService.draftSuccess = "";
                                }
                            }
                            placeholderText: Translation.tr("Help command (e.g. opencode --help)")
                            onAccepted: {
                                AiUsageService.draftError = "";
                                AiUsageService.draftSuccess = "";
                                AiUsageService.probeToolHelp(text);
                            }
                        }

                        RippleButton {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: detectBtnRow.implicitWidth + 22
                            implicitHeight: 36
                            padding: 0
                            buttonRadius: Appearance.rounding.full
                            colBackground: enabled ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer2
                            colBackgroundHover: enabled ? Appearance.colors.colSecondaryContainerHover : Appearance.colors.colLayer2
                            enabled: !AiUsageService.probing && AiUsageService.draftHelpCmd.trim().length > 0
                            opacity: enabled ? 1.0 : 0.72
                            onClicked: {
                                AiUsageService.draftError = "";
                                AiUsageService.draftSuccess = "";
                                AiUsageService.probeToolHelp(AiUsageService.draftHelpCmd);
                            }
                            contentItem: Item {
                                anchors.fill: parent
                                Row {
                                    id: detectBtnRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    MaterialSymbol {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: AiUsageService.probing ? "hourglass_top" : "manage_search"
                                        iconSize: 16
                                        color: Appearance.colors.colOnSecondaryContainer
                                    }
                                    StyledText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Translation.tr("Detect")
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        font.weight: Font.Medium
                                        color: Appearance.colors.colOnSecondaryContainer
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        spacing: 6

                        StyledText {
                            text: Translation.tr("Icon")
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                            Layout.rightMargin: 4
                        }

                        Repeater {
                            model: root.customIconChoices

                            delegate: Rectangle {
                                required property string modelData
                                readonly property bool selected: AiUsageService.draftIcon === modelData
                                width: 30; height: 30; radius: 8
                                color: selected
                                    ? Appearance.colors.colPrimaryContainer
                                    : Appearance.colors.colLayer2
                                border.width: 1
                                border.color: selected
                                    ? Appearance.colors.colPrimary
                                    : "transparent"

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: modelData
                                    iconSize: 16
                                    color: selected
                                        ? Appearance.colors.colOnPrimaryContainer
                                        : Appearance.colors.colSubtext
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: AiUsageService.draftIcon = modelData
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        RippleButton {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: addBtnRow.implicitWidth + 24
                            implicitHeight: 30
                            padding: 0
                            buttonRadius: Appearance.rounding.full
                            colBackground: Appearance.colors.colPrimaryContainer
                            colBackgroundHover: Appearance.colors.colPrimaryContainerHover
                            enabled: !AiUsageService.probing
                            onClicked: root.submitCustomTool()

                            contentItem: Item {
                                anchors.fill: parent
                                Row {
                                    id: addBtnRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    MaterialSymbol {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "add"
                                        iconSize: 16
                                        color: Appearance.colors.colOnPrimaryContainer
                                    }

                                    StyledText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Translation.tr("Add")
                                        font.pixelSize: Appearance.font.pixelSize.smaller
                                        font.weight: Font.DemiBold
                                        color: Appearance.colors.colOnPrimaryContainer
                                    }
                                }
                            }
                        }
                    }

                    StyledText {
                        visible: AiUsageService.draftSuccess.length > 0
                        Layout.fillWidth: true
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colPrimary
                        wrapMode: Text.WordWrap
                        text: AiUsageService.draftSuccess
                    }

                    StyledText {
                        visible: AiUsageService.draftError.length > 0
                        Layout.fillWidth: true
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colError
                        wrapMode: Text.WordWrap
                        text: AiUsageService.draftError
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
