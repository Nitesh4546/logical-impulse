import QtQuick
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

QuickToggleModel {
    name: Translation.tr("Hotspot")
    statusText: HotspotService.busy ? (HotspotService.active ? Translation.tr("Stopping...") : Translation.tr("Starting...")) : (HotspotService.active ? (HotspotService.clientCount > 0 ? Translation.tr("%1 (%2)").arg(HotspotService.ssid).arg(HotspotService.clientCount) : HotspotService.ssid) : Translation.tr("Off"))
    tooltipText: HotspotService.busy ? Translation.tr("Hotspot is busy...") : (HotspotService.active ? Translation.tr("Hotspot: %1 (%2 devices connected) | Click icon to turn off, click button to configure").arg(HotspotService.ssid).arg(HotspotService.clientCount) : Translation.tr("Hotspot is off | Click icon to turn on, click button to configure"))
    icon: HotspotService.busy ? "progress_activity" : (HotspotService.active ? "wifi_tethering" : "wifi_tethering_off")

    toggled: HotspotService.active
    mainAction: () => {
        if (!HotspotService.busy) {
            HotspotService.toggle();
        }
    }
    hasMenu: true
}
