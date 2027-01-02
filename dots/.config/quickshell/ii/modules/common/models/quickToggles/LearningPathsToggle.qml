import QtQuick
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

QuickToggleModel {
    name: Translation.tr("Learn")
    hasStatusText: false
    toggled: false
    icon: "school"

    mainAction: () => {
        GlobalStates.sidebarRightOpen = false;
        GlobalStates.learningPathsOpen = true;
    }

    tooltipText: Translation.tr("Open Learn")
}
