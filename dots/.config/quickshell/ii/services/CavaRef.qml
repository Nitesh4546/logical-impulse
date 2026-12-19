// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/designsystem/services/CavaRef.qml
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: GPL-3.0

import QtQuick
import qs.services

QtObject {
    id: root

    property bool active: true
    property bool held: false

    function sync() {
        if (root.active === root.held) return;
        CavaService.refCount += root.active ? 1 : -1;
        root.held = root.active;
    }

    onActiveChanged: root.sync()
    Component.onCompleted: root.sync()
    Component.onDestruction: {
        if (!root.held) return;
        CavaService.refCount--;
        root.held = false;
    }
}

