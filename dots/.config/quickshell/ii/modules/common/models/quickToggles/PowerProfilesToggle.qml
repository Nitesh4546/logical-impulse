import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

QuickToggleModel {
    name: Translation.tr("Power Profile")
    toggled: PowerProfiles.profile !== PowerProfile.Balanced
    icon: switch(PowerProfiles.profile) {
        case PowerProfile.PowerSaver: return "energy_savings_leaf"
        case PowerProfile.Balanced: return "airwave"
        case PowerProfile.Performance: return "local_fire_department"
        default: return "airwave"
    }
    statusText: switch(PowerProfiles.profile) {
        case PowerProfile.PowerSaver: return Translation.tr("Power Saver")
        case PowerProfile.Balanced: return Translation.tr("Balanced")
        case PowerProfile.Performance: return Translation.tr("Performance")
        default: return Translation.tr("Balanced")
    }
    
    mainAction: () => {
        let nextProfile = PowerProfile.Balanced
        let nextProfileStr = "balanced"

        if (PowerProfiles.hasPerformanceProfile) {
            switch(PowerProfiles.profile) {
                case PowerProfile.PowerSaver:
                    nextProfile = PowerProfile.Balanced
                    nextProfileStr = "balanced"
                    break
                case PowerProfile.Balanced:
                    nextProfile = PowerProfile.Performance
                    nextProfileStr = "performance"
                    break
                case PowerProfile.Performance:
                    nextProfile = PowerProfile.PowerSaver
                    nextProfileStr = "power-saver"
                    break
                default:
                    nextProfile = PowerProfile.Balanced
                    nextProfileStr = "balanced"
                    break
            }
        } else {
            if (PowerProfiles.profile === PowerProfile.Balanced) {
                nextProfile = PowerProfile.PowerSaver
                nextProfileStr = "power-saver"
            } else {
                nextProfile = PowerProfile.Balanced
                nextProfileStr = "balanced"
            }
        }

        try {
            PowerProfiles.profile = nextProfile
        } catch (e) {
            console.warn("Could not set PowerProfiles.profile directly:", e)
        }
        Quickshell.execDetached(["powerprofilesctl", "set", nextProfileStr])
    }
    tooltipText: Translation.tr("Click to cycle through power profiles")
}
