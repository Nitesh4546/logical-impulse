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
    property bool managing: false
    property string selectedCustomIcon: "terminal"
    property string addError: ""

    readonly property var customIconChoices: ["terminal", "code", "smart_toy", "auto_awesome", "bolt", "neurology", "rocket_launch"]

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
        const name = customNameField.text.trim();
        const checkCmd = customCmdField.text.trim();
        if (!name || !checkCmd) {
            root.addError = Translation.tr("Enter both a tool name and CLI command.");
            return;
        }
        root.addError = "";
        AiUsageService.addCustomTool({
            name: name,
            checkCmd: checkCmd,
            loginCmd: customLoginField.text.trim(),
            usageCmd: customUsageField.text.trim(),
            icon: root.selectedCustomIcon
        });
        customNameField.text = "";
        customCmdField.text = "";
        customLoginField.text = "";
        customUsageField.text = "";
        root.selectedCustomIcon = "terminal";
    }

    Timer {
        interval: 300000 // 5 minutes
        repeat: true
        running: root.visible
        onTriggered: AiUsageService.refresh()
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
                text: root.managing ? Translation.tr("Manage AI Tools") : Translation.tr("AI Usage Limits")
                font.pixelSize: Appearance.font.pixelSize.larger
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer0
            }

            StyledText {
                visible: !root.managing && AiUsageService.lastUpdated.length > 0
                text: Translation.tr("· Updated %1").arg(AiUsageService.formatLastUpdated(AiUsageService.lastUpdated))
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
            }

            Item { Layout.fillWidth: true }

            // Legend pills (compact)
            RowLayout {
                visible: !root.managing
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
                materialIcon: root.managing ? "arrow_back" : "tune"
                mainText: root.managing ? Translation.tr("Done") : Translation.tr("Manage")
                colBackground: root.managing ? Appearance.colors.colPrimaryContainer : Appearance.colors.colLayer2
                colBackgroundHover: root.managing ? Appearance.colors.colPrimaryContainerHover : Appearance.colors.colLayer2Hover
                onClicked: {
                    root.managing = !root.managing;
                    root.addError = "";
                }
            }

            // Refresh button
            RippleButton {
                visible: !root.managing
                implicitWidth: 32
                implicitHeight: 32
                padding: 0
                buttonRadius: Appearance.rounding.full
                colBackground: Appearance.colors.colLayer2
                colBackgroundHover: Appearance.colors.colLayer2Hover
                enabled: !AiUsageService.loading
                onClicked: AiUsageService.refresh()
                contentItem: Item {
                    anchors.fill: parent
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: AiUsageService.loading ? "hourglass_top" : "refresh"
                        iconSize: 18
                        color: Appearance.colors.colOnLayer2
                    }
                }
                StyledToolTip {
                    text: Translation.tr("Refresh usage limits")
                }
            }
        }

        // Empty state when all tools are hidden
        Item {
            visible: !root.managing && AiUsageService.visibleProviders.length === 0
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
                    onClicked: root.managing = true
                }
            }
        }

        // Provider Cards View (auto-scrolls horizontally if > 3 tools)
        Flickable {
            id: cardsFlick
            visible: !root.managing && AiUsageService.visibleProviders.length > 0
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
                : 268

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

                            // Action button
                            RippleButtonWithIcon {
                                Layout.fillWidth: true
                                implicitHeight: 34
                                buttonRadius: Appearance.rounding.full
                                materialIcon: card.isLive
                                    ? "refresh"
                                    : (card.modelData.installed ? "login" : "download")
                                mainText: card.isLive
                                    ? Translation.tr("Refresh")
                                    : (card.modelData.configured
                                        ? (card.modelData.isCustom ? Translation.tr("Launch") : Translation.tr("Manage"))
                                        : (card.modelData.installed ? Translation.tr("Sign in") : Translation.tr("Set up")))
                                colBackground: card.isLive
                                    ? Appearance.colors.colLayer2
                                    : Appearance.colors.colPrimaryContainer
                                colBackgroundHover: card.isLive
                                    ? Appearance.colors.colLayer2Hover
                                    : Appearance.colors.colPrimaryContainerHover
                                onClicked: {
                                    if (card.isLive) {
                                        AiUsageService.refresh();
                                    } else {
                                        AiUsageService.signInOrSetup(card.modelData.id);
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
            visible: root.managing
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

                        ColumnLayout {
                            id: toggleListCol
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: AiUsageService.providers

                                delegate: Rectangle {
                                    id: toggleRow
                                    required property var modelData
                                    readonly property bool isShown: AiUsageService.isProviderVisible(modelData.id)

                                    Layout.fillWidth: true
                                    implicitHeight: 46
                                    radius: Appearance.rounding.small
                                    color: Appearance.colors.colLayer2

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        spacing: 10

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

                    MaterialTextField {
                        id: customNameField
                        Layout.fillWidth: true
                        topPadding: 10
                        bottomPadding: 10
                        placeholderText: Translation.tr("Name (e.g. OpenCode)")
                    }

                    MaterialTextField {
                        id: customCmdField
                        Layout.fillWidth: true
                        topPadding: 10
                        bottomPadding: 10
                        placeholderText: Translation.tr("CLI command (e.g. opencode)")
                    }

                    MaterialTextField {
                        id: customLoginField
                        Layout.fillWidth: true
                        topPadding: 10
                        bottomPadding: 10
                        placeholderText: Translation.tr("Login command (optional, e.g. opencode auth login)")
                    }

                    MaterialTextField {
                        id: customUsageField
                        Layout.fillWidth: true
                        topPadding: 10
                        bottomPadding: 10
                        placeholderText: Translation.tr("Usage JSON command (optional)")
                        StyledToolTip {
                            text: Translation.tr("Command printing {\"fiveHour\":{\"percentLeft\":80},\"weekly\":{\"percentLeft\":60}}")
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 2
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
                                readonly property bool selected: root.selectedCustomIcon === modelData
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
                                    onClicked: root.selectedCustomIcon = modelData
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
                        visible: root.addError.length > 0
                        Layout.fillWidth: true
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colError
                        text: root.addError
                    }

                    Item { Layout.fillHeight: true }
                }
            }
        }
    }
}
