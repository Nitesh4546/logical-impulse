import QtQuick
import Quickshell
import Quickshell.Io
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

ContentPage {
    id: generalConfigRoot
    forceWidth: true

    property string selectedMonitorName: {
        if (HyprlandData.monitors && HyprlandData.monitors.length > 0) {
            const focused = HyprlandData.monitors.find(m => m.focused);
            return focused ? focused.name : HyprlandData.monitors[0].name;
        }
        return "eDP-1";
    }

    readonly property var currentMonitorData: {
        if (HyprlandData.monitors && HyprlandData.monitors.length > 0) {
            const found = HyprlandData.monitors.find(m => m.name === selectedMonitorName);
            if (found) return found;
            return HyprlandData.monitors[0];
        }
        return null;
    }

    readonly property int currentTransform: currentMonitorData?.transform ?? 0

    function applyRotation(monName, transformVal) {
        const mon = currentMonitorData;
        const scaleVal = (mon && mon.scale) ? mon.scale : 1;
        const isSwapped = (mon && mon.transform && (mon.transform % 2 === 1));
        const nativeW = isSwapped ? mon.height : (mon ? mon.width : 1920);
        const nativeH = isSwapped ? mon.width : (mon ? mon.height : 1080);
        const modeStr = (mon && mon.availableModes && mon.availableModes.length > 0) ? mon.availableModes[0] :
            ((mon && nativeW && nativeH) ? `${nativeW}x${nativeH}@${mon.refreshRate ? mon.refreshRate.toFixed(2) : 60}Hz` : "preferred");
        const posStr = (mon && mon.x !== undefined && mon.y !== undefined) ? `${mon.x}x${mon.y}` : "0x0";

        const keepMouse = Config.options?.input?.keepMouseUnaffected ?? true;
        const angleDeg = (transformVal % 4) * 90;
        const mouseRot = keepMouse ? ((360 - angleDeg) % 360) : 0;

        applyRotationProc.monName = monName;
        applyRotationProc.transform = transformVal;
        applyRotationProc.scale = scaleVal;
        applyRotationProc.mode = modeStr;
        applyRotationProc.position = posStr;
        applyRotationProc.mouseRotation = mouseRot;
        applyRotationProc.running = false;
        applyRotationProc.running = true;
    }

    function updateMouseRotation() {
        const keepMouse = Config.options?.input?.keepMouseUnaffected ?? true;
        const angleDeg = (currentTransform % 4) * 90;
        const mouseRot = keepMouse ? ((360 - angleDeg) % 360) : 0;
        Quickshell.execDetached(["bash", "-c", `hyprctl eval "hl.config({ input = { rotation = ${mouseRot} } })" 2>/dev/null`]);
    }

    function rotateLeft() {
        const base = currentTransform % 4;
        const flipped = currentTransform >= 4 ? 4 : 0;
        const next = (base + 3) % 4 + flipped;
        applyRotation(selectedMonitorName, next);
    }

    function rotateRight() {
        const base = currentTransform % 4;
        const flipped = currentTransform >= 4 ? 4 : 0;
        const next = (base + 1) % 4 + flipped;
        applyRotation(selectedMonitorName, next);
    }

    function flipHorizontal() {
        const next = currentTransform ^ 4;
        applyRotation(selectedMonitorName, next);
    }

    function resetOrientation() {
        applyRotation(selectedMonitorName, 0);
    }

    function setPresetAngle(val) {
        const flipped = currentTransform >= 4 ? 4 : 0;
        applyRotation(selectedMonitorName, val + flipped);
    }

    Process {
        id: applyRotationProc
        property string monName: ""
        property int transform: 0
        property real scale: 1
        property string mode: "preferred"
        property string position: "0x0"
        property int mouseRotation: 0
        command: [
            "bash", "-c",
            `hyprctl eval "hl.monitor({ output = '${applyRotationProc.monName}', mode = '${applyRotationProc.mode}', position = '${applyRotationProc.position}', scale = ${applyRotationProc.scale}, transform = ${applyRotationProc.transform} }); hl.config({ input = { rotation = ${applyRotationProc.mouseRotation} } })" 2>/dev/null; ` +
            `mkdir -p ~/.config/hypr/custom; ` +
            `grep -v 'output = "${applyRotationProc.monName}"' ~/.config/hypr/custom/variables.lua 2>/dev/null | grep -v 'input = { rotation' > ~/.config/hypr/custom/variables.lua.tmp || true; ` +
            `echo 'hl.monitor({ output = "${applyRotationProc.monName}", mode = "${applyRotationProc.mode}", position = "${applyRotationProc.position}", scale = ${applyRotationProc.scale}, transform = ${applyRotationProc.transform} })' >> ~/.config/hypr/custom/variables.lua.tmp; ` +
            `echo 'hl.config({ input = { rotation = ${applyRotationProc.mouseRotation} } })' >> ~/.config/hypr/custom/variables.lua.tmp; ` +
            `mv ~/.config/hypr/custom/variables.lua.tmp ~/.config/hypr/custom/variables.lua`
        ]
        onExited: {
            HyprlandData.updateMonitors();
        }
    }

    Process {
        id: translationProc
        property string locale: ""
        command: [Directories.aiTranslationScriptPath, translationProc.locale]
    }

    ContentSection {
        icon: "volume_up"
        title: Translation.tr("Audio")

        ConfigSwitch {
            buttonIcon: "hearing"
            text: Translation.tr("Earbang protection")
            checked: Config.options.audio.protection.enable
            onCheckedChanged: {
                Config.options.audio.protection.enable = checked;
            }
            StyledToolTip {
                text: Translation.tr("Prevents abrupt increments and restricts volume limit")
            }
        }
        ConfigRow {
            enabled: Config.options.audio.protection.enable
            ConfigSpinBox {
                icon: "arrow_warm_up"
                text: Translation.tr("Max allowed increase")
                value: Config.options.audio.protection.maxAllowedIncrease
                from: 0
                to: 100
                stepSize: 2
                onValueChanged: {
                    Config.options.audio.protection.maxAllowedIncrease = value;
                }
            }
            ConfigSpinBox {
                icon: "vertical_align_top"
                text: Translation.tr("Volume limit")
                value: Config.options.audio.protection.maxAllowed
                from: 0
                to: 154 // pavucontrol allows up to 153%
                stepSize: 2
                onValueChanged: {
                    Config.options.audio.protection.maxAllowed = value;
                }
            }
        }
    }

    ContentSection {
        icon: "battery_android_full"
        title: Translation.tr("Battery")

        ConfigRow {
            uniform: true
            ConfigSpinBox {
                icon: "warning"
                text: Translation.tr("Low warning")
                value: Config.options.battery.low
                from: 0
                to: 100
                stepSize: 5
                onValueChanged: {
                    Config.options.battery.low = value;
                }
            }
            ConfigSpinBox {
                icon: "dangerous"
                text: Translation.tr("Critical warning")
                value: Config.options.battery.critical
                from: 0
                to: 100
                stepSize: 5
                onValueChanged: {
                    Config.options.battery.critical = value;
                }
            }
        }
        ConfigRow {
            uniform: false
            Layout.fillWidth: false
            ConfigSwitch {
                buttonIcon: "pause"
                text: Translation.tr("Automatic suspend")
                checked: Config.options.battery.automaticSuspend
                onCheckedChanged: {
                    Config.options.battery.automaticSuspend = checked;
                }
                StyledToolTip {
                    text: Translation.tr("Automatically suspends the system when battery is low")
                }
            }
            ConfigSpinBox {
                enabled: Config.options.battery.automaticSuspend
                text: Translation.tr("at")
                value: Config.options.battery.suspend
                from: 0
                to: 100
                stepSize: 5
                onValueChanged: {
                    Config.options.battery.suspend = value;
                }
            }
        }
        ConfigRow {
            uniform: true
            ConfigSpinBox {
                icon: "charger"
                text: Translation.tr("Full warning")
                value: Config.options.battery.full
                from: 0
                to: 101
                stepSize: 5
                onValueChanged: {
                    Config.options.battery.full = value;
                }
            }
        }
    }

    ContentSection {
        icon: "screen_rotation"
        title: Translation.tr("Display Orientation")

        // Monitor Selector (when multiple monitors exist)
        ContentSubsection {
            visible: (HyprlandData.monitors?.length ?? 0) > 1
            title: Translation.tr("Target Display")
            tooltip: Translation.tr("Select the monitor to rotate or flip")

            StyledComboBox {
                id: monitorSelector
                buttonIcon: "desktop_windows"
                textRole: "displayName"
                model: (HyprlandData.monitors ?? []).map(m => {
                    return {
                        displayName: `${m.name} (${m.width}×${m.height}${m.description ? " - " + m.description : ""})`,
                        value: m.name
                    };
                })
                currentIndex: {
                    const idx = model.findIndex(item => item.value === generalConfigRoot.selectedMonitorName);
                    return idx !== -1 ? idx : 0;
                }
                onActivated: index => {
                    if (model[index]) generalConfigRoot.selectedMonitorName = model[index].value;
                }
            }
        }

        // Visual Preview Card & Photo-editor Controls
        ContentSubsection {
            title: Translation.tr("Screen Rotation")
            tooltip: Translation.tr("Rotate or flip the display output in real-time, just like in photo editing software")

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                // Visual Orientation Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 120
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer1
                    border.width: 1
                    border.color: Appearance.colors.colLayer0Border
                    clip: true

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 20

                        // Mini Interactive Monitor Preview
                        Item {
                            implicitWidth: 100
                            implicitHeight: 90
                            Layout.alignment: Qt.AlignVCenter

                            // Monitor Stand Base
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 36
                                height: 4
                                radius: 2
                                color: Appearance.colors.colSubtext
                                opacity: 0.5
                            }

                            // Monitor Neck
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 4
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 8
                                height: 12
                                color: Appearance.colors.colSubtext
                                opacity: 0.4
                            }

                            // Rotating Screen Bezel
                            Rectangle {
                                id: miniScreenBezel
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -6
                                width: (generalConfigRoot.currentTransform % 2 === 1) ? 46 : 68
                                height: (generalConfigRoot.currentTransform % 2 === 1) ? 68 : 46
                                radius: 6
                                color: Appearance.colors.colLayer2
                                border.width: 2
                                border.color: Appearance.colors.colPrimary
                                clip: true

                                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                                Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                                // Screen Display Contents
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    radius: 3
                                    color: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.15)

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 2
                                        MaterialSymbol {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: generalConfigRoot.currentTransform >= 4 ? "flip" : "wallpaper"
                                            iconSize: 16
                                            color: Appearance.colors.colPrimary
                                        }
                                        StyledText {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: `${(generalConfigRoot.currentTransform % 4) * 90}°`
                                            font.pixelSize: Appearance.font.pixelSize.smallest * 0.8
                                            font.weight: Font.Bold
                                            color: Appearance.colors.colPrimary
                                        }
                                    }
                                }
                            }
                        }

                        // Monitor Info & Status Description
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 4

                            RowLayout {
                                spacing: 8
                                StyledText {
                                    text: generalConfigRoot.selectedMonitorName
                                    font.pixelSize: Appearance.font.pixelSize.normal
                                    font.weight: Font.Bold
                                    color: Appearance.colors.colOnLayer1
                                }
                                Rectangle {
                                    implicitHeight: 20
                                    implicitWidth: resText.implicitWidth + 10
                                    radius: 10
                                    color: Appearance.colors.colLayer2
                                    StyledText {
                                        id: resText
                                        anchors.centerIn: parent
                                        text: generalConfigRoot.currentMonitorData ? `${generalConfigRoot.currentMonitorData.width}×${generalConfigRoot.currentMonitorData.height}` : "1920×1080"
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        color: Appearance.colors.colSubtext
                                    }
                                }
                            }

                            StyledText {
                                text: {
                                    const base = generalConfigRoot.currentTransform % 4;
                                    const isFlipped = generalConfigRoot.currentTransform >= 4;
                                    let desc = "";
                                    switch (base) {
                                        case 0: desc = Translation.tr("Standard Landscape (0°)"); break;
                                        case 1: desc = Translation.tr("Portrait / Clockwise (90°)"); break;
                                        case 2: desc = Translation.tr("Inverted Landscape (180°)"); break;
                                        case 3: desc = Translation.tr("Inverted Portrait (270°)"); break;
                                    }
                                    if (isFlipped) desc += " • " + Translation.tr("Flipped");
                                    return desc;
                                }
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colPrimary
                            }

                            StyledText {
                                text: Translation.tr("Instant transform applied directly to Wayland compositor")
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                color: Appearance.colors.colSubtext
                            }
                        }
                    }
                }

                // Photo-editor Action Buttons Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RippleButtonWithIcon {
                        Layout.fillWidth: true
                        materialIcon: "rotate_left"
                        mainText: Translation.tr("90° Left")
                        onClicked: generalConfigRoot.rotateLeft()
                    }

                    RippleButtonWithIcon {
                        Layout.fillWidth: true
                        materialIcon: "rotate_right"
                        mainText: Translation.tr("90° Right")
                        onClicked: generalConfigRoot.rotateRight()
                    }

                    RippleButtonWithIcon {
                        Layout.fillWidth: true
                        materialIcon: "flip"
                        mainText: Translation.tr("Flip")
                        onClicked: generalConfigRoot.flipHorizontal()
                    }

                    RippleButtonWithIcon {
                        Layout.fillWidth: true
                        materialIcon: "restart_alt"
                        mainText: Translation.tr("Reset 0°")
                        onClicked: generalConfigRoot.resetOrientation()
                    }
                }

                // Quick Preset Angle Buttons
                ConfigSelectionArray {
                    currentValue: generalConfigRoot.currentTransform % 4
                    onSelected: newValue => {
                        generalConfigRoot.setPresetAngle(newValue);
                    }
                    options: [
                        {
                            displayName: Translation.tr("0° Standard"),
                            icon: "stay_current_landscape",
                            value: 0
                        },
                        {
                            displayName: Translation.tr("90° Portrait"),
                            icon: "stay_current_portrait",
                            value: 1
                        },
                        {
                            displayName: Translation.tr("180° Inverted"),
                            icon: "screen_rotation",
                            value: 2
                        },
                        {
                            displayName: Translation.tr("270° Portrait"),
                            icon: "stay_current_portrait",
                            value: 3
                        }
                    ]
                }

                ConfigSwitch {
                    buttonIcon: "mouse"
                    text: Translation.tr("Keep mouse movement unaffected by rotation")
                    checked: Config.options?.input?.keepMouseUnaffected ?? true
                    onCheckedChanged: {
                        if (Config.options?.input) {
                            Config.options.input.keepMouseUnaffected = checked;
                            generalConfigRoot.updateMouseRotation();
                        }
                    }
                    StyledToolTip {
                        text: Translation.tr("Maintains natural mouse movement (pushing mouse up moves cursor up) regardless of display orientation")
                    }
                }
            }
        }

        // Wallpaper Handling with Rotation
        ContentSubsection {
            title: Translation.tr("Wallpaper Orientation")
            tooltip: Translation.tr("Control how the wallpaper adapts or rotates when the display orientation changes")

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                ConfigSwitch {
                    buttonIcon: "sync"
                    text: Translation.tr("Auto-rotate wallpaper with display")
                    checked: Config.options.background.autoRotateWithScreen ?? false
                    onCheckedChanged: {
                        Config.options.background.autoRotateWithScreen = checked;
                    }
                    StyledToolTip {
                        text: Translation.tr("Automatically matches wallpaper orientation to the display transform")
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RippleButtonWithIcon {
                        Layout.fillWidth: true
                        materialIcon: "rotate_left"
                        mainText: Translation.tr("90° Left")
                        onClicked: {
                            const cur = Config.options.background.wallpaperRotation ?? 0;
                            Config.options.background.wallpaperRotation = (cur + 270) % 360;
                        }
                    }

                    RippleButtonWithIcon {
                        Layout.fillWidth: true
                        materialIcon: "rotate_right"
                        mainText: Translation.tr("90° Right")
                        onClicked: {
                            const cur = Config.options.background.wallpaperRotation ?? 0;
                            Config.options.background.wallpaperRotation = (cur + 90) % 360;
                        }
                    }

                    RippleButtonWithIcon {
                        Layout.fillWidth: true
                        materialIcon: "restart_alt"
                        mainText: Translation.tr("Reset 0°")
                        onClicked: {
                            Config.options.background.wallpaperRotation = 0;
                        }
                    }
                }

                ConfigSelectionArray {
                    currentValue: Config.options.background.wallpaperRotation ?? 0
                    onSelected: newValue => {
                        Config.options.background.wallpaperRotation = newValue;
                    }
                    options: [
                        {
                            displayName: Translation.tr("0° Standard"),
                            icon: "wallpaper",
                            value: 0
                        },
                        {
                            displayName: Translation.tr("90°"),
                            icon: "rotate_90_degrees_cw",
                            value: 90
                        },
                        {
                            displayName: Translation.tr("180°"),
                            icon: "screen_rotation",
                            value: 180
                        },
                        {
                            displayName: Translation.tr("270°"),
                            icon: "rotate_90_degrees_ccw",
                            value: 270
                        }
                    ]
                }
            }
        }
    }

    ContentSection {
        icon: "language"
        title: Translation.tr("Language")

        ContentSubsection {
            title: Translation.tr("Interface Language")
            tooltip: Translation.tr("Select the language for the user interface.\n\"Auto\" will use your system's locale.")

            StyledComboBox {
                id: languageSelector
                buttonIcon: "language"
                textRole: "displayName"

                model: [
                    {
                        displayName: Translation.tr("Auto (System)"),
                        value: "auto"
                    },
                    ...Translation.allAvailableLanguages.map(lang => {
                        return {
                            displayName: lang,
                            value: lang
                        };
                    })]

                currentIndex: {
                    const index = model.findIndex(item => item.value === Config.options.language.ui);
                    return index !== -1 ? index : 0;
                }

                onActivated: index => {
                    Config.options.language.ui = model[index].value;
                }
            }
        }
        ContentSubsection {
            title: Translation.tr("Generate translation with Gemini")
            tooltip: Translation.tr("You'll need to enter your Gemini API key first.\nType /key on the sidebar for instructions.")

            ConfigRow {
                MaterialTextArea {
                    id: localeInput
                    Layout.fillWidth: true
                    placeholderText: Translation.tr("Locale code, e.g. fr_FR, de_DE, zh_CN...")
                    text: Config.options.language.ui === "auto" ? Qt.locale().name : Config.options.language.ui
                }
                RippleButtonWithIcon {
                    id: generateTranslationBtn
                    Layout.fillHeight: true
                    nerdIcon: ""
                    enabled: !translationProc.running || (translationProc.locale !== localeInput.text.trim())
                    mainText: enabled ? Translation.tr("Generate\nTypically takes 2 minutes") : Translation.tr("Generating...\nDon't close this window!")
                    onClicked: {
                        translationProc.locale = localeInput.text.trim();
                        translationProc.running = false;
                        translationProc.running = true;
                    }
                }
            }
        }
    }

    ContentSection {
        icon: "rule"
        title: Translation.tr("Policies")

        ConfigRow {

            // AI policy
            ColumnLayout {
                ContentSubsectionLabel {
                    text: Translation.tr("AI")
                }

                ConfigSelectionArray {
                    currentValue: Config.options.policies.ai
                    onSelected: newValue => {
                        Config.options.policies.ai = newValue;
                    }
                    options: [
                        {
                            displayName: Translation.tr("No"),
                            icon: "close",
                            value: 0
                        },
                        {
                            displayName: Translation.tr("Yes"),
                            icon: "check",
                            value: 1
                        },
                        {
                            displayName: Translation.tr("Local only"),
                            icon: "sync_saved_locally",
                            value: 2
                        }
                    ]
                }
            }

            // Learning Paths policy
            ColumnLayout {
                ContentSubsectionLabel {
                    text: Translation.tr("Learning paths")
                }

                ConfigSelectionArray {
                    currentValue: Config.options.policies.learningPaths
                    onSelected: newValue => {
                        Config.options.policies.learningPaths = newValue;
                        if (newValue === 0) {
                            GlobalStates.learningPathsOpen = false;
                        }
                    }
                    options: [
                        {
                            displayName: Translation.tr("No"),
                            icon: "close",
                            value: 0
                        },
                        {
                            displayName: Translation.tr("Yes"),
                            icon: "check",
                            value: 1
                        }
                    ]
                }
            }

        }
    }

    ContentSection {
        icon: "notification_sound"
        title: Translation.tr("Sounds")
        ConfigRow {
            uniform: true
            ConfigSwitch {
                buttonIcon: "battery_android_full"
                text: Translation.tr("Battery")
                checked: Config.options.sounds.battery
                onCheckedChanged: {
                    Config.options.sounds.battery = checked;
                }
            }
            ConfigSwitch {
                buttonIcon: "av_timer"
                text: Translation.tr("Pomodoro")
                checked: Config.options.sounds.pomodoro
                onCheckedChanged: {
                    Config.options.sounds.pomodoro = checked;
                }
            }
        }
    }

    ContentSection {
        icon: "nest_clock_farsight_analog"
        title: Translation.tr("Time")

        ConfigSwitch {
            buttonIcon: "pace"
            text: Translation.tr("Second precision")
            checked: Config.options.time.secondPrecision
            onCheckedChanged: {
                Config.options.time.secondPrecision = checked;
            }
            StyledToolTip {
                text: Translation.tr("Enable if you want clocks to show seconds accurately")
            }
        }

        ContentSubsection {
            title: Translation.tr("Format")
            tooltip: ""

            ConfigSelectionArray {
                currentValue: Config.options.time.format
                onSelected: newValue => {
                    if (newValue === "hh:mm") {
                        Quickshell.execDetached(["bash", "-c", `sed -i 's/\\TIME12\\b/TIME/' '${FileUtils.trimFileProtocol(Directories.config)}/hypr/hyprlock.conf'`]);
                    } else {
                        Quickshell.execDetached(["bash", "-c", `sed -i 's/\\TIME\\b/TIME12/' '${FileUtils.trimFileProtocol(Directories.config)}/hypr/hyprlock.conf'`]);
                    }

                    Config.options.time.format = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("24h"),
                        value: "hh:mm"
                    },
                    {
                        displayName: Translation.tr("12h am/pm"),
                        value: "h:mm ap"
                    },
                    {
                        displayName: Translation.tr("12h AM/PM"),
                        value: "h:mm AP"
                    },
                ]
            }
        }
    }

    ContentSection {
        icon: "bedtime"
        title: Translation.tr("Power & idle")

        ConfigRow {
            uniform: true
            ConfigSwitch {
                buttonIcon: "schedule"
                text: Translation.tr("Enable idle actions")
                checked: Config.options?.idle?.enable ?? true
                onCheckedChanged: Config.options.idle.enable = checked
                StyledToolTip {
                    text: Translation.tr("Automatically lock, turn off screen, or sleep when unattended (via hypridle).")
                }
            }
            ConfigSwitch {
                buttonIcon: "battery_charging_full"
                text: Translation.tr("Separate battery & plugged in")
                enabled: Config.options?.idle?.enable ?? true
                checked: Config.options?.idle?.separateBatteryAC ?? true
                onCheckedChanged: Config.options.idle.separateBatteryAC = checked
            }
        }

        ColumnLayout {
            visible: Config.options?.idle?.enable ?? true
            spacing: 8

            // On battery profile (shown when separateBatteryAC is ON)
            ContentSubsection {
                visible: Config.options?.idle?.separateBatteryAC ?? true
                title: Translation.tr("On battery (0 = never)")

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    ConfigRow {
                        uniform: true
                        ConfigSpinBox {
                            icon: "lock"
                            text: Translation.tr("Lock (min)")
                            value: Config.options?.idle?.battery?.lockMin ?? 5
                            from: 0
                            to: 120
                            stepSize: 1
                            onValueChanged: Config.options.idle.battery.lockMin = value
                        }
                        ConfigSpinBox {
                            icon: "monitor"
                            text: Translation.tr("Screen off (min)")
                            value: Config.options?.idle?.battery?.screenOffMin ?? 7
                            from: 0
                            to: 120
                            stepSize: 1
                            onValueChanged: Config.options.idle.battery.screenOffMin = value
                        }
                    }
                    ConfigSpinBox {
                        icon: "bedtime"
                        text: Translation.tr("Sleep (min)")
                        value: Config.options?.idle?.battery?.sleepMin ?? 15
                        from: 0
                        to: 180
                        stepSize: 1
                        onValueChanged: Config.options.idle.battery.sleepMin = value
                    }
                }
            }

            // Plugged in (or shared) profile
            ContentSubsection {
                title: (Config.options?.idle?.separateBatteryAC ?? true)
                    ? Translation.tr("Plugged in (0 = never)")
                    : Translation.tr("Timeouts (0 = never)")

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    ConfigRow {
                        uniform: true
                        ConfigSpinBox {
                            icon: "lock"
                            text: Translation.tr("Lock (min)")
                            value: Config.options?.idle?.ac?.lockMin ?? 10
                            from: 0
                            to: 120
                            stepSize: 1
                            onValueChanged: Config.options.idle.ac.lockMin = value
                        }
                        ConfigSpinBox {
                            icon: "monitor"
                            text: Translation.tr("Screen off (min)")
                            value: Config.options?.idle?.ac?.screenOffMin ?? 15
                            from: 0
                            to: 120
                            stepSize: 1
                            onValueChanged: Config.options.idle.ac.screenOffMin = value
                        }
                    }
                    ConfigSpinBox {
                        icon: "bedtime"
                        text: Translation.tr("Sleep (min)")
                        value: Config.options?.idle?.ac?.sleepMin ?? 30
                        from: 0
                        to: 180
                        stepSize: 1
                        onValueChanged: Config.options.idle.ac.sleepMin = value
                    }
                }
            }

            ConfigRow {
                uniform: true
                ConfigSwitch {
                    buttonIcon: "lock_clock"
                    text: Translation.tr("Lock before sleep")
                    checked: Config.options?.idle?.lockBeforeSleep ?? true
                    onCheckedChanged: Config.options.idle.lockBeforeSleep = checked
                }
                ConfigSwitch {
                    buttonIcon: "play_circle"
                    text: Translation.tr("Respect media inhibitors")
                    checked: Config.options?.idle?.respectInhibitors ?? true
                    onCheckedChanged: Config.options.idle.respectInhibitors = checked
                }
            }

            ConfigSwitch {
                buttonIcon: "brightness_low"
                text: Translation.tr("Dim screen 30s before lock")
                checked: Config.options?.idle?.dimBeforeLock ?? false
                onCheckedChanged: Config.options.idle.dimBeforeLock = checked
            }

            StyledText {
                text: Translation.tr("Active profile: %1 · Changes apply automatically to hypridle")
                    .arg((Battery.available && !Battery.isPluggedIn) ? Translation.tr("Battery") : Translation.tr("Plugged in"))
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
            }
        }
    }

    ContentSection {
        icon: "work_alert"
        title: Translation.tr("Work safety")

        ConfigSwitch {
            buttonIcon: "assignment"
            text: Translation.tr("Hide clipboard images copied from sussy sources")
            checked: Config.options.workSafety.enable.clipboard
            onCheckedChanged: {
                Config.options.workSafety.enable.clipboard = checked;
            }
        }
        ConfigSwitch {
            buttonIcon: "wallpaper"
            text: Translation.tr("Hide sussy wallpapers")
            checked: Config.options.workSafety.enable.wallpaper
            onCheckedChanged: {
                Config.options.workSafety.enable.wallpaper = checked;
            }
        }
    }
}
