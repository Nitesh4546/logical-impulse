pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root

    Timer {
        interval: 1000
        repeat: true
        running: !(GameMode.active && (Config.options?.gameMode?.pauseServices ?? true))
        onTriggered: HyprlandData.updateMonitors()
    }

    Connections {
        target: GameMode
        function onExited() {
            HyprlandData.updateMonitors();
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            HyprlandData.updateMonitors();
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: hudWindow
            required property var modelData
            screen: modelData

            readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)
            readonly property var monitorData: HyprlandData.monitors.find(m => m.name === modelData.name || m.id === monitor?.id)
            readonly property int transform: monitorData?.transform ?? monitor?.transform ?? 0
            readonly property bool isPortrait: modelData.width < modelData.height
            readonly property int effectiveTransform: transform !== 0 ? transform : (isPortrait ? 1 : 0)
            property bool dismissed: false

            onEffectiveTransformChanged: {
                dismissed = false;
            }

            Connections {
                target: hudWindow.modelData
                function onGeometryChanged() {
                    HyprlandData.updateMonitors();
                }
            }

            visible: effectiveTransform !== 0 && !dismissed && !GlobalStates.screenLocked

            WlrLayershell.namespace: "quickshell:rotationReset"
            WlrLayershell.layer: WlrLayer.Overlay
            exclusionMode: ExclusionMode.Ignore

            anchors {
                bottom: true
                right: true
            }
            margins {
                bottom: 28
                right: 28
            }

            implicitWidth: hudContainer.implicitWidth
            implicitHeight: hudContainer.implicitHeight
            color: "transparent"

            mask: Region {
                item: hudCard
            }

            readonly property string angleString: {
                const t = effectiveTransform;
                const base = t % 4;
                const isFlipped = t >= 4;
                const angles = ["0°", "90°", "180°", "270°"];
                return `${angles[base]}${isFlipped ? " (Flipped)" : ""}`;
            }

            function resetToStandard() {
                const mon = monitorData;
                const monName = modelData?.name ?? "eDP-1";
                const scaleVal = (mon && mon.scale) ? mon.scale : 1;
                const isSwapped = (mon && mon.transform && (mon.transform % 2 === 1)) || isPortrait;
                const nativeW = isSwapped ? (mon ? mon.height : modelData.height) : (mon ? mon.width : modelData.width);
                const nativeH = isSwapped ? (mon ? mon.width : modelData.width) : (mon ? mon.height : modelData.height);
                const modeStr = (mon && mon.availableModes && mon.availableModes.length > 0) ? mon.availableModes[0] :
                    `${nativeW}x${nativeH}@${(mon && mon.refreshRate) ? mon.refreshRate.toFixed(2) : 60}Hz`;
                const posStr = (mon && mon.x !== undefined && mon.y !== undefined) ? `${mon.x}x${mon.y}` : "0x0";

                resetProc.monName = monName;
                resetProc.mode = modeStr;
                resetProc.position = posStr;
                resetProc.scale = scaleVal;
                resetProc.running = false;
                resetProc.running = true;

                // Optimistically hide the button immediately
                hudWindow.dismissed = true;
            }

            Process {
                id: resetProc
                property string monName: ""
                property string mode: "preferred"
                property string position: "0x0"
                property real scale: 1
                command: [
                    "bash", "-c",
                    `hyprctl eval "hl.monitor({ output = '${resetProc.monName}', mode = '${resetProc.mode}', position = '${resetProc.position}', scale = ${resetProc.scale}, transform = 0 }); hl.config({ input = { rotation = 0 } })" 2>/dev/null; ` +
                    `mkdir -p ~/.config/hypr/custom; ` +
                    `grep -v 'output = "${resetProc.monName}"' ~/.config/hypr/custom/variables.lua 2>/dev/null | grep -v 'input = { rotation' > ~/.config/hypr/custom/variables.lua.tmp || true; ` +
                    `echo 'hl.monitor({ output = "${resetProc.monName}", mode = "${resetProc.mode}", position = "${resetProc.position}", scale = ${resetProc.scale}, transform = 0 })' >> ~/.config/hypr/custom/variables.lua.tmp; ` +
                    `echo 'hl.config({ input = { rotation = 0 } })' >> ~/.config/hypr/custom/variables.lua.tmp; ` +
                    `mv ~/.config/hypr/custom/variables.lua.tmp ~/.config/hypr/custom/variables.lua`
                ]
                onExited: {
                    HyprlandData.updateMonitors();
                }
            }

            Item {
                id: hudContainer
                implicitWidth: hudCard.implicitWidth + Appearance.sizes.elevationMargin * 2
                implicitHeight: hudCard.implicitHeight + Appearance.sizes.elevationMargin * 2

                StyledRectangularShadow {
                    target: hudCard
                }

                Rectangle {
                    id: hudCard
                    anchors.centerIn: parent
                    radius: Appearance.rounding.full
                    color: Appearance.colors.colLayer0
                    border.color: Appearance.colors.colOutlineVariant
                    border.width: 1
                    implicitHeight: 52
                    implicitWidth: contentRow.implicitWidth + 24

                    RowLayout {
                        id: contentRow
                        anchors.centerIn: parent
                        spacing: 10

                        // Screen rotation icon badge
                        Rectangle {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            radius: Appearance.rounding.full
                            color: Appearance.colors.colPrimaryContainer

                            MaterialSymbol {
                                anchors.centerIn: parent
                                iconSize: 20
                                color: Appearance.colors.colOnPrimaryContainer
                                text: "screen_rotation"
                            }
                        }

                        // Text information
                        ColumnLayout {
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 1

                            StyledText {
                                text: Translation.tr("Screen Rotated")
                                font.pixelSize: 12
                                font.weight: 600
                                color: Appearance.colors.colOnLayer0
                            }
                            StyledText {
                                text: Translation.tr("Active: %1").arg(hudWindow.angleString)
                                font.pixelSize: 11
                                color: Appearance.colors.colSubtext
                            }
                        }

                        Item {
                            Layout.preferredWidth: 2
                        }

                        // Reset button
                        RippleButton {
                            Layout.preferredHeight: 34
                            Layout.preferredWidth: 105
                            Layout.alignment: Qt.AlignVCenter
                            buttonRadius: Appearance.rounding.full
                            colBackground: Appearance.colors.colPrimary
                            colBackgroundHover: Appearance.colors.colPrimaryHover
                            colRipple: Appearance.colors.colPrimaryActive

                            onClicked: {
                                hudWindow.resetToStandard();
                            }

                            contentItem: RowLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                MaterialSymbol {
                                    iconSize: 17
                                    color: Appearance.colors.colOnPrimary
                                    text: "restart_alt"
                                }
                                StyledText {
                                    text: Translation.tr("Reset 0°")
                                    font.pixelSize: 12
                                    font.weight: 600
                                    color: Appearance.colors.colOnPrimary
                                }
                            }

                            StyledToolTip {
                                text: Translation.tr("Return screen to standard 0° landscape")
                            }
                        }

                        // Dismiss button
                        RippleButton {
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 30
                            Layout.alignment: Qt.AlignVCenter
                            buttonRadius: Appearance.rounding.full
                            colBackground: "transparent"
                            colBackgroundHover: Appearance.colors.colLayer1Hover
                            colRipple: Appearance.colors.colLayer1Active

                            onClicked: {
                                hudWindow.dismissed = true;
                            }

                            contentItem: MaterialSymbol {
                                anchors.centerIn: parent
                                iconSize: 17
                                color: Appearance.colors.colSubtext
                                text: "close"
                            }

                            StyledToolTip {
                                text: Translation.tr("Dismiss")
                            }
                        }
                    }
                }
            }
        }
    }
}
