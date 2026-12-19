import qs.modules.common
import qs.modules.common.widgets
import qs.services

QuickToggleButton {
    id: root
    buttonIcon: "gamepad"
    toggled: GameMode.active

    onClicked: GameMode.toggle()

    StyledToolTip {
        text: Translation.tr("Game mode")
    }
}