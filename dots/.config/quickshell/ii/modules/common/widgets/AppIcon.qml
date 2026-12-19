import QtQuick
import org.kde.kirigami as Kirigami
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root

    property real implicitSize: 26
    property var source: ""
    property bool animated: true
    property bool roundToIconSize: false
    property bool isMask: false
    property alias fallback: iconItem.fallback
    property color color: "transparent"

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    readonly property bool hasValidSource: {
        const s = String(root.source ?? "").trim();
        return s.length > 0 && iconItem.valid;
    }

    Kirigami.Icon {
        id: iconItem
        anchors.fill: parent
        source: root.source
        roundToIconSize: root.roundToIconSize
        animated: root.animated
        isMask: root.isMask
        color: root.color
        visible: root.hasValidSource
    }

    MaterialSymbol {
        anchors.centerIn: parent
        visible: !root.hasValidSource
        text: "apps"
        iconSize: Math.max(12, Math.round(root.implicitSize * 0.85))
        color: Appearance.colors.colSubtext
    }
}
