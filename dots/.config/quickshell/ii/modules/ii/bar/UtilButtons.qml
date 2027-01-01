import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Item {
    id: root
    property bool borderless: Config.options.bar.borderless
    property bool vertical: false
    implicitWidth: vertical ? gridLayout.implicitWidth : ((Config?.options?.bar?.style === "pills") ? gridLayout.implicitWidth : (gridLayout.implicitWidth + gridLayout.columnSpacing * 2))
    implicitHeight: vertical ? gridLayout.implicitHeight : gridLayout.implicitHeight

    GridLayout {
        id: gridLayout

        columns: root.vertical ? 1 : 10
        rowSpacing: 4
        columnSpacing: 4
        anchors.centerIn: parent

        Loader {
            active: Config.options.bar.utilButtons.showScreenSnip
            visible: Config.options.bar.utilButtons.showScreenSnip
            sourceComponent: CircleUtilButton {
                Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                onClicked: Quickshell.execDetached(["qs", "-p", Quickshell.shellPath(""), "ipc", "call", "region", "screenshot"]);
                MaterialSymbol {
                    horizontalAlignment: Qt.AlignHCenter
                    fill: 1
                    text: "screenshot_region"
                    iconSize: Appearance.font.pixelSize.large
                    color: Appearance.colors.colOnLayer2
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showScreenRecord
            visible: Config.options.bar.utilButtons.showScreenRecord
            sourceComponent: CircleUtilButton {
                Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                onClicked: Quickshell.execDetached([Directories.recordScriptPath])
                MaterialSymbol {
                    horizontalAlignment: Qt.AlignHCenter
                    fill: 1
                    text: "videocam"
                    iconSize: Appearance.font.pixelSize.large
                    color: Appearance.colors.colOnLayer2
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showOcr
            visible: Config.options.bar.utilButtons.showOcr
            sourceComponent: CircleUtilButton {
                Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                onClicked: Quickshell.execDetached(["qs", "-p", Quickshell.shellPath(""), "ipc", "call", "region", "ocr"])
                MaterialSymbol {
                    horizontalAlignment: Qt.AlignHCenter
                    fill: 0
                    text: "document_scanner"
                    iconSize: Appearance.font.pixelSize.large
                    color: Appearance.colors.colOnLayer2
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showQrScanner
            visible: Config.options.bar.utilButtons.showQrScanner
            sourceComponent: CircleUtilButton {
                Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                onClicked: Quickshell.execDetached(["qs", "-p", Quickshell.shellPath(""), "ipc", "call", "region", "qr"])
                MaterialSymbol {
                    horizontalAlignment: Qt.AlignHCenter
                    fill: 0
                    text: "qr_code_scanner"
                    iconSize: Appearance.font.pixelSize.large
                    color: Appearance.colors.colOnLayer2
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showColorPicker
            visible: Config.options.bar.utilButtons.showColorPicker
            sourceComponent: CircleUtilButton {
                Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                onClicked: Quickshell.execDetached(["hyprpicker", "-a"])
                MaterialSymbol {
                    horizontalAlignment: Qt.AlignHCenter
                    fill: 1
                    text: "colorize"
                    iconSize: Appearance.font.pixelSize.large
                    color: Appearance.colors.colOnLayer2
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showKeyboardToggle
            visible: Config.options.bar.utilButtons.showKeyboardToggle
            sourceComponent: CircleUtilButton {
                Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                onClicked: GlobalStates.oskOpen = !GlobalStates.oskOpen
                MaterialSymbol {
                    horizontalAlignment: Qt.AlignHCenter
                    fill: 0
                    text: "keyboard"
                    iconSize: Appearance.font.pixelSize.large
                    color: Appearance.colors.colOnLayer2
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showMicToggle
            visible: Config.options.bar.utilButtons.showMicToggle
            sourceComponent: CircleUtilButton {
                Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                onClicked: Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_SOURCE@", "toggle"])
                MaterialSymbol {
                    horizontalAlignment: Qt.AlignHCenter
                    fill: 0
                    text: Pipewire.defaultAudioSource?.audio?.muted ? "mic_off" : "mic"
                    iconSize: Appearance.font.pixelSize.large
                    color: Appearance.colors.colOnLayer2
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showDarkModeToggle
            visible: Config.options.bar.utilButtons.showDarkModeToggle
            sourceComponent: CircleUtilButton {
                Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                onClicked: event => {
                    MaterialThemeLoader.setMode(!Appearance.m3colors.darkmode);
                }
                MaterialSymbol {
                    horizontalAlignment: Qt.AlignHCenter
                    fill: 0
                    text: Appearance.m3colors.darkmode ? "light_mode" : "dark_mode"
                    iconSize: Appearance.font.pixelSize.large
                    color: Appearance.colors.colOnLayer2
                }
            }
        }

        Loader {
            active: Config.options.bar.utilButtons.showPerformanceProfileToggle
            visible: Config.options.bar.utilButtons.showPerformanceProfileToggle
            sourceComponent: CircleUtilButton {
                Layout.alignment: root.vertical ? Qt.AlignHCenter : Qt.AlignVCenter
                onClicked: event => {
                    let nextProfile = PowerProfile.Balanced
                    let nextProfileStr = "balanced"
                    if (PowerProfiles.hasPerformanceProfile) {
                        switch(PowerProfiles.profile) {
                            case PowerProfile.PowerSaver:
                                nextProfile = PowerProfile.Balanced
                                nextProfileStr = "balanced"
                                break
                            case PowerProfile.Balanced:
                                nextProfile = PowerProfile.Performance
                                nextProfileStr = "performance"
                                break
                            case PowerProfile.Performance:
                                nextProfile = PowerProfile.PowerSaver
                                nextProfileStr = "power-saver"
                                break
                            default:
                                nextProfile = PowerProfile.Balanced
                                nextProfileStr = "balanced"
                                break
                        }
                    } else {
                        if (PowerProfiles.profile === PowerProfile.Balanced) {
                            nextProfile = PowerProfile.PowerSaver
                            nextProfileStr = "power-saver"
                        } else {
                            nextProfile = PowerProfile.Balanced
                            nextProfileStr = "balanced"
                        }
                    }
                    try {
                        PowerProfiles.profile = nextProfile
                    } catch (e) {
                        console.warn("Could not set PowerProfiles.profile:", e)
                    }
                    Quickshell.execDetached(["powerprofilesctl", "set", nextProfileStr])
                }
                MaterialSymbol {
                    horizontalAlignment: Qt.AlignHCenter
                    fill: 0
                    text: switch(PowerProfiles.profile) {
                        case PowerProfile.PowerSaver: return "energy_savings_leaf"
                        case PowerProfile.Balanced: return "airwave"
                        case PowerProfile.Performance: return "local_fire_department"
                        default: return "airwave"
                    }
                    iconSize: Appearance.font.pixelSize.large
                    color: Appearance.colors.colOnLayer2
                }
            }
        }
    }
}
