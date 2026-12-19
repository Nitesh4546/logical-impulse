import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

Item {
    id: root

    property real padding: 4
    readonly property alias showHelp: notesEditor.showHelp

    function focusInput() {
        notesEditor.focusEditor();
    }

    function toggleHelp() {
        notesEditor.toggleHelp();
    }

    function saveAndBlur() {
        notesEditor.saveAndBlur();
    }

    onVisibleChanged: {
        if (!visible) {
            notesEditor.saveAndBlur();
        }
    }

    Connections {
        target: GlobalStates
        function onSidebarLeftOpenChanged() {
            if (!GlobalStates.sidebarLeftOpen) {
                notesEditor.saveAndBlur();
            }
        }
    }

    NotesEditor {
        id: notesEditor
        surface: "sidebar"
        anchors {
            fill: parent
            margins: root.padding
        }
    }
}
