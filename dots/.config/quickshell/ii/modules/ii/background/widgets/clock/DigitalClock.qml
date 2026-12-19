pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property color colText: Appearance.colors.colOnSecondaryContainer
    property var textHorizontalAlignment: Text.AlignHCenter

    readonly property bool isStacked: (Config.options?.background?.widgets?.clock?.digital?.style ?? "stacked") === "stacked"

    implicitWidth: clockLoader.item ? clockLoader.item.implicitWidth : 0
    implicitHeight: clockLoader.item ? clockLoader.item.implicitHeight : 0
    width: implicitWidth
    height: implicitHeight

    Loader {
        id: clockLoader
        anchors.centerIn: parent
        sourceComponent: root.isStacked ? stackedClockComp : classicClockComp
    }

    Component {
        id: stackedClockComp
        StackedDigitalClock {
            textHorizontalAlignment: root.textHorizontalAlignment
        }
    }

    Component {
        id: classicClockComp
        ColumnLayout {
            id: clockColumn
            spacing: 4

            property bool isVertical: Config.options.background.widgets.clock.digital.vertical

            // Time
            ClockText {
                id: timeTextTop
                text: clockColumn.isVertical ? DateTime.time.split(":")[0].padStart(2, "0") : DateTime.time
                color: root.colText
                horizontalAlignment: Text.AlignHCenter
                font {
                    pixelSize: Config.options.background.widgets.clock.digital.font.size
                    weight: Config.options.background.widgets.clock.digital.font.weight
                    family: Config.options.background.widgets.clock.digital.font.family
                    variableAxes: ({
                            "wdth": Config.options.background.widgets.clock.digital.font.width,
                            "ROND": Config.options.background.widgets.clock.digital.font.roundness
                        })
                }
            }

            Loader {
                Layout.topMargin: -40
                Layout.fillWidth: true
                active: clockColumn.isVertical
                visible: active
                sourceComponent: ClockText {
                    id: timeTextBottom
                    text: DateTime.time.split(":")[1].split(" ")[0].padStart(2, "0")
                    color: root.colText
                    horizontalAlignment: root.textHorizontalAlignment
                    font {
                        pixelSize: timeTextTop.font.pixelSize
                        weight: timeTextTop.font.weight
                        family: timeTextTop.font.family
                        variableAxes: timeTextTop.font.variableAxes
                    }
                }
            }

            // Date
            ClockText {
                visible: Config.options.background.widgets.clock.digital.showDate
                Layout.topMargin: -20
                Layout.fillWidth: true
                text: DateTime.longDate
                color: root.colText
                horizontalAlignment: root.textHorizontalAlignment
            }

            // Quote
            ClockText {
                visible: Config.options.background.widgets.clock.quote.enable && Config.options.background.widgets.clock.quote.text.length > 0
                font.pixelSize: Appearance.font.pixelSize.normal
                text: Config.options.background.widgets.clock.quote.text
                animateChange: false
                color: root.colText
                horizontalAlignment: root.textHorizontalAlignment
            }
        }
    }
}
