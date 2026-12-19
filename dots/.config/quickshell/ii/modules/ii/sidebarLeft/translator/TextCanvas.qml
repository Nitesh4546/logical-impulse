import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    property bool isInput: true // true for input, false for output
    property string placeholderText
    property string text: ""
    property var inputTextArea: isInput ? inputLoader.item : undefined
    readonly property string displayedText: isInput ? inputLoader.item.text : 
        root.text.length > 0 ? outputLoader.item.text : ""
    default property alias actionButtons: actions.groupData
    Layout.fillWidth: true
    implicitHeight: Math.max(150, inputColumn.implicitHeight)
    color: Appearance.colors.colLayer2
    border.width: (root.isInput && hoverHandler.hovered) ? 1 : 0
    border.color: (root.isInput && hoverHandler.hovered) ? Appearance.colors.colPrimary : "transparent"
    radius: Appearance.rounding.normal

    Behavior on border.color {
        animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
    }

    HoverHandler {
        id: hoverHandler
        enabled: root.isInput
    }

    signal inputTextChanged(); // Signal emitted when text changes

    ColumnLayout {
        id: inputColumn
        anchors.fill: parent
        spacing: 0

        Flickable {
            id: inputFlickable
            visible: root.isInput
            Layout.fillWidth: true
            Layout.fillHeight: root.isInput
            implicitHeight: inputLoader.item ? inputLoader.item.implicitHeight : 0
            contentWidth: width
            contentHeight: inputLoader.item ? inputLoader.item.implicitHeight : 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: StyledScrollBar {}

            Loader {
                id: inputLoader
                active: root.isInput
                width: inputFlickable.width
                sourceComponent: StyledTextArea { // Input area
                    id: inputTextArea
                    width: inputFlickable.width
                    placeholderText: root.placeholderText
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer1
                    padding: 15
                    background: null
                    onTextChanged: root.inputTextChanged()
                    onCursorRectangleChanged: {
                        if (cursorRectangle.y < inputFlickable.contentY) {
                            inputFlickable.contentY = cursorRectangle.y;
                        } else if (cursorRectangle.y + cursorRectangle.height > inputFlickable.contentY + inputFlickable.height) {
                            inputFlickable.contentY = cursorRectangle.y + cursorRectangle.height - inputFlickable.height;
                        }
                    }
                }
            }
        }

        Loader {
            id: outputLoader
            active: !root.isInput
            visible: !root.isInput
            Layout.fillWidth: true
            sourceComponent: StyledText { // Output area
                id: outputTextArea
                padding: 15
                wrapMode: Text.Wrap
                font.pixelSize: Appearance.font.pixelSize.small
                color: root.text.length > 0 ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext
                text: root.text.length > 0 ? root.text : root.placeholderText
            }
        }

        Item {
            visible: !root.isInput
            Layout.fillHeight: !root.isInput
        }

        RowLayout { // Status row
            Layout.fillWidth: true
            Layout.margins: 10
            spacing: 10

            Loader {
                active: root.isInput
                visible: root.isInput
                Layout.leftMargin: 10
                sourceComponent: Text {
                    text: Translation.tr("%1 characters").arg(inputLoader.item.text.length)
                    color: Appearance.colors.colOnLayer1
                    font.pixelSize: Appearance.font.pixelSize.smaller
                }
            }
            Item { Layout.fillWidth: true }
            ButtonGroup {
                id: actions
            }
        }
    }
}