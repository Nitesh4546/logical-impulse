pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: pillsConfigRoot
    implicitWidth: parent ? parent.width : 500
    implicitHeight: mainLayout.implicitHeight

    readonly property var allKnownItems: [
        { id: "launcher", name: Translation.tr("Launcher"), icon: "apps" },
        { id: "workspaces", name: Translation.tr("Workspaces"), icon: "workspaces" },
        { id: "activeWindow", name: Translation.tr("Active Window"), icon: "desktop_windows" },
        { id: "clock", name: Translation.tr("Clock"), icon: "schedule" },
        { id: "media", name: Translation.tr("Media"), icon: "music_note" },
        { id: "nextEvent", name: Translation.tr("Next Event"), icon: "upcoming" },
        { id: "pomodoro", name: Translation.tr("Pomodoro"), icon: "timer" },
        { id: "stopwatch", name: Translation.tr("Stopwatch"), icon: "watch" },
        { id: "dot", name: Translation.tr("Dot Separator"), icon: "circle" },
        { id: "tray", name: Translation.tr("System Tray"), icon: "shelf_auto_hide" },
        { id: "privacy", name: Translation.tr("Privacy"), icon: "shield" },
        { id: "keepAwake", name: Translation.tr("Keep Awake"), icon: "coffee" },
        { id: "battery", name: Translation.tr("Battery"), icon: "battery_charging_full" },
        { id: "network", name: Translation.tr("Network"), icon: "wifi" },
        { id: "volume", name: Translation.tr("Volume"), icon: "volume_up" },
        { id: "notifications", name: Translation.tr("Notifications"), icon: "notifications" },
        { id: "utilButtons", name: Translation.tr("Utility Buttons"), icon: "widgets" },
        { id: "weather", name: Translation.tr("Weather"), icon: "cloud" },
        { id: "resources", name: Translation.tr("Resources"), icon: "memory" },
        { id: "statusIndicators", name: Translation.tr("Status Group"), icon: "tune" },
        { id: "bluetooth", name: Translation.tr("Bluetooth"), icon: "bluetooth" },
        { id: "keyboard", name: Translation.tr("Keyboard"), icon: "keyboard" },
        { id: "ocr", name: Translation.tr("OCR"), icon: "document_scanner" },
        { id: "qrScanner", name: Translation.tr("QR Scanner"), icon: "qr_code_scanner" }
    ]

    readonly property var shapeOptions: [
        { displayName: Translation.tr("Soft Boom"), icon: "auto_awesome", value: "SoftBoom" },
        { displayName: Translation.tr("Flower"), icon: "local_florist", value: "Flower" },
        { displayName: Translation.tr("Sunny"), icon: "wb_sunny", value: "Sunny" },
        { displayName: Translation.tr("Cookie 4"), icon: "cookie", value: "Cookie4Sided" },
        { displayName: Translation.tr("Cookie 12"), icon: "cookie", value: "Cookie12Sided" },
        { displayName: Translation.tr("Circle"), icon: "circle", value: "Circle" },
        { displayName: Translation.tr("Heart"), icon: "favorite", value: "Heart" },
        { displayName: Translation.tr("Gem"), icon: "diamond", value: "Gem" },
        { displayName: Translation.tr("Clover"), icon: "energy_program_saving", value: "Clover4Leaf" },
        { displayName: Translation.tr("Square"), icon: "square", value: "Square" },
        { displayName: Translation.tr("Diamond"), icon: "square", value: "Diamond" },
        { displayName: Translation.tr("Pill"), icon: "pill", value: "Pill" },
        { displayName: Translation.tr("Triangle"), icon: "change_history", value: "Triangle" }
    ]

    function resolveShape(shapeName, defaultShape) {
        if (!shapeName || shapeName === "default" || shapeName === "Mixed") {
            return defaultShape;
        }
        switch (shapeName) {
            case "Cookie4Sided":  return MaterialShape.Shape.Cookie4Sided;
            case "Cookie12Sided": return MaterialShape.Shape.Cookie12Sided;
            case "Circle":        return MaterialShape.Shape.Circle;
            case "Heart":         return MaterialShape.Shape.Heart;
            case "Gem":           return MaterialShape.Shape.Gem;
            case "Clover4Leaf":   return MaterialShape.Shape.Clover4Leaf;
            case "Flower":        return MaterialShape.Shape.Flower;
            case "Sunny":         return MaterialShape.Shape.Sunny;
            case "Square":        return MaterialShape.Shape.Square;
            case "Diamond":       return MaterialShape.Shape.Diamond;
            case "Pill":          return MaterialShape.Shape.Pill;
            case "Triangle":      return MaterialShape.Shape.Triangle;
            case "SoftBoom":      return MaterialShape.Shape.SoftBoom;
            default:              return defaultShape;
        }
    }

    function getItemInfo(itemId) {
        for (let i = 0; i < allKnownItems.length; ++i) {
            if (allKnownItems[i].id === itemId) return allKnownItems[i];
        }
        return { id: itemId, name: itemId, icon: "widgets" };
    }

    function getAssignedItemIds() {
        const assigned = [];
        const caps = Config.options?.bar?.pills?.capsules ?? [];
        for (let c = 0; c < caps.length; ++c) {
            const items = caps[c].items ?? [];
            for (let i = 0; i < items.length; ++i) {
                assigned.push(items[i]);
            }
        }
        return assigned;
    }

    readonly property var reusableItemIds: ["dot"]

    function isReusableItem(itemId) {
        return pillsConfigRoot.reusableItemIds.includes(itemId);
    }

    function getUnassignedItems() {
        const assigned = getAssignedItemIds();
        return allKnownItems.filter(item => isReusableItem(item.id) || !assigned.includes(item.id));
    }

    function updateCapsules(newList) {
        Config.options.bar.pills.capsules = newList;
    }

    function moveItemToCapsule(itemId, targetCapsuleIndex, sourceCapsuleIndex, sourceItemIndex) {
        const caps = JSON.parse(JSON.stringify(Config.options.bar.pills.capsules ?? []));
        const fromAssigned = (sourceCapsuleIndex !== undefined && sourceCapsuleIndex >= 0 && sourceItemIndex !== undefined && sourceItemIndex >= 0);
        if (isReusableItem(itemId)) {
            if (fromAssigned && caps[sourceCapsuleIndex] && Array.isArray(caps[sourceCapsuleIndex].items)) {
                caps[sourceCapsuleIndex].items.splice(sourceItemIndex, 1);
            }
        } else {
            // Remove non-reusable items from all capsules first
            for (let c = 0; c < caps.length; ++c) {
                caps[c].items = (caps[c].items ?? []).filter(id => id !== itemId);
            }
        }
        if (targetCapsuleIndex >= 0 && targetCapsuleIndex < caps.length) {
            caps[targetCapsuleIndex].items.push(itemId);
        }
        updateCapsules(caps);
    }

    function removeItemFromCapsule(itemId, capsuleIndex, itemIndex) {
        const caps = JSON.parse(JSON.stringify(Config.options.bar.pills.capsules ?? []));
        if (capsuleIndex !== undefined && capsuleIndex >= 0 && itemIndex !== undefined && itemIndex >= 0 && caps[capsuleIndex] && Array.isArray(caps[capsuleIndex].items)) {
            caps[capsuleIndex].items.splice(itemIndex, 1);
        } else {
            for (let c = 0; c < caps.length; ++c) {
                caps[c].items = (caps[c].items ?? []).filter(id => id !== itemId);
            }
        }
        updateCapsules(caps);
    }

    function reorderItemInCapsule(capsuleIndex, itemIndex, delta) {
        const caps = JSON.parse(JSON.stringify(Config.options.bar.pills.capsules ?? []));
        const items = caps[capsuleIndex]?.items ?? [];
        const targetIndex = itemIndex + delta;
        if (targetIndex >= 0 && targetIndex < items.length) {
            const temp = items[itemIndex];
            items[itemIndex] = items[targetIndex];
            items[targetIndex] = temp;
            caps[capsuleIndex].items = items;
            updateCapsules(caps);
        }
    }

    function reorderCapsule(capsuleIndex, delta) {
        const caps = JSON.parse(JSON.stringify(Config.options.bar.pills.capsules ?? []));
        const targetIndex = capsuleIndex + delta;
        if (targetIndex >= 0 && targetIndex < caps.length) {
            const temp = caps[capsuleIndex];
            caps[capsuleIndex] = caps[targetIndex];
            caps[targetIndex] = temp;
            updateCapsules(caps);
        }
    }

    function addCapsule() {
        const caps = JSON.parse(JSON.stringify(Config.options.bar.pills.capsules ?? []));
        caps.push({
            id: "capsule_" + Date.now(),
            name: "New Capsule",
            enabled: true,
            anchor: "center",
            items: []
        });
        updateCapsules(caps);
    }

    function deleteCapsule(index) {
        const caps = JSON.parse(JSON.stringify(Config.options.bar.pills.capsules ?? []));
        caps.splice(index, 1);
        updateCapsules(caps);
    }

    function setCapsuleAnchor(index, anchor) {
        const caps = JSON.parse(JSON.stringify(Config.options.bar.pills.capsules ?? []));
        if (caps[index]) {
            caps[index].anchor = anchor;
            updateCapsules(caps);
        }
    }

    function toggleCapsuleEnabled(index) {
        const caps = JSON.parse(JSON.stringify(Config.options.bar.pills.capsules ?? []));
        if (caps[index]) {
            caps[index].enabled = !(caps[index].enabled ?? true);
            updateCapsules(caps);
        }
    }

    function capsulesMatch(c1, c2) {
        if (!c1 || !c2 || c1.length !== c2.length) return false;
        for (let i = 0; i < c1.length; ++i) {
            if (c1[i].id !== c2[i].id) return false;
            if ((c1[i].anchor ?? "left") !== (c2[i].anchor ?? "left")) return false;
            const it1 = c1[i].items ?? [];
            const it2 = c2[i].items ?? [];
            if (it1.length !== it2.length) return false;
            for (let j = 0; j < it1.length; ++j) {
                if (it1[j] !== it2[j]) return false;
            }
        }
        return true;
    }

    readonly property string detectedPreset: {
        const p = Config.options?.bar?.pills;
        if (!p) return "custom";
        const caps = p.capsules ?? [];

        // Classic
        const classicCaps = [
            { "id": "left", "anchor": "left", "items": ["launcher", "workspaces", "activeWindow"] },
            { "id": "center", "anchor": "center", "items": ["clock", "media", "nextEvent"] },
            { "id": "right", "anchor": "right", "items": ["tray", "privacy", "keepAwake", "network", "battery", "volume", "notifications"] }
        ];
        if (capsulesMatch(caps, classicCaps) && (p.radius ?? 20) === 20 && (p.gap ?? 8) === 8 && (p.edgeMargin ?? 6) === 6 && !(p.dynamicIsland ?? false)) {
            return "classic";
        }

        // Floating
        const floatingCaps = [
            { "id": "launcher", "anchor": "left", "items": ["launcher"] },
            { "id": "workspaces", "anchor": "left", "items": ["workspaces"] },
            { "id": "window", "anchor": "left", "items": ["activeWindow"] },
            { "id": "center", "anchor": "center", "items": ["clock", "media"] },
            { "id": "status", "anchor": "right", "items": ["network", "volume", "battery"] },
            { "id": "tray", "anchor": "right", "items": ["tray", "notifications"] }
        ];
        if (capsulesMatch(caps, floatingCaps) && (p.radius ?? 24) === 24 && (p.gap ?? 10) === 10 && (p.edgeMargin ?? 8) === 8) {
            return "floating";
        }

        // Minimal
        const minimalCaps = [
            { "id": "workspaces", "anchor": "left", "items": ["workspaces"] },
            { "id": "clock", "anchor": "center", "items": ["clock"] },
            { "id": "status", "anchor": "right", "items": ["statusIndicators"] }
        ];
        if (capsulesMatch(caps, minimalCaps) && (p.radius ?? 18) === 18 && (p.gap ?? 6) === 6 && (p.edgeMargin ?? 6) === 6) {
            return "minimal";
        }

        // Island
        const islandCaps = [
            { "id": "left", "anchor": "left", "items": ["workspaces"] },
            { "id": "island", "anchor": "center", "items": ["clock", "media", "nextEvent"] },
            { "id": "right", "anchor": "right", "items": ["statusIndicators", "tray"] }
        ];
        if (capsulesMatch(caps, islandCaps) && (p.dynamicIsland ?? false) && (p.radius ?? 22) === 22 && (p.gap ?? 10) === 10) {
            return "island";
        }

        return "custom";
    }

    function applyPreset(name) {
        if (name === "classic") {
            Config.options.bar.pills.capsules = [
                { "id": "left", "name": "Left", "enabled": true, "anchor": "left", "items": ["launcher", "workspaces", "activeWindow"] },
                { "id": "center", "name": "Center", "enabled": true, "anchor": "center", "items": ["clock", "media", "nextEvent"] },
                { "id": "right", "name": "Right", "enabled": true, "anchor": "right", "items": ["tray", "privacy", "keepAwake", "network", "battery", "volume", "notifications"] }
            ];
            Config.options.bar.pills.radius = 20;
            Config.options.bar.pills.gap = 8;
            Config.options.bar.pills.edgeMargin = 6;
            Config.options.bar.pills.dynamicIsland = false;
            Config.options.bar.pills.transparentBar = true;
        } else if (name === "floating") {
            Config.options.bar.pills.capsules = [
                { "id": "launcher", "name": "Launcher", "enabled": true, "anchor": "left", "items": ["launcher"] },
                { "id": "workspaces", "name": "Workspaces", "enabled": true, "anchor": "left", "items": ["workspaces"] },
                { "id": "window", "name": "Window", "enabled": true, "anchor": "left", "items": ["activeWindow"] },
                { "id": "center", "name": "Center", "enabled": true, "anchor": "center", "items": ["clock", "media"] },
                { "id": "status", "name": "Status", "enabled": true, "anchor": "right", "items": ["network", "volume", "battery"] },
                { "id": "tray", "name": "Tray", "enabled": true, "anchor": "right", "items": ["tray", "notifications"] }
            ];
            Config.options.bar.pills.radius = 24;
            Config.options.bar.pills.gap = 10;
            Config.options.bar.pills.edgeMargin = 8;
        } else if (name === "minimal") {
            Config.options.bar.pills.capsules = [
                { "id": "workspaces", "name": "Workspaces", "enabled": true, "anchor": "left", "items": ["workspaces"] },
                { "id": "clock", "name": "Clock", "enabled": true, "anchor": "center", "items": ["clock"] },
                { "id": "status", "name": "Status", "enabled": true, "anchor": "right", "items": ["statusIndicators"] }
            ];
            Config.options.bar.pills.radius = 18;
            Config.options.bar.pills.gap = 6;
            Config.options.bar.pills.edgeMargin = 6;
        } else if (name === "island") {
            Config.options.bar.pills.capsules = [
                { "id": "left", "name": "Workspaces", "enabled": true, "anchor": "left", "items": ["workspaces"] },
                { "id": "island", "name": "Island", "enabled": true, "anchor": "center", "items": ["clock", "media", "nextEvent"] },
                { "id": "right", "name": "Status", "enabled": true, "anchor": "right", "items": ["statusIndicators", "tray"] }
            ];
            Config.options.bar.pills.dynamicIsland = true;
            Config.options.bar.pills.workspaceMorph = true;
            Config.options.bar.pills.radius = 22;
            Config.options.bar.pills.gap = 10;
        }
    }

    ColumnLayout {
        id: mainLayout
        anchors {
            left: parent.left
            right: parent.right
        }
        spacing: 16

        // Presets
        ContentSection {
            icon: "auto_awesome"
            title: Translation.tr("Presets")

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                ConfigSelectionArray {
                    Layout.fillWidth: true
                    currentValue: pillsConfigRoot.detectedPreset
                    onSelected: newValue => pillsConfigRoot.applyPreset(newValue)
                    options: [
                        { displayName: Translation.tr("Classic"), icon: "view_agenda", value: "classic" },
                        { displayName: Translation.tr("Floating"), icon: "bubble_chart", value: "floating" },
                        { displayName: Translation.tr("Minimal"), icon: "crop_portrait", value: "minimal" },
                        { displayName: Translation.tr("Island"), icon: "animation", value: "island" }
                    ]
                }

                Rectangle {
                    visible: pillsConfigRoot.detectedPreset === "custom"
                    implicitWidth: customChipText.implicitWidth + 16
                    implicitHeight: 28
                    radius: Appearance.rounding.full
                    color: Appearance.colors.colLayer2
                    border.width: 1
                    border.color: Appearance.colors.colOutlineVariant
                    Layout.alignment: Qt.AlignVCenter

                    StyledText {
                        id: customChipText
                        anchors.centerIn: parent
                        text: Translation.tr("Custom")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colPrimary
                    }
                }
            }
        }

        // Layout & Capsules Editor
        ContentSection {
            icon: "dashboard_customize"
            title: Translation.tr("Capsule Layout")

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                RippleButton {
                    implicitHeight: 34
                    implicitWidth: addCapsuleRow.implicitWidth + 24
                    buttonRadius: Appearance.rounding.full
                    colBackground: Appearance.colors.colPrimary
                    colBackgroundHover: Appearance.colors.colPrimaryHover
                    onPressed: pillsConfigRoot.addCapsule()
                    RowLayout {
                        id: addCapsuleRow
                        anchors.centerIn: parent
                        spacing: 6
                        MaterialSymbol { text: "add"; iconSize: 16; color: Appearance.colors.colOnPrimary }
                        StyledText { text: Translation.tr("Add capsule"); color: Appearance.colors.colOnPrimary; font.weight: Font.DemiBold }
                    }
                }

                RippleButton {
                    implicitHeight: 34
                    implicitWidth: resetLayoutRow.implicitWidth + 20
                    buttonRadius: Appearance.rounding.full
                    colBackground: Appearance.colors.colLayer2
                    colBackgroundHover: Appearance.colors.colLayer2Hover
                    onPressed: pillsConfigRoot.applyPreset("classic")
                    RowLayout {
                        id: resetLayoutRow
                        anchors.centerIn: parent
                        spacing: 6
                        MaterialSymbol { text: "restart_alt"; iconSize: 16; color: Appearance.colors.colOnLayer2 }
                        StyledText { text: Translation.tr("Reset layout"); color: Appearance.colors.colOnLayer2 }
                    }
                }
            }

            // List of Capsules
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    id: capsulesRepeater
                    model: Config.options?.bar?.pills?.capsules ?? []

                    delegate: Rectangle {
                        id: capsuleCardDelegate
                        required property int index
                        required property var modelData

                        Layout.fillWidth: true
                        implicitHeight: capColumn.implicitHeight + 20
                        radius: Appearance.rounding.normal
                        color: Appearance.colors.colLayer1
                        border.width: 1
                        border.color: Appearance.colors.colLayer0Border

                        DropArea {
                            anchors.fill: parent
                            keys: ["bar-item"]
                            onDropped: drop => {
                                pillsConfigRoot.moveItemToCapsule(
                                    drop.source.itemId,
                                    capsuleCardDelegate.index,
                                    drop.source.sourceCapsuleIndex,
                                    drop.source.sourceItemIndex
                                );
                            }
                        }

                        ColumnLayout {
                            id: capColumn
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: parent.top
                                margins: 10
                            }
                            spacing: 8

                            // Capsule Header Row
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                MaterialSymbol {
                                    text: "drag_handle"
                                    iconSize: 18
                                    color: Appearance.colors.colOutline
                                }

                                StyledText {
                                    text: capsuleCardDelegate.modelData.name ?? (`Capsule ${capsuleCardDelegate.index + 1}`)
                                    font.weight: Font.DemiBold
                                    font.pixelSize: Appearance.font.pixelSize.normal
                                    color: Appearance.colors.colOnLayer1
                                }

                                Item { Layout.fillWidth: true }

                                // Anchor Selector
                                RowLayout {
                                    spacing: 2
                                    RippleButton {
                                        implicitWidth: 30; implicitHeight: 28
                                        buttonRadius: Appearance.rounding.small
                                        colBackground: (capsuleCardDelegate.modelData.anchor ?? "left") === "left" ? Appearance.colors.colPrimary : Appearance.colors.colLayer2
                                        onPressed: pillsConfigRoot.setCapsuleAnchor(capsuleCardDelegate.index, "left")
                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            text: "align_horizontal_left"
                                            iconSize: 14
                                            color: (capsuleCardDelegate.modelData.anchor ?? "left") === "left" ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
                                        }
                                    }
                                    RippleButton {
                                        implicitWidth: 30; implicitHeight: 28
                                        buttonRadius: Appearance.rounding.small
                                        colBackground: capsuleCardDelegate.modelData.anchor === "center" ? Appearance.colors.colPrimary : Appearance.colors.colLayer2
                                        onPressed: pillsConfigRoot.setCapsuleAnchor(capsuleCardDelegate.index, "center")
                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            text: "align_horizontal_center"
                                            iconSize: 14
                                            color: capsuleCardDelegate.modelData.anchor === "center" ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
                                        }
                                    }
                                    RippleButton {
                                        implicitWidth: 30; implicitHeight: 28
                                        buttonRadius: Appearance.rounding.small
                                        colBackground: capsuleCardDelegate.modelData.anchor === "right" ? Appearance.colors.colPrimary : Appearance.colors.colLayer2
                                        onPressed: pillsConfigRoot.setCapsuleAnchor(capsuleCardDelegate.index, "right")
                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            text: "align_horizontal_right"
                                            iconSize: 14
                                            color: capsuleCardDelegate.modelData.anchor === "right" ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer2
                                        }
                                    }
                                }

                                // Enabled Toggle
                                RippleButton {
                                    implicitWidth: 30; implicitHeight: 28
                                    buttonRadius: Appearance.rounding.small
                                    colBackground: (capsuleCardDelegate.modelData.enabled ?? true) ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer2
                                    onPressed: pillsConfigRoot.toggleCapsuleEnabled(capsuleCardDelegate.index)
                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: (capsuleCardDelegate.modelData.enabled ?? true) ? "visibility" : "visibility_off"
                                        iconSize: 15
                                        color: (capsuleCardDelegate.modelData.enabled ?? true) ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOutline
                                    }
                                }

                                // Move Up
                                RippleButton {
                                    visible: capsuleCardDelegate.index > 0
                                    implicitWidth: 28; implicitHeight: 28
                                    buttonRadius: Appearance.rounding.small
                                    colBackground: Appearance.colors.colLayer2
                                    onPressed: pillsConfigRoot.reorderCapsule(capsuleCardDelegate.index, -1)
                                    MaterialSymbol { anchors.centerIn: parent; text: "arrow_upward"; iconSize: 14; color: Appearance.colors.colOnLayer2 }
                                }

                                // Move Down
                                RippleButton {
                                    visible: capsuleCardDelegate.index < (Config.options?.bar?.pills?.capsules?.length ?? 1) - 1
                                    implicitWidth: 28; implicitHeight: 28
                                    buttonRadius: Appearance.rounding.small
                                    colBackground: Appearance.colors.colLayer2
                                    onPressed: pillsConfigRoot.reorderCapsule(capsuleCardDelegate.index, 1)
                                    MaterialSymbol { anchors.centerIn: parent; text: "arrow_downward"; iconSize: 14; color: Appearance.colors.colOnLayer2 }
                                }

                                // Delete Capsule
                                RippleButton {
                                    implicitWidth: 28; implicitHeight: 28
                                    buttonRadius: Appearance.rounding.small
                                    colBackground: Appearance.colors.colErrorContainer
                                    onPressed: pillsConfigRoot.deleteCapsule(capsuleCardDelegate.index)
                                    MaterialSymbol { anchors.centerIn: parent; text: "delete"; iconSize: 14; color: Appearance.colors.colOnErrorContainer }
                                }
                            }

                            // Items Flow (Chips)
                            Flow {
                                Layout.fillWidth: true
                                spacing: 6

                                Repeater {
                                    model: capsuleCardDelegate.modelData.items ?? []

                                    delegate: Rectangle {
                                        id: itemChip
                                        required property int index
                                        required property string modelData

                                        readonly property var info: pillsConfigRoot.getItemInfo(itemChip.modelData)
                                        property string itemId: itemChip.modelData
                                        property int sourceCapsuleIndex: capsuleCardDelegate.index
                                        property int sourceItemIndex: itemChip.index

                                        width: chipRow.implicitWidth + 14
                                        height: 30
                                        radius: Appearance.rounding.full
                                        color: Appearance.colors.colLayer2
                                        border.width: 1
                                        border.color: Appearance.colors.colLayer0Border

                                        Drag.active: dragMouseArea.drag.active
                                        Drag.hotSpot.x: width / 2
                                        Drag.hotSpot.y: height / 2
                                        Drag.keys: ["bar-item"]

                                        MouseArea {
                                            id: dragMouseArea
                                            anchors.fill: parent
                                            drag.target: itemChip
                                            onReleased: itemChip.Drag.drop()
                                        }

                                        RowLayout {
                                            id: chipRow
                                            anchors.centerIn: parent
                                            spacing: 4

                                            MaterialSymbol {
                                                text: itemChip.info.icon
                                                iconSize: 14
                                                color: Appearance.colors.colPrimary
                                            }

                                            StyledText {
                                                text: itemChip.info.name
                                                font.pixelSize: Appearance.font.pixelSize.smaller
                                                color: Appearance.colors.colOnLayer2
                                            }

                                            // Reorder left
                                            MouseArea {
                                                visible: itemChip.index > 0
                                                implicitWidth: 16; implicitHeight: 16
                                                onClicked: pillsConfigRoot.reorderItemInCapsule(capsuleCardDelegate.index, itemChip.index, -1)
                                                MaterialSymbol { anchors.centerIn: parent; text: "chevron_left"; iconSize: 14; color: Appearance.colors.colOutline }
                                            }

                                            // Reorder right
                                            MouseArea {
                                                visible: itemChip.index < (capsuleCardDelegate.modelData.items?.length ?? 1) - 1
                                                implicitWidth: 16; implicitHeight: 16
                                                onClicked: pillsConfigRoot.reorderItemInCapsule(capsuleCardDelegate.index, itemChip.index, 1)
                                                MaterialSymbol { anchors.centerIn: parent; text: "chevron_right"; iconSize: 14; color: Appearance.colors.colOutline }
                                            }

                                            // Remove item from capsule
                                            MouseArea {
                                                implicitWidth: 16; implicitHeight: 16
                                                onClicked: pillsConfigRoot.removeItemFromCapsule(itemChip.modelData, capsuleCardDelegate.index, itemChip.index)
                                                MaterialSymbol { anchors.centerIn: parent; text: "close"; iconSize: 13; color: Appearance.colors.colOutline }
                                            }
                                        }
                                    }
                                }

                                StyledText {
                                    visible: (capsuleCardDelegate.modelData.items?.length ?? 0) === 0
                                    text: Translation.tr("Drop items here or use tray below")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colOutline
                                    Layout.alignment: Qt.AlignVCenter
                                }
                            }
                        }
                    }
                }
            }

            // Unassigned Items Tray
            ContentSubsection {
                title: Translation.tr("Unassigned Items")

                Flow {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: pillsConfigRoot.getUnassignedItems()

                        delegate: Rectangle {
                            id: unassignedChip
                            required property var modelData

                            width: unassignedRow.implicitWidth + 14
                            height: 30
                            radius: Appearance.rounding.full
                            color: Appearance.colors.colLayer1
                            border.width: 1
                            border.color: Appearance.colors.colOutlineVariant

                            RowLayout {
                                id: unassignedRow
                                anchors.centerIn: parent
                                spacing: 4

                                MaterialSymbol {
                                    text: unassignedChip.modelData.icon
                                    iconSize: 14
                                    color: Appearance.colors.colOutline
                                }

                                StyledText {
                                    text: unassignedChip.modelData.name
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colOnLayer1
                                }

                                MouseArea {
                                    implicitWidth: 18; implicitHeight: 18
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        // Assign to the first capsule, or create one if none exist
                                        const caps = Config.options?.bar?.pills?.capsules ?? [];
                                        if (caps.length === 0) pillsConfigRoot.addCapsule();
                                        pillsConfigRoot.moveItemToCapsule(unassignedChip.modelData.id, 0);
                                    }
                                    MaterialSymbol { anchors.centerIn: parent; text: "add_circle"; iconSize: 15; color: Appearance.colors.colPrimary }
                                }
                            }
                        }
                    }

                    StyledText {
                        visible: pillsConfigRoot.getUnassignedItems().length === 0
                        text: Translation.tr("All items are currently assigned to capsules")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOutline
                    }
                }
            }
        }

        // Appearance (Pills style only)
        ContentSection {
            visible: (Config.options?.bar?.style ?? "default") === "pills"
            icon: "palette"
            title: Translation.tr("Pills Appearance")

            ConfigSpinBox {
                icon: "rounded_corner"
                text: Translation.tr("Corner radius (px)")
                value: Config.options?.bar?.pills?.radius ?? 20
                from: 8
                to: 32
                stepSize: 2
                onValueChanged: Config.options.bar.pills.radius = value
            }

            ConfigSwitch {
                buttonIcon: "border_style"
                text: Translation.tr("Border")
                checked: Config.options?.bar?.pills?.border ?? true
                onCheckedChanged: Config.options.bar.pills.border = checked
            }

            ConfigSwitch {
                buttonIcon: "shadow"
                text: Translation.tr("Shadow")
                checked: Config.options?.bar?.pills?.shadow ?? true
                onCheckedChanged: Config.options.bar.pills.shadow = checked
            }

            ConfigSwitch {
                buttonIcon: "blur_on"
                text: Translation.tr("Blur effect")
                checked: Config.options?.bar?.pills?.blur ?? true
                onCheckedChanged: Config.options.bar.pills.blur = checked
            }

            ConfigSwitch {
                buttonIcon: "pan_tool_alt"
                text: Translation.tr("Hover lift")
                checked: Config.options?.bar?.pills?.hoverLift ?? true
                onCheckedChanged: Config.options.bar.pills.hoverLift = checked
            }

            ConfigSwitch {
                buttonIcon: "clear"
                text: Translation.tr("Transparent bar (no outer background)")
                checked: Config.options?.bar?.pills?.transparentBar ?? true
                onCheckedChanged: Config.options.bar.pills.transparentBar = checked
            }
        }

        // Optional Features (Pills style only)
        ContentSection {
            visible: (Config.options?.bar?.style ?? "default") === "pills"
            icon: "extension"
            title: Translation.tr("Pills Features")

            ConfigSwitch {
                buttonIcon: "radio_button_checked"
                text: Translation.tr("Workspace indicator morph")
                checked: Config.options?.bar?.pills?.workspaceMorph ?? false
                onCheckedChanged: Config.options.bar.pills.workspaceMorph = checked
            }

            ConfigSwitch {
                buttonIcon: "contrast"
                text: Translation.tr("Adaptive opacity (fully opaque when window is fullscreen)")
                checked: Config.options?.bar?.pills?.adaptiveOpacity ?? false
                onCheckedChanged: Config.options.bar.pills.adaptiveOpacity = checked
            }

            ConfigSwitch {
                buttonIcon: "palette"
                text: Translation.tr("Material tint per capsule")
                checked: Config.options?.bar?.pills?.materialTint ?? false
                onCheckedChanged: Config.options.bar.pills.materialTint = checked
            }

            ConfigSwitch {
                buttonIcon: "timer"
                text: Translation.tr("Fade capsule group when idle")
                checked: Config.options?.bar?.pills?.fadeWhenIdle ?? false
                onCheckedChanged: Config.options.bar.pills.fadeWhenIdle = checked
            }
        }

        // Dynamic Island Section
        ContentSection {
            visible: (Config.options?.bar?.style ?? "default") === "pills"
            icon: "dynamic_feed"
            title: Translation.tr("Dynamic Island")

            ConfigSwitch {
                buttonIcon: "flash_on"
                text: Translation.tr("Enable Dynamic Island")
                checked: Config.options?.bar?.island?.enable ?? false
                onCheckedChanged: Config.options.bar.island.enable = checked
            }

            ColumnLayout {
                visible: Config.options?.bar?.island?.enable ?? false
                Layout.fillWidth: true
                spacing: 12

            ConfigSwitch {
                buttonIcon: "dynamic_feed"
                text: Translation.tr("Dynamic Island (center capsule expands for media & alerts)")
                checked: Config.options?.bar?.pills?.dynamicIsland ?? false
                onCheckedChanged: Config.options.bar.pills.dynamicIsland = checked
            }

            ConfigSwitch {
                buttonIcon: "history"
                text: Translation.tr("Remember last opened tab")
                checked: Config.options?.bar?.island?.rememberLastTab ?? false
                onCheckedChanged: Config.options.bar.island.rememberLastTab = checked
                StyledToolTip {
                    text: Translation.tr("Reopens the last active tab instead of resetting to the default tab when opening the Dynamic Island")
                }
            }

            ContentSubsection {
                title: Translation.tr("Scroll action over collapsed island")

                ConfigSelectionArray {
                    currentValue: Config.options?.bar?.island?.scrollAction ?? "none"
                    onSelected: val => Config.options.bar.island.scrollAction = val
                    options: [
                        { displayName: Translation.tr("None"), icon: "block", value: "none" },
                        { displayName: Translation.tr("Volume"), icon: "volume_up", value: "volume" },
                        { displayName: Translation.tr("Media Track"), icon: "skip_next", value: "track" }
                    ]
                }
            }

            ContentSubsection {
                title: Translation.tr("Expanded Panel Tabs")

                ConfigSwitch {
                    buttonIcon: "dashboard"
                    text: Translation.tr("Dashboard Tab")
                    checked: Config.options?.bar?.island?.tabs?.dashboard ?? true
                    onCheckedChanged: Config.options.bar.island.tabs.dashboard = checked
                }

                ConfigSwitch {
                    buttonIcon: "music_note"
                    text: Translation.tr("Media Tab")
                    checked: Config.options?.bar?.island?.tabs?.media ?? true
                    onCheckedChanged: Config.options.bar.island.tabs.media = checked
                }

                ConfigSwitch {
                    buttonIcon: "speed"
                    text: Translation.tr("Performance Tab")
                    checked: Config.options?.bar?.island?.tabs?.performance ?? true
                    onCheckedChanged: Config.options.bar.island.tabs.performance = checked
                }

                ConfigSwitch {
                    buttonIcon: "checklist"
                    text: Translation.tr("Tasks Tab")
                    checked: Config.options?.bar?.island?.tabs?.tasks ?? (Config.options?.bar?.island?.tabs?.workspaces ?? true)
                    onCheckedChanged: Config.options.bar.island.tabs.tasks = checked
                }
            }

            ContentSubsection {
                title: Translation.tr("User Card Avatar")

                // Avatar Picker Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Avatar Preview (Shape or Image)
                    Item {
                        implicitWidth: 44
                        implicitHeight: 44

                        // Shape preview when no image is chosen or available
                        Item {
                            anchors.fill: parent
                            visible: avatarPreviewImg.status !== Image.Ready

                            MaterialShape {
                                anchors.centerIn: parent
                                implicitSize: 42
                                shape: pillsConfigRoot.resolveShape(Config.options?.bar?.island?.dashboard?.avatarShape ?? "SoftBoom", MaterialShape.Shape.SoftBoom)
                                color: Appearance.colors.colPrimaryContainer
                            }

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "person"
                                iconSize: 22
                                color: Appearance.colors.colOnPrimaryContainer
                            }
                        }

                        // Circular Image preview when custom file is selected
                        Item {
                            anchors.fill: parent
                            visible: avatarPreviewImg.status === Image.Ready

                            Image {
                                id: avatarPreviewImg
                                anchors.fill: parent
                                asynchronous: true
                                fillMode: Image.PreserveAspectCrop
                                property string currentPath: Config.options?.bar?.island?.dashboard?.avatarPath ?? ""
                                source: currentPath !== "" ? (currentPath.startsWith("file://") || currentPath.startsWith("/") ? ("file://" + currentPath.replace("file://", "")) : "") : ""

                                layer.enabled: true
                                layer.effect: OpacityMask {
                                    maskSource: Rectangle {
                                        width: avatarPreviewImg.width
                                        height: avatarPreviewImg.height
                                        radius: width / 2
                                    }
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: Appearance.rounding.full
                                color: "transparent"
                                border.width: 1
                                border.color: Appearance.colors.colLayer0Border
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        StyledText {
                            text: Translation.tr("Avatar image")
                            font.weight: Font.DemiBold
                            font.pixelSize: Appearance.font.pixelSize.normal
                            color: Appearance.colors.colOnLayer1
                        }

                        StyledText {
                            Layout.fillWidth: true
                            elide: Text.ElideMiddle
                            text: {
                                const p = Config.options?.bar?.island?.dashboard?.avatarPath ?? "";
                                if (!p) return Translation.tr("Default (Material shape)");
                                return p;
                            }
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                        }
                    }

                    // Browse Button
                    BrowseButton {
                        materialIcon: "image"
                        onClicked: {
                            avatarPickerProc.running = false;
                            avatarPickerProc.running = true;
                        }
                    }

                    // Reset / Clear Button
                    RippleButton {
                        visible: (Config.options?.bar?.island?.dashboard?.avatarPath ?? "") !== ""
                        implicitHeight: 34
                        implicitWidth: clearRow.implicitWidth + 20
                        buttonRadius: Appearance.rounding.full
                        colBackground: Appearance.colors.colLayer2
                        colBackgroundHover: Appearance.colors.colLayer2Hover
                        onClicked: Config.options.bar.island.dashboard.avatarPath = ""

                        RowLayout {
                            id: clearRow
                            anchors.centerIn: parent
                            spacing: 6
                            MaterialSymbol {
                                text: "restart_alt"
                                iconSize: 16
                                color: Appearance.colors.colOnLayer2
                            }
                            StyledText {
                                text: Translation.tr("Reset")
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colOnLayer2
                            }
                        }
                    }
                }

                Process {
                    id: avatarPickerProc
                    command: [
                        "bash", "-c",
                        `if command -v kdialog &>/dev/null; then
                            kdialog --geometry 900x600 --getopenfilename "$(xdg-user-dir PICTURES 2>/dev/null || echo $HOME/Pictures)" "*.png *.jpg *.jpeg *.webp *.avif *.gif *.bmp *.tiff|Image Files" --title "Select Avatar Image"
                        elif command -v zenity &>/dev/null; then
                            zenity --file-selection --title="Select Avatar Image" --file-filter="Images | *.png *.jpg *.jpeg *.webp *.avif *.gif *.bmp *.tiff"
                        fi`
                    ]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const selected = text.trim();
                            if (selected.length > 0) {
                                Config.options.bar.island.dashboard.avatarPath = selected;
                            }
                        }
                    }
                }

                ConfigRow {
                    Layout.fillWidth: true
                    uniform: false

                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Default avatar shape (when no image chosen)")
                        font.pixelSize: Appearance.font.pixelSize.normal
                        color: Appearance.colors.colOnLayer1
                    }

                    StyledComboBox {
                        implicitWidth: 160
                        textRole: "displayName"
                        model: pillsConfigRoot.shapeOptions
                        currentIndex: {
                            const val = Config.options?.bar?.island?.dashboard?.avatarShape ?? "SoftBoom";
                            const idx = model.findIndex(item => item.value === val);
                            return idx !== -1 ? idx : 0;
                        }
                        onActivated: index => {
                            Config.options.bar.island.dashboard.avatarShape = model[index].value;
                        }
                    }
                }
            }

            ContentSubsection {
                title: ""

                ConfigRow {
                    Layout.fillWidth: true
                    uniform: false

                    // GIF Preview Box
                    Item {
                        implicitWidth: 64
                        implicitHeight: 46

                        Rectangle {
                            anchors.fill: parent
                            radius: Appearance.rounding.small
                            color: Appearance.colors.colLayer2
                            clip: true

                            AnimatedImage {
                                id: gifPreviewImg
                                anchors.fill: parent
                                anchors.margins: 2
                                fillMode: Image.PreserveAspectFit
                                property string currentPath: Config.options?.bar?.island?.customGifPath ?? ""
                                source: {
                                    if (currentPath && currentPath.trim() !== "") {
                                        const trimmed = currentPath.trim();
                                        if (trimmed.startsWith("file://") || trimmed.startsWith("http://") || trimmed.startsWith("https://")) return trimmed;
                                        if (trimmed.startsWith("/")) return "file://" + trimmed;
                                        return Quickshell.shellPath(trimmed);
                                    }
                                    return Quickshell.shellPath("assets/images/bongocat.gif");
                                }
                                playing: true
                                smooth: true
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        StyledText {
                            text: Translation.tr("Custom GIF")
                            font.weight: Font.DemiBold
                            font.pixelSize: Appearance.font.pixelSize.normal
                            color: Appearance.colors.colOnLayer1
                        }

                        StyledText {
                            Layout.fillWidth: true
                            elide: Text.ElideMiddle
                            text: {
                                const p = Config.options?.bar?.island?.customGifPath ?? "";
                                if (!p) return Translation.tr("Default (Bongo Cat - assets/images/bongocat.gif)");
                                return p;
                            }
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                        }
                    }

                    // Browse Button
                    BrowseButton {
                        materialIcon: "gif"
                        onClicked: {
                            mascotPickerProc.running = false;
                            mascotPickerProc.running = true;
                        }
                    }

                    // Reset / Clear Button
                    RippleButton {
                        visible: (Config.options?.bar?.island?.customGifPath ?? "") !== ""
                        implicitHeight: 34
                        implicitWidth: clearMascotRow.implicitWidth + 20
                        buttonRadius: Appearance.rounding.full
                        colBackground: Appearance.colors.colLayer2
                        colBackgroundHover: Appearance.colors.colLayer2Hover
                        onClicked: {
                            if (Config.options?.bar?.island) {
                                Config.options.bar.island.customGifPath = "";
                            }
                        }

                        RowLayout {
                            id: clearMascotRow
                            anchors.centerIn: parent
                            spacing: 6
                            MaterialSymbol {
                                text: "restart_alt"
                                iconSize: 16
                                color: Appearance.colors.colOnLayer2
                            }
                            StyledText {
                                text: Translation.tr("Reset")
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colOnLayer2
                            }
                        }
                    }
                }

                Process {
                    id: mascotPickerProc
                    command: [
                        "bash", "-c",
                        `if command -v kdialog &>/dev/null; then
                            kdialog --geometry 900x600 --getopenfilename "$(xdg-user-dir PICTURES 2>/dev/null || echo $HOME/Pictures)" "*.gif *.webp *.png *.jpg|GIF & Animated Files" --title "Select Custom GIF"
                        elif command -v zenity &>/dev/null; then
                            zenity --file-selection --title="Select Custom GIF" --file-filter="GIF & Animated Files | *.gif *.webp *.png *.jpg"
                        fi`
                    ]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            const selected = text.trim();
                            if (selected.length > 0 && Config.options?.bar?.island) {
                                Config.options.bar.island.customGifPath = selected;
                            }
                        }
                    }
                }
            }
            }
        }
    }
}
