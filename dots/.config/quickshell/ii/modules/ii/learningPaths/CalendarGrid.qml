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
    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()
    property string selectedIso: ""

    signal daySelected(string isoDate, int count)

    function isoDate(y, m, d) {
        return `${y}-${String(m + 1).padStart(2, "0")}-${String(d).padStart(2, "0")}`;
    }

    function prevMonth() {
        if (viewMonth === 0) {
            viewMonth = 11;
            viewYear--;
        } else {
            viewMonth--;
        }
    }

    function nextMonth() {
        if (viewMonth === 11) {
            viewMonth = 0;
            viewYear++;
        } else {
            viewMonth++;
        }
    }

    function goToToday() {
        const now = new Date();
        viewYear = now.getFullYear();
        viewMonth = now.getMonth();
        const todayStr = isoDate(viewYear, viewMonth, now.getDate());
        selectedIso = todayStr;
        const cnt = Number((daysMap && daysMap[todayStr]) ? daysMap[todayStr] : 0);
        daySelected(todayStr, cnt);
    }

    readonly property string monthTitle: {
        const names = [
            Translation.tr("January"), Translation.tr("February"), Translation.tr("March"),
            Translation.tr("April"), Translation.tr("May"), Translation.tr("June"),
            Translation.tr("July"), Translation.tr("August"), Translation.tr("September"),
            Translation.tr("October"), Translation.tr("November"), Translation.tr("December")
        ];
        return `${names[root.viewMonth]} ${root.viewYear}`;
    }

    readonly property var gridItems: {
        const items = [];
        const weekdays = ["S", "M", "T", "W", "T", "F", "S"];
        for (let i = 0; i < 7; i++) {
            items.push({ isHeader: true, label: weekdays[i], empty: false, day: 0, iso: "", count: 0, isToday: false, isFuture: false });
        }

        const y = root.viewYear;
        const m = root.viewMonth;
        const firstDow = new Date(y, m, 1).getDay();
        const daysInMonth = new Date(y, m + 1, 0).getDate();
        const now = new Date();
        const todayIso = root.isoDate(now.getFullYear(), now.getMonth(), now.getDate());
        const map = root.daysMap || ({});

        for (let i = 0; i < firstDow; i++) {
            items.push({ isHeader: false, label: "", empty: true, day: 0, iso: "", count: 0, isToday: false, isFuture: false });
        }
        for (let d = 1; d <= daysInMonth; d++) {
            const iso = root.isoDate(y, m, d);
            const count = Number(map[iso] ?? 0);
            items.push({
                isHeader: false,
                label: String(d),
                empty: false,
                day: d,
                iso: iso,
                count: count,
                isToday: iso === todayIso,
                isFuture: iso > todayIso
            });
        }
        while ((items.length - 7) % 7 !== 0) {
            items.push({ isHeader: false, label: "", empty: true, day: 0, iso: "", count: 0, isToday: false, isFuture: false });
        }
        return items;
    }

    implicitHeight: calCol.implicitHeight + 32
    radius: 16
    color: Appearance.colors.colLayer1
    border.width: 1
    border.color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.08)

    ColumnLayout {
        id: calCol
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // Header: "December 2026" + Today button + prev/next arrows
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            StyledText {
                text: root.monthTitle
                font.pixelSize: 14
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnLayer1
                Layout.fillWidth: true
            }

            RippleButton {
                implicitHeight: 26
                implicitWidth: todayLbl.implicitWidth + 16
                buttonRadius: Appearance.rounding.full
                colBackground: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.14)
                colBackgroundHover: ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.24)
                onClicked: root.goToToday()
                contentItem: StyledText {
                    id: todayLbl
                    anchors.centerIn: parent
                    text: Translation.tr("Today")
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Appearance.colors.colPrimary
                }
            }

            RippleButton {
                implicitWidth: 28
                implicitHeight: 28
                padding: 0
                buttonRadius: Appearance.rounding.full
                colBackground: "transparent"
                colBackgroundHover: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.1)
                onClicked: root.prevMonth()
                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "chevron_left"
                    iconSize: 18
                    color: Appearance.colors.colOnLayer1
                }
            }

            RippleButton {
                implicitWidth: 28
                implicitHeight: 28
                padding: 0
                buttonRadius: Appearance.rounding.full
                colBackground: "transparent"
                colBackgroundHover: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.1)
                onClicked: root.nextMonth()
                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    text: "chevron_right"
                    iconSize: 18
                    color: Appearance.colors.colOnLayer1
                }
            }
        }

        // Single 7-column GridLayout for both weekday headers and day cells
        GridLayout {
            id: uniformGrid
            Layout.fillWidth: true
            columns: 7
            columnSpacing: 0
            rowSpacing: 4

            Repeater {
                model: root.gridItems
                delegate: Item {
                    id: cell
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: modelData.isHeader ? 22 : 34

                    readonly property bool isSelected: !modelData.isHeader && !modelData.empty && root.selectedIso === modelData.iso
                    readonly property bool hasActivity: !modelData.isHeader && !modelData.empty && modelData.count > 0

                    // Header label
                    StyledText {
                        visible: cell.modelData.isHeader
                        anchors.centerIn: parent
                        text: cell.modelData.label
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.6)
                    }

                    // Today filled circle, or selected outline
                    Rectangle {
                        visible: !cell.modelData.isHeader && !cell.modelData.empty && (cell.modelData.isToday || cell.isSelected)
                        anchors.centerIn: parent
                        width: 28
                        height: 28
                        radius: 14
                        color: cell.modelData.isToday
                            ? Appearance.colors.colPrimary
                            : ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.16)
                        border.width: cell.isSelected && !cell.modelData.isToday ? 1 : 0
                        border.color: Appearance.colors.colPrimary
                    }

                    // Day number
                    StyledText {
                        visible: !cell.modelData.isHeader && !cell.modelData.empty
                        anchors.centerIn: parent
                        text: cell.modelData.label
                        font.pixelSize: 12
                        font.weight: (cell.modelData.isToday || cell.isSelected) ? Font.DemiBold : Font.Normal
                        color: {
                            if (cell.modelData.isToday) return Appearance.colors.colOnPrimary;
                            if (cell.modelData.isFuture) return ColorUtils.applyAlpha(Appearance.colors.colOnLayer1, 0.35);
                            return Appearance.colors.colOnLayer1;
                        }
                    }

                    // Activity dot ONLY on days with real activity
                    Rectangle {
                        visible: cell.hasActivity && !cell.modelData.isToday
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 1
                        width: 4
                        height: 4
                        radius: 2
                        color: Appearance.colors.colPrimary
                    }

                    MouseArea {
                        id: cellMouse
                        anchors.fill: parent
                        enabled: !cell.modelData.isHeader && !cell.modelData.empty
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            root.selectedIso = cell.modelData.iso;
                            root.daySelected(cell.modelData.iso, cell.modelData.count);
                        }
                    }

                    StyledToolTip {
                        visible: !cell.modelData.isHeader && !cell.modelData.empty && cellMouse.containsMouse
                        text: cell.modelData.empty ? "" : (
                            cell.modelData.count > 0
                                ? `${cell.modelData.count} ${cell.modelData.count === 1 ? "step" : "steps"} · ${cell.modelData.iso}`
                                : cell.modelData.iso
                        )
                    }
                }
            }
        }
    }
}
