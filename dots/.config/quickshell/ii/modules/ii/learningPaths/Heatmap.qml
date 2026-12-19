pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.services
import qs.modules.common.widgets
import qs.services
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    required property var daysMap
    property int weekCount: 16

    function isoDate(d) {
        return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`;
    }

    function shortMonthDay(iso) {
        if (!iso) return "";
        const parts = iso.split("-");
        if (parts.length !== 3) return iso;
        const names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        const m = parseInt(parts[1], 10) - 1;
        const day = parseInt(parts[2], 10);
        return `${names[m] || parts[1]} ${day}`;
    }

    readonly property bool hasAnyActivity: {
        const map = root.daysMap || ({});
        for (const k in map) {
            if (Number(map[k] ?? 0) > 0) return true;
        }
        return false;
    }

    readonly property var heatmapColumns: {
        const weeks = root.weekCount;
        const now = new Date();
        const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
        const endDow = today.getDay(); // 0=Sun..6=Sat
        const totalDays = (weeks - 1) * 7 + endDow + 1;
        const start = new Date(today.getTime() - (totalDays - 1) * 86400000);
        const map = root.daysMap || ({});
        const todayIso = root.isoDate(today);
        const monthNames = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

        const cols = [];
        let cursor = new Date(start.getTime());
        let lastMonth = -1;
        for (let w = 0; w < weeks; w++) {
            const col = [];
            let monthLabel = "";
            for (let r = 0; r < 7; r++) {
                const iso = root.isoDate(cursor);
                const isFuture = (iso > todayIso);
                const count = isFuture ? -1 : Number(map[iso] ?? 0);
                if (r === 0 || cursor.getDate() === 1) {
                    const m = cursor.getMonth();
                    if (m !== lastMonth) {
                        monthLabel = monthNames[m];
                        lastMonth = m;
                    }
                }
                col.push({ iso: iso, count: count, isFuture: isFuture });
                cursor = new Date(cursor.getTime() + 86400000);
            }
            cols.push({ monthLabel: monthLabel, days: col });
        }
        return cols;
    }

    readonly property real cellGap: 4
    readonly property real dayLabelWidth: 28
    readonly property real gridAreaWidth: Math.max(120, heatInnerCol.width - dayLabelWidth - 8)
    readonly property real cellSize: Math.max(8, Math.floor((gridAreaWidth - (root.weekCount - 1) * cellGap) / root.weekCount))

    implicitHeight: heatInnerCol.implicitHeight + 32
    radius: 16
    color: Appearance.colors.colLayer1
    border.width: 1
    border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.08)

    ColumnLayout {
        id: heatInnerCol
        anchors.fill: parent
        anchors.margins: 16
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            StyledText {
                text: Translation.tr("Activity Heatmap")
                font.pixelSize: 14
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
                Layout.fillWidth: true
            }
            StyledText {
                text: root.hasAnyActivity
                    ? Translation.tr("Last %1 weeks").arg(root.weekCount)
                    : Translation.tr("Complete a step to start your streak")
                font.pixelSize: 12
                color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.72)
            }
        }

        // Month labels row aligned with columns
        Row {
            Layout.leftMargin: root.dayLabelWidth + 8
            spacing: root.cellGap

            Repeater {
                model: root.heatmapColumns
                delegate: Item {
                    required property var modelData
                    width: root.cellSize
                    height: 14

                    StyledText {
                        text: modelData.monthLabel
                        font.pixelSize: 11
                        color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.65)
                        visible: text.length > 0
                    }
                }
            }
        }

        // Mon/Wed/Fri labels + responsive square grid
        Row {
            Layout.fillWidth: true
            spacing: 8

            Column {
                width: root.dayLabelWidth
                spacing: root.cellGap
                Repeater {
                    model: ["", "Mon", "", "Wed", "", "Fri", ""]
                    delegate: Item {
                        required property string modelData
                        width: root.dayLabelWidth
                        height: root.cellSize

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            text: modelData
                            font.pixelSize: 11
                            color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.65)
                            visible: modelData.length > 0
                        }
                    }
                }
            }

            Row {
                spacing: root.cellGap

                Repeater {
                    model: root.heatmapColumns
                    delegate: Column {
                        required property var modelData
                        spacing: root.cellGap

                        Repeater {
                            model: modelData.days
                            delegate: Rectangle {
                                id: heatCell
                                required property var modelData
                                width: root.cellSize
                                height: root.cellSize
                                radius: Math.max(2, Math.round(root.cellSize * 0.22))
                                opacity: modelData.isFuture ? 0.22 : 1.0
                                color: {
                                    const c = modelData.count;
                                    if (c <= 0) return ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.07);
                                    if (c === 1) return ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.28);
                                    if (c === 2) return ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.50);
                                    if (c <= 4) return ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.75);
                                    return Appearance.colors.colPrimary;
                                }

                                MouseArea {
                                    id: heatHover
                                    anchors.fill: parent
                                    hoverEnabled: !heatCell.modelData.isFuture
                                    enabled: !heatCell.modelData.isFuture
                                }
                                StyledToolTip {
                                    visible: !heatCell.modelData.isFuture && heatHover.containsMouse
                                    text: `${heatCell.modelData.count} ${heatCell.modelData.count === 1 ? "step" : "steps"} · ${root.shortMonthDay(heatCell.modelData.iso)}`
                                }
                            }
                        }
                    }
                }
            }
        }

        // Right-aligned 5-step accent alpha legend directly under the grid
        RowLayout {
            Layout.fillWidth: true
            spacing: 5

            Item { Layout.fillWidth: true }

            StyledText {
                text: Translation.tr("Less")
                font.pixelSize: 11
                color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.65)
            }

            Repeater {
                model: [
                    ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.07),
                    ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.28),
                    ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.50),
                    ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.75),
                    Appearance.colors.colPrimary
                ]
                delegate: Rectangle {
                    required property color modelData
                    width: 11
                    height: 11
                    radius: 3
                    color: modelData
                }
            }

            StyledText {
                text: Translation.tr("More")
                font.pixelSize: 11
                color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.65)
            }
        }
    }
}
