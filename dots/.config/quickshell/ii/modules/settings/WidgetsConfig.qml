import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets

ContentPage {
    id: backgroundConfigPage
    forceWidth: true

    readonly property var shapeOptions: [
        { displayName: Translation.tr("Cookie 4"), icon: "cookie", value: "Cookie4Sided" },
        { displayName: Translation.tr("Cookie 12"), icon: "cookie", value: "Cookie12Sided" },
        { displayName: Translation.tr("Circle"), icon: "circle", value: "Circle" },
        { displayName: Translation.tr("Heart"), icon: "favorite", value: "Heart" },
        { displayName: Translation.tr("Gem"), icon: "diamond", value: "Gem" },
        { displayName: Translation.tr("Clover"), icon: "energy_program_saving", value: "Clover4Leaf" },
        { displayName: Translation.tr("Flower"), icon: "local_florist", value: "Flower" },
        { displayName: Translation.tr("Sunny"), icon: "wb_sunny", value: "Sunny" },
    ]

    ContentSection {
        id: settingsTodo
        icon: "checklist"
        title: Translation.tr("Widget: To-Do")

        ConfigRow {
            Layout.fillWidth: true
            ConfigSwitch {
                buttonIcon: "check"
                text: Translation.tr("Enable")
                checked: Config.options?.background?.widgets?.todo?.enable ?? false
                onCheckedChanged: {
                    Config.options.background.widgets.todo.enable = checked;
                }
            }
        }

        ContentSubsection {
            visible: Config.options?.background?.widgets?.todo?.enable ?? false
            title: Translation.tr("Placement strategy")

            ConfigSelectionArray {
                currentValue: Config.options?.background?.widgets?.todo?.placementStrategy ?? "free"
                onSelected: newValue => {
                    Config.options.background.widgets.todo.placementStrategy = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Draggable"),
                        icon: "drag_pan",
                        value: "free"
                    },
                    {
                        displayName: Translation.tr("Least busy"),
                        icon: "category",
                        value: "leastBusy"
                    },
                    {
                        displayName: Translation.tr("Most busy"),
                        icon: "shapes",
                        value: "mostBusy"
                    }
                ]
            }
        }

        ConfigSpinBox {
            visible: Config.options?.background?.widgets?.todo?.enable ?? false
            icon: "format_list_numbered"
            text: Translation.tr("Max tasks shown")
            value: Config.options?.background?.widgets?.todo?.maxTasks ?? 5
            from: 1
            to: 10
            stepSize: 1
            onValueChanged: {
                Config.options.background.widgets.todo.maxTasks = value;
            }
        }

        ConfigSwitch {
            visible: Config.options?.background?.widgets?.todo?.enable ?? false
            buttonIcon: "priority_high"
            text: Translation.tr("Prioritize highest-priority tasks first")
            checked: Config.options?.background?.widgets?.todo?.sortByPriority ?? true
            onCheckedChanged: {
                Config.options.background.widgets.todo.sortByPriority = checked;
            }
        }

        ConfigSwitch {
            visible: Config.options?.background?.widgets?.todo?.enable ?? false
            buttonIcon: "event"
            text: Translation.tr("Show due dates")
            checked: Config.options?.background?.widgets?.todo?.showDueDate ?? true
            onCheckedChanged: {
                Config.options.background.widgets.todo.showDueDate = checked;
            }
        }
    }

    ContentSection {
        id: settingsClock
        icon: "clock_loader_40"
        title: Translation.tr("Widget: Clock")

        function stylePresent(styleName) {
            if (!Config.options.background.widgets.clock.showOnlyWhenLocked && Config.options.background.widgets.clock.style === styleName) {
                return true;
            }
            if (Config.options.background.widgets.clock.styleLocked === styleName) {
                return true;
            }
            return false;
        }

        readonly property bool digitalPresent: stylePresent("digital")
        readonly property bool cookiePresent: stylePresent("cookie")

        ConfigRow {
            Layout.fillWidth: true

            ConfigSwitch {
                Layout.fillWidth: false
                buttonIcon: "check"
                text: Translation.tr("Enable")
                checked: Config.options.background.widgets.clock.enable
                onCheckedChanged: {
                    Config.options.background.widgets.clock.enable = checked;
                }
            }
            Item {
                Layout.fillWidth: true
            }
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: Config.options.background.widgets.clock.placementStrategy
                onSelected: newValue => {
                    Config.options.background.widgets.clock.placementStrategy = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Draggable"),
                        icon: "drag_pan",
                        value: "free"
                    },
                    {
                        displayName: Translation.tr("Least busy"),
                        icon: "category",
                        value: "leastBusy"
                    },
                    {
                        displayName: Translation.tr("Most busy"),
                        icon: "shapes",
                        value: "mostBusy"
                    },
                ]
            }
        }

        ConfigSwitch {
            buttonIcon: "lock_clock"
            text: Translation.tr("Show only when locked")
            checked: Config.options.background.widgets.clock.showOnlyWhenLocked
            onCheckedChanged: {
                Config.options.background.widgets.clock.showOnlyWhenLocked = checked;
            }
        }

        ConfigRow {
            ContentSubsection {
                visible: !Config.options.background.widgets.clock.showOnlyWhenLocked
                title: Translation.tr("Clock style")
                Layout.fillWidth: true
                ConfigSelectionArray {
                    currentValue: Config.options.background.widgets.clock.style
                    onSelected: newValue => {
                        Config.options.background.widgets.clock.style = newValue;
                    }
                    options: [
                        {
                            displayName: Translation.tr("Digital"),
                            icon: "timer_10",
                            value: "digital"
                        },
                        {
                            displayName: Translation.tr("Cookie"),
                            icon: "cookie",
                            value: "cookie"
                        }
                    ]
                }
            }

            ContentSubsection {
                title: Translation.tr("Clock style (locked)")
                Layout.fillWidth: false
                ConfigSelectionArray {
                    currentValue: Config.options.background.widgets.clock.styleLocked
                    onSelected: newValue => {
                        Config.options.background.widgets.clock.styleLocked = newValue;
                    }
                    options: [
                        {
                            displayName: Translation.tr("Digital"),
                            icon: "timer_10",
                            value: "digital"
                        },
                        {
                            displayName: Translation.tr("Cookie"),
                            icon: "cookie",
                            value: "cookie"
                        }
                    ]
                }
            }
        }

        ContentSubsection {
            visible: settingsClock.digitalPresent
            title: Translation.tr("Digital clock settings")
            tooltip: Translation.tr("Font width and roundness settings are only available for some fonts like Google Sans Flex")

            ConfigRow {
                uniform: true
                ContentSubsection {
                    title: Translation.tr("Style")
                    Layout.fillWidth: false
                    ConfigSelectionArray {
                        currentValue: Config.options.background.widgets.clock.digital.style
                        onSelected: newValue => {
                            Config.options.background.widgets.clock.digital.style = newValue;
                        }
                        options: [
                            {
                                displayName: Translation.tr("Stacked"),
                                icon: "grid_view",
                                value: "stacked"
                            },
                            {
                                displayName: Translation.tr("Classic"),
                                icon: "format_align_center",
                                value: "classic"
                            }
                        ]
                    }
                }
                ContentSubsection {
                    visible: Config.options.background.widgets.clock.digital.style === "stacked"
                    title: Translation.tr("Accent colour")
                    Layout.fillWidth: false
                    ConfigSelectionArray {
                        currentValue: Config.options.background.widgets.clock.digital.accent
                        onSelected: newValue => {
                            Config.options.background.widgets.clock.digital.accent = newValue;
                        }
                        options: [
                            {
                                displayName: Translation.tr("Primary"),
                                icon: "palette",
                                value: "primary"
                            },
                            {
                                displayName: Translation.tr("Secondary"),
                                icon: "palette",
                                value: "secondary"
                            },
                            {
                                displayName: Translation.tr("Tertiary"),
                                icon: "palette",
                                value: "tertiary"
                            }
                        ]
                    }
                }
            }

            ConfigRow {
                uniform: true
                ConfigSwitch {
                    visible: Config.options.background.widgets.clock.digital.style === "classic"
                    buttonIcon: "vertical_distribute"
                    text: Translation.tr("Vertical")
                    checked: Config.options.background.widgets.clock.digital.vertical
                    onCheckedChanged: {
                        Config.options.background.widgets.clock.digital.vertical = checked;
                    }
                }
                ConfigSwitch {
                    buttonIcon: "animation"
                    text: Translation.tr("Animate time change")
                    checked: Config.options.background.widgets.clock.digital.animateChange
                    onCheckedChanged: {
                        Config.options.background.widgets.clock.digital.animateChange = checked;
                    }
                }
            }

            ConfigRow {
                uniform: true

                ConfigSwitch {
                    buttonIcon: "date_range"
                    text: Translation.tr("Show date")
                    checked: Config.options.background.widgets.clock.digital.showDate
                    onCheckedChanged: {
                        Config.options.background.widgets.clock.digital.showDate = checked;
                    }
                }
                ConfigSwitch {
                    visible: Config.options.background.widgets.clock.digital.style === "classic"
                    buttonIcon: "activity_zone"
                    text: Translation.tr("Use adaptive alignment")
                    checked: Config.options.background.widgets.clock.digital.adaptiveAlignment
                    onCheckedChanged: {
                        Config.options.background.widgets.clock.digital.adaptiveAlignment = checked;
                    }
                    StyledToolTip {
                        text: Translation.tr("Aligns the date and quote to left, center or right depending on its position on the screen.")
                    }
                }
            }

            MaterialTextArea {
                Layout.fillWidth: true
                placeholderText: Translation.tr("Font family")
                text: Config.options.background.widgets.clock.digital.font.family
                wrapMode: TextEdit.Wrap
                onTextChanged: {
                    Config.options.background.widgets.clock.digital.font.family = text;
                }
            }

            ConfigSpinBox {
                icon: "format_size"
                text: Translation.tr("Font size")
                value: Config.options.background.widgets.clock.digital.font.size
                from: 20
                to: 500
                stepSize: 2
                onValueChanged: {
                    Config.options.background.widgets.clock.digital.font.size = value;
                }
            }

            ConfigRow {
                visible: Config.options.background.widgets.clock.digital.style === "classic"
                uniform: true
                ConfigSpinBox {
                    icon: "format_bold"
                    text: Translation.tr("Font weight")
                    value: Config.options.background.widgets.clock.digital.font.weight
                    from: 100
                    to: 1000
                    stepSize: 50
                    onValueChanged: {
                        Config.options.background.widgets.clock.digital.font.weight = value;
                    }
                }
                ConfigSpinBox {
                    icon: "fit_width"
                    text: Translation.tr("Font width")
                    value: Config.options.background.widgets.clock.digital.font.width
                    from: 25
                    to: 150
                    stepSize: 5
                    onValueChanged: {
                        Config.options.background.widgets.clock.digital.font.width = value;
                    }
                }
            }

            ConfigSpinBox {
                visible: Config.options.background.widgets.clock.digital.style === "classic"
                icon: "line_curve"
                text: Translation.tr("Font roundness")
                value: Config.options.background.widgets.clock.digital.font.roundness
                from: 0
                to: 100
                stepSize: 5
                onValueChanged: {
                    Config.options.background.widgets.clock.digital.font.roundness = value;
                }
            }
        }

        ContentSubsection {
            visible: settingsClock.cookiePresent
            title: Translation.tr("Cookie clock settings")

            ConfigSwitch {
                buttonIcon: "wand_stars"
                text: Translation.tr("Auto styling with Gemini")
                checked: Config.options.background.widgets.clock.cookie.aiStyling
                onCheckedChanged: {
                    Config.options.background.widgets.clock.cookie.aiStyling = checked;
                }
                StyledToolTip {
                    text: Translation.tr("Uses Gemini to categorize the wallpaper then picks a preset based on it.\nYou'll need to set Gemini API key on the left sidebar first.\nImages are downscaled for performance, but just to be safe,\ndo not select wallpapers with sensitive information.")
                }
            }

            ConfigSwitch {
                buttonIcon: "airwave"
                text: Translation.tr("Use old sine wave cookie implementation")
                checked: Config.options.background.widgets.clock.cookie.useSineCookie
                onCheckedChanged: {
                    Config.options.background.widgets.clock.cookie.useSineCookie = checked;
                }
                StyledToolTip {
                    text: Translation.tr("Looks a bit softer and more consistent with different number of sides,\nbut has less impressive morphing")
                }
            }

            ConfigSpinBox {
                icon: "add_triangle"
                text: Translation.tr("Sides")
                value: Config.options.background.widgets.clock.cookie.sides
                from: 0
                to: 40
                stepSize: 1
                onValueChanged: {
                    Config.options.background.widgets.clock.cookie.sides = value;
                }
            }

            ConfigSwitch {
                buttonIcon: "autoplay"
                text: Translation.tr("Constantly rotate")
                checked: Config.options.background.widgets.clock.cookie.constantlyRotate
                onCheckedChanged: {
                    Config.options.background.widgets.clock.cookie.constantlyRotate = checked;
                }
                StyledToolTip {
                    text: Translation.tr("Makes the clock always rotate. This is extremely expensive\n(expect 50% usage on Intel UHD Graphics) and thus impractical.")
                }
            }

            ConfigRow {

                ConfigSwitch {
                    enabled: Config.options.background.widgets.clock.cookie.dialNumberStyle === "dots" || Config.options.background.widgets.clock.cookie.dialNumberStyle === "full"
                    buttonIcon: "brightness_7"
                    text: Translation.tr("Hour marks")
                    checked: Config.options.background.widgets.clock.cookie.hourMarks
                    onEnabledChanged: {
                        checked = Config.options.background.widgets.clock.cookie.hourMarks;
                    }
                    onCheckedChanged: {
                        Config.options.background.widgets.clock.cookie.hourMarks = checked;
                    }
                    StyledToolTip {
                        text: Translation.tr("Can only be turned on using the 'Dots' or 'Full' dial style for aesthetic reasons")
                    }
                }

                ConfigSwitch {
                    enabled: Config.options.background.widgets.clock.cookie.dialNumberStyle !== "numbers"
                    buttonIcon: "timer_10"
                    text: Translation.tr("Digits in the middle")
                    checked: Config.options.background.widgets.clock.cookie.timeIndicators
                    onEnabledChanged: {
                        checked = Config.options.background.widgets.clock.cookie.timeIndicators;
                    }
                    onCheckedChanged: {
                        Config.options.background.widgets.clock.cookie.timeIndicators = checked;
                    }
                    StyledToolTip {
                        text: Translation.tr("Can't be turned on when using 'Numbers' dial style for aesthetic reasons")
                    }
                }
            }
        }

        ContentSubsection {
            visible: settingsClock.cookiePresent
            title: Translation.tr("Dial style")
            ConfigSelectionArray {
                currentValue: Config.options.background.widgets.clock.cookie.dialNumberStyle
                onSelected: newValue => {
                    Config.options.background.widgets.clock.cookie.dialNumberStyle = newValue;
                    if (newValue !== "dots" && newValue !== "full") {
                        Config.options.background.widgets.clock.cookie.hourMarks = false;
                    }
                    if (newValue === "numbers") {
                        Config.options.background.widgets.clock.cookie.timeIndicators = false;
                    }
                }
                options: [
                    {
                        displayName: "",
                        icon: "block",
                        value: "none"
                    },
                    {
                        displayName: Translation.tr("Dots"),
                        icon: "graph_6",
                        value: "dots"
                    },
                    {
                        displayName: Translation.tr("Full"),
                        icon: "history_toggle_off",
                        value: "full"
                    },
                    {
                        displayName: Translation.tr("Numbers"),
                        icon: "counter_1",
                        value: "numbers"
                    }
                ]
            }
        }

        ContentSubsection {
            visible: settingsClock.cookiePresent
            title: Translation.tr("Hour hand")
            ConfigSelectionArray {
                currentValue: Config.options.background.widgets.clock.cookie.hourHandStyle
                onSelected: newValue => {
                    Config.options.background.widgets.clock.cookie.hourHandStyle = newValue;
                }
                options: [
                    {
                        displayName: "",
                        icon: "block",
                        value: "hide"
                    },
                    {
                        displayName: Translation.tr("Classic"),
                        icon: "radio",
                        value: "classic"
                    },
                    {
                        displayName: Translation.tr("Hollow"),
                        icon: "circle",
                        value: "hollow"
                    },
                    {
                        displayName: Translation.tr("Fill"),
                        icon: "eraser_size_5",
                        value: "fill"
                    },
                ]
            }
        }

        ContentSubsection {
            visible: settingsClock.cookiePresent
            title: Translation.tr("Minute hand")

            ConfigSelectionArray {
                currentValue: Config.options.background.widgets.clock.cookie.minuteHandStyle
                onSelected: newValue => {
                    Config.options.background.widgets.clock.cookie.minuteHandStyle = newValue;
                }
                options: [
                    {
                        displayName: "",
                        icon: "block",
                        value: "hide"
                    },
                    {
                        displayName: Translation.tr("Classic"),
                        icon: "radio",
                        value: "classic"
                    },
                    {
                        displayName: Translation.tr("Thin"),
                        icon: "line_end",
                        value: "thin"
                    },
                    {
                        displayName: Translation.tr("Medium"),
                        icon: "eraser_size_2",
                        value: "medium"
                    },
                    {
                        displayName: Translation.tr("Bold"),
                        icon: "eraser_size_4",
                        value: "bold"
                    },
                ]
            }
        }

        ContentSubsection {
            visible: settingsClock.cookiePresent
            title: Translation.tr("Second hand")

            ConfigSelectionArray {
                currentValue: Config.options.background.widgets.clock.cookie.secondHandStyle
                onSelected: newValue => {
                    Config.options.background.widgets.clock.cookie.secondHandStyle = newValue;
                }
                options: [
                    {
                        displayName: "",
                        icon: "block",
                        value: "hide"
                    },
                    {
                        displayName: Translation.tr("Classic"),
                        icon: "radio",
                        value: "classic"
                    },
                    {
                        displayName: Translation.tr("Line"),
                        icon: "line_end",
                        value: "line"
                    },
                    {
                        displayName: Translation.tr("Dot"),
                        icon: "adjust",
                        value: "dot"
                    },
                ]
            }
        }

        ContentSubsection {
            visible: settingsClock.cookiePresent
            title: Translation.tr("Date style")

            ConfigSelectionArray {
                currentValue: Config.options.background.widgets.clock.cookie.dateStyle
                onSelected: newValue => {
                    Config.options.background.widgets.clock.cookie.dateStyle = newValue;
                }
                options: [
                    {
                        displayName: "",
                        icon: "block",
                        value: "hide"
                    },
                    {
                        displayName: Translation.tr("Bubble"),
                        icon: "bubble_chart",
                        value: "bubble"
                    },
                    {
                        displayName: Translation.tr("Border"),
                        icon: "rotate_right",
                        value: "border"
                    },
                    {
                        displayName: Translation.tr("Rect"),
                        icon: "rectangle",
                        value: "rect"
                    }
                ]
            }
        }

        ContentSubsection {
            title: Translation.tr("Quote")

            ConfigSwitch {
                buttonIcon: "check"
                text: Translation.tr("Enable")
                checked: Config.options.background.widgets.clock.quote.enable
                onCheckedChanged: {
                    Config.options.background.widgets.clock.quote.enable = checked;
                }
            }
            MaterialTextArea {
                Layout.fillWidth: true
                placeholderText: Translation.tr("Quote")
                text: Config.options.background.widgets.clock.quote.text
                wrapMode: TextEdit.Wrap
                onTextChanged: {
                    Config.options.background.widgets.clock.quote.text = text;
                }
            }
        }
    }

    ContentSection {
        icon: "weather_mix"
        title: Translation.tr("Widget: Weather")

        ConfigRow {
            Layout.fillWidth: true

            ConfigSwitch {
                Layout.fillWidth: false
                buttonIcon: "check"
                text: Translation.tr("Enable")
                checked: Config.options.background.widgets.weather.enable
                onCheckedChanged: {
                    Config.options.background.widgets.weather.enable = checked;
                }
            }
            Item {
                Layout.fillWidth: true
            }
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: Config.options.background.widgets.weather.placementStrategy
                onSelected: newValue => {
                    Config.options.background.widgets.weather.placementStrategy = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Draggable"),
                        icon: "drag_pan",
                        value: "free"
                    },
                    {
                        displayName: Translation.tr("Least busy"),
                        icon: "category",
                        value: "leastBusy"
                    },
                    {
                        displayName: Translation.tr("Most busy"),
                        icon: "shapes",
                        value: "mostBusy"
                    },
                ]
            }
        }

        ConfigRow {
            Layout.fillWidth: true

            ConfigSwitch {
                Layout.fillWidth: false
                buttonIcon: "vertical_align_center"
                text: Translation.tr("Show high and low")
                checked: Config.options.background.widgets.weather.showHighLow ?? true
                onCheckedChanged: {
                    Config.options.background.widgets.weather.showHighLow = checked;
                }
            }
            Item {
                Layout.fillWidth: true
            }
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: Config.options.background.widgets.weather.sizeMode ?? "3x1"
                onSelected: newValue => {
                    Config.options.background.widgets.weather.sizeMode = newValue;
                }
                options: [
                    { displayName: "1x1", icon: "crop_square", value: "1x1" },
                    { displayName: "2x1", icon: "crop_16_9", value: "2x1" },
                    { displayName: "3x1", icon: "view_column", value: "3x1" },
                    { displayName: "3x2", icon: "grid_view", value: "3x2" }
                ]
            }
        }
    }

    ContentSection {
        icon: "music_note"
        title: Translation.tr("Widget: Media player")

        ConfigRow {
            Layout.fillWidth: true

            ConfigSwitch {
                Layout.fillWidth: false
                buttonIcon: "check"
                text: Translation.tr("Enable")
                checked: Config.options.background.widgets.mediaPlayer?.enable ?? false
                onCheckedChanged: {
                    Config.options.background.widgets.mediaPlayer.enable = checked;
                }
            }
            Item {
                Layout.fillWidth: true
            }
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: Config.options.background.widgets.mediaPlayer?.placementStrategy ?? "free"
                onSelected: newValue => {
                    Config.options.background.widgets.mediaPlayer.placementStrategy = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Draggable"),
                        icon: "drag_pan",
                        value: "free"
                    },
                    {
                        displayName: Translation.tr("Least busy"),
                        icon: "category",
                        value: "leastBusy"
                    },
                    {
                        displayName: Translation.tr("Most busy"),
                        icon: "shapes",
                        value: "mostBusy"
                    },
                ]
            }
        }

        ConfigRow {
            Layout.fillWidth: true

            Item {
                Layout.fillWidth: true
            }
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: Config.options.background.widgets.mediaPlayer?.sizeMode ?? "3x2"
                onSelected: newValue => {
                    Config.options.background.widgets.mediaPlayer.sizeMode = newValue;
                }
                options: [
                    { displayName: "3x2", icon: "grid_view", value: "3x2" },
                    { displayName: "2x2", icon: "crop_square", value: "2x2" },
                    { displayName: "2x1", icon: "crop_16_9", value: "2x1" },
                    { displayName: "1x1", icon: "crop_square", value: "1x1" }
                ]
            }
        }
    }

    ContentSection {
        icon: "bar_chart"
        title: Translation.tr("Widget: Usage")

        ConfigRow {
            Layout.fillWidth: true

            ConfigSwitch {
                Layout.fillWidth: false
                buttonIcon: "check"
                text: Translation.tr("Enable")
                checked: Config.options.background.widgets.usage.enable
                onCheckedChanged: {
                    Config.options.background.widgets.usage.enable = checked;
                }
            }
            ConfigSwitch {
                Layout.fillWidth: false
                buttonIcon: "contract"
                text: Translation.tr("Compact")
                checked: Config.options.background.widgets.usage.compact
                onCheckedChanged: {
                    Config.options.background.widgets.usage.compact = checked;
                }
            }
            Item {
                Layout.fillWidth: true
            }
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: Config.options.background.widgets.usage.placementStrategy
                onSelected: newValue => {
                    Config.options.background.widgets.usage.placementStrategy = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Draggable"),
                        icon: "drag_pan",
                        value: "free"
                    },
                    {
                        displayName: Translation.tr("Least busy"),
                        icon: "category",
                        value: "leastBusy"
                    },
                    {
                        displayName: Translation.tr("Most busy"),
                        icon: "shapes",
                        value: "mostBusy"
                    },
                ]
            }
        }
    }

    ContentSection {
        id: settingsSystemMonitor
        icon: "developer_board"
        title: Translation.tr("Widget: System Monitor")

        ConfigRow {
            Layout.fillWidth: true

            ConfigSwitch {
                Layout.fillWidth: false
                buttonIcon: "check"
                text: Translation.tr("Enable")
                checked: Config.options.background.widgets.systemMonitor.enable
                onCheckedChanged: {
                    Config.options.background.widgets.systemMonitor.enable = checked;
                }
            }
            Item {
                Layout.fillWidth: true
            }
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: Config.options.background.widgets.systemMonitor.placementStrategy
                onSelected: newValue => {
                    Config.options.background.widgets.systemMonitor.placementStrategy = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Draggable"),
                        icon: "drag_pan",
                        value: "free"
                    },
                    {
                        displayName: Translation.tr("Least busy"),
                        icon: "category",
                        value: "leastBusy"
                    },
                    {
                        displayName: Translation.tr("Most busy"),
                        icon: "shapes",
                        value: "mostBusy"
                    },
                ]
            }
        }

        ConfigRow {
            visible: Config.options.background.widgets.systemMonitor.enable
            Layout.fillWidth: true
            uniform: true

            ConfigSwitch {
                buttonIcon: "vertical_distribute"
                text: Translation.tr("Vertical")
                checked: Config.options.background.widgets.systemMonitor.vertical
                onCheckedChanged: {
                    Config.options.background.widgets.systemMonitor.vertical = checked;
                }
            }
            Item {
                Layout.fillWidth: true
            }
        }

        ContentSubsection {
            visible: Config.options.background.widgets.systemMonitor.enable
            title: Translation.tr("Resources & shapes")
            Layout.fillWidth: true

            ConfigRow {
                Layout.fillWidth: true
                uniform: true

                ConfigSwitch {
                    id: cpuSwitch
                    buttonIcon: "planner_review"
                    text: Translation.tr("CPU")
                    checked: Config.options.background.widgets.systemMonitor.showCpu ?? true
                    onCheckedChanged: {
                        Config.options.background.widgets.systemMonitor.showCpu = checked;
                    }
                }
                StyledComboBox {
                    enabled: cpuSwitch.checked
                    opacity: enabled ? 1.0 : 0.38
                    textRole: "displayName"
                    model: backgroundConfigPage.shapeOptions
                    currentIndex: {
                        const val = Config.options.background.widgets.systemMonitor.shapeCpu ?? "Gem";
                        const idx = model.findIndex(item => item.value === val);
                        return idx !== -1 ? idx : 4;
                    }
                    onActivated: index => {
                        Config.options.background.widgets.systemMonitor.shapeCpu = model[index].value;
                    }
                }
            }

            ConfigRow {
                Layout.fillWidth: true
                uniform: true

                ConfigSwitch {
                    id: ramSwitch
                    buttonIcon: "memory"
                    text: Translation.tr("RAM")
                    checked: Config.options.background.widgets.systemMonitor.showRam ?? true
                    onCheckedChanged: {
                        Config.options.background.widgets.systemMonitor.showRam = checked;
                    }
                }
                StyledComboBox {
                    enabled: ramSwitch.checked
                    opacity: enabled ? 1.0 : 0.38
                    textRole: "displayName"
                    model: backgroundConfigPage.shapeOptions
                    currentIndex: {
                        const val = Config.options.background.widgets.systemMonitor.shapeRam ?? "Cookie4Sided";
                        const idx = model.findIndex(item => item.value === val);
                        return idx !== -1 ? idx : 0;
                    }
                    onActivated: index => {
                        Config.options.background.widgets.systemMonitor.shapeRam = model[index].value;
                    }
                }
            }

            ConfigRow {
                Layout.fillWidth: true
                uniform: true

                ConfigSwitch {
                    id: diskSwitch
                    buttonIcon: "storage"
                    text: Translation.tr("Disk")
                    checked: Config.options.background.widgets.systemMonitor.showDisk ?? true
                    onCheckedChanged: {
                        Config.options.background.widgets.systemMonitor.showDisk = checked;
                    }
                }
                StyledComboBox {
                    enabled: diskSwitch.checked
                    opacity: enabled ? 1.0 : 0.38
                    textRole: "displayName"
                    model: backgroundConfigPage.shapeOptions
                    currentIndex: {
                        const val = Config.options.background.widgets.systemMonitor.shapeDisk ?? "Cookie12Sided";
                        const idx = model.findIndex(item => item.value === val);
                        return idx !== -1 ? idx : 1;
                    }
                    onActivated: index => {
                        Config.options.background.widgets.systemMonitor.shapeDisk = model[index].value;
                    }
                }
            }

            ConfigRow {
                Layout.fillWidth: true
                uniform: true

                ConfigSwitch {
                    id: swapSwitch
                    buttonIcon: "swap_horiz"
                    text: Translation.tr("Swap")
                    checked: Config.options.background.widgets.systemMonitor.showSwap ?? false
                    onCheckedChanged: {
                        Config.options.background.widgets.systemMonitor.showSwap = checked;
                    }
                }
                StyledComboBox {
                    enabled: swapSwitch.checked
                    opacity: enabled ? 1.0 : 0.38
                    textRole: "displayName"
                    model: backgroundConfigPage.shapeOptions
                    currentIndex: {
                        const val = Config.options.background.widgets.systemMonitor.shapeSwap ?? "Clover4Leaf";
                        const idx = model.findIndex(item => item.value === val);
                        return idx !== -1 ? idx : 5;
                    }
                    onActivated: index => {
                        Config.options.background.widgets.systemMonitor.shapeSwap = model[index].value;
                    }
                }
            }

            ConfigRow {
                Layout.fillWidth: true
                uniform: true

                ConfigSwitch {
                    id: batterySwitch
                    buttonIcon: "battery_charging_full"
                    text: Translation.tr("Battery")
                    checked: Config.options.background.widgets.systemMonitor.showBattery ?? false
                    onCheckedChanged: {
                        Config.options.background.widgets.systemMonitor.showBattery = checked;
                    }
                }
                StyledComboBox {
                    enabled: batterySwitch.checked
                    opacity: enabled ? 1.0 : 0.38
                    textRole: "displayName"
                    model: backgroundConfigPage.shapeOptions
                    currentIndex: {
                        const val = Config.options.background.widgets.systemMonitor.shapeBattery ?? "Cookie12Sided";
                        const idx = model.findIndex(item => item.value === val);
                        return idx !== -1 ? idx : 1;
                    }
                    onActivated: index => {
                        Config.options.background.widgets.systemMonitor.shapeBattery = model[index].value;
                    }
                }
            }
        }

        ConfigRow {
            visible: Config.options.background.widgets.systemMonitor.enable
            Layout.fillWidth: true
            uniform: true

            ConfigSwitch {
                buttonIcon: "waves"
                text: Translation.tr("Animate the fill (wave)")
                checked: Config.options.background.widgets.systemMonitor.waveAnimation
                onCheckedChanged: {
                    Config.options.background.widgets.systemMonitor.waveAnimation = checked;
                }
            }
        }

        ContentSubsection {
            visible: Config.options.background.widgets.systemMonitor.enable && Config.options.background.widgets.systemMonitor.waveAnimation
            title: Translation.tr("Wave intensity")
            Layout.fillWidth: true
            ConfigSelectionArray {
                currentValue: Config.options.background.widgets.systemMonitor.waveIntensity ?? "moderate"
                onSelected: newValue => {
                    Config.options.background.widgets.systemMonitor.waveIntensity = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Subtle"),
                        icon: "water_drop",
                        value: "subtle"
                    },
                    {
                        displayName: Translation.tr("Moderate"),
                        icon: "waves",
                        value: "moderate"
                    },
                    {
                        displayName: Translation.tr("Intense"),
                        icon: "tsunami",
                        value: "intense"
                    }
                ]
            }
        }
    }

    ContentSection {
        id: settingsVisualizer
        icon: "equalizer"
        title: Translation.tr("Widget: Audio Visualizer")

        ConfigRow {
            Layout.fillWidth: true

            ConfigSwitch {
                Layout.fillWidth: false
                buttonIcon: "check"
                text: Translation.tr("Enable")
                checked: Config.options.background.widgets.visualizer.enable
                onCheckedChanged: {
                    Config.options.background.widgets.visualizer.enable = checked;
                }
            }
            Item {
                Layout.fillWidth: true
            }
        }

        ConfigSpinBox {
            visible: Config.options.background.widgets.visualizer.enable
            icon: "height"
            text: Translation.tr("Max bar height")
            value: Config.options.background.widgets.visualizer.maxBarHeight
            from: 40
            to: 600
            stepSize: 10
            onValueChanged: {
                Config.options.background.widgets.visualizer.maxBarHeight = value;
            }
        }

        ConfigRow {
            visible: Config.options.background.widgets.visualizer.enable
            Layout.fillWidth: true
            uniform: true

            ConfigSpinBox {
                icon: "width"
                text: Translation.tr("Bar width")
                value: Config.options.background.widgets.visualizer.barWidth
                from: 1
                to: 32
                stepSize: 1
                onValueChanged: {
                    Config.options.background.widgets.visualizer.barWidth = value;
                }
            }

            ConfigSpinBox {
                icon: "space_bar"
                text: Translation.tr("Bar spacing")
                value: Config.options.background.widgets.visualizer.barSpacing
                from: 0
                to: 32
                stepSize: 1
                onValueChanged: {
                    Config.options.background.widgets.visualizer.barSpacing = value;
                }
            }
        }
    }

    ContentSection {
        id: settingsCustomImage
        icon: "image"
        title: Translation.tr("Widget: Custom Image")

        ConfigRow {
            Layout.fillWidth: true

            ConfigSwitch {
                Layout.fillWidth: false
                buttonIcon: "check"
                text: Translation.tr("Enable")
                checked: Config.options.background.widgets.customImage.enable
                onCheckedChanged: {
                    Config.options.background.widgets.customImage.enable = checked;
                }
            }
            Item {
                Layout.fillWidth: true
            }
            ConfigSelectionArray {
                Layout.fillWidth: false
                currentValue: Config.options.background.widgets.customImage.placementStrategy
                onSelected: newValue => {
                    Config.options.background.widgets.customImage.placementStrategy = newValue;
                }
                options: [
                    {
                        displayName: Translation.tr("Draggable"),
                        icon: "drag_pan",
                        value: "free"
                    },
                    {
                        displayName: Translation.tr("Least busy"),
                        icon: "category",
                        value: "leastBusy"
                    },
                    {
                        displayName: Translation.tr("Most busy"),
                        icon: "shapes",
                        value: "mostBusy"
                    },
                ]
            }
        }

        ConfigSpinBox {
            id: customImageSizeSpinBox
            visible: Config.options.background.widgets.customImage.enable
            Layout.fillWidth: true
            icon: "photo_size_select_large"
            text: Translation.tr("Size (px)")
            value: Config.options.background.widgets.customImage.size
            from: 80
            to: 800
            stepSize: 10
            onValueChanged: {
                if (Config.options.background.widgets.customImage.size !== value) {
                    Config.options.background.widgets.customImage.size = value;
                }
            }
        }

        Binding {
            target: customImageSizeSpinBox
            property: "value"
            value: Config.options.background.widgets.customImage.size
        }

        ContentSubsection {
            visible: Config.options.background.widgets.customImage.enable
            title: Translation.tr("Image / GIF path (or drag & drop onto widget)")
            Layout.fillWidth: true

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                MaterialTextField {
                    id: imagePathInput
                    Layout.fillWidth: true
                    placeholderText: Translation.tr("Absolute path to image (/path/to/image.png)")
                    text: Config.options.background.widgets.customImage.path
                    onEditingFinished: {
                        Config.options.background.widgets.customImage.path = text.trim();
                    }
                }

                BrowseButton {
                    materialIcon: "image"
                    onClicked: {
                        filePickerProc.running = false;
                        filePickerProc.running = true;
                    }
                }

                Process {
                    id: filePickerProc
                    command: [
                        "bash", "-c",
                        `if command -v kdialog &>/dev/null; then
                            kdialog --geometry 900x600 --getopenfilename "$(xdg-user-dir PICTURES 2>/dev/null || echo $HOME/Pictures)" "*.png *.jpg *.jpeg *.webp *.avif *.gif *.bmp *.tiff|Image Files" --title "Select Widget Image"
                        elif command -v zenity &>/dev/null; then
                            zenity --file-selection --title="Select Widget Image" --file-filter="Images | *.png *.jpg *.jpeg *.webp *.avif *.gif *.bmp *.tiff"
                        fi`
                    ]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const selected = text.trim();
                            if (selected.length > 0) {
                                Config.options.background.widgets.customImage.path = selected;
                            }
                        }
                    }
                }
            }
        }

        ContentSubsection {
            visible: Config.options.background.widgets.customImage.enable
            title: Translation.tr("Shape")
            Layout.fillWidth: true

            ConfigSelectionArray {
                currentValue: Config.options.background.widgets.customImage.shape
                onSelected: newValue => {
                    Config.options.background.widgets.customImage.shape = newValue;
                }
                options: [
                    { displayName: Translation.tr("Cookie 4"), icon: "cookie", value: "Cookie4Sided" },
                    { displayName: Translation.tr("Cookie 12"), icon: "cookie", value: "Cookie12Sided" },
                    { displayName: Translation.tr("Circle"), icon: "circle", value: "Circle" },
                    { displayName: Translation.tr("Heart"), icon: "favorite", value: "Heart" },
                    { displayName: Translation.tr("Gem"), icon: "diamond", value: "Gem" },
                    { displayName: Translation.tr("Clover"), icon: "energy_program_saving", value: "Clover4Leaf" },
                    { displayName: Translation.tr("Flower"), icon: "local_florist", value: "Flower" },
                    { displayName: Translation.tr("Sunny"), icon: "wb_sunny", value: "Sunny" },
                    { displayName: Translation.tr("None (Raw)"), icon: "crop_free", value: "None" },
                ]
            }
        }
    }
}
