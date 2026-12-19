pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

Item {
    id: root
    property real padding: 4
    property bool settingsOpen: false
    implicitWidth: QsWindow?.window?.screen.width * 0.76 ?? 0
    implicitHeight: QsWindow?.window?.screen.height * 0.72 ?? 0

    readonly property var allCategories: [...HyprlandKeybinds.keybindCategories, ""]

    readonly property var activeCategories: {
        const raw = allCategories;
        const allBinds = HyprlandKeybinds.keybinds || [];
        return raw.filter(cat => {
            if (!cat || cat.length === 0) {
                return allBinds.some(b => (b.description && b.description.length > 0 && b.description.indexOf(":") === -1));
            }
            return allBinds.some(b => (b.description && b.description.startsWith(cat + ":")));
        });
    }

    function bindCountForCategory(cat) {
        const allBinds = HyprlandKeybinds.keybinds || [];
        if (!cat || cat.length === 0) {
            return allBinds.filter(b => (b.description && b.description.length > 0 && b.description.indexOf(":") === -1)).length;
        }
        return allBinds.filter(b => (b.description && b.description.startsWith(cat + ":"))).length;
    }

    readonly property int columnCount: Math.max(1, Math.min(4, Math.floor((flickable.width + 24) / 320)))

    // Distribute categories into columns using height-balanced greedy placement
    readonly property var columnData: {
        const cats = [...activeCategories];
        const numCols = Math.max(1, columnCount);
        const cols = [];
        const heights = [];
        for (let i = 0; i < numCols; i++) {
            cols.push([]);
            heights.push(0);
        }

        // Sort descending by item count so largest categories anchor top of each column
        cats.sort((a, b) => bindCountForCategory(b) - bindCountForCategory(a));

        for (let i = 0; i < cats.length; i++) {
            const cat = cats[i];
            let minCol = 0;
            for (let c = 1; c < numCols; c++) {
                if (heights[c] < heights[minCol]) {
                    minCol = c;
                }
            }
            cols[minCol].push(cat);
            heights[minCol] += Math.max(bindCountForCategory(cat), 1) + 2;
        }
        return cols;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.rounding.small
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Item { Layout.fillWidth: true }

            RippleButton {
                id: keybindsSettingsBtn
                implicitWidth: 34
                implicitHeight: 34
                buttonRadius: Appearance.rounding.full
                toggled: root.settingsOpen
                colBackground: Appearance.colors.colLayer1
                colBackgroundToggled: Appearance.colors.colSecondaryContainer
                colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                onClicked: root.settingsOpen = !root.settingsOpen

                StyledToolTip {
                    text: Translation.tr("Keybinds tab settings")
                }

                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    text: "tune"
                    iconSize: 18
                    color: root.settingsOpen ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                }
            }
        }

        Rectangle {
            visible: root.settingsOpen
            Layout.fillWidth: true
            implicitHeight: keybindsSettingsCol.implicitHeight + 20
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer1
            border.width: 1
            border.color: Appearance.colors.colLayer0Border

            ColumnLayout {
                id: keybindsSettingsCol
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                ContentSubsection {
                    title: Translation.tr("Super key symbol")
                    ConfigSelectionArray {
                        currentValue: Config.options.cheatsheet.superKey
                        onSelected: newValue => Config.options.cheatsheet.superKey = newValue
                        options: ([
                            "󰖳", "", "󰨡", "", "󰌽", "󰣇", "", "", "",
                            "", "", "󱄛", "", "", "", "⌘", "󰀲", "󰟍", ""
                        ]).map(icon => ({ displayName: icon, value: icon }))
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 14

                    ConfigSwitch {
                        buttonIcon: "󰘵"
                        text: Translation.tr("macOS mod symbols")
                        checked: Config.options.cheatsheet.useMacSymbol
                        onCheckedChanged: Config.options.cheatsheet.useMacSymbol = checked
                    }
                    ConfigSwitch {
                        buttonIcon: "󱊶"
                        text: Translation.tr("Function key symbols")
                        checked: Config.options.cheatsheet.useFnSymbol
                        onCheckedChanged: Config.options.cheatsheet.useFnSymbol = checked
                    }
                    ConfigSwitch {
                        buttonIcon: "󰍽"
                        text: Translation.tr("Mouse symbols")
                        checked: Config.options.cheatsheet.useMouseSymbol
                        onCheckedChanged: Config.options.cheatsheet.useMouseSymbol = checked
                    }
                    ConfigSwitch {
                        buttonIcon: "highlight_keyboard_focus"
                        text: Translation.tr("Split buttons")
                        checked: Config.options.cheatsheet.splitButtons
                        onCheckedChanged: Config.options.cheatsheet.splitButtons = checked
                    }
                    ConfigSpinBox {
                        text: Translation.tr("Key font size")
                        value: Config.options.cheatsheet.fontSize.key
                        from: 8
                        to: 30
                        stepSize: 1
                        onValueChanged: Config.options.cheatsheet.fontSize.key = value
                    }
                    ConfigSpinBox {
                        text: Translation.tr("Description font size")
                        value: Config.options.cheatsheet.fontSize.comment
                        from: 8
                        to: 30
                        stepSize: 1
                        onValueChanged: Config.options.cheatsheet.fontSize.comment = value
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            StyledFlickable {
                id: flickable
                clip: true
                anchors.fill: parent
                flickableDirection: Flickable.VerticalFlick
                contentWidth: width
                contentHeight: columnsRow.implicitHeight + Appearance.rounding.small * 2

                Row {
                    id: columnsRow
                    width: flickable.width
                    spacing: 20

                    Repeater {
                        model: root.columnCount

                        Column {
                            id: colItem
                            required property int index
                            property real availableWidth: flickable.width - (columnsRow.spacing * (root.columnCount - 1))
                            width: Math.floor(availableWidth / root.columnCount)
                            spacing: 24

                            readonly property var categories: (root.columnData && root.columnData[index]) ? root.columnData[index] : []

                            Repeater {
                                model: colItem.categories

                                CheatsheetKeybindsCategory {
                                    required property var modelData
                                    categoryName: modelData
                                    width: colItem.width
                                }
                            }
                        }
                    }
                }
            }

            ScrollEdgeFade {
                target: flickable
                vertical: true
                color: Appearance.colors.colLayer0Base
            }
        }
    }
}
