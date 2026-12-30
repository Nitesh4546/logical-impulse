import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Dialogs
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentPage {
    id: interfacePage
    forceWidth: true

    FileDialog {
        id: fontFileDialog
        title: Translation.tr("Import font file or archive")
        nameFilters: [
            Translation.tr("Fonts & archives (*.ttf *.otf *.ttc *.woff *.woff2 *.zip *.tar.gz *.tgz *.tar.xz *.txz *.tar.bz2 *.tbz2 *.tar)"),
            Translation.tr("All files (*)")
        ]
        onAccepted: SystemThemeService.importFont(selectedFile.toString())
    }

    FolderDialog {
        id: fontFolderDialog
        title: Translation.tr("Import font folder")
        onAccepted: SystemThemeService.importFont(selectedFolder.toString())
    }

    component FontPickerDropdown: ComboBox {
        id: fpCombo
        property string currentFamily: ""
        signal familySelected(string family)

        Layout.fillWidth: true
        implicitHeight: 42
        model: SystemThemeService.fontFamilies.length > 0
            ? SystemThemeService.fontFamilies
            : (currentFamily.length > 0 ? [currentFamily] : [])

        currentIndex: {
            const m = fpCombo.model;
            if (!m || !m.length) return -1;
            const target = fpCombo.currentFamily;
            for (let i = 0; i < m.length; ++i) {
                if (m[i] === target) return i;
            }
            return -1;
        }

        onActivated: (idx) => {
            const fam = fpCombo.textAt(idx);
            if (fam && fam.length > 0) {
                fpCombo.familySelected(fam);
            }
        }

        background: Rectangle {
            radius: Appearance.rounding.small
            color: fpCombo.hovered ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2
            border.width: fpCombo.popup.visible ? 1.5 : 1
            border.color: fpCombo.popup.visible
                ? Appearance.colors.colPrimary
                : Appearance.colors.colLayer0Border
        }

        indicator: MaterialSymbol {
            x: fpCombo.width - width - 12
            y: fpCombo.height / 2 - height / 2
            text: fpCombo.popup.visible ? "expand_less" : "expand_more"
            iconSize: 20
            color: Appearance.colors.colSubtext
        }

        contentItem: RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 36
            spacing: 10

            Rectangle {
                width: 28; height: 26; radius: 6
                color: Appearance.colors.colLayer1

                StyledText {
                    anchors.centerIn: parent
                    text: "Aa"
                    font.family: fpCombo.currentFamily || Appearance.font.family.main
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colPrimary
                }
            }

            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: fpCombo.currentFamily.length > 0
                    ? fpCombo.currentFamily
                    : Translation.tr("Select font...")
                font.family: fpCombo.currentFamily || Appearance.font.family.main
                font.pixelSize: Appearance.font.pixelSize.small
                color: fpCombo.currentFamily.length > 0
                    ? Appearance.colors.colOnLayer1
                    : Appearance.colors.colSubtext
            }
        }

        popup: Popup {
            y: fpCombo.height + 4
            width: fpCombo.width
            implicitHeight: Math.min(320, fontListView.contentHeight + 12)
            padding: 6

            background: Rectangle {
                radius: Appearance.rounding.small
                color: {
                    const c = Qt.color(Appearance.m3colors.m3surfaceContainerHigh ?? Appearance.m3colors.m3surfaceContainer);
                    return Qt.rgba(c.r, c.g, c.b, 1.0);
                }
                border.width: 1
                border.color: Appearance.colors.colOutlineVariant
            }

            contentItem: ListView {
                id: fontListView
                clip: true
                implicitHeight: contentHeight
                model: fpCombo.popup.visible ? fpCombo.delegateModel : null
                currentIndex: fpCombo.highlightedIndex
                ScrollBar.vertical: StyledScrollBar {}
            }
        }

        delegate: ItemDelegate {
            id: fpItem
            required property int index
            required property var modelData
            readonly property bool isSelected: String(modelData) === fpCombo.currentFamily

            width: fpCombo.popup.width - 12
            height: 38
            highlighted: fpCombo.highlightedIndex === index

            background: Rectangle {
                radius: Appearance.rounding.small
                color: fpItem.isSelected
                    ? Appearance.colors.colPrimaryContainer
                    : (fpItem.hovered ? Appearance.colors.colLayer2Hover : "transparent")
            }

            contentItem: RowLayout {
                spacing: 10

                Rectangle {
                    width: 28; height: 24; radius: 6
                    color: fpItem.isSelected
                        ? Appearance.colors.colLayer1
                        : Appearance.colors.colLayer2

                    StyledText {
                        anchors.centerIn: parent
                        text: "Aa"
                        font.family: String(fpItem.modelData)
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: fpItem.isSelected
                            ? Appearance.colors.colPrimary
                            : Appearance.colors.colSubtext
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: String(fpItem.modelData)
                    font.family: String(fpItem.modelData)
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.weight: fpItem.isSelected ? Font.DemiBold : Font.Normal
                    color: fpItem.isSelected
                        ? Appearance.colors.colOnPrimaryContainer
                        : Appearance.colors.colOnLayer1
                }

                MaterialSymbol {
                    visible: fpItem.isSelected
                    text: "check"
                    iconSize: 16
                    color: Appearance.colors.colPrimary
                }
            }
        }
    }

    FileDialog {
        id: cursorArchiveDialog
        title: Translation.tr("Import cursor theme archive")
        nameFilters: [
            Translation.tr("Theme archives (*.tar.gz *.tgz *.tar.xz *.txz *.tar.bz2 *.tbz2 *.tar *.zip)"),
            Translation.tr("All files (*)")
        ]
        onAccepted: SystemThemeService.importTheme("cursor", selectedFile.toString())
    }

    FolderDialog {
        id: cursorFolderDialog
        title: Translation.tr("Import cursor theme folder")
        onAccepted: SystemThemeService.importTheme("cursor", selectedFolder.toString())
    }

    FileDialog {
        id: iconArchiveDialog
        title: Translation.tr("Import icon theme archive")
        nameFilters: [
            Translation.tr("Theme archives (*.tar.gz *.tgz *.tar.xz *.txz *.tar.bz2 *.tbz2 *.tar *.zip)"),
            Translation.tr("All files (*)")
        ]
        onAccepted: SystemThemeService.importTheme("icon", selectedFile.toString())
    }

    FolderDialog {
        id: iconFolderDialog
        title: Translation.tr("Import icon theme folder")
        onAccepted: SystemThemeService.importTheme("icon", selectedFolder.toString())
    }

    ContentSection {
        icon: "gamepad"
        title: Translation.tr("Game mode")

        ConfigSwitch {
            buttonIcon: "animation"
            text: Translation.tr("Disable animations")
            checked: Config.options.gameMode.disableAnimations
            onCheckedChanged: {
                Config.options.gameMode.disableAnimations = checked;
            }
        }

        ConfigSwitch {
            buttonIcon: "blur_off"
            text: Translation.tr("Disable visual effects")
            checked: Config.options.gameMode.disableEffects
            onCheckedChanged: {
                Config.options.gameMode.disableEffects = checked;
            }
        }

        ConfigSwitch {
            buttonIcon: "wallpaper"
            text: Translation.tr("Pause desktop background motion")
            checked: Config.options.gameMode.pauseBackground
            onCheckedChanged: {
                Config.options.gameMode.pauseBackground = checked;
            }
        }

        ConfigSwitch {
            buttonIcon: "graphic_eq"
            text: Translation.tr("Show audio visualizer")
            checked: Config.options.gameMode.showVisualizer
            onCheckedChanged: {
                Config.options.gameMode.showVisualizer = checked;
            }
        }

        ConfigSwitch {
            buttonIcon: "pause_circle"
            text: Translation.tr("Pause background service polling")
            checked: Config.options.gameMode.pauseServices
            onCheckedChanged: {
                Config.options.gameMode.pauseServices = checked;
            }
        }

        ConfigSwitch {
            buttonIcon: "rounded_corner"
            text: Translation.tr("Hide screen corners and dock")
            checked: Config.options.gameMode.hideDecorations
            onCheckedChanged: {
                Config.options.gameMode.hideDecorations = checked;
            }
        }
    }

    ContentSection {
        icon: "call_to_action"
        title: Translation.tr("Dock")

        ConfigSwitch {
            buttonIcon: "check"
            text: Translation.tr("Enable")
            checked: Config.options.dock.enable
            onCheckedChanged: {
                Config.options.dock.enable = checked;
            }
        }

        ConfigRow {
            uniform: true
            ConfigSwitch {
                buttonIcon: "highlight_mouse_cursor"
                text: Translation.tr("Hover to reveal")
                checked: Config.options.dock.hoverToReveal
                onCheckedChanged: {
                    Config.options.dock.hoverToReveal = checked;
                }
            }
            ConfigSwitch {
                buttonIcon: "keep"
                text: Translation.tr("Pinned on startup")
                checked: Config.options.dock.pinnedOnStartup
                onCheckedChanged: {
                    Config.options.dock.pinnedOnStartup = checked;
                }
            }
        }
        ConfigSwitch {
            buttonIcon: "colors"
            text: Translation.tr("Tint app icons")
            checked: Config.options.dock.monochromeIcons
            onCheckedChanged: {
                Config.options.dock.monochromeIcons = checked;
            }
        }
    }

    ContentSection {
        icon: "lock"
        title: Translation.tr("Lock screen")

        ConfigSwitch {
            buttonIcon: "water_drop"
            text: Translation.tr('Use Hyprlock (instead of Quickshell)')
            checked: Config.options.lock.useHyprlock
            onCheckedChanged: {
                Config.options.lock.useHyprlock = checked;
            }
            StyledToolTip {
                text: Translation.tr("If you want to somehow use fingerprint unlock...")
            }
        }

        ConfigSwitch {
            buttonIcon: "account_circle"
            text: Translation.tr('Launch on startup')
            checked: Config.options.lock.launchOnStartup
            onCheckedChanged: {
                Config.options.lock.launchOnStartup = checked;
            }
        }

        ContentSubsection {
            title: Translation.tr("Security")

            ConfigSwitch {
                buttonIcon: "settings_power"
                text: Translation.tr('Require password to power off/restart')
                checked: Config.options.lock.security.requirePasswordToPower
                onCheckedChanged: {
                    Config.options.lock.security.requirePasswordToPower = checked;
                }
                StyledToolTip {
                    text: Translation.tr("Remember that on most devices one can always hold the power button to force shutdown\nThis only makes it a tiny bit harder for accidents to happen")
                }
            }

            ConfigSwitch {
                buttonIcon: "key_vertical"
                text: Translation.tr('Also unlock keyring')
                checked: Config.options.lock.security.unlockKeyring
                onCheckedChanged: {
                    Config.options.lock.security.unlockKeyring = checked;
                }
                StyledToolTip {
                    text: Translation.tr("This is usually safe and needed for your browser and AI sidebar anyway\nMostly useful for those who use lock on startup instead of a display manager that does it (GDM, SDDM, etc.)")
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Style: general")

            ConfigSwitch {
                buttonIcon: "center_focus_weak"
                text: Translation.tr('Center clock')
                checked: Config.options.lock.centerClock
                onCheckedChanged: {
                    Config.options.lock.centerClock = checked;
                }
            }

            ConfigSwitch {
                buttonIcon: "info"
                text: Translation.tr('Show "Locked" text')
                checked: Config.options.lock.showLockedText
                onCheckedChanged: {
                    Config.options.lock.showLockedText = checked;
                }
            }

            ConfigSwitch {
                buttonIcon: "shapes"
                text: Translation.tr('Use varying shapes for password characters')
                checked: Config.options.lock.materialShapeChars
                onCheckedChanged: {
                    Config.options.lock.materialShapeChars = checked;
                }
            }

            //togle for the media on the lock screen
            ConfigSwitch {
                buttonIcon: "play_arrow"
                text: Translation.tr('Allow media controls on lock screen')
                checked: Config.options.lock.enableMedia
                onCheckedChanged: {
                    Config.options.lock.enableMedia = checked;
                }
            }
        }
        ContentSubsection {
            title: Translation.tr("Style: Blurred")

            ConfigSwitch {
                buttonIcon: "blur_on"
                text: Translation.tr('Enable blur')
                checked: Config.options.lock.blur.enable
                onCheckedChanged: {
                    Config.options.lock.blur.enable = checked;
                }
            }

            ConfigSpinBox {
                icon: "loupe"
                text: Translation.tr("Extra wallpaper zoom (%)")
                value: Config.options.lock.blur.extraZoom * 100
                from: 1
                to: 150
                stepSize: 2
                onValueChanged: {
                    Config.options.lock.blur.extraZoom = value / 100;
                }
            }
        }
    }

    ContentSection {
        icon: "notifications"
        title: Translation.tr("Notifications")

        ConfigSpinBox {
            icon: "av_timer"
            text: Translation.tr("Timeout duration (if not defined by notification) (ms)")
            value: Config.options.notifications.timeout
            from: 1000
            to: 60000
            stepSize: 1000
            onValueChanged: {
                Config.options.notifications.timeout = value;
            }
        }

        ConfigSwitch {
            buttonIcon: "monitor"
            text: Translation.tr("Force specific monitor")
            checked: Config.options.notifications.forceMonitor.enable
            onCheckedChanged: {
                Config.options.notifications.forceMonitor.enable = checked;
            }
            StyledToolTip {
                text: Translation.tr("If you have multiple monitors and want notifications to only show on one of them, enable this and enter the monitor name below (e.g., eDP-1)")
            }
        }

        ConfigRow {
            enabled: Config.options.notifications.forceMonitor.enable
            MaterialTextArea {
                Layout.fillWidth: true
                placeholderText: Translation.tr("Monitor name to show notifications on (e.g., eDP-1)")
                text: Config.options.notifications.forceMonitor.name
                wrapMode: TextEdit.Wrap
                onTextChanged: {
                    Config.options.notifications.forceMonitor.name = text;
                }
            }
        }
    }

    ContentSection {
        icon: "select_window"
        title: Translation.tr("Overlay: General")

        ConfigSwitch {
            buttonIcon: "high_density"
            text: Translation.tr("Enable opening zoom animation")
            checked: Config.options.overlay.openingZoomAnimation
            onCheckedChanged: {
                Config.options.overlay.openingZoomAnimation = checked;
            }
        }
        ConfigSwitch {
            buttonIcon: "texture"
            text: Translation.tr("Darken screen")
            checked: Config.options.overlay.darkenScreen
            onCheckedChanged: {
                Config.options.overlay.darkenScreen = checked;
            }
        }
    }

    ContentSection {
        icon: "point_scan"
        title: Translation.tr("Overlay: Crosshair")

        MaterialTextArea {
            Layout.fillWidth: true
            placeholderText: Translation.tr("Crosshair code (in Valorant's format)")
            text: Config.options.crosshair.code
            wrapMode: TextEdit.Wrap
            onTextChanged: {
                Config.options.crosshair.code = text;
            }
        }

        RowLayout {
            StyledText {
                Layout.leftMargin: 10
                color: Appearance.colors.colSubtext
                font.pixelSize: Appearance.font.pixelSize.smallie
                text: Translation.tr("Press Super+G to open the overlay and pin the crosshair")
            }
            Item {
                Layout.fillWidth: true
            }
            RippleButtonWithIcon {
                id: editorButton
                buttonRadius: Appearance.rounding.full
                materialIcon: "open_in_new"
                mainText: Translation.tr("Open editor")
                onClicked: {
                    Qt.openUrlExternally(`https://www.vcrdb.net/builder?c=${Config.options.crosshair.code}`);
                }
                StyledToolTip {
                    text: "www.vcrdb.net"
                }
            }
        }
    }

    ContentSection {
        icon: "point_scan"
        title: Translation.tr("Overlay: Floating Image")

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            MaterialTextField {
                Layout.fillWidth: true
                placeholderText: Translation.tr("Image source (/path/to/image.png)")
                text: Config.options.overlay.floatingImage.imageSource
                onEditingFinished: {
                    Config.options.overlay.floatingImage.imageSource = text.trim();
                }
            }

            BrowseButton {
                materialIcon: "image"
                onClicked: {
                    floatingImgPickerProc.running = false;
                    floatingImgPickerProc.running = true;
                }
            }

            Process {
                id: floatingImgPickerProc
                command: [
                    "bash", "-c",
                    `if command -v kdialog &>/dev/null; then
                        kdialog --geometry 900x600 --getopenfilename "$(xdg-user-dir PICTURES 2>/dev/null || echo $HOME/Pictures)" "*.png *.jpg *.jpeg *.webp *.avif *.gif *.bmp *.tiff|Image Files" --title "Select Floating Image"
                    elif command -v zenity &>/dev/null; then
                        zenity --file-selection --title="Select Floating Image" --file-filter="Images | *.png *.jpg *.jpeg *.webp *.avif *.gif *.bmp *.tiff"
                    fi`
                ]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const selected = text.trim();
                        if (selected.length > 0) {
                            Config.options.overlay.floatingImage.imageSource = selected;
                        }
                    }
                }
            }
        }
    }

    ContentSection {
        icon: "screenshot_frame_2"
        title: Translation.tr("Region selector (screen snipping/Google Lens)")

        ContentSubsection {
            title: Translation.tr("Hint target regions")
            ConfigRow {
                ConfigSwitch {
                    buttonIcon: "select_window"
                    text: Translation.tr('Windows')
                    checked: Config.options.regionSelector.targetRegions.windows
                    onCheckedChanged: {
                        Config.options.regionSelector.targetRegions.windows = checked;
                    }
                }
                ConfigSwitch {
                    buttonIcon: "right_panel_open"
                    text: Translation.tr('Layers')
                    checked: Config.options.regionSelector.targetRegions.layers
                    onCheckedChanged: {
                        Config.options.regionSelector.targetRegions.layers = checked;
                    }
                }
                ConfigSwitch {
                    buttonIcon: "nearby"
                    text: Translation.tr('Content')
                    checked: Config.options.regionSelector.targetRegions.content
                    onCheckedChanged: {
                        Config.options.regionSelector.targetRegions.content = checked;
                    }
                    StyledToolTip {
                        text: Translation.tr("Could be images or parts of the screen that have some containment.\nMight not always be accurate.\nThis is done with an image processing algorithm run locally and no AI is used.")
                    }
                }
            }
        }
        
        ContentSubsection {
            title: Translation.tr("Google Lens")
            
            ConfigSelectionArray {
                currentValue: Config.options.search.imageSearch.useCircleSelection ? "circle" : "rectangles"
                onSelected: newValue => {
                    Config.options.search.imageSearch.useCircleSelection = (newValue === "circle");
                }
                options: [
                    { icon: "activity_zone", value: "rectangles", displayName: Translation.tr("Rectangular selection") },
                    { icon: "gesture", value: "circle", displayName: Translation.tr("Circle to Search") }
                ]
            }
        }

        ContentSubsection {
            title: Translation.tr("Rectangular selection")

            ConfigSwitch {
                buttonIcon: "point_scan"
                text: Translation.tr("Show aim lines")
                checked: Config.options.regionSelector.rect.showAimLines
                onCheckedChanged: {
                    Config.options.regionSelector.rect.showAimLines = checked;
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Circle selection")
            
            ConfigSpinBox {
                icon: "eraser_size_3"
                text: Translation.tr("Stroke width")
                value: Config.options.regionSelector.circle.strokeWidth
                from: 1
                to: 20
                stepSize: 1
                onValueChanged: {
                    Config.options.regionSelector.circle.strokeWidth = value;
                }
            }

            ConfigSpinBox {
                icon: "screenshot_frame_2"
                text: Translation.tr("Padding")
                value: Config.options.regionSelector.circle.padding
                from: 0
                to: 100
                stepSize: 5
                onValueChanged: {
                    Config.options.regionSelector.circle.padding = value;
                }
            }
        }
    }

    ContentSection {
        icon: "side_navigation"
        title: Translation.tr("Sidebars")

        ConfigSwitch {
            buttonIcon: "memory"
            text: Translation.tr('Keep right sidebar loaded')
            checked: Config.options.sidebar.keepRightSidebarLoaded
            onCheckedChanged: {
                Config.options.sidebar.keepRightSidebarLoaded = checked;
            }
            StyledToolTip {
                text: Translation.tr("When enabled keeps the content of the right sidebar loaded to reduce the delay when opening,\nat the cost of around 15MB of consistent RAM usage. Delay significance depends on your system's performance.\nUsing a custom kernel like linux-cachyos might help")
            }
        }

        ConfigSwitch {
            buttonIcon: "event"
            text: Translation.tr("Show events and tasks on sidebar calendar")
            checked: Config.options.sidebar.showCalendarMarkers
            onCheckedChanged: {
                Config.options.sidebar.showCalendarMarkers = checked;
            }
        }

        ContentSubsection {
            title: Translation.tr("Quick toggles")
            
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: Config.options.sidebar.quickToggles.style
                onSelected: newValue => {
                    Config.options.sidebar.quickToggles.style = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Classic"),
                        icon: "password_2",
                        value: "classic"
                    },
                    {
                        displayName: Translation.tr("Android"),
                        icon: "action_key",
                        value: "android"
                    }
                ]
            }

            ConfigSpinBox {
                enabled: Config.options.sidebar.quickToggles.style === "android"
                icon: "splitscreen_left"
                text: Translation.tr("Columns")
                value: Config.options.sidebar.quickToggles.android.columns
                from: 1
                to: 8
                stepSize: 1
                onValueChanged: {
                    Config.options.sidebar.quickToggles.android.columns = value;
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Sliders")

            ConfigSwitch {
                buttonIcon: "check"
                text: Translation.tr("Enable")
                checked: Config.options.sidebar.quickSliders.enable
                onCheckedChanged: {
                    Config.options.sidebar.quickSliders.enable = checked;
                }
            }
            
            ConfigSwitch {
                buttonIcon: "brightness_6"
                text: Translation.tr("Brightness")
                enabled: Config.options.sidebar.quickSliders.enable
                checked: Config.options.sidebar.quickSliders.showBrightness
                onCheckedChanged: {
                    Config.options.sidebar.quickSliders.showBrightness = checked;
                }
            }

            ConfigSwitch {
                buttonIcon: "volume_up"
                text: Translation.tr("Volume")
                enabled: Config.options.sidebar.quickSliders.enable
                checked: Config.options.sidebar.quickSliders.showVolume
                onCheckedChanged: {
                    Config.options.sidebar.quickSliders.showVolume = checked;
                }
            }

            ConfigSwitch {
                buttonIcon: "mic"
                text: Translation.tr("Microphone")
                enabled: Config.options.sidebar.quickSliders.enable
                checked: Config.options.sidebar.quickSliders.showMic
                onCheckedChanged: {
                    Config.options.sidebar.quickSliders.showMic = checked;
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Corner open")
            tooltip: Translation.tr("Allows you to open sidebars by clicking or hovering screen corners regardless of bar position")
            ConfigRow {
                uniform: true
                ConfigSwitch {
                    buttonIcon: "check"
                    text: Translation.tr("Enable")
                    checked: Config.options.sidebar.cornerOpen.enable
                    onCheckedChanged: {
                        Config.options.sidebar.cornerOpen.enable = checked;
                    }
                }
            }
            ConfigSwitch {
                buttonIcon: "highlight_mouse_cursor"
                text: Translation.tr("Hover to trigger")
                checked: Config.options.sidebar.cornerOpen.clickless
                onCheckedChanged: {
                    Config.options.sidebar.cornerOpen.clickless = checked;
                }

                StyledToolTip {
                    text: Translation.tr("When this is off you'll have to click")
                }
            }
            Row {
                ConfigSwitch {
                    enabled: !Config.options.sidebar.cornerOpen.clickless
                    text: Translation.tr("Force hover open at absolute corner")
                    checked: Config.options.sidebar.cornerOpen.clicklessCornerEnd
                    onCheckedChanged: {
                        Config.options.sidebar.cornerOpen.clicklessCornerEnd = checked;
                    }

                    StyledToolTip {
                        text: Translation.tr("When the previous option is off and this is on,\nyou can still hover the corner's end to open sidebar,\nand the remaining area can be used for volume/brightness scroll")
                    }
                }
                ConfigSpinBox {
                    icon: "arrow_cool_down"
                    text: Translation.tr("with vertical offset")
                    value: Config.options.sidebar.cornerOpen.clicklessCornerVerticalOffset
                    from: 0
                    to: 20
                    stepSize: 1
                    onValueChanged: {
                        Config.options.sidebar.cornerOpen.clicklessCornerVerticalOffset = value;
                    }
                    MouseArea {
                        id: mouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                        StyledToolTip {
                            extraVisibleCondition: mouseArea.containsMouse
                            text: Translation.tr("Why this is cool:\nFor non-0 values, it won't trigger when you reach the\nscreen corner along the horizontal edge, but it will when\nyou do along the vertical edge")
                        }
                    }
                }
            }
            
            ConfigRow {
                uniform: true
                ConfigSwitch {
                    buttonIcon: "vertical_align_bottom"
                    text: Translation.tr("Place at bottom")
                    checked: Config.options.sidebar.cornerOpen.bottom
                    onCheckedChanged: {
                        Config.options.sidebar.cornerOpen.bottom = checked;
                    }

                    StyledToolTip {
                        text: Translation.tr("Place the corners to trigger at the bottom")
                    }
                }
                ConfigSwitch {
                    buttonIcon: "unfold_more_double"
                    text: Translation.tr("Value scroll")
                    checked: Config.options.sidebar.cornerOpen.valueScroll
                    onCheckedChanged: {
                        Config.options.sidebar.cornerOpen.valueScroll = checked;
                    }

                    StyledToolTip {
                        text: Translation.tr("Brightness and volume")
                    }
                }
            }
            ConfigSwitch {
                buttonIcon: "visibility"
                text: Translation.tr("Visualize region")
                checked: Config.options.sidebar.cornerOpen.visualize
                onCheckedChanged: {
                    Config.options.sidebar.cornerOpen.visualize = checked;
                }
            }
            ConfigRow {
                ConfigSpinBox {
                    icon: "arrow_range"
                    text: Translation.tr("Region width")
                    value: Config.options.sidebar.cornerOpen.cornerRegionWidth
                    from: 1
                    to: 300
                    stepSize: 1
                    onValueChanged: {
                        Config.options.sidebar.cornerOpen.cornerRegionWidth = value;
                    }
                }
                ConfigSpinBox {
                    icon: "height"
                    text: Translation.tr("Region height")
                    value: Config.options.sidebar.cornerOpen.cornerRegionHeight
                    from: 1
                    to: 300
                    stepSize: 1
                    onValueChanged: {
                        Config.options.sidebar.cornerOpen.cornerRegionHeight = value;
                    }
                }
            }
        }
    }

    ContentSection {
        id: leftSidebarSection
        icon: "left_panel_open"
        title: Translation.tr("Left sidebar")

        readonly property bool aiPolicyEnabled: Config.options.policies.ai !== 0
        readonly property bool aiEffective: aiPolicyEnabled && (Config.options.sidebar.showAiTab ?? true)
        readonly property bool notesEffective: Config.options.sidebar.showNotesTab ?? true
        readonly property bool translateEffective: Config.options.sidebar.translator.enable ?? false
        readonly property int visibleTabCount: (aiEffective ? 1 : 0) + (notesEffective ? 1 : 0) + (translateEffective ? 1 : 0)

        ConfigSwitch {
            id: aiTabSwitch
            buttonIcon: "neurology"
            text: Translation.tr("Intelligence")
            checked: Config.options.sidebar.showAiTab ?? true
            enabled: leftSidebarSection.aiPolicyEnabled && !(leftSidebarSection.aiEffective && leftSidebarSection.visibleTabCount <= 1)
            onCheckedChanged: {
                Config.options.sidebar.showAiTab = checked;
            }
            MouseArea {
                id: aiMouseArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
            }
            StyledToolTip {
                extraVisibleCondition: aiMouseArea.containsMouse
                text: !leftSidebarSection.aiPolicyEnabled
                    ? Translation.tr("AI is turned off in General > Policies")
                    : (leftSidebarSection.aiEffective && leftSidebarSection.visibleTabCount <= 1
                        ? Translation.tr("At least one tab must stay on")
                        : Translation.tr("Show AI chat tab in the left sidebar"))
            }
        }

        ConfigSwitch {
            id: notesTabSwitch
            buttonIcon: "sticky_note_2"
            text: Translation.tr("Notes")
            checked: Config.options.sidebar.showNotesTab ?? true
            enabled: !(leftSidebarSection.notesEffective && leftSidebarSection.visibleTabCount <= 1)
            onCheckedChanged: {
                Config.options.sidebar.showNotesTab = checked;
            }
            MouseArea {
                id: notesMouseArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
            }
            StyledToolTip {
                extraVisibleCondition: notesMouseArea.containsMouse
                text: (leftSidebarSection.notesEffective && leftSidebarSection.visibleTabCount <= 1)
                    ? Translation.tr("At least one tab must stay on")
                    : Translation.tr("Show quick notes tab in the left sidebar")
            }
        }

        ConfigSwitch {
            id: translateTabSwitch
            buttonIcon: "translate"
            text: Translation.tr("Translate")
            checked: Config.options.sidebar.translator.enable ?? false
            enabled: !(leftSidebarSection.translateEffective && leftSidebarSection.visibleTabCount <= 1)
            onCheckedChanged: {
                Config.options.sidebar.translator.enable = checked;
            }
            MouseArea {
                id: translateMouseArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.NoButton
            }
            StyledToolTip {
                extraVisibleCondition: translateMouseArea.containsMouse
                text: (leftSidebarSection.translateEffective && leftSidebarSection.visibleTabCount <= 1)
                    ? Translation.tr("At least one tab must stay on")
                    : Translation.tr("Show translator tab in the left sidebar")
            }
        }
    }

    ContentSection {
        id: notesSettingsSection
        icon: "sticky_note_2"
        title: Translation.tr("Notes")

        ConfigSpinBox {
            icon: "width"
            text: Translation.tr("Notes tab width")
            value: (Config.options && Config.options.sidebar && Config.options.sidebar.notes && Config.options.sidebar.notes.width !== undefined) ? Config.options.sidebar.notes.width : 600
            from: 460
            to: 900
            stepSize: 10
            onValueChanged: {
                if (Config.options && Config.options.sidebar && Config.options.sidebar.notes) {
                    Config.options.sidebar.notes.width = value;
                }
            }
        }

        ConfigSpinBox {
            icon: "dock_to_right"
            text: Translation.tr("Width with hints open")
            value: (Config.options && Config.options.sidebar && Config.options.sidebar.notes && Config.options.sidebar.notes.widthWithHints !== undefined) ? Config.options.sidebar.notes.widthWithHints : 780
            from: 520
            to: 1100
            stepSize: 10
            onValueChanged: {
                if (Config.options && Config.options.sidebar && Config.options.sidebar.notes) {
                    Config.options.sidebar.notes.widthWithHints = value;
                }
            }
        }

        ConfigSwitch {
            buttonIcon: "markdown"
            text: Translation.tr("Render markdown in notes")
            checked: Boolean(Config.options && Config.options.notes && Config.options.notes.markdown && Config.options.notes.markdown.enable)
            onCheckedChanged: {
                if (Config.options && Config.options.notes && Config.options.notes.markdown) {
                    Config.options.notes.markdown.enable = checked;
                }
            }
            StyledToolTip {
                text: Translation.tr("Enable live markdown formatting in notes")
            }
        }
    }

    ContentSection {
        icon: "voting_chip"
        title: Translation.tr("On-screen display")

        ConfigSpinBox {
            icon: "av_timer"
            text: Translation.tr("Timeout (ms)")
            value: Config.options.osd.timeout
            from: 100
            to: 3000
            stepSize: 100
            onValueChanged: {
                Config.options.osd.timeout = value;
            }
        }
    }

    ContentSection {
        icon: "overview_key"
        title: Translation.tr("Overview")

        ConfigSwitch {
            buttonIcon: "check"
            text: Translation.tr("Enable")
            checked: Config.options.overview.enable
            onCheckedChanged: {
                Config.options.overview.enable = checked;
            }
        }
        ConfigSwitch {
            buttonIcon: "center_focus_strong"
            text: Translation.tr("Center icons")
            checked: Config.options.overview.centerIcons
            onCheckedChanged: {
                Config.options.overview.centerIcons = checked;
            }
        }
        ConfigSpinBox {
            icon: "loupe"
            text: Translation.tr("Scale (%)")
            value: Config.options.overview.scale * 100
            from: 1
            to: 100
            stepSize: 1
            onValueChanged: {
                Config.options.overview.scale = value / 100;
            }
        }
        ConfigRow {
            uniform: true
            ConfigSpinBox {
                icon: "splitscreen_bottom"
                text: Translation.tr("Rows")
                value: Config.options.overview.rows
                from: 1
                to: 20
                stepSize: 1
                onValueChanged: {
                    Config.options.overview.rows = value;
                }
            }
            ConfigSpinBox {
                icon: "splitscreen_right"
                text: Translation.tr("Columns")
                value: Config.options.overview.columns
                from: 1
                to: 20
                stepSize: 1
                onValueChanged: {
                    Config.options.overview.columns = value;
                }
            }
        }
        ConfigRow {
            uniform: true
            ConfigSelectionArray {
                currentValue: Config.options.overview.orderRightLeft
                onSelected: newValue => {
                    Config.options.overview.orderRightLeft = newValue
                }
                options: [
                    {
                        displayName: Translation.tr("Left to right"),
                        icon: "arrow_forward",
                        value: 0
                    },
                    {
                        displayName: Translation.tr("Right to left"),
                        icon: "arrow_back",
                        value: 1
                    }
                ]
            }
            ConfigSelectionArray {
                currentValue: Config.options.overview.orderBottomUp
                onSelected: newValue => {
                    Config.options.overview.orderBottomUp = newValue
                }
                options: [
                    {
                        displayName: Translation.tr("Top-down"),
                        icon: "arrow_downward",
                        value: 0
                    },
                    {
                        displayName: Translation.tr("Bottom-up"),
                        icon: "arrow_upward",
                        value: 1
                    }
                ]
            }
        }
    }

    ContentSection {
        icon: "wallpaper_slideshow"
        title: Translation.tr("Wallpaper selector")

        ConfigSwitch {
            buttonIcon: "ad"
            text: Translation.tr('Use system file picker')
            checked: Config.options.wallpaperSelector.useSystemFileDialog
            onCheckedChanged: {
                Config.options.wallpaperSelector.useSystemFileDialog = checked;
            }
        }
    }

    ContentSection {
        icon: "palette"
        title: Translation.tr("Cursor & Icon Themes")

        StyledText {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
            text: Translation.tr("Managed independently of KDE settings. Applied to Hyprland, GTK, and Qt apps and re-applied on startup.")
        }

        // Status message banner
        Rectangle {
            visible: SystemThemeService.statusMessage.length > 0
            Layout.fillWidth: true
            implicitHeight: themeStatusRow.implicitHeight + 14
            radius: Appearance.rounding.small
            color: SystemThemeService.statusIsError
                ? Appearance.colors.colErrorContainer
                : Appearance.colors.colPrimaryContainer

            RowLayout {
                id: themeStatusRow
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8

                MaterialSymbol {
                    text: SystemThemeService.statusIsError ? "error" : "check_circle"
                    iconSize: 16
                    color: SystemThemeService.statusIsError
                        ? Appearance.colors.colOnErrorContainer
                        : Appearance.colors.colOnPrimaryContainer
                }

                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: SystemThemeService.statusIsError
                        ? Appearance.colors.colOnErrorContainer
                        : Appearance.colors.colOnPrimaryContainer
                    text: SystemThemeService.statusMessage
                }

                RippleButton {
                    implicitWidth: 22
                    implicitHeight: 22
                    padding: 0
                    buttonRadius: Appearance.rounding.full
                    onClicked: SystemThemeService.statusMessage = ""
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        text: "close"
                        iconSize: 14
                        color: SystemThemeService.statusIsError
                            ? Appearance.colors.colOnErrorContainer
                            : Appearance.colors.colOnPrimaryContainer
                    }
                }
            }
        }

        // Mouse Cursor Theme
        ContentSubsection {
            title: Translation.tr("Mouse cursor style")
            tooltip: Translation.tr("Select or import a cursor theme")

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                RippleButtonWithIcon {
                    materialIcon: "upload_file"
                    mainText: Translation.tr("Import archive")
                    buttonRadius: Appearance.rounding.full
                    implicitHeight: 32
                    onClicked: cursorArchiveDialog.open()
                }

                RippleButtonWithIcon {
                    materialIcon: "folder_open"
                    mainText: Translation.tr("Import folder")
                    buttonRadius: Appearance.rounding.full
                    implicitHeight: 32
                    onClicked: cursorFolderDialog.open()
                }

                Item { Layout.fillWidth: true }

                RippleButtonWithIcon {
                    materialIcon: "refresh"
                    mainText: Translation.tr("Refresh")
                    buttonRadius: Appearance.rounding.full
                    implicitHeight: 32
                    onClicked: SystemThemeService.refresh()
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: SystemThemeService.cursorThemes

                    delegate: Rectangle {
                        id: cursorCard
                        required property var modelData
                        readonly property bool selected: SystemThemeService.currentCursorTheme === modelData.name

                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        implicitHeight: 54
                        radius: Appearance.rounding.small
                        color: cursorCard.selected
                            ? Appearance.colors.colPrimaryContainer
                            : (cursorMouse.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2)
                        border.width: cursorCard.selected ? 1.5 : 1
                        border.color: cursorCard.selected
                            ? Appearance.colors.colPrimary
                            : Appearance.colors.colLayer0Border

                        Behavior on color { ColorAnimation { duration: 120 } }

                        MouseArea {
                            id: cursorMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemThemeService.applyCursor(cursorCard.modelData.name, SystemThemeService.currentCursorSize)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            // Real cursor preview icon container
                            Rectangle {
                                width: 34; height: 34; radius: 8
                                color: cursorCard.selected
                                    ? Appearance.colors.colLayer1
                                    : Appearance.colors.colLayer1

                                Image {
                                    id: cursorPreviewImg
                                    anchors.centerIn: parent
                                    width: 24; height: 24
                                    source: cursorCard.modelData.previewUrl || ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    visible: status === Image.Ready
                                }

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    visible: cursorPreviewImg.status !== Image.Ready
                                    text: "arrow_selector_tool"
                                    iconSize: 20
                                    color: cursorCard.selected
                                        ? Appearance.colors.colPrimary
                                        : Appearance.colors.colSubtext
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: cursorCard.modelData.displayName || cursorCard.modelData.name
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    font.weight: cursorCard.selected ? Font.DemiBold : Font.Medium
                                    color: cursorCard.selected
                                        ? Appearance.colors.colOnPrimaryContainer
                                        : Appearance.colors.colOnLayer1
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: cursorCard.modelData.userInstalled ? Translation.tr("Custom") : Translation.tr("System")
                                    font.pixelSize: 10
                                    color: cursorCard.selected
                                        ? Appearance.colors.colOnPrimaryContainer
                                        : Appearance.colors.colSubtext
                                    opacity: 0.78
                                }
                            }

                            RippleButton {
                                visible: Boolean(cursorCard.modelData.userInstalled)
                                implicitWidth: 26; implicitHeight: 26
                                padding: 0
                                buttonRadius: Appearance.rounding.full
                                onClicked: SystemThemeService.deleteTheme(cursorCard.modelData.name)
                                contentItem: MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "delete"
                                    iconSize: 15
                                    color: Appearance.colors.colError
                                }
                                StyledToolTip { text: Translation.tr("Delete custom theme") }
                            }

                            MaterialSymbol {
                                visible: cursorCard.selected
                                text: "check_circle"
                                iconSize: 18
                                color: Appearance.colors.colPrimary
                            }
                        }
                    }
                }
            }

            ConfigSpinBox {
                icon: "open_in_full"
                text: Translation.tr("Cursor size")
                value: SystemThemeService.currentCursorSize
                from: 16
                to: 64
                stepSize: 2
                onValueChanged: {
                    if (value !== SystemThemeService.currentCursorSize && SystemThemeService.currentCursorTheme.length > 0) {
                        SystemThemeService.applyCursor(SystemThemeService.currentCursorTheme, value);
                    } else if (value !== SystemThemeService.currentCursorSize) {
                        SystemThemeService.currentCursorSize = value;
                    }
                }
            }
        }

        // App Icon Theme
        ContentSubsection {
            title: Translation.tr("App icon style")
            tooltip: Translation.tr("Select or import an icon theme")

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                RippleButtonWithIcon {
                    materialIcon: "upload_file"
                    mainText: Translation.tr("Import archive")
                    buttonRadius: Appearance.rounding.full
                    implicitHeight: 32
                    onClicked: iconArchiveDialog.open()
                }

                RippleButtonWithIcon {
                    materialIcon: "folder_open"
                    mainText: Translation.tr("Import folder")
                    buttonRadius: Appearance.rounding.full
                    implicitHeight: 32
                    onClicked: iconFolderDialog.open()
                }

                Item { Layout.fillWidth: true }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: SystemThemeService.iconThemes

                    delegate: Rectangle {
                        id: iconCard
                        required property var modelData
                        readonly property bool selected: SystemThemeService.currentIconTheme === modelData.name

                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        implicitHeight: 54
                        radius: Appearance.rounding.small
                        color: iconCard.selected
                            ? Appearance.colors.colPrimaryContainer
                            : (iconMouse.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2)
                        border.width: iconCard.selected ? 1.5 : 1
                        border.color: iconCard.selected
                            ? Appearance.colors.colPrimary
                            : Appearance.colors.colLayer0Border

                        Behavior on color { ColorAnimation { duration: 120 } }

                        MouseArea {
                            id: iconMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SystemThemeService.applyIcon(iconCard.modelData.name)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            // Real sample icon preview container
                            Rectangle {
                                width: 34; height: 34; radius: 8
                                color: Appearance.colors.colLayer1

                                Image {
                                    id: iconPreviewImg
                                    anchors.centerIn: parent
                                    width: 24; height: 24
                                    source: iconCard.modelData.previewUrl || ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    sourceSize: Qt.size(48, 48)
                                    visible: status === Image.Ready
                                }

                                MaterialSymbol {
                                    anchors.centerIn: parent
                                    visible: iconPreviewImg.status !== Image.Ready
                                    text: "apps"
                                    iconSize: 20
                                    color: iconCard.selected
                                        ? Appearance.colors.colPrimary
                                        : Appearance.colors.colSubtext
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: iconCard.modelData.displayName || iconCard.modelData.name
                                    font.pixelSize: Appearance.font.pixelSize.small
                                    font.weight: iconCard.selected ? Font.DemiBold : Font.Medium
                                    color: iconCard.selected
                                        ? Appearance.colors.colOnPrimaryContainer
                                        : Appearance.colors.colOnLayer1
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: iconCard.modelData.userInstalled ? Translation.tr("Custom") : Translation.tr("System")
                                    font.pixelSize: 10
                                    color: iconCard.selected
                                        ? Appearance.colors.colOnPrimaryContainer
                                        : Appearance.colors.colSubtext
                                    opacity: 0.78
                                }
                            }

                            RippleButton {
                                visible: Boolean(iconCard.modelData.userInstalled)
                                implicitWidth: 26; implicitHeight: 26
                                padding: 0
                                buttonRadius: Appearance.rounding.full
                                onClicked: SystemThemeService.deleteTheme(iconCard.modelData.name)
                                contentItem: MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "delete"
                                    iconSize: 15
                                    color: Appearance.colors.colError
                                }
                                StyledToolTip { text: Translation.tr("Delete custom theme") }
                            }

                            MaterialSymbol {
                                visible: iconCard.selected
                                text: "check_circle"
                                iconSize: 18
                                color: Appearance.colors.colPrimary
                            }
                        }
                    }
                }
            }
        }
    }

    ContentSection {
        icon: "text_format"
        title: Translation.tr("Fonts")

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            RippleButtonWithIcon {
                materialIcon: "upload_file"
                mainText: Translation.tr("Import font / archive")
                buttonRadius: Appearance.rounding.full
                implicitHeight: 32
                onClicked: fontFileDialog.open()
            }

            RippleButtonWithIcon {
                materialIcon: "folder_open"
                mainText: Translation.tr("Import folder")
                buttonRadius: Appearance.rounding.full
                implicitHeight: 32
                onClicked: fontFolderDialog.open()
            }

            Item { Layout.fillWidth: true }

            RippleButtonWithIcon {
                materialIcon: "refresh"
                mainText: Translation.tr("Refresh")
                buttonRadius: Appearance.rounding.full
                implicitHeight: 32
                onClicked: SystemThemeService.refreshFonts()
            }
        }

        // Font import status banner
        Rectangle {
            visible: SystemThemeService.fontStatusMessage.length > 0
            Layout.fillWidth: true
            implicitHeight: fontStatusRow.implicitHeight + 14
            radius: Appearance.rounding.small
            color: SystemThemeService.fontStatusIsError
                ? Appearance.colors.colErrorContainer
                : Appearance.colors.colPrimaryContainer

            RowLayout {
                id: fontStatusRow
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8

                MaterialSymbol {
                    text: SystemThemeService.fontStatusIsError ? "error" : "check_circle"
                    iconSize: 16
                    color: SystemThemeService.fontStatusIsError
                        ? Appearance.colors.colOnErrorContainer
                        : Appearance.colors.colOnPrimaryContainer
                }

                StyledText {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: SystemThemeService.fontStatusIsError
                        ? Appearance.colors.colOnErrorContainer
                        : Appearance.colors.colOnPrimaryContainer
                    text: SystemThemeService.fontStatusMessage
                }

                RippleButton {
                    implicitWidth: 22
                    implicitHeight: 22
                    padding: 0
                    buttonRadius: Appearance.rounding.full
                    onClicked: SystemThemeService.fontStatusMessage = ""
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        text: "close"
                        iconSize: 14
                        color: SystemThemeService.fontStatusIsError
                            ? Appearance.colors.colOnErrorContainer
                            : Appearance.colors.colOnPrimaryContainer
                    }
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Main font")
            tooltip: Translation.tr("Used for general UI text")

            FontPickerDropdown {
                currentFamily: Config.options.appearance.fonts.main
                onFamilySelected: fam => Config.options.appearance.fonts.main = fam
            }
        }

        ContentSubsection {
            title: Translation.tr("Numbers font")
            tooltip: Translation.tr("Used for displaying numbers")

            FontPickerDropdown {
                currentFamily: Config.options.appearance.fonts.numbers
                onFamilySelected: fam => Config.options.appearance.fonts.numbers = fam
            }
        }

        ContentSubsection {
            title: Translation.tr("Title font")
            tooltip: Translation.tr("Used for headings and titles")

            FontPickerDropdown {
                currentFamily: Config.options.appearance.fonts.title
                onFamilySelected: fam => Config.options.appearance.fonts.title = fam
            }
        }

        ContentSubsection {
            title: Translation.tr("Monospace font")
            tooltip: Translation.tr("Used for code and terminal")

            FontPickerDropdown {
                currentFamily: Config.options.appearance.fonts.monospace
                onFamilySelected: fam => Config.options.appearance.fonts.monospace = fam
            }
        }

        ContentSubsection {
            title: Translation.tr("Nerd font icons")
            tooltip: Translation.tr("Font used for Nerd Font icons")

            FontPickerDropdown {
                currentFamily: Config.options.appearance.fonts.iconNerd
                onFamilySelected: fam => Config.options.appearance.fonts.iconNerd = fam
            }
        }

        ContentSubsection {
            title: Translation.tr("Reading font")
            tooltip: Translation.tr("Used for reading large blocks of text")

            FontPickerDropdown {
                currentFamily: Config.options.appearance.fonts.reading
                onFamilySelected: fam => Config.options.appearance.fonts.reading = fam
            }
        }

        ContentSubsection {
            title: Translation.tr("Expressive font")
            tooltip: Translation.tr("Used for decorative/expressive text")

            FontPickerDropdown {
                currentFamily: Config.options.appearance.fonts.expressive
                onFamilySelected: fam => Config.options.appearance.fonts.expressive = fam
            }
        }
    }

}
