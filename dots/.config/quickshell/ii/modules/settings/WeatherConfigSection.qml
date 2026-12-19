pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "."

ContentSection {
    id: root
    icon: "weather_mix"
    title: Translation.tr("Weather")

    // Master enable toggle
    ConfigSwitch {
        buttonIcon: "check"
        text: Translation.tr("Enable Weather")
        checked: Config.options.bar.weather.enable
        onCheckedChanged: {
            Config.options.bar.weather.enable = checked;
        }
    }

    ColumnLayout {
        visible: Config.options.bar.weather.enable
        Layout.fillWidth: true
        spacing: 12
        Layout.topMargin: 4

        // 1. Location Source Choice (Current Location vs Manual Location)
        ContentSubsection {
            title: Translation.tr("Location Source")
            tooltip: Translation.tr("Choose between automatic geolocation or entering a specific location")

            ConfigSelectionArray {
                currentValue: (Config.options.bar.weather.enableGPS ?? true) ? "auto" : "manual"
                onSelected: newValue => {
                    if (newValue === "auto") {
                        Weather.useCurrentLocation();
                    } else {
                        Config.options.bar.weather.enableGPS = false;
                        Weather.gpsActive = false;
                    }
                }
                options: [
                    {
                        displayName: Translation.tr("Use Current Location"),
                        icon: "my_location",
                        value: "auto"
                    },
                    {
                        displayName: Translation.tr("Enter Location Manually"),
                        icon: "edit_location",
                        value: "manual"
                    }
                ]
            }
        }

        // 2. Current Location Panel (when mode is "auto")
        Rectangle {
            visible: Config.options.bar.weather.enableGPS ?? true
            Layout.fillWidth: true
            implicitHeight: autoColumn.implicitHeight + 24
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer1
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            ColumnLayout {
                id: autoColumn
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 12
                }
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // "Use my current location" button
                    RippleButton {
                        implicitHeight: 36
                        implicitWidth: useLocRow.implicitWidth + 24
                        buttonRadius: Appearance.rounding.full
                        colBackground: Appearance.colors.colPrimary
                        colBackgroundHover: Appearance.colors.colPrimaryHover
                        enabled: !Weather.locating
                        onPressed: Weather.detectLocation()

                        RowLayout {
                            id: useLocRow
                            anchors.centerIn: parent
                            spacing: 8
                            MaterialSymbol {
                                text: "my_location"
                                iconSize: 18
                                color: Appearance.colors.colOnPrimary
                            }
                            StyledText {
                                text: Translation.tr("Use my current location")
                                font.weight: Font.DemiBold
                                font.pixelSize: Appearance.font.pixelSize.small
                                color: Appearance.colors.colOnPrimary
                            }
                        }
                    }

                    // Loading indicator while locating
                    RowLayout {
                        visible: Weather.locating
                        spacing: 6

                        MaterialSymbol {
                            text: "progress_activity"
                            iconSize: 18
                            color: Appearance.colors.colPrimary

                            RotationAnimation on rotation {
                                running: Weather.locating && !Appearance.disableAnimations
                                from: 0
                                to: 360
                                duration: 1000
                                loops: Animation.Infinite
                            }
                        }

                        StyledText {
                            text: Translation.tr("Detecting location...")
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                // Current detected location feedback card
                Rectangle {
                    visible: (Weather.lastDetectedLocation !== "") || (Weather.data.city !== "")
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: Appearance.rounding.small
                    color: Appearance.colors.colLayer2
                    border.width: 1
                    border.color: Appearance.colors.colLayer0Border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        MaterialSymbol {
                            text: "near_me"
                            iconSize: 16
                            color: Appearance.colors.colPrimary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: {
                                if (Weather.lastDetectedLocation) return Weather.lastDetectedLocation;
                                if (Weather.data.city) return Weather.data.city;
                                return Translation.tr("Detecting location...");
                            }
                            font.weight: Font.Medium
                            font.pixelSize: Appearance.font.pixelSize.small
                            color: Appearance.colors.colOnLayer2
                        }

                        StyledText {
                            visible: Weather.locationStatus !== "" && !Weather.locating
                            text: Weather.locationStatus
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Weather.isError ? Appearance.colors.colError : Appearance.colors.colSubtext
                        }
                    }
                }
            }
        }

        // 3. Manual Location Panel (when mode is "manual")
        Rectangle {
            visible: !(Config.options.bar.weather.enableGPS ?? true)
            Layout.fillWidth: true
            implicitHeight: manualColumn.implicitHeight + 24
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer1
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            ColumnLayout {
                id: manualColumn
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 12
                }
                spacing: 10

                StyledText {
                    text: Translation.tr("Enter city name, region, or postal code for accurate weather information:")
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    MaterialTextField {
                        id: cityInput
                        Layout.fillWidth: true
                        placeholderText: Translation.tr("e.g. Ahmedabad, Tokyo, London, New York")
                        text: Config.options.bar.weather.city ?? ""
                        onAccepted: {
                            Weather.setManualLocation(text);
                        }
                    }

                    RippleButton {
                        implicitHeight: cityInput.height > 0 ? cityInput.height : 36
                        implicitWidth: applyRow.implicitWidth + 24
                        buttonRadius: Appearance.rounding.small
                        colBackground: Appearance.colors.colSecondaryContainer
                        colBackgroundHover: Appearance.colors.colSecondaryContainerHover
                        onPressed: {
                            Weather.setManualLocation(cityInput.text);
                        }

                        RowLayout {
                            id: applyRow
                            anchors.centerIn: parent
                            spacing: 6
                            MaterialSymbol {
                                text: "check"
                                iconSize: 18
                                color: Appearance.colors.colOnSecondaryContainer
                            }
                            StyledText {
                                text: Translation.tr("Apply")
                                font.weight: Font.DemiBold
                                font.pixelSize: Appearance.font.pixelSize.small
                                color: Appearance.colors.colOnSecondaryContainer
                            }
                        }
                    }
                }

                // Active manual location badge
                RowLayout {
                    spacing: 6
                    MaterialSymbol {
                        text: "location_city"
                        iconSize: 16
                        color: Appearance.colors.colPrimary
                    }
                    StyledText {
                        text: Config.options.bar.weather.city ? Translation.tr("Active location: %1").arg(Config.options.bar.weather.city) : Translation.tr("No location set yet")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOnLayer1
                    }
                }
            }
        }

        // 4. Live Weather Preview & Refresh Banner
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: weatherSummaryRow.implicitHeight + 16
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer2
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            RowLayout {
                id: weatherSummaryRow
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    margins: 12
                }
                spacing: 12

                MaterialShape {
                    implicitSize: 42
                    shape: {
                        const wCode = Weather.data.wCode;
                        if (wCode === 113) return MaterialShape.Shape.Sunny;
                        if (wCode === 116 || wCode === 119 || wCode === 122) return MaterialShape.Shape.Puffy;
                        if (wCode >= 200 && wCode < 400) return MaterialShape.Shape.Flower;
                        return MaterialShape.Shape.Sunny;
                    }
                    color: Appearance.colors.colPrimaryContainer

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: Icons.getWeatherIcon(Weather.data.wCode) ?? "cloud"
                        iconSize: 22
                        color: Appearance.colors.colOnPrimaryContainer
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        spacing: 6
                        StyledText {
                            text: Weather.data.city || Translation.tr("Weather")
                            font.weight: Font.Bold
                            font.pixelSize: Appearance.font.pixelSize.normal
                            color: Appearance.colors.colOnLayer2
                        }
                        StyledText {
                            text: "•"
                            color: Appearance.colors.colSubtext
                        }
                        StyledText {
                            text: Weather.data.description || Translation.tr("Clear")
                            font.pixelSize: Appearance.font.pixelSize.small
                            color: Appearance.colors.colSubtext
                        }
                    }

                    RowLayout {
                        spacing: 8
                        StyledText {
                            text: (Weather.data.temp || "--")
                            font.weight: Font.DemiBold
                            font.pixelSize: Appearance.font.pixelSize.small
                            color: Appearance.colors.colPrimary
                        }
                        StyledText {
                            visible: Weather.data.humidity !== ""
                            text: `💧 ${Weather.data.humidity}`
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                        }
                        StyledText {
                            visible: Weather.data.wind !== ""
                            text: `💨 ${Weather.data.wind}`
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                        }
                        StyledText {
                            visible: Weather.data.lastRefresh !== ""
                            text: `🕒 ${Weather.data.lastRefresh}`
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                        }
                    }
                }

                // Refresh Now Button
                RippleButton {
                    implicitWidth: 34
                    implicitHeight: 34
                    buttonRadius: Appearance.rounding.full
                    colBackground: Appearance.colors.colLayer1
                    colBackgroundHover: Appearance.colors.colLayer1Hover
                    onPressed: Weather.getData()
                    StyledToolTip { text: Translation.tr("Refresh weather now") }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "refresh"
                        iconSize: 18
                        color: Appearance.colors.colOnLayer1
                    }
                }
            }
        }

        // 5. Weather Preferences (Units & Interval)
        ContentSubsection {
            title: Translation.tr("Preferences")

            ConfigSwitch {
                buttonIcon: "thermometer"
                text: Translation.tr("Fahrenheit unit (°F)")
                checked: Config.options.bar.weather.useUSCS
                onCheckedChanged: {
                    Config.options.bar.weather.useUSCS = checked;
                }
            }

            ConfigSpinBox {
                icon: "av_timer"
                text: Translation.tr("Polling interval (minutes)")
                value: Config.options.bar.weather.fetchInterval
                from: 5
                to: 60
                stepSize: 5
                onValueChanged: {
                    Config.options.bar.weather.fetchInterval = value;
                }
            }
        }
    }
}
