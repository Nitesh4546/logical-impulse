//@ pragma UseQApplication
//@ pragma Env QS_POLKIT_AGENT=1
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic

import qs
import qs.services
import qs.modules.common
import qs.modules.ii.polkit
import qs.modules.waffle.polkit
import QtQuick
import Quickshell

ShellRoot {
    id: root

    Component.onCompleted: {
        Quickshell.watchFiles = false;
        // Force PolkitService singleton initialization immediately
        void(PolkitService.active);
    }

    LazyLoader {
        active: Config.ready && Config.options.panelFamily !== "waffle"
        component: Polkit {}
    }

    LazyLoader {
        active: Config.ready && Config.options.panelFamily === "waffle"
        component: WafflePolkit {}
    }
}
