import QtQuick
import QtQuick.Controls.Material
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root
    readonly property bool usePasswordChars: !PolkitService.flow?.responseVisible ?? true
    readonly property bool hasAuthError: Boolean(PolkitService.flow?.failed) || Boolean(PolkitService.flow?.supplementaryIsError)

    Keys.onPressed: event => { // Esc to close
        if (event.key === Qt.Key_Escape) {
            PolkitService.cancel();
        }
    }

    function submit() {
        PolkitService.submit(inputField.text);
    }
    Connections {
        target: PolkitService
        function onInteractionAvailableChanged() {
            if (!PolkitService.interactionAvailable) return;
            inputField.text = "";
            inputField.forceActiveFocus();
        }
    }

    WindowDialog {
        anchors.fill: parent
        backgroundWidth: 450
        show: Appearance.animation.elementMoveFast.duration <= 0
        Component.onCompleted: {
            show = true
        }

        MaterialSymbol {
            Layout.alignment: Qt.AlignHCenter
            iconSize: 26
            text: "security"
            color: Appearance.colors.colSecondary
        }

        WindowDialogTitle {
            id: titleText
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: Translation.tr("Authentication")
        }

        WindowDialogParagraph {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignLeft
            text: PolkitService.cleanMessage
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: inputField.implicitHeight

            MaterialTextField {
                id: inputField
                anchors.fill: parent
                focus: true
                enabled: PolkitService.interactionAvailable
                Material.accent: root.hasAuthError ? Appearance.colors.colError : Appearance.m3colors.m3primary
                Material.primary: root.hasAuthError ? Appearance.colors.colError : Appearance.m3colors.m3primary
                placeholderText: PolkitService.cleanPrompt
                echoMode: root.usePasswordChars ? TextInput.Password : TextInput.Normal
                onAccepted: root.submit();
                Component.onCompleted: {
                    if (PolkitService.interactionAvailable) {
                        Qt.callLater(() => inputField.forceActiveFocus());
                    }
                }

                Keys.onPressed: event => { // Esc to close
                    if (event.key === Qt.Key_Escape) {
                        PolkitService.cancel();
                    }
                }
            }

            Rectangle {
                visible: root.hasAuthError
                anchors.top: inputField.top
                anchors.topMargin: -2
                anchors.right: inputField.right
                anchors.rightMargin: 12
                implicitWidth: wrongPassText.implicitWidth + 8
                implicitHeight: wrongPassText.implicitHeight
                color: Appearance.m3colors.m3surfaceContainerHigh

                StyledText {
                    id: wrongPassText
                    anchors.centerIn: parent
                    text: {
                        const sup = (PolkitService.flow?.supplementaryMessage ?? "").trim();
                        if (sup.toLowerCase().includes("lock")) return Translation.tr("Account locked");
                        return Translation.tr("Wrong password");
                    }
                    font.pixelSize: 12
                    color: Appearance.colors.colError
                }
            }
        }

        WindowDialogButtonRow {
            Layout.bottomMargin: 10 // I honestly don't know why this is necessary
            Item {
                Layout.fillWidth: true
            }
            DialogButton {
                buttonText: Translation.tr("Cancel")
                onClicked: PolkitService.cancel();
            }
            DialogButton {
                enabled: PolkitService.interactionAvailable
                buttonText: Translation.tr("OK")
                onClicked: root.submit();
            }
        }
    }
}
