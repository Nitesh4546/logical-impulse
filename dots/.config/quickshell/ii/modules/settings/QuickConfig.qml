import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

ContentPage {
    forceWidth: true

    Process {
        id: randomWallProc
        property string status: ""
        property string scriptPath: `${Directories.scriptPath}/colors/random/random_konachan_wall.sh`
        command: ["bash", "-c", FileUtils.trimFileProtocol(randomWallProc.scriptPath)]
        stdout: SplitParser {
            onRead: data => {
                randomWallProc.status = data.trim();
            }
        }
    }

    Process {
        id: pickLightWallProc
        command: [
            "bash", "-c",
            `if command -v kdialog &>/dev/null; then
                kdialog --geometry 900x600 --getopenfilename "$(xdg-user-dir PICTURES 2>/dev/null || echo $HOME/Pictures)" "*.png *.jpg *.jpeg *.webp *.avif *.gif *.bmp|Image Files" --title "Select Light Theme Wallpaper"
            elif command -v zenity &>/dev/null; then
                zenity --file-selection --title="Select Light Theme Wallpaper" --file-filter="Images | *.png *.jpg *.jpeg *.webp *.avif *.gif *.bmp"
            fi`
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const selected = text.trim();
                if (selected.length > 0) {
                    Config.options.appearance.autoTheme.lightWallpaper = selected;
                }
            }
        }
    }

    Process {
        id: pickDarkWallProc
        command: [
            "bash", "-c",
            `if command -v kdialog &>/dev/null; then
                kdialog --geometry 900x600 --getopenfilename "$(xdg-user-dir PICTURES 2>/dev/null || echo $HOME/Pictures)" "*.png *.jpg *.jpeg *.webp *.avif *.gif *.bmp|Image Files" --title "Select Dark Theme Wallpaper"
            elif command -v zenity &>/dev/null; then
                zenity --file-selection --title="Select Dark Theme Wallpaper" --file-filter="Images | *.png *.jpg *.jpeg *.webp *.avif *.gif *.bmp"
            fi`
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const selected = text.trim();
                if (selected.length > 0) {
                    Config.options.appearance.autoTheme.darkWallpaper = selected;
                }
            }
        }
    }

    component ThemePreferenceButton: RippleButton {
        id: themePreferenceButton
        required property string mode // "light", "dark", "auto"
        readonly property bool isAuto: mode === "auto"
        readonly property bool isDark: mode === "dark"
        readonly property bool isLight: mode === "light"

        readonly property bool isToggled: {
            if (isAuto) {
                return Config.options.appearance.autoTheme.enable;
            } else if (isDark) {
                return !Config.options.appearance.autoTheme.enable && Appearance.m3colors.darkmode;
            } else {
                return !Config.options.appearance.autoTheme.enable && !Appearance.m3colors.darkmode;
            }
        }
        toggled: isToggled

        property color colText: toggled ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
        padding: 5
        Layout.fillWidth: true
        colBackground: Appearance.colors.colLayer2
        onClicked: {
            if (isAuto) {
                Config.options.appearance.autoTheme.enable = true;
                MaterialThemeLoader.checkSchedule(true);
            } else {
                Config.options.appearance.autoTheme.enable = false;
                MaterialThemeLoader.setMode(isDark);
            }
        }
        contentItem: Item {
            anchors.centerIn: parent
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 0
                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    iconSize: 30
                    text: {
                        if (themePreferenceButton.isAuto) return "brightness_auto";
                        return themePreferenceButton.isDark ? "dark_mode" : "light_mode";
                    }
                    color: themePreferenceButton.colText
                }
                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: {
                        if (themePreferenceButton.isAuto) return Translation.tr("Auto");
                        return themePreferenceButton.isDark ? Translation.tr("Dark") : Translation.tr("Light");
                    }
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: themePreferenceButton.colText
                }
            }
        }
    }

    // Wallpaper selection
    ContentSection {
        icon: "format_paint"
        title: Translation.tr("Wallpaper & Colors")
        Layout.fillWidth: true

        RowLayout {
            Layout.fillWidth: true

            Item {
                implicitWidth: 340
                implicitHeight: 200
                
                StyledImage {
                    id: wallpaperPreview
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: Config.options.background.wallpaperPath
                    cache: false
                    layer.enabled: true
                    layer.effect: OpacityMask {
                        maskSource: Rectangle {
                            width: 360
                            height: 200
                            radius: Appearance.rounding.normal
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                RippleButtonWithIcon {
                    Layout.fillWidth: true
                    materialIcon: "wallpaper"
                    StyledToolTip {
                        text: Translation.tr("Pick wallpaper image on your system")
                    }
                    onClicked: {
                        Quickshell.execDetached(`${Directories.wallpaperSwitchScriptPath}`);
                    }
                    mainContentComponent: Component {
                        RowLayout {
                            spacing: 10
                            StyledText {
                                font.pixelSize: Appearance.font.pixelSize.small
                                text: Translation.tr("Choose file")
                                color: Appearance.colors.colOnSecondaryContainer
                            }
                            RowLayout {
                                spacing: 3
                                KeyboardKey {
                                    key: "Ctrl"
                                }
                                KeyboardKey {
                                    key: Config.options.cheatsheet.superKey ?? "󰖳"
                                }
                                StyledText {
                                    Layout.alignment: Qt.AlignVCenter
                                    text: "+"
                                }
                                KeyboardKey {
                                    key: "T"
                                }
                            }
                        }
                    }
                }

                RippleButtonWithIcon {
                    Layout.fillWidth: true
                    materialIcon: "wallpaper"
                    mainText: Translation.tr("Default")
                    StyledToolTip {
                        text: Translation.tr("Use the default wallpaper that changes automatically with light/dark theme")
                    }
                    onClicked: {
                        const isDark = Appearance.m3colors.darkmode;
                        const target = isDark ? FirstRunExperience.defaultDarkWallpaperPath : FirstRunExperience.defaultLightWallpaperPath;
                        Quickshell.execDetached([Directories.wallpaperSwitchScriptPath, "--mode", isDark ? "dark" : "light", "--image", target]);
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.fillWidth: true
                    Layout.preferredHeight: 96
                    uniformCellSizes: true

                    ThemePreferenceButton {
                        Layout.fillHeight: true
                        mode: "light"
                    }
                    ThemePreferenceButton {
                        Layout.fillHeight: true
                        mode: "dark"
                    }
                    ThemePreferenceButton {
                        Layout.fillHeight: true
                        mode: "auto"
                    }
                }
            }
        }

        ConfigSelectionArray {
            currentValue: Config.options.appearance.palette.type
            onSelected: newValue => {
                Config.options.appearance.palette.type = newValue;
                Quickshell.execDetached(["bash", "-c", `${Directories.wallpaperSwitchScriptPath} --noswitch`]);
            }
            options: [
                {
                    "value": "auto",
                    "displayName": Translation.tr("Auto")
                },
                {
                    "value": "scheme-content",
                    "displayName": Translation.tr("Content")
                },
                {
                    "value": "scheme-expressive",
                    "displayName": Translation.tr("Expressive")
                },
                {
                    "value": "scheme-fidelity",
                    "displayName": Translation.tr("Fidelity")
                },
                {
                    "value": "scheme-fruit-salad",
                    "displayName": Translation.tr("Fruit Salad")
                },
                {
                    "value": "scheme-monochrome",
                    "displayName": Translation.tr("Monochrome")
                },
                {
                    "value": "scheme-neutral",
                    "displayName": Translation.tr("Neutral")
                },
                {
                    "value": "scheme-rainbow",
                    "displayName": Translation.tr("Rainbow")
                },
                {
                    "value": "scheme-tonal-spot",
                    "displayName": Translation.tr("Tonal Spot")
                }
            ]
        }

        ContentSubsection {
            title: Translation.tr("Wallpaper Transition")

            ConfigSelectionArray {
                currentValue: Config.options.background.transition.type
                onSelected: newValue => {
                    Config.options.background.transition.type = newValue;
                }
                options: [
                    { displayName: Translation.tr("None"), icon: "block", value: "none" },
                    { displayName: Translation.tr("Fade"), icon: "blur_on", value: "fade" },
                    { displayName: Translation.tr("Wipe"), icon: "view_column", value: "wipe" },
                    { displayName: Translation.tr("Zoom"), icon: "zoom_in", value: "zoom" },
                    { displayName: Translation.tr("Circle Reveal"), icon: "adjust", value: "circle" }
                ]
            }

            ConfigSpinBox {
                icon: "timer"
                text: Translation.tr("Transition duration (ms)")
                value: Config.options.background.transition.duration
                from: 100
                to: 3000
                stepSize: 50
                onValueChanged: {
                    Config.options.background.transition.duration = value;
                }
            }
        }

        ConfigSwitch {
            buttonIcon: "ev_shadow"
            text: Translation.tr("Transparency")
            checked: Config.options.appearance.transparency.enable
            onCheckedChanged: {
                Config.options.appearance.transparency.enable = checked;
            }
        }

        ContentSubsection {
            title: Translation.tr("Theme Wallpapers")
            Layout.fillWidth: true

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                ConfigSwitch {
                    buttonIcon: "wallpaper"
                    text: Translation.tr("Use separate wallpapers for light and dark themes")
                    checked: Config.options.appearance.autoTheme.themeWallpapers
                    onCheckedChanged: {
                        Config.options.appearance.autoTheme.themeWallpapers = checked;
                    }
                }

                ColumnLayout {
                    visible: Config.options.appearance.autoTheme.themeWallpapers
                    Layout.fillWidth: true
                    spacing: 10

                    // Light wallpaper card
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: lightCardLayout.implicitHeight + 20
                        radius: Appearance.rounding.normal
                        color: Appearance.colors.colLayer1

                    RowLayout {
                        id: lightCardLayout
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 14

                        // Wallpaper preview
                        Rectangle {
                            implicitWidth: 160
                            implicitHeight: 96
                            radius: Appearance.rounding.small
                            color: Appearance.colors.colLayer2
                            clip: true

                            StyledImage {
                                anchors.fill: parent
                                source: Config.options.appearance.autoTheme.lightWallpaper
                                fillMode: Image.PreserveAspectCrop
                                visible: Config.options.appearance.autoTheme.lightWallpaper !== ""
                            }

                            ColumnLayout {
                                anchors.centerIn: parent
                                visible: Config.options.appearance.autoTheme.lightWallpaper === ""
                                spacing: 4

                                MaterialSymbol {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "light_mode"
                                    color: Appearance.colors.colSubtext
                                    iconSize: 26
                                }
                                StyledText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: Translation.tr("Default")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colSubtext
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    pickLightWallProc.running = false;
                                    pickLightWallProc.running = true;
                                }
                            }
                        }

                        // Details & controls
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                spacing: 6
                                MaterialSymbol {
                                    text: "light_mode"
                                    iconSize: 20
                                    color: Appearance.colors.colPrimary
                                }
                                StyledText {
                                    text: Translation.tr("Light Theme Wallpaper")
                                    font.pixelSize: Appearance.font.pixelSize.normal
                                    font.bold: true
                                    color: Appearance.colors.colOnLayer1
                                }
                                StyledText {
                                    text: Config.options.appearance.autoTheme.lightWallpaper !== "" ? Translation.tr("• Custom") : Translation.tr("• Uses desktop wallpaper")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colSubtext
                                }
                            }

                            RowLayout {
                                spacing: 8

                                BrowseButton {
                                    materialIcon: "wallpaper"
                                    onClicked: {
                                        pickLightWallProc.running = false;
                                        pickLightWallProc.running = true;
                                    }
                                }

                                RippleButtonWithIcon {
                                    materialIcon: "wallpaper"
                                    mainText: Translation.tr("Use current")
                                    StyledToolTip {
                                        text: Translation.tr("Set currently active wallpaper for light theme")
                                    }
                                    onClicked: {
                                        Config.options.appearance.autoTheme.lightWallpaper = Config.options.background.wallpaperPath;
                                    }
                                }

                                RippleButtonWithIcon {
                                    visible: Config.options.appearance.autoTheme.lightWallpaper !== ""
                                    materialIcon: "check"
                                    mainText: Translation.tr("Apply")
                                    StyledToolTip {
                                        text: Translation.tr("Apply light theme with this wallpaper")
                                    }
                                    onClicked: {
                                        MaterialThemeLoader.setMode(false);
                                    }
                                }

                                RippleButtonWithIcon {
                                    visible: Config.options.appearance.autoTheme.lightWallpaper !== ""
                                    materialIcon: "close"
                                    mainText: Translation.tr("Clear")
                                    StyledToolTip {
                                        text: Translation.tr("Reset to default (uses current wallpaper)")
                                    }
                                    onClicked: {
                                        Config.options.appearance.autoTheme.lightWallpaper = "";
                                    }
                                }
                            }
                        }
                    }
                }

                // Dark wallpaper card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: darkCardLayout.implicitHeight + 20
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer1

                    RowLayout {
                        id: darkCardLayout
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 14

                        // Wallpaper preview
                        Rectangle {
                            implicitWidth: 160
                            implicitHeight: 96
                            radius: Appearance.rounding.small
                            color: Appearance.colors.colLayer2
                            clip: true

                            StyledImage {
                                anchors.fill: parent
                                source: Config.options.appearance.autoTheme.darkWallpaper
                                fillMode: Image.PreserveAspectCrop
                                visible: Config.options.appearance.autoTheme.darkWallpaper !== ""
                            }

                            ColumnLayout {
                                anchors.centerIn: parent
                                visible: Config.options.appearance.autoTheme.darkWallpaper === ""
                                spacing: 4

                                MaterialSymbol {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "dark_mode"
                                    color: Appearance.colors.colSubtext
                                    iconSize: 26
                                }
                                StyledText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: Translation.tr("Default")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colSubtext
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    pickDarkWallProc.running = false;
                                    pickDarkWallProc.running = true;
                                }
                            }
                        }

                        // Details & controls
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                spacing: 6
                                MaterialSymbol {
                                    text: "dark_mode"
                                    iconSize: 20
                                    color: Appearance.colors.colPrimary
                                }
                                StyledText {
                                    text: Translation.tr("Dark Theme Wallpaper")
                                    font.pixelSize: Appearance.font.pixelSize.normal
                                    font.bold: true
                                    color: Appearance.colors.colOnLayer1
                                }
                                StyledText {
                                    text: Config.options.appearance.autoTheme.darkWallpaper !== "" ? Translation.tr("• Custom") : Translation.tr("• Uses desktop wallpaper")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colSubtext
                                }
                            }

                            RowLayout {
                                spacing: 8

                                BrowseButton {
                                    materialIcon: "wallpaper"
                                    onClicked: {
                                        pickDarkWallProc.running = false;
                                        pickDarkWallProc.running = true;
                                    }
                                }

                                RippleButtonWithIcon {
                                    materialIcon: "wallpaper"
                                    mainText: Translation.tr("Use current")
                                    StyledToolTip {
                                        text: Translation.tr("Set currently active wallpaper for dark theme")
                                    }
                                    onClicked: {
                                        Config.options.appearance.autoTheme.darkWallpaper = Config.options.background.wallpaperPath;
                                    }
                                }

                                RippleButtonWithIcon {
                                    visible: Config.options.appearance.autoTheme.darkWallpaper !== ""
                                    materialIcon: "check"
                                    mainText: Translation.tr("Apply")
                                    StyledToolTip {
                                        text: Translation.tr("Apply dark theme with this wallpaper")
                                    }
                                    onClicked: {
                                        MaterialThemeLoader.setMode(true);
                                    }
                                }

                                RippleButtonWithIcon {
                                    visible: Config.options.appearance.autoTheme.darkWallpaper !== ""
                                    materialIcon: "close"
                                    mainText: Translation.tr("Clear")
                                    StyledToolTip {
                                        text: Translation.tr("Reset to default (uses current wallpaper)")
                                    }
                                    onClicked: {
                                        Config.options.appearance.autoTheme.darkWallpaper = "";
                                    }
                                }
                            }
                        }
                    }
                }
                }
            }
        }

        ContentSubsection {
            visible: Config.options.appearance.autoTheme.enable
            title: Translation.tr("Auto Theme Schedule")
            Layout.fillWidth: true

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                // Light mode time row
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: lightTimeRow.implicitHeight + 16
                    color: Appearance.colors.colLayer1
                    radius: Appearance.rounding.normal

                    RowLayout {
                        id: lightTimeRow
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        MaterialSymbol {
                            text: "light_mode"
                            iconSize: 22
                            color: Appearance.colors.colPrimary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: Translation.tr("Switch to Light theme at")
                            font.pixelSize: Appearance.font.pixelSize.normal
                            color: Appearance.colors.colOnLayer1
                        }

                        StyledSpinBox {
                            from: 1
                            to: 12
                            stepSize: 1
                            value: {
                                const h24 = Config.options.appearance.autoTheme.lightHour ?? 7;
                                const h12 = h24 % 12;
                                return h12 === 0 ? 12 : h12;
                            }
                            onValueChanged: {
                                const isPm = (Config.options.appearance.autoTheme.lightHour ?? 7) >= 12;
                                const newH24 = isPm ? (value === 12 ? 12 : value + 12) : (value === 12 ? 0 : value);
                                Config.options.appearance.autoTheme.lightHour = newH24;
                            }
                        }

                        StyledText {
                            text: ":"
                            font.bold: true
                            font.pixelSize: Appearance.font.pixelSize.normal
                            color: Appearance.colors.colOnLayer1
                        }

                        StyledSpinBox {
                            from: 0
                            to: 59
                            stepSize: 1
                            value: Config.options.appearance.autoTheme.lightMinute ?? 0
                            onValueChanged: {
                                Config.options.appearance.autoTheme.lightMinute = value;
                            }
                        }

                        ConfigSelectionArray {
                            currentValue: (Config.options.appearance.autoTheme.lightHour ?? 7) >= 12 ? "PM" : "AM"
                            options: [
                                { "displayName": "AM", "value": "AM" },
                                { "displayName": "PM", "value": "PM" }
                            ]
                            onSelected: val => {
                                const currentH24 = Config.options.appearance.autoTheme.lightHour ?? 7;
                                const h12 = currentH24 % 12;
                                const baseH12 = h12 === 0 ? 12 : h12;
                                const isPm = (val === "PM");
                                const newH24 = isPm ? (baseH12 === 12 ? 12 : baseH12 + 12) : (baseH12 === 12 ? 0 : baseH12);
                                Config.options.appearance.autoTheme.lightHour = newH24;
                            }
                        }
                    }
                }

                // Dark mode time row
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: darkTimeRow.implicitHeight + 16
                    color: Appearance.colors.colLayer1
                    radius: Appearance.rounding.normal

                    RowLayout {
                        id: darkTimeRow
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        MaterialSymbol {
                            text: "dark_mode"
                            iconSize: 22
                            color: Appearance.colors.colPrimary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: Translation.tr("Switch to Dark theme at")
                            font.pixelSize: Appearance.font.pixelSize.normal
                            color: Appearance.colors.colOnLayer1
                        }

                        StyledSpinBox {
                            from: 1
                            to: 12
                            stepSize: 1
                            value: {
                                const h24 = Config.options.appearance.autoTheme.darkHour ?? 19;
                                const h12 = h24 % 12;
                                return h12 === 0 ? 12 : h12;
                            }
                            onValueChanged: {
                                const isPm = (Config.options.appearance.autoTheme.darkHour ?? 19) >= 12;
                                const newH24 = isPm ? (value === 12 ? 12 : value + 12) : (value === 12 ? 0 : value);
                                Config.options.appearance.autoTheme.darkHour = newH24;
                            }
                        }

                        StyledText {
                            text: ":"
                            font.bold: true
                            font.pixelSize: Appearance.font.pixelSize.normal
                            color: Appearance.colors.colOnLayer1
                        }

                        StyledSpinBox {
                            from: 0
                            to: 59
                            stepSize: 1
                            value: Config.options.appearance.autoTheme.darkMinute ?? 0
                            onValueChanged: {
                                Config.options.appearance.autoTheme.darkMinute = value;
                            }
                        }

                        ConfigSelectionArray {
                            currentValue: (Config.options.appearance.autoTheme.darkHour ?? 19) >= 12 ? "PM" : "AM"
                            options: [
                                { "displayName": "AM", "value": "AM" },
                                { "displayName": "PM", "value": "PM" }
                            ]
                            onSelected: val => {
                                const currentH24 = Config.options.appearance.autoTheme.darkHour ?? 19;
                                const h12 = currentH24 % 12;
                                const baseH12 = h12 === 0 ? 12 : h12;
                                const isPm = (val === "PM");
                                const newH24 = isPm ? (baseH12 === 12 ? 12 : baseH12 + 12) : (baseH12 === 12 ? 0 : baseH12);
                                Config.options.appearance.autoTheme.darkHour = newH24;
                            }
                        }
                    }
                }
            }
        }
    }

    ContentSection {
        icon: "sync_alt"
        title: Translation.tr("Parallax")

        ConfigSwitch {
            buttonIcon: "unfold_more_double"
            text: Translation.tr("Vertical")
            checked: Config.options.background.parallax.vertical
            onCheckedChanged: {
                Config.options.background.parallax.vertical = checked;
            }
        }

        ConfigRow {
            uniform: true
            ConfigSwitch {
                buttonIcon: "counter_1"
                text: Translation.tr("Depends on workspace")
                checked: Config.options.background.parallax.enableWorkspace
                onCheckedChanged: {
                    Config.options.background.parallax.enableWorkspace = checked;
                }
            }
            ConfigSwitch {
                buttonIcon: "side_navigation"
                text: Translation.tr("Depends on sidebars")
                checked: Config.options.background.parallax.enableSidebar
                onCheckedChanged: {
                    Config.options.background.parallax.enableSidebar = checked;
                }
            }
        }
        ConfigSpinBox {
            icon: "loupe"
            text: Translation.tr("Preferred wallpaper zoom (%)")
            value: Config.options.background.parallax.workspaceZoom * 100
            from: 10
            to: 200
            stepSize: 1
            onValueChanged: {
                Config.options.background.parallax.workspaceZoom = value / 100;
            }
        }

        ContentSubsection {
            title: Translation.tr("Parallax after the last workspace")

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                readonly property bool parallaxEnabled: Config.options.background.parallax.enableWorkspace

                ConfigSelectionArray {
                    enabled: parent.parallaxEnabled
                    opacity: enabled ? 1 : 0.5
                    currentValue: Config.options.background.parallax.workspaceOverflow ?? "auto"
                    onSelected: newValue => {
                        Config.options.background.parallax.workspaceOverflow = newValue;
                    }
                    options: [
                        {
                            displayName: Translation.tr("Auto (recommended)"),
                            icon: "auto_awesome",
                            value: "auto"
                        },
                        {
                            displayName: Translation.tr("Stop"),
                            icon: "pan_tool",
                            value: "stop"
                        },
                        {
                            displayName: Translation.tr("Bounce back"),
                            icon: "sync_alt",
                            value: "bounce"
                        },
                        {
                            displayName: Translation.tr("Loop"),
                            icon: "repeat",
                            value: "loop"
                        },
                        {
                            displayName: Translation.tr("Loop (mirrored)"),
                            icon: "swap_horiz",
                            value: "loopMirror"
                        }
                    ]
                }
            }
        }
    }

    ContentSection {
        icon: "screenshot_monitor"
        title: Translation.tr("Bar & screen")

        ConfigRow {
            ContentSubsection {
                title: Translation.tr("Bar position")
                ConfigSelectionArray {
                    currentValue: (Config.options.bar.bottom ? 1 : 0) | (Config.options.bar.vertical ? 2 : 0)
                    onSelected: newValue => {
                        Config.options.bar.bottom = (newValue & 1) !== 0;
                        Config.options.bar.vertical = (newValue & 2) !== 0;
                    }
                    options: [
                        {
                            displayName: Translation.tr("Top"),
                            icon: "arrow_upward",
                            value: 0 // bottom: false, vertical: false
                        },
                        {
                            displayName: Translation.tr("Left"),
                            icon: "arrow_back",
                            value: 2 // bottom: false, vertical: true
                        },
                        {
                            displayName: Translation.tr("Bottom"),
                            icon: "arrow_downward",
                            value: 1 // bottom: true, vertical: false
                        },
                        {
                            displayName: Translation.tr("Right"),
                            icon: "arrow_forward",
                            value: 3 // bottom: true, vertical: true
                        }
                    ]
                }
            }
            ContentSubsection {
                title: Translation.tr("Bar style")

                ConfigSelectionArray {
                    currentValue: Config.options.bar.style ?? "default"
                    onSelected: newValue => {
                        if (newValue === "pills") {
                            const existingCaps = Config.options?.bar?.pills?.capsules;
                            const hasValidCapsules = existingCaps && typeof existingCaps.length === "number" && existingCaps.length > 0;
                            if (!hasValidCapsules) {
                                Config.options.bar.pills.capsules = [
                                    { "id": "left", "name": "Left", "enabled": true, "anchor": "left", "items": ["launcher", "workspaces", "activeWindow"] },
                                    { "id": "center", "name": "Center", "enabled": true, "anchor": "center", "items": ["clock", "media", "nextEvent"] },
                                    { "id": "right", "name": "Right", "enabled": true, "anchor": "right", "items": ["tray", "privacy", "keepAwake", "network", "battery", "volume", "notifications"] }
                                ];
                            }
                        }
                        Config.options.bar.style = newValue;
                    }
                    options: [
                        {
                            displayName: Translation.tr("Default"),
                            icon: "toolbar",
                            value: "default"
                        },
                        {
                            displayName: Translation.tr("Pills"),
                            icon: "view_carousel",
                            value: "pills"
                        }
                    ]
                }
            }
        }

        ConfigRow {
            ContentSubsection {
                title: Translation.tr("Screen round corner")

                ConfigSelectionArray {
                    currentValue: Config.options.appearance.fakeScreenRounding
                    onSelected: newValue => {
                        Config.options.appearance.fakeScreenRounding = newValue;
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
                            displayName: Translation.tr("When not fullscreen"),
                            icon: "fullscreen_exit",
                            value: 2
                        }
                    ]
                }
            }
            ContentSubsection {
                title: Translation.tr("Automatically hide")

                ConfigSelectionArray {
                    currentValue: Config.options.bar.autoHide.enable
                    onSelected: newValue => {
                        Config.options.bar.autoHide.enable = newValue;
                    }
                    options: [
                        {
                            displayName: Translation.tr("No"),
                            icon: "close",
                            value: false
                        },
                        {
                            displayName: Translation.tr("Yes"),
                            icon: "check",
                            value: true
                        }
                    ]
                }
            }
        }
    }

    ContentSection {
        icon: "apps"
        title: Translation.tr("App menu")

        ConfigRow {
            ContentSubsection {
                title: Translation.tr("App menu style")

                ConfigSelectionArray {
                    currentValue: Config.options.search.appMenuStyle ?? "list"
                    onSelected: newValue => {
                        Config.options.search.appMenuStyle = newValue;
                    }
                    options: [
                        {
                            displayName: Translation.tr("List"),
                            icon: "view_list",
                            value: "list"
                        },
                        {
                            displayName: Translation.tr("Grid"),
                            icon: "grid_view",
                            value: "grid"
                        },
                        {
                            displayName: Translation.tr("Categorized"),
                            icon: "category",
                            value: "categorized"
                        }
                    ]
                }
            }
        }
    }

    NoticeBox {
        Layout.fillWidth: true
        text: Translation.tr('Not all options are available in this app. You should also check the config file by hitting the "Config file" button on the topleft corner or opening %1 manually.').arg(Directories.shellConfigPath)

        Item {
            Layout.fillWidth: true
        }
        RippleButtonWithIcon {
            id: copyPathButton
            property bool justCopied: false
            Layout.fillWidth: false
            buttonRadius: Appearance.rounding.small
            materialIcon: justCopied ? "check" : "content_copy"
            mainText: justCopied ? Translation.tr("Path copied") : Translation.tr("Copy path")
            onClicked: {
                copyPathButton.justCopied = true
                Quickshell.clipboardText = FileUtils.trimFileProtocol(`${Directories.config}/logical-impulse/config.json`);
                revertTextTimer.restart();
            }
            colBackground: ColorUtils.transparentize(Appearance.colors.colPrimaryContainer)
            colBackgroundHover: Appearance.colors.colPrimaryContainerHover
            colRipple: Appearance.colors.colPrimaryContainerActive

            Timer {
                id: revertTextTimer
                interval: 1500
                onTriggered: {
                    copyPathButton.justCopied = false
                }
            }
        }
    }
}
