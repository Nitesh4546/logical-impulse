import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ComboBox {
    id: fpCombo
    property string currentFamily: ""
    signal familySelected(string family)

    Layout.fillWidth: true
    implicitHeight: 42
    model: SystemThemeService.fontFamilies.length > 0
        ? SystemThemeService.fontFamilies
        : (currentFamily.length > 0 ? [currentFamily] : [])

    currentIndex: {
        const m = fpCombo.model;
        if (!m || !m.length) return -1;
        const target = fpCombo.currentFamily;
        for (let i = 0; i < m.length; ++i) {
            if (m[i] === target) return i;
        }
        return -1;
    }

    onActivated: (idx) => {
        const fam = fpCombo.textAt(idx);
        if (fam && fam.length > 0) {
            fpCombo.familySelected(fam);
        }
    }

    background: Rectangle {
        radius: Appearance.rounding.small
        color: fpCombo.hovered ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2
        border.width: fpCombo.popup.visible ? 1.5 : 1
        border.color: fpCombo.popup.visible
            ? Appearance.colors.colPrimary
            : Appearance.colors.colLayer0Border
    }

    indicator: MaterialSymbol {
        x: fpCombo.width - width - 12
        y: fpCombo.height / 2 - height / 2
        text: fpCombo.popup.visible ? "expand_less" : "expand_more"
        iconSize: 20
        color: Appearance.colors.colSubtext
    }

    contentItem: RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 36
        spacing: 10

        Rectangle {
            width: 28; height: 26; radius: 6
            color: Appearance.colors.colLayer1

            StyledText {
                anchors.centerIn: parent
                text: "Aa"
                font.family: fpCombo.currentFamily || Appearance.font.family.main
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: Appearance.colors.colPrimary
            }
        }

        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: fpCombo.currentFamily.length > 0
                ? fpCombo.currentFamily
                : Translation.tr("Select font...")
            font.family: fpCombo.currentFamily || Appearance.font.family.main
            font.pixelSize: Appearance.font.pixelSize.small
            color: fpCombo.currentFamily.length > 0
                ? Appearance.colors.colOnLayer1
                : Appearance.colors.colSubtext
        }
    }

    popup: Popup {
        y: fpCombo.height + 4
        width: fpCombo.width
        implicitHeight: Math.min(320, fontListView.contentHeight + 12)
        padding: 6

        background: Rectangle {
            radius: Appearance.rounding.small
            color: {
                const c = Qt.color(Appearance.m3colors.m3surfaceContainerHigh ?? Appearance.m3colors.m3surfaceContainer);
                return Qt.rgba(c.r, c.g, c.b, 1.0);
            }
            border.width: 1
            border.color: Appearance.colors.colOutlineVariant
        }

        contentItem: ListView {
            id: fontListView
            clip: true
            implicitHeight: contentHeight
            model: fpCombo.popup.visible ? fpCombo.delegateModel : null
            currentIndex: fpCombo.highlightedIndex
            ScrollBar.vertical: StyledScrollBar {}
        }
    }

    delegate: ItemDelegate {
        id: fpItem
        required property int index
        required property var modelData
        readonly property bool isSelected: String(modelData) === fpCombo.currentFamily

        width: fpCombo.popup.width - 12
        height: 38
        highlighted: fpCombo.highlightedIndex === index

        background: Rectangle {
            radius: Appearance.rounding.small
            color: fpItem.isSelected
                ? Appearance.colors.colPrimaryContainer
                : (fpItem.hovered ? Appearance.colors.colLayer2Hover : "transparent")
        }

        contentItem: RowLayout {
            spacing: 10

            Rectangle {
                width: 28; height: 24; radius: 6
                color: fpItem.isSelected
                    ? Appearance.colors.colLayer1
                    : Appearance.colors.colLayer2

                StyledText {
                    anchors.centerIn: parent
                    text: "Aa"
                    font.family: String(fpItem.modelData)
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: fpItem.isSelected
                        ? Appearance.colors.colPrimary
                        : Appearance.colors.colSubtext
                }
            }

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: String(fpItem.modelData)
                font.family: String(fpItem.modelData)
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: fpItem.isSelected ? Font.DemiBold : Font.Normal
                color: fpItem.isSelected
                    ? Appearance.colors.colOnPrimaryContainer
                    : Appearance.colors.colOnLayer1
            }

            MaterialSymbol {
                visible: fpItem.isSelected
                text: "check"
                iconSize: 16
                color: Appearance.colors.colPrimary
            }
        }
    }
}
