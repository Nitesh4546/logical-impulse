pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Rectangle {
    id: root

    property string style: "categorized" // "grid" | "categorized"
    property bool embedded: false
    property string filterText: ""
    property string selectedCategory: "All"
    property real maxPanelWidth: 880
    property real maxPanelHeight: 460

    readonly property var categoryOrder: [
        "All",
        "Network",
        "Development",
        "Office",
        "Graphics",
        "AudioVideo",
        "Game",
        "Education",
        "Science",
        "System",
        "Settings",
        "Utility",
        "Other"
    ]

    readonly property var categoryMeta: ({
        "All": { label: Translation.tr("All"), icon: "apps" },
        "Network": { label: Translation.tr("Internet"), icon: "public" },
        "Development": { label: Translation.tr("Dev"), icon: "code" },
        "Office": { label: Translation.tr("Office"), icon: "description" },
        "Graphics": { label: Translation.tr("Graphics"), icon: "palette" },
        "AudioVideo": { label: Translation.tr("Media"), icon: "perm_media" },
        "Game": { label: Translation.tr("Games"), icon: "sports_esports" },
        "Education": { label: Translation.tr("Education"), icon: "school" },
        "Science": { label: Translation.tr("Science"), icon: "science" },
        "System": { label: Translation.tr("System"), icon: "settings_applications" },
        "Settings": { label: Translation.tr("Settings"), icon: "tune" },
        "Utility": { label: Translation.tr("Utilities"), icon: "build" },
        "Other": { label: Translation.tr("Other"), icon: "more_horiz" }
    })

    function primaryCategory(entry) {
        const cats = entry?.categories ?? [];
        for (let i = 1; i < root.categoryOrder.length - 1; ++i) {
            const c = root.categoryOrder[i];
            if (cats.indexOf(c) !== -1) return c;
        }
        if (cats.indexOf("Audio") !== -1 || cats.indexOf("Video") !== -1) return "AudioVideo";
        return "Other";
    }

    readonly property var allEntries: {
        const raw = DesktopEntries.applications.values ?? [];
        const out = [];
        for (let i = 0; i < raw.length; ++i) {
            const e = raw[i];
            if (!e || e.noDisplay || !e.name) continue;
            out.push({
                entry: e,
                name: e.name,
                comment: e.comment ?? "",
                icon: e.icon ?? "",
                category: root.primaryCategory(e),
                searchBlob: ((e.name ?? "") + " " + (e.comment ?? "") + " " + (e.genericName ?? "") + " " + (e.id ?? "")).toLowerCase()
            });
        }
        out.sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()));
        return out;
    }

    readonly property var availableCategories: {
        const present = { "All": true };
        for (let i = 0; i < root.allEntries.length; ++i) {
            present[root.allEntries[i].category] = true;
        }
        const result = [];
        for (let i = 0; i < root.categoryOrder.length; ++i) {
            const c = root.categoryOrder[i];
            if (present[c]) result.push(c);
        }
        return result;
    }

    readonly property var filteredEntries: {
        const q = (root.filterText ?? "").trim().toLowerCase();
        const cat = (root.style === "categorized" && q.length === 0) ? root.selectedCategory : "All";
        return root.allEntries.filter(item => {
            if (cat !== "All" && item.category !== cat) return false;
            if (q.length > 0 && item.searchBlob.indexOf(q) === -1) return false;
            return true;
        });
    }

    readonly property bool showCategoryBar: root.style === "categorized" && (root.filterText ?? "").trim().length === 0 && root.availableCategories.length > 2
    readonly property int columns: Math.max(4, Math.min(6, Math.floor((root.maxPanelWidth - 36) / 132)))
    readonly property real cellWidth: Math.floor((root.maxPanelWidth - 36) / root.columns)
    readonly property real cellHeight: 108

    implicitWidth: root.maxPanelWidth
    implicitHeight: Math.min(
        root.maxPanelHeight,
        Math.max(180, (root.showCategoryBar ? (categoryBar.implicitHeight + 12) : 0) + Math.ceil(Math.max(1, root.filteredEntries.length) / root.columns) * root.cellHeight + 32)
    )
    width: implicitWidth
    height: implicitHeight

    radius: root.embedded ? 0 : Appearance.rounding.large
    color: root.embedded ? "transparent" : ColorUtils.applyAlpha(Appearance.colors.colLayer0, Appearance.disableEffects ? 1.0 : 0.94)
    border.width: root.embedded ? 0 : 1
    border.color: Appearance.colors.colLayer0Border

    // Reset category whenever reopened cleanly
    Connections {
        target: GlobalStates
        function onOverviewOpenChanged() {
            if (GlobalStates.overviewOpen) {
                root.selectedCategory = "All";
                gridView.contentY = 0;
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // GNOME-style category pill strip (only in categorized mode when not typing)
        Flickable {
            id: categoryBar
            visible: root.showCategoryBar
            Layout.fillWidth: true
            implicitHeight: 34
            contentWidth: catRow.implicitWidth
            contentHeight: implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.HorizontalFlick

            RowLayout {
                id: catRow
                height: parent.height
                spacing: 6

                Repeater {
                    model: root.availableCategories
                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool selected: root.selectedCategory === modelData
                        readonly property var meta: root.categoryMeta[modelData] ?? { label: modelData, icon: "folder" }

                        implicitWidth: chipRow.implicitWidth + 20
                        implicitHeight: 30
                        radius: Appearance.rounding.full
                        color: selected
                            ? Appearance.colors.colPrimaryContainer
                            : (chipMouse.containsMouse ? Appearance.colors.colLayer1Hover : Appearance.colors.colLayer1)
                        border.width: selected ? 0 : 1
                        border.color: Appearance.colors.colOutlineVariant

                        RowLayout {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 6

                            MaterialSymbol {
                                text: meta.icon
                                iconSize: Appearance.font.pixelSize.normal
                                color: selected ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnLayer1
                            }

                            StyledText {
                                text: meta.label
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: selected ? Font.DemiBold : Font.Normal
                                color: selected ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnLayer1
                            }
                        }

                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedCategory = modelData;
                                gridView.contentY = 0;
                            }
                        }
                    }
                }
            }
        }

        // Scrollable app icon grid
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            GridView {
                id: gridView
                anchors.fill: parent
                clip: true
                cellWidth: root.cellWidth
                cellHeight: root.cellHeight
                boundsBehavior: Flickable.StopAtBounds
                model: root.filteredEntries

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                }

                delegate: Item {
                    id: appCell
                    required property var modelData
                    width: gridView.cellWidth
                    height: gridView.cellHeight

                    Rectangle {
                        id: cellBg
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: Appearance.rounding.normal
                        color: cellMouse.containsMouse
                            ? Appearance.colors.colLayer1Hover
                            : "transparent"

                        scale: cellMouse.pressed ? 0.95 : 1.0
                        Behavior on scale {
                            NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                width: 48
                                height: 48

                                IconImage {
                                    anchors.fill: parent
                                    source: Quickshell.iconPath(
                                        appCell.modelData.icon || AppSearch.guessIcon(appCell.modelData.entry?.id),
                                        "application-x-executable"
                                    )
                                    smooth: true
                                    mipmap: true
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignHCenter
                                text: appCell.modelData.name
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.weight: Font.Medium
                                color: Appearance.colors.colOnLayer0
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: cellMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const e = appCell.modelData.entry;
                                if (e && typeof e.execute === "function") {
                                    e.execute();
                                }
                                GlobalStates.overviewOpen = false;
                            }
                        }

                        PopupToolTip {
                            visible: cellMouse.containsMouse && (appCell.modelData.comment?.length ?? 0) > 0
                            text: appCell.modelData.comment
                        }
                    }
                }
            }

            // Empty state
            ColumnLayout {
                anchors.centerIn: parent
                visible: root.filteredEntries.length === 0
                spacing: 8

                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    text: "search_off"
                    iconSize: 32
                    color: Appearance.colors.colSubtext
                }

                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: Translation.tr("No matching applications")
                    font.pixelSize: Appearance.font.pixelSize.normal
                    color: Appearance.colors.colSubtext
                }
            }
        }
    }
}
