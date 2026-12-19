import QtQuick
import qs.services

QuickToggleModel {
    id: root
    name: Translation.tr("Game mode")
    toggled: GameMode.active
    icon: "gamepad"

    mainAction: () => {
        GameMode.toggle();
    }

    tooltipText: Translation.tr("Game mode")
}
