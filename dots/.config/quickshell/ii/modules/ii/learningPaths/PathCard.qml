pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.services
import qs.modules.common.widgets
import qs.services
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    required property var pathData
    property bool busy: false
    property bool confirmingRemove: false

    signal openRequested(string pathId)
    signal startServerRequested(string pathId)
    signal stopRequested(string pathId)
    signal updateRequested(string pathId)
    signal removePromptRequested(string pathId)
    signal removeConfirmRequested(string pathId)
    signal removeCancelRequested()

    readonly property var summary: pathData.summary || ({})
    readonly property int pct: Math.max(0, Math.min(100, summary.percent ?? 0))
    readonly property int doneCount: summary.completed ?? 0
    readonly property int totalCount: summary.total ?? 0
    readonly property string nextItem: summary.next ?? ""
    readonly property bool isRunning: !!pathData.running

    implicitHeight: cardCol.implicitHeight + 32
    radius: 16
    color: cardHover.hovered ? Appearance.colors.colLayer1Hover : Appearance.colors.colLayer1
    border.width: 1
    border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.08)

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    HoverHandler {
        id: cardHover
    }

    ColumnLayout {
        id: cardCol
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // Top row: 44px icon tile + title + non-clipping status pill
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                Layout.alignment: Qt.AlignVCenter
                radius: 12
                color: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.14)

                Image {
                    id: pathIconImg
                    anchors.fill: parent
                    anchors.margins: 6
                    fillMode: Image.PreserveAspectFit
                    source: root.pathData.iconPath ? ("file://" + root.pathData.iconPath) : ""
                    visible: status === Image.Ready
                }
                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: !pathIconImg.visible
                    text: "school"
                    iconSize: 24
                    color: Appearance.colors.colPrimary
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: titleTxt.implicitHeight

                        StyledText {
                            id: titleTxt
                            width: parent.width
                            text: root.pathData.name || root.pathData.id
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            color: Appearance.colors.colOnLayer1
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: titleHover
                            anchors.fill: parent
                            hoverEnabled: titleTxt.truncated
                            acceptedButtons: Qt.NoButton
                        }
                        StyledToolTip {
                            visible: titleTxt.truncated && titleHover.containsMouse
                            text: root.pathData.name || root.pathData.id
                        }
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        implicitHeight: 24
                        implicitWidth: statusPillRow.implicitWidth + 16
                        radius: Appearance.rounding.full
                        color: root.isRunning
                            ? ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.16)
                            : ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.08)

                        RowLayout {
                            id: statusPillRow
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                width: 7
                                height: 7
                                radius: 4
                                color: root.isRunning
                                    ? Appearance.colors.colPrimary
                                    : ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.45)
                            }
                            StyledText {
                                text: root.isRunning ? Translation.tr("Running") : Translation.tr("Stopped")
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: root.isRunning
                                    ? Appearance.colors.colPrimary
                                    : ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.72)
                            }
                        }
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.nextItem.length > 0
                        ? Translation.tr("Next: %1").arg(root.nextItem)
                        : Translation.tr("Port %1").arg(root.pathData.port)
                    font.pixelSize: 12
                    color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.72)
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }
        }

        // Progress bar + progress text on its own row below
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 8
                radius: 4
                color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.1)

                Rectangle {
                    height: parent.height
                    width: parent.width * (root.pct / 100)
                    radius: 4
                    color: Appearance.colors.colPrimary
                    Behavior on width {
                        NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: root.totalCount > 0
                    ? `${root.doneCount}/${root.totalCount} · ${root.pct}%`
                    : `${root.pct}%`
                font.pixelSize: 12
                font.family: Appearance.font.family.monospace
                color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.72)
            }

            // Clickable resource storage location
            Rectangle {
                id: locationPill
                readonly property string fullPath: String(root.pathData.storagePath ?? "")
                readonly property string displayPath: {
                    if (!fullPath) return "";
                    const home = (Directories.home ?? "").replace(/^file:\/\//, "");
                    return (home && fullPath.startsWith(home)) ? ("~" + fullPath.slice(home.length)) : fullPath;
                }
                visible: fullPath.length > 0
                Layout.fillWidth: true
                implicitHeight: locRow.implicitHeight + 6
                radius: 8
                color: locMouse.containsMouse
                    ? ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.08)
                    : "transparent"

                RowLayout {
                    id: locRow
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: 4
                        rightMargin: 4
                    }
                    spacing: 5

                    MaterialSymbol {
                        text: "folder_open"
                        iconSize: 14
                        color: Appearance.colors.colSubtext
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: locationPill.displayPath
                        font.pixelSize: 11
                        font.family: Appearance.font.family.monospace
                        color: Appearance.colors.colSubtext
                        elide: Text.ElideMiddle
                    }
                }

                MouseArea {
                    id: locMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (locationPill.fullPath) {
                            Qt.openUrlExternally("file://" + locationPill.fullPath);
                        }
                    }
                }

                StyledToolTip {
                    visible: locMouse.containsMouse
                    text: `${locationPill.fullPath}\n${Translation.tr("Click to open folder")}`
                }
            }
        }

        // Actions row (or inline remove confirmation)
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: !root.confirmingRemove

            RippleButton {
                id: openBtn
                implicitHeight: 34
                implicitWidth: openRow.implicitWidth + 28
                padding: 0
                buttonRadius: Appearance.rounding.full
                colBackground: Appearance.colors.colPrimary
                colBackgroundHover: Appearance.colors.colPrimaryHover
                enabled: !root.busy
                scale: pressed ? 0.97 : 1.0
                Behavior on scale { NumberAnimation { duration: 120 } }
                onClicked: root.openRequested(root.pathData.id)

                contentItem: Item {
                    anchors.fill: parent
                    RowLayout {
                        id: openRow
                        anchors.centerIn: parent
                        spacing: 6
                        MaterialSymbol {
                            Layout.alignment: Qt.AlignVCenter
                            text: "open_in_new"
                            iconSize: 16
                            color: Appearance.colors.colOnPrimary
                        }
                        StyledText {
                            Layout.alignment: Qt.AlignVCenter
                            text: Translation.tr("Open")
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            color: Appearance.colors.colOnPrimary
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            RippleButton {
                id: serverToggleBtn
                implicitWidth: 34
                implicitHeight: 34
                padding: 0
                buttonRadius: Appearance.rounding.full
                colBackground: root.isRunning
                    ? ColorUtils.applyAlpha(Appearance.colors.colError, 0.14)
                    : ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.14)
                colBackgroundHover: root.isRunning
                    ? Appearance.colors.colErrorContainer
                    : Appearance.colors.colPrimaryContainer
                enabled: !root.busy
                scale: pressed ? 0.94 : 1.0
                Behavior on scale { NumberAnimation { duration: 120 } }
                onClicked: {
                    if (root.isRunning) {
                        root.stopRequested(root.pathData.id);
                    } else {
                        root.startServerRequested(root.pathData.id);
                    }
                }

                StyledToolTip {
                    text: root.isRunning ? Translation.tr("Stop server") : Translation.tr("Start server")
                }

                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: root.isRunning ? "stop" : "play_arrow"
                    iconSize: 18
                    color: {
                        if (root.isRunning) {
                            return serverToggleBtn.hovered ? Appearance.colors.colOnErrorContainer : Appearance.colors.colError;
                        }
                        return serverToggleBtn.hovered ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colPrimary;
                    }
                }
            }

            RippleButton {
                id: updateBtn
                implicitWidth: 34
                implicitHeight: 34
                padding: 0
                buttonRadius: Appearance.rounding.full
                colBackground: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.06)
                colBackgroundHover: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.14)
                enabled: !root.busy
                scale: pressed ? 0.94 : 1.0
                Behavior on scale { NumberAnimation { duration: 120 } }
                onClicked: root.updateRequested(root.pathData.id)

                StyledToolTip { text: Translation.tr("Update from .zip") }

                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "update"
                    iconSize: 18
                    color: Appearance.colors.colOnLayer1
                }
            }

            RippleButton {
                id: removeBtn
                implicitWidth: 34
                implicitHeight: 34
                padding: 0
                buttonRadius: Appearance.rounding.full
                colBackground: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.06)
                colBackgroundHover: Appearance.colors.colErrorContainer
                enabled: !root.busy
                scale: pressed ? 0.94 : 1.0
                Behavior on scale { NumberAnimation { duration: 120 } }
                onClicked: root.removePromptRequested(root.pathData.id)

                StyledToolTip { text: Translation.tr("Remove learning path") }

                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "delete"
                    iconSize: 18
                    color: removeBtn.hovered ? Appearance.colors.colError : Appearance.colors.colOnLayer1
                }
            }
        }

        // Inline confirmation row
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: root.confirmingRemove

            StyledText {
                Layout.fillWidth: true
                text: Translation.tr("Remove?")
                font.pixelSize: 13
                font.weight: Font.Medium
                color: Appearance.colors.colError
            }

            RippleButton {
                implicitHeight: 32
                implicitWidth: cancelLbl.implicitWidth + 20
                buttonRadius: Appearance.rounding.full
                colBackground: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.08)
                colBackgroundHover: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.16)
                onClicked: root.removeCancelRequested()
                contentItem: StyledText {
                    id: cancelLbl
                    anchors.centerIn: parent
                    text: Translation.tr("Cancel")
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: Appearance.colors.colOnLayer1
                }
            }

            RippleButton {
                implicitHeight: 32
                implicitWidth: confirmLbl.implicitWidth + 20
                buttonRadius: Appearance.rounding.full
                colBackground: Appearance.colors.colErrorContainer
                colBackgroundHover: Appearance.colors.colError
                enabled: !root.busy
                onClicked: root.removeConfirmRequested(root.pathData.id)
                contentItem: StyledText {
                    id: confirmLbl
                    anchors.centerIn: parent
                    text: Translation.tr("Delete all")
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    color: parent.hovered ? Appearance.colors.colOnError : Appearance.colors.colOnErrorContainer
                }
            }
        }
    }
}
