import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.overlay

OverlayBackground {
    id: root

    property bool isClickthrough: false

    implicitWidth: 320
    implicitHeight: 240

    NotesEditor {
        id: notesEditor
        surface: "overlay"
        anchors.fill: parent
        anchors.margins: 8
    }
}
