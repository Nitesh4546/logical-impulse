import QtQuick
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

QuickToggleModel {
    name: Translation.tr("Learn")
    hasStatusText: false
    toggled: GlobalStates.learningPathsOpen
    icon: "school"

    mainAction: () => {
        GlobalStates.sidebarRightOpen = false;
        GlobalStates.learningPathsOpen = !GlobalStates.learningPathsOpen;
    }

    tooltipText: Translation.tr("Open Learning Paths")
}
