import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

WindowDialog {
    id: root
    backgroundWidth: 360

    property bool editMode: false
    property bool qrMode: false
    property bool blocklistMode: false
    property string qrImagePath: "/tmp/hotspot_qr.png"
    property real qrTimestamp: 0
    property string feedbackMessage: ""
    property bool feedbackIsError: false

    onVisibleChanged: {
        if (!visible) {
            root.editMode = false;
            root.qrMode = false;
            root.blocklistMode = false;
            root.feedbackMessage = "";
        } else {
            HotspotService.refresh();
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.visible && !root.editMode && !root.qrMode && !root.blocklistMode
        onTriggered: HotspotService.refresh()
    }

    Process {
        id: qrGenProc
        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                root.qrTimestamp = Date.now();
            } else {
                root.feedbackIsError = true;
                root.feedbackMessage = Translation.tr("Failed to generate QR code");
            }
        }
    }

    Connections {
        target: HotspotService
        function onSsidChanged() {
            if (root.qrMode) root.showQrCode();
        }
        function onPasswordChanged() {
            if (root.qrMode) root.showQrCode();
        }
    }

    function showQrCode() {
        const ssid = HotspotService.ssid || "Hotspot";
        const pass = HotspotService.password || "";
        const escapedSsid = ssid.replace(/([\\;,:"])/g, "\\$1");
        const escapedPass = pass.replace(/([\\;,:"])/g, "\\$1");
        const authType = pass ? "WPA" : "nopass";
        const qrPayload = "WIFI:S:" + escapedSsid + ";T:" + authType + ";P:" + escapedPass + ";;";
        root.qrTimestamp = 0;
        root.qrMode = true;
        qrGenProc.running = false;
        qrGenProc.command = ["qrencode", "-s", "8", "-m", "2", "-o", root.qrImagePath, qrPayload];
        qrGenProc.running = true;
    }

    // Content-based responsive height calculation
    backgroundHeight: {
        const contentH = root.blocklistMode ? blocklistContent.implicitHeight : (root.qrMode ? qrContent.implicitHeight : (root.editMode ? editContent.implicitHeight : viewContent.implicitHeight));
        const total = dialogTitle.implicitHeight + topSeparator.implicitHeight + contentH + bottomSeparator.implicitHeight + buttonRow.implicitHeight + 112;
        const minH = (root.blocklistMode || root.qrMode) ? 240 : 460;
        return Math.min(parent ? Math.max(300, parent.height - 40) : 700, Math.max(minH, total));
    }

    WindowDialogTitle {
        id: dialogTitle
        text: root.blocklistMode ? Translation.tr("Blocked Devices") : (root.qrMode ? Translation.tr("Hotspot QR Code") : (root.editMode ? Translation.tr("Change Details") : Translation.tr("Wi-Fi Hotspot")))
    }

    WindowDialogSeparator {
        id: topSeparator
        visible: !HotspotService.busy
        Layout.topMargin: -4
        Layout.bottomMargin: -4
    }

    StyledIndeterminateProgressBar {
        visible: HotspotService.busy
        Layout.fillWidth: true
        Layout.topMargin: -8
        Layout.bottomMargin: -8
        Layout.leftMargin: -Appearance.rounding.large
        Layout.rightMargin: -Appearance.rounding.large
    }

    // View Mode Content
    ColumnLayout {
        id: viewContent
        Layout.fillWidth: true
        spacing: 10
        visible: !root.editMode && !root.qrMode && !root.blocklistMode

        // Status Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: statusRow.implicitHeight + 20
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer2
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            RowLayout {
                id: statusRow
                anchors {
                    fill: parent
                    leftMargin: 12
                    rightMargin: 12
                    topMargin: 10
                    bottomMargin: 10
                }
                spacing: 12

                Rectangle {
                    implicitWidth: 36
                    implicitHeight: 36
                    radius: width / 2
                    color: HotspotService.active ? Appearance.colors.colPrimary : Appearance.colors.colLayer3
                    Layout.alignment: Qt.AlignVCenter

                    Behavior on color {
                        animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                    }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        iconSize: 20
                        fill: HotspotService.active ? 1 : 0
                        color: HotspotService.active ? Appearance.colors.colOnPrimary : Appearance.colors.colOnSurfaceVariant
                        text: HotspotService.busy ? "progress_activity" : (HotspotService.active ? "wifi_tethering" : "wifi_tethering_off")
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    StyledText {
                        Layout.fillWidth: true
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.weight: 600
                        color: Appearance.colors.colOnSurface
                        text: HotspotService.busy ? (HotspotService.active ? Translation.tr("Stopping hotspot...") : Translation.tr("Starting hotspot...")) : (HotspotService.active ? Translation.tr("Hotspot Active") : Translation.tr("Hotspot Off"))
                    }

                    StyledText {
                        Layout.fillWidth: true
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOnSurfaceVariant
                        text: HotspotService.active ? Translation.tr("Virtual AP ready (ap0)") : Translation.tr("Virtual AP on wlp2s0")
                    }
                }

                StyledSwitch {
                    Layout.alignment: Qt.AlignVCenter
                    checked: HotspotService.active
                    enabled: !HotspotService.busy
                    onClicked: HotspotService.toggle()
                }
            }
        }

        // Credentials Card: Unified Name & Password display, balanced 50/50 columns
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: credsRow.implicitHeight + 20
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer2
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            RowLayout {
                id: credsRow
                anchors {
                    fill: parent
                    leftMargin: 12
                    rightMargin: 12
                    topMargin: 10
                    bottomMargin: 10
                }
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 2

                    StyledText {
                        text: Translation.tr("Hotspot Name (SSID)")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: 500
                        color: Appearance.colors.colOnSurfaceVariant
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: HotspotService.ssid || Translation.tr("Not set")
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.weight: 600
                        color: Appearance.colors.colOnSurface
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    implicitWidth: 1
                    Layout.fillHeight: true
                    Layout.topMargin: 2
                    Layout.bottomMargin: 2
                    color: Appearance.colors.colLayer0Border
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 2

                    StyledText {
                        text: Translation.tr("Password")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: 500
                        color: Appearance.colors.colOnSurfaceVariant
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: HotspotService.password || Translation.tr("None")
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.weight: 600
                        color: Appearance.colors.colOnSurface
                        font.family: Appearance.font.family.mono
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    implicitWidth: 1
                    Layout.fillHeight: true
                    Layout.topMargin: 2
                    Layout.bottomMargin: 2
                    color: Appearance.colors.colLayer0Border
                }

                RippleButton {
                    id: qrBtn
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 32
                    implicitHeight: 32
                    buttonRadius: Appearance.rounding.small
                    colBackground: "transparent"
                    colBackgroundHover: Appearance.colors.colLayer3Hover

                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        iconSize: 20
                        text: "qr_code"
                        color: qrBtn.hovered ? Appearance.colors.colPrimary : Appearance.colors.colOnSurfaceVariant
                    }

                    StyledToolTip {
                        text: Translation.tr("Share via QR Code")
                    }

                    onClicked: {
                        root.showQrCode();
                    }
                }
            }
        }

        // Auto-turn off when idle Card (10 mins, warns 2 min before)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: autoOffRow.implicitHeight + 20
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer2
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            RowLayout {
                id: autoOffRow
                anchors {
                    fill: parent
                    leftMargin: 12
                    rightMargin: 12
                    topMargin: 10
                    bottomMargin: 10
                }
                spacing: 12

                Rectangle {
                    implicitWidth: 36
                    implicitHeight: 36
                    radius: width / 2
                    color: HotspotService.autoTurnOffIdle ?
                        ColorUtils.transparentize(Appearance.colors.colPrimary, 0.85) :
                        Appearance.colors.colLayer3
                    Layout.alignment: Qt.AlignVCenter

                    Behavior on color {
                        animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                    }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "timer"
                        iconSize: 20
                        color: HotspotService.autoTurnOffIdle ? Appearance.colors.colPrimary : Appearance.colors.colOnSurfaceVariant
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Auto turn off when idle")
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.weight: 600
                        color: Appearance.colors.colOnSurface
                    }

                    StyledText {
                        Layout.fillWidth: true
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOnSurfaceVariant
                        elide: Text.ElideRight
                        text: {
                            if (HotspotService.active && HotspotService.autoTurnOffIdle) {
                                if (HotspotService.clientCount > 0) {
                                    return Translation.tr("%1 device(s) connected — timer paused").arg(HotspotService.clientCount);
                                }
                                const m = Math.floor(HotspotService.idleRemainingSeconds / 60);
                                const s = HotspotService.idleRemainingSeconds % 60;
                                return Translation.tr("Auto-off in %1m %2s (warns at 2m)").arg(m).arg(s < 10 ? "0" + s : s);
                            }
                            return Translation.tr("Turns off after 10 min without devices (warns at 8m)");
                        }
                    }
                }

                StyledSwitch {
                    Layout.alignment: Qt.AlignVCenter
                    checked: HotspotService.autoTurnOffIdle
                    onClicked: HotspotService.autoTurnOffIdle = !HotspotService.autoTurnOffIdle
                }
            }
        }

        // Connected Devices Header
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 8

            MaterialSymbol {
                text: "devices"
                iconSize: 18
                color: Appearance.colors.colPrimary
                Layout.alignment: Qt.AlignVCenter
            }

            StyledText {
                text: Translation.tr("Connected Devices")
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: 600
                color: Appearance.colors.colOnSurface
                Layout.alignment: Qt.AlignVCenter
            }

            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: 20
                implicitWidth: Math.max(20, badgeText.implicitWidth + 12)
                radius: 10
                color: HotspotService.clientCount > 0 ? Appearance.colors.colPrimary : Appearance.colors.colLayer3

                Behavior on color {
                    animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                }

                StyledText {
                    id: badgeText
                    anchors.centerIn: parent
                    text: HotspotService.clientCount.toString()
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: 600
                    color: HotspotService.clientCount > 0 ? Appearance.colors.colOnPrimary : Appearance.colors.colOnSurfaceVariant
                }
            }

            Item {
                Layout.fillWidth: true
            }

            RippleButton {
                id: blocklistHeaderBtn
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: 24
                implicitWidth: blockRow.implicitWidth + 16
                buttonRadius: 12
                colBackground: HotspotService.blockedCount > 0 ? ColorUtils.transparentize(Appearance.colors.colError, 0.85) : Appearance.colors.colLayer3
                colBackgroundHover: Appearance.colors.colLayer3Hover

                RowLayout {
                    id: blockRow
                    anchors.centerIn: parent
                    spacing: 4

                    MaterialSymbol {
                        text: "block"
                        iconSize: 13
                        color: HotspotService.blockedCount > 0 ? Appearance.colors.colError : Appearance.colors.colOnSurfaceVariant
                    }

                    StyledText {
                        text: Translation.tr("Blocked (%1)").arg(HotspotService.blockedCount)
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        font.weight: 500
                        color: HotspotService.blockedCount > 0 ? Appearance.colors.colError : Appearance.colors.colOnSurfaceVariant
                    }
                }

                StyledToolTip {
                    text: Translation.tr("Manage blocked devices")
                }

                onClicked: {
                    root.blocklistMode = true;
                }
            }
        }

        // Connected Devices List Container
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.max(devicesCol.implicitHeight + 16, 52)
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer2
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            ColumnLayout {
                id: devicesCol
                anchors {
                    fill: parent
                    leftMargin: 6
                    rightMargin: 6
                    topMargin: 6
                    bottomMargin: 6
                }
                spacing: 4

                // Empty state
                RowLayout {
                    visible: !HotspotService.active || HotspotService.clientCount === 0
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8
                    Layout.topMargin: 8
                    Layout.bottomMargin: 8

                    MaterialSymbol {
                        text: HotspotService.active ? "wifi_find" : "wifi_tethering_off"
                        iconSize: 18
                        color: Appearance.colors.colOnSurfaceVariant
                        Layout.alignment: Qt.AlignVCenter
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOnSurfaceVariant
                        text: HotspotService.active ?
                            Translation.tr("No devices currently connected") :
                            Translation.tr("Turn on hotspot to connect devices")
                    }
                }

                // Client list items
                Repeater {
                    model: ScriptModel {
                        values: HotspotService.connectedClients
                    }
                    delegate: Rectangle {
                        id: deviceRowCard
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: deviceRowContent.implicitHeight + 12
                        radius: Appearance.rounding.small
                        color: rowHoverHandler.hovered ? Appearance.colors.colLayer3Hover : "transparent"
                        border.width: 1
                        border.color: rowHoverHandler.hovered ? Appearance.colors.colLayer0Border : "transparent"

                        Behavior on color {
                            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                        }
                        Behavior on border.color {
                            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
                        }

                        HoverHandler {
                            id: rowHoverHandler
                        }

                        RowLayout {
                            id: deviceRowContent
                            anchors {
                                fill: parent
                                leftMargin: 8
                                rightMargin: 8
                                topMargin: 6
                                bottomMargin: 6
                            }
                            spacing: 10

                            // Device icon container
                            Rectangle {
                                implicitWidth: 32
                                implicitHeight: 32
                                radius: width / 2
                                color: Appearance.colors.colLayer3
                                Layout.alignment: Qt.AlignVCenter

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "smartphone"
                                    iconSize: 18
                                    color: Appearance.colors.colPrimary
                                }
                            }

                            // Device info column: Primary line (name + MAC) and Secondary line (IP + signal + data)
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 2

                                // Primary line: Prominent device name + muted MAC address
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 6

                                    StyledText {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        text: modelData.name || modelData.ip || modelData.mac
                                        font.pixelSize: Appearance.font.pixelSize.smallie
                                        font.weight: 600
                                        color: Appearance.colors.colOnSurface
                                        elide: Text.ElideRight
                                    }

                                    StyledText {
                                        id: macText
                                        visible: Boolean(modelData.name && modelData.mac && modelData.name !== modelData.mac)
                                        text: modelData.mac
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        font.family: Appearance.font.family.mono
                                        color: Appearance.colors.colSubtext
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                }

                                // Secondary line: IP address, signal strength, data usage
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 4

                                    StyledText {
                                        visible: Boolean(modelData.ip)
                                        text: modelData.ip
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        font.weight: 500
                                        color: Appearance.colors.colOnSurfaceVariant
                                    }

                                    StyledText {
                                        visible: Boolean(modelData.ip && modelData.signal)
                                        text: "•"
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        color: Appearance.colors.colSubtext
                                    }

                                    StyledText {
                                        visible: Boolean(modelData.signal)
                                        text: modelData.signal
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        color: Appearance.colors.colSubtext
                                    }

                                    StyledText {
                                        visible: Boolean((modelData.ip || modelData.signal) && modelData.dataFormatted)
                                        text: "•"
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        color: Appearance.colors.colSubtext
                                    }

                                    StyledText {
                                        visible: Boolean(modelData.dataFormatted)
                                        text: Translation.tr("Data: %1").arg(modelData.dataFormatted)
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        color: Appearance.colors.colPrimary
                                    }
                                }
                            }

                            // Device Action Buttons: Disconnect & Block
                            RowLayout {
                                spacing: 2
                                Layout.alignment: Qt.AlignVCenter

                                RippleButton {
                                    id: disconnectBtn
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    buttonRadius: Appearance.rounding.small
                                    colBackground: "transparent"
                                    colBackgroundHover: ColorUtils.transparentize(Appearance.colors.colError, 0.85)

                                    contentItem: MaterialSymbol {
                                        anchors.centerIn: parent
                                        iconSize: 16
                                        text: "link_off"
                                        color: disconnectBtn.hovered ? Appearance.colors.colError : Appearance.colors.colSubtext
                                    }

                                    StyledToolTip {
                                        text: Translation.tr("Disconnect device")
                                    }

                                    onClicked: {
                                        HotspotService.disconnectClient(modelData.mac);
                                    }
                                }

                                RippleButton {
                                    id: blockDeviceBtn
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    buttonRadius: Appearance.rounding.small
                                    colBackground: "transparent"
                                    colBackgroundHover: ColorUtils.transparentize(Appearance.colors.colError, 0.85)

                                    contentItem: MaterialSymbol {
                                        anchors.centerIn: parent
                                        iconSize: 16
                                        text: "block"
                                        color: blockDeviceBtn.hovered ? Appearance.colors.colError : Appearance.colors.colSubtext
                                    }

                                    StyledToolTip {
                                        text: Translation.tr("Block device")
                                    }

                                    onClicked: {
                                        HotspotService.blockClient(modelData.mac, modelData.name);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Feedback / Info
        StyledText {
            Layout.fillWidth: true
            visible: root.feedbackMessage !== ""
            text: root.feedbackMessage
            color: root.feedbackIsError ? Appearance.colors.colError : Appearance.colors.colPrimary
            font.pixelSize: Appearance.font.pixelSize.smaller
            wrapMode: Text.Wrap
        }
    }

    // QR Code Share View
    ColumnLayout {
        id: qrContent
        Layout.fillWidth: true
        spacing: 12
        visible: root.qrMode

        StyledText {
            Layout.fillWidth: true
            text: Translation.tr("Scan to Connect")
            font.pixelSize: Appearance.font.pixelSize.normal
            font.weight: 600
            color: Appearance.colors.colOnSurface
            horizontalAlignment: Text.AlignHCenter
        }

        StyledText {
            Layout.fillWidth: true
            text: Translation.tr("Scan this QR code with another device to connect directly to the hotspot.")
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colOnSurfaceVariant
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }

        // QR Code Container Card (clean white card so the QR code has high contrast and is effortlessly scannable)
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 196
            implicitHeight: 196
            radius: Appearance.rounding.normal
            color: "#FFFFFF"
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            Image {
                id: qrImg
                anchors.centerIn: parent
                width: 176
                height: 176
                fillMode: Image.PreserveAspectFit
                smooth: false
                source: (root.qrTimestamp > 0 && root.qrMode) ? ("file://" + root.qrImagePath + "?t=" + root.qrTimestamp) : ""
                cache: false
            }
        }

        // Network Info Card below QR
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: qrInfoRow.implicitHeight + 16
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer2
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            RowLayout {
                id: qrInfoRow
                anchors {
                    fill: parent
                    leftMargin: 12
                    rightMargin: 12
                    topMargin: 8
                    bottomMargin: 8
                }
                spacing: 10

                MaterialSymbol {
                    text: "wifi_password"
                    iconSize: 22
                    color: Appearance.colors.colPrimary
                    Layout.alignment: Qt.AlignVCenter
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        text: HotspotService.ssid || Translation.tr("Wi-Fi Hotspot")
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: 600
                        color: Appearance.colors.colOnSurface
                        elide: Text.ElideRight
                    }

                    StyledText {
                        text: HotspotService.password ? Translation.tr("Password: %1").arg(HotspotService.password) : Translation.tr("No password (Open network)")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.family: Appearance.font.family.mono
                        color: Appearance.colors.colOnSurfaceVariant
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // Blocklist View
    ColumnLayout {
        id: blocklistContent
        Layout.fillWidth: true
        spacing: 10
        visible: root.blocklistMode

        StyledText {
            Layout.fillWidth: true
            text: Translation.tr("Devices in this list are blocked from connecting to your Wi-Fi hotspot.")
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colOnSurfaceVariant
            wrapMode: Text.Wrap
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.max(blockedCol.implicitHeight + 16, 52)
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer2
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            ColumnLayout {
                id: blockedCol
                anchors {
                    fill: parent
                    leftMargin: 6
                    rightMargin: 6
                    topMargin: 6
                    bottomMargin: 6
                }
                spacing: 4

                // Empty state
                RowLayout {
                    visible: HotspotService.blockedCount === 0
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8
                    Layout.topMargin: 8
                    Layout.bottomMargin: 8

                    MaterialSymbol {
                        text: "check_circle"
                        iconSize: 18
                        color: Appearance.colors.colPrimary
                        Layout.alignment: Qt.AlignVCenter
                    }

                    StyledText {
                        Layout.alignment: Qt.AlignVCenter
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOnSurfaceVariant
                        text: Translation.tr("No devices are currently blocked")
                    }
                }

                // Blocked items
                Repeater {
                    model: ScriptModel {
                        values: HotspotService.blockedDevices
                    }
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: blockedRowContent.implicitHeight + 12
                        radius: Appearance.rounding.small
                        color: blockedRowHover.hovered ? Appearance.colors.colLayer3Hover : "transparent"
                        border.width: 1
                        border.color: blockedRowHover.hovered ? Appearance.colors.colLayer0Border : "transparent"

                        HoverHandler {
                            id: blockedRowHover
                        }

                        RowLayout {
                            id: blockedRowContent
                            anchors {
                                fill: parent
                                leftMargin: 8
                                rightMargin: 8
                                topMargin: 6
                                bottomMargin: 6
                            }
                            spacing: 10

                            Rectangle {
                                implicitWidth: 32
                                implicitHeight: 32
                                radius: width / 2
                                color: ColorUtils.transparentize(Appearance.colors.colError, 0.85)
                                Layout.alignment: Qt.AlignVCenter

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "block"
                                    iconSize: 16
                                    color: Appearance.colors.colError
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 2

                                StyledText {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: modelData.name || modelData.mac
                                    font.pixelSize: Appearance.font.pixelSize.smallie
                                    font.weight: 600
                                    color: Appearance.colors.colOnSurface
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: modelData.mac + (modelData.time ? (" • " + modelData.time) : "")
                                    font.pixelSize: Appearance.font.pixelSize.smallest
                                    font.family: Appearance.font.family.mono
                                    color: Appearance.colors.colSubtext
                                    elide: Text.ElideRight
                                }
                            }

                            // Unblock button
                            RippleButton {
                                id: unblockBtn
                                Layout.alignment: Qt.AlignVCenter
                                implicitHeight: 28
                                implicitWidth: unblockRow.implicitWidth + 16
                                buttonRadius: 14
                                colBackground: Appearance.colors.colLayer3
                                colBackgroundHover: Appearance.colors.colLayer3Hover

                                RowLayout {
                                    id: unblockRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    MaterialSymbol {
                                        text: "lock_open"
                                        iconSize: 14
                                        color: Appearance.colors.colPrimary
                                    }

                                    StyledText {
                                        text: Translation.tr("Unblock")
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        font.weight: 600
                                        color: Appearance.colors.colPrimary
                                    }
                                }

                                StyledToolTip {
                                    text: Translation.tr("Allow this device to connect")
                                }

                                onClicked: {
                                    HotspotService.unblockClient(modelData.mac);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Edit Section (When user clicks Change details)
    ColumnLayout {
        id: editContent
        Layout.fillWidth: true
        spacing: 12
        visible: root.editMode

        StyledText {
            text: Translation.tr("Change Hotspot Details")
            font.pixelSize: Appearance.font.pixelSize.normal
            font.weight: 600
            color: Appearance.colors.colOnSurface
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            StyledText {
                text: Translation.tr("Hotspot Name (SSID)")
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colOnSurfaceVariant
            }

            MaterialTextField {
                id: editSsidField
                Layout.fillWidth: true
                placeholderText: Translation.tr("Network Name (SSID)")
                text: HotspotService.ssid
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            StyledText {
                text: Translation.tr("Password (min. 8 characters)")
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colOnSurfaceVariant
            }

            MaterialTextField {
                id: editPassField
                Layout.fillWidth: true
                placeholderText: Translation.tr("Password")
                text: HotspotService.password
            }
        }

        StyledText {
            Layout.fillWidth: true
            text: root.feedbackMessage !== "" ? root.feedbackMessage : Translation.tr("WPA2 password must be at least 8 characters.")
            color: root.feedbackIsError ? Appearance.colors.colError : Appearance.colors.colOnSurfaceVariant
            font.pixelSize: Appearance.font.pixelSize.smaller
            wrapMode: Text.Wrap
        }
    }

    WindowDialogSeparator {
        id: bottomSeparator
        Layout.topMargin: -2
        Layout.bottomMargin: -2
    }

    WindowDialogButtonRow {
        id: buttonRow
        Layout.fillWidth: true

        DialogButton {
            visible: !root.qrMode && !root.blocklistMode
            buttonText: root.editMode ? Translation.tr("Cancel") : Translation.tr("Change details")
            colEnabled: Appearance.colors.colOnSurfaceVariant
            colBackgroundHover: Appearance.colors.colLayer3Hover
            onClicked: {
                if (root.editMode) {
                    root.editMode = false;
                    root.feedbackMessage = "";
                } else {
                    editSsidField.text = HotspotService.ssid;
                    editPassField.text = HotspotService.password;
                    root.feedbackMessage = "";
                    root.editMode = true;
                }
            }
        }

        Item {
            Layout.fillWidth: true
        }

        DialogButton {
            buttonText: (root.qrMode || root.blocklistMode) ? Translation.tr("Back") : (root.editMode ? Translation.tr("Save") : Translation.tr("Done"))
            colEnabled: Appearance.colors.colPrimary
            onClicked: {
                if (root.blocklistMode) {
                    root.blocklistMode = false;
                } else if (root.qrMode) {
                    root.qrMode = false;
                } else if (root.editMode) {
                    root.feedbackMessage = Translation.tr("Saving...");
                    root.feedbackIsError = false;
                    HotspotService.updateCredentials(editSsidField.text, editPassField.text, (success, msg) => {
                        root.feedbackIsError = !success;
                        root.feedbackMessage = msg;
                        if (success) {
                            root.editMode = false;
                        }
                    });
                } else {
                    root.dismiss();
                }
            }
        }
    }
}
