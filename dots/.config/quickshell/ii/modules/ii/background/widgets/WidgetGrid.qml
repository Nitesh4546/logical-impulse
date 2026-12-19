pragma Singleton
import QtQuick

// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0

QtObject {
    id: root

    readonly property real cellWidth: 132
    readonly property real cellHeight: 108
    readonly property real gap: 12

    function spanX(cols) {
        return cols * cellWidth + (cols - 1) * gap;
    }

    function spanY(rows) {
        return rows * cellHeight + (rows - 1) * gap;
    }
}
