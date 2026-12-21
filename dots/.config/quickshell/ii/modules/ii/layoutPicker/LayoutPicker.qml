pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Scope {
    id: root

    property string currentWorkspaceName: ""
    property string currentLayout: "dwindle"
    property int focusedIndex: 0

    readonly property var layouts: [
        { id: "dwindle", name: Translation.tr("Dwindle") },
        { id: "master", name: Translation.tr("Master") },
        { id: "scrolling", name: Translation.tr("Scrolling") },
        { id: "monocle", name: Translation.tr("Monocle") }
    ]

    function syncActiveWorkspace() {
        wsQueryProc.running = false;
        wsQueryProc.running = true;
    }

    function applyLayout(layoutId) {
        if (!layoutId) return;
        const ws = root.currentWorkspaceName;
        if (ws && ws.length > 0) {
            const escapedWs = ws.replace(/\\/g, "\\\\").replace(/"/g, '\\"');
            Quickshell.execDetached([
                "hyprctl", "eval",
                `hl.workspace_rule({ workspace = "${escapedWs}", layout = "${layoutId}" })`
            ]);
        } else {
            Quickshell.execDetached([
                "hyprctl", "eval",
                `hl.config({ general = { layout = "${layoutId}" } })`
            ]);
        }
        root.currentLayout = layoutId;
        HyprlandKeybinds.activeLayout = layoutId;
        GlobalStates.layoutPickerOpen = false;
    }

    Process {
        id: wsQueryProc
        command: ["hyprctl", "activeworkspace", "-j"]
        stdout: StdioCollector {
            id: wsQueryOut
            onStreamFinished: {
                try {
                    const data = JSON.parse(wsQueryOut.text);
                    root.currentWorkspaceName = String(data.name ?? data.id ?? "");
                    const activeL = String(data.tiledLayout ?? "dwindle").toLowerCase();
                    root.currentLayout = activeL;
                    const idx = root.layouts.findIndex(item => item.id === activeL);
                    root.focusedIndex = idx >= 0 ? idx : 0;
                } catch (e) {
                    root.currentWorkspaceName = "";
                }
            }
        }
    }

    Connections {
        target: GlobalStates
        function onLayoutPickerOpenChanged() {
            if (GlobalStates.layoutPickerOpen) {
                root.syncActiveWorkspace();
            }
        }
    }

    GlobalShortcut {
        name: "layoutPickerToggle"
        description: "Toggles the workspace layout picker"
        onPressed: {
            GlobalStates.layoutPickerOpen = !GlobalStates.layoutPickerOpen;
        }
    }

    IpcHandler {
        target: "layoutPicker"
        function toggle(): void {
            GlobalStates.layoutPickerOpen = !GlobalStates.layoutPickerOpen;
        }
        function open(): void {
            GlobalStates.layoutPickerOpen = true;
        }
        function close(): void {
            GlobalStates.layoutPickerOpen = false;
        }
    }

    component LayoutPreview: Item {
        id: preview
        required property string layoutId
        required property bool selected
        readonly property color paneColor: selected
            ? Appearance.colors.colPrimary
            : ColorUtils.transparentize(Appearance.colors.colOnLayer1, 0.72)
        readonly property color paneSecondary: selected
            ? ColorUtils.transparentize(Appearance.colors.colPrimary, 0.45)
            : ColorUtils.transparentize(Appearance.colors.colOnLayer1, 0.85)
        readonly property color paneBorder: selected
            ? Appearance.colors.colPrimary
            : ColorUtils.transparentize(Appearance.colors.colOutlineVariant, 0.45)

        implicitWidth: 112
        implicitHeight: 68

        // Outer frame representing the monitor/workspace
        Rectangle {
            anchors.fill: parent
            radius: 10
            color: Appearance.colors.colLayer0
            border.width: 1
            border.color: ColorUtils.transparentize(Appearance.colors.colOutlineVariant, 0.45)
            clip: true

            // Dwindle preview: left half, right top, right bottom split in 2
            Item {
                visible: preview.layoutId === "dwindle"
                anchors.fill: parent
                anchors.margins: 6

                Rectangle {
                    x: 0; y: 0
                    width: (parent.width - 4) * 0.5
                    height: parent.height
                    radius: 4
                    color: preview.paneColor
                    border.width: 1
                    border.color: preview.paneBorder
                }
                Rectangle {
                    x: (parent.width - 4) * 0.5 + 4; y: 0
                    width: (parent.width - 4) * 0.5
                    height: (parent.height - 4) * 0.5
                    radius: 4
                    color: preview.paneSecondary
                    border.width: 1
                    border.color: preview.paneBorder
                }
                Rectangle {
                    x: (parent.width - 4) * 0.5 + 4; y: (parent.height - 4) * 0.5 + 4
                    width: ((parent.width - 4) * 0.5 - 4) * 0.5
                    height: (parent.height - 4) * 0.5
                    radius: 4
                    color: preview.paneSecondary
                    border.width: 1
                    border.color: preview.paneBorder
                }
                Rectangle {
                    x: (parent.width - 4) * 0.5 + 4 + ((parent.width - 4) * 0.5 - 4) * 0.5 + 4
                    y: (parent.height - 4) * 0.5 + 4
                    width: ((parent.width - 4) * 0.5 - 4) * 0.5
                    height: (parent.height - 4) * 0.5
                    radius: 4
                    color: preview.paneSecondary
                    border.width: 1
                    border.color: preview.paneBorder
                }
            }

            // Master preview: wide left master + 3 stacked slaves on right
            Item {
                visible: preview.layoutId === "master"
                anchors.fill: parent
                anchors.margins: 6

                Rectangle {
                    x: 0; y: 0
                    width: (parent.width - 4) * 0.58
                    height: parent.height
                    radius: 4
                    color: preview.paneColor
                    border.width: 1
                    border.color: preview.paneBorder
                }
                Column {
                    x: (parent.width - 4) * 0.58 + 4
                    y: 0
                    width: (parent.width - 4) * 0.42
                    height: parent.height
                    spacing: 4

                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            width: parent.width
                            height: (parent.height - 8) / 3
                            radius: 4
                            color: preview.paneSecondary
                            border.width: 1
                            border.color: preview.paneBorder
                        }
                    }
                }
            }

            // Scrolling preview: horizontal strip of tall columns peeking at edges
            Item {
                visible: preview.layoutId === "scrolling"
                anchors.fill: parent
                anchors.topMargin: 6
                anchors.bottomMargin: 6

                Rectangle {
                    x: -14; y: 0
                    width: 28; height: parent.height
                    radius: 4
                    color: preview.paneSecondary
                    border.width: 1
                    border.color: preview.paneBorder
                }
                Rectangle {
                    x: 18; y: 0
                    width: 44; height: parent.height
                    radius: 4
                    color: preview.paneColor
                    border.width: 1
                    border.color: preview.paneBorder
                }
                Rectangle {
                    x: 66; y: 0
                    width: 40; height: parent.height
                    radius: 4
                    color: preview.paneSecondary
                    border.width: 1
                    border.color: preview.paneBorder
                }
            }

            // Monocle preview: single maximized window with subtle stacked edges behind
            Item {
                visible: preview.layoutId === "monocle"
                anchors.fill: parent
                anchors.margins: 6

                Rectangle {
                    x: 8; y: 0
                    width: parent.width - 16
                    height: parent.height - 10
                    radius: 4
                    color: preview.paneSecondary
                    opacity: 0.45
                }
                Rectangle {
                    x: 4; y: 3
                    width: parent.width - 8
                    height: parent.height - 8
                    radius: 4
                    color: preview.paneSecondary
                    opacity: 0.72
                }
                Rectangle {
                    x: 0; y: 6
                    width: parent.width
                    height: parent.height - 6
                    radius: 4
                    color: preview.paneColor
                    border.width: 1
                    border.color: preview.paneBorder
                }
            }
        }
    }

    LazyLoader {
        id: loader
        active: GlobalStates.layoutPickerOpen

        component: PanelWindow {
            id: win
            color: "transparent"

            readonly property real topBarOffset: (
                Config.options.bar.style === "pills"
                    ? ((Config.options?.bar?.pills?.height ?? Appearance.sizes.baseBarHeight) + (Config.options?.bar?.pills?.edgeMargin ?? 5) * 2)
                    : Appearance.sizes.barHeight
            ) + (Config.options.bar.bottom ? 0 : (Config.options.bar.screenMargin ?? 0))

            anchors {
                top: true
            }
            margins {
                top: win.topBarOffset + 12
            }

            implicitWidth: card.implicitWidth + Appearance.sizes.elevationMargin * 2
            implicitHeight: card.implicitHeight + Appearance.sizes.elevationMargin * 2

            WlrLayershell.namespace: "quickshell:layoutPicker"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0

            Component.onCompleted: {
                GlobalFocusGrab.addDismissable(win);
                card.forceActiveFocus();
                openAnim.start();
            }
            Component.onDestruction: {
                GlobalFocusGrab.removeDismissable(win);
            }

            Connections {
                target: GlobalFocusGrab
                function onDismissed() {
                    GlobalStates.layoutPickerOpen = false;
                }
            }

            StyledRectangularShadow {
                target: card
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                implicitWidth: mainCol.implicitWidth + 32
                implicitHeight: mainCol.implicitHeight + 28
                radius: 20
                color: Appearance.m3colors.m3surfaceContainer
                border.width: 1
                border.color: Appearance.colors.colLayer0Border
                focus: true

                property real slideOffset: -10
                opacity: 0
                transform: Translate { y: card.slideOffset }

                ParallelAnimation {
                    id: openAnim
                    NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic }
                    NumberAnimation { target: card; property: "slideOffset"; from: -10; to: 0; duration: 160; easing.type: Easing.OutCubic }
                }

                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Escape) {
                        GlobalStates.layoutPickerOpen = false;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Left) {
                        root.focusedIndex = (root.focusedIndex - 1 + root.layouts.length) % root.layouts.length;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Right) {
                        root.focusedIndex = (root.focusedIndex + 1) % root.layouts.length;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        root.applyLayout(root.layouts[root.focusedIndex].id);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_1) {
                        root.applyLayout(root.layouts[0].id);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_2) {
                        root.applyLayout(root.layouts[1].id);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_3) {
                        root.applyLayout(root.layouts[2].id);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_4) {
                        root.applyLayout(root.layouts[3].id);
                        event.accepted = true;
                    }
                }

                ColumnLayout {
                    id: mainCol
                    anchors.centerIn: parent
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        MaterialSymbol {
                            text: "dashboard_customize"
                            iconSize: 18
                            color: Appearance.colors.colPrimary
                        }

                        StyledText {
                            text: root.currentWorkspaceName.length > 0
                                ? Translation.tr("Workspace %1 layout").arg(root.currentWorkspaceName)
                                : Translation.tr("Workspace layout")
                            font.pixelSize: Appearance.font.pixelSize.normal
                            font.weight: Font.DemiBold
                            color: Appearance.colors.colOnLayer1
                        }

                        Item { Layout.fillWidth: true }

                        StyledText {
                            text: Translation.tr("Esc to close")
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                        }
                    }

                    RowLayout {
                        spacing: 10

                        Repeater {
                            model: root.layouts

                            delegate: Rectangle {
                                id: optionCard
                                required property var modelData
                                required property int index
                                readonly property bool isCurrent: root.currentLayout === modelData.id
                                readonly property bool isFocused: root.focusedIndex === index

                                implicitWidth: optionCol.implicitWidth + 16
                                implicitHeight: optionCol.implicitHeight + 16
                                radius: 14
                                color: optionMouse.containsMouse || isFocused
                                    ? Appearance.colors.colLayer2Hover
                                    : (isCurrent
                                        ? ColorUtils.transparentize(Appearance.colors.colPrimaryContainer, 0.55)
                                        : Appearance.colors.colLayer1)
                                border.width: isCurrent || isFocused ? 1.5 : 1
                                border.color: isCurrent
                                    ? Appearance.colors.colPrimary
                                    : (isFocused
                                        ? ColorUtils.transparentize(Appearance.colors.colPrimary, 0.45)
                                        : Appearance.colors.colLayer0Border)

                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on border.color { ColorAnimation { duration: 120 } }

                                ColumnLayout {
                                    id: optionCol
                                    anchors.centerIn: parent
                                    spacing: 8

                                    LayoutPreview {
                                        layoutId: optionCard.modelData.id
                                        selected: optionCard.isCurrent
                                    }

                                    // Name followed by selection box below the preview
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        StyledText {
                                            text: optionCard.modelData.name
                                            font.pixelSize: Appearance.font.pixelSize.small
                                            font.weight: optionCard.isCurrent ? Font.DemiBold : Font.Normal
                                            color: optionCard.isCurrent
                                                ? Appearance.colors.colOnLayer1
                                                : Appearance.colors.colSubtext
                                        }

                                        Item { Layout.fillWidth: true }

                                        // Selection box (rounded checkbox / radio)
                                        Rectangle {
                                            width: 16
                                            height: 16
                                            radius: 5
                                            color: optionCard.isCurrent
                                                ? Appearance.colors.colPrimary
                                                : "transparent"
                                            border.width: 1.5
                                            border.color: optionCard.isCurrent
                                                ? Appearance.colors.colPrimary
                                                : Appearance.colors.colOutline

                                            Behavior on color { ColorAnimation { duration: 120 } }

                                            MaterialSymbol {
                                                anchors.centerIn: parent
                                                visible: optionCard.isCurrent
                                                text: "check"
                                                iconSize: 12
                                                color: Appearance.colors.colOnPrimary
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: optionMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: root.focusedIndex = optionCard.index
                                    onClicked: root.applyLayout(optionCard.modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
