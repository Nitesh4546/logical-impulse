// Source: XephyLon/immaterial-impulse:dots/.config/quickshell/imi/modules/common/plugins/bundled/nandoroid-media/Widget.qml
// Commit: a79750979c7d5343744eee30f80439688bae49c9
// License: AGPL-3.0 (derived from na-ive/nandoroid-shell)

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import qs
import qs.modules.common
import qs.modules.common.functions as Functions
import qs.modules.common.widgets
import qs.services
import qs.modules.ii.background.widgets
import "media_layouts.js" as MediaLayouts
import "media_geometry.js" as Geometry
import "../../../../common/functions/media_art.js" as MediaArt

AbstractBackgroundWidget {
    id: root

    configEntryName: "mediaPlayer"

    property string sizeMode: (root.configEntry && root.configEntry.sizeMode) ? root.configEntry.sizeMode : "3x2"

    property string screenName: ""
    readonly property bool behindSpecial: (HyprlandData.specialWorkspaceByMonitorName && HyprlandData.specialWorkspaceByMonitorName[root.screenName]) ?? false

    readonly property var span: MediaLayouts.spanFor(root.sizeMode)
    readonly property string spanName: root.span.cols + "x" + root.span.rows

    implicitWidth: WidgetGrid.spanX(root.span.cols)
    implicitHeight: WidgetGrid.spanY(root.span.rows)
    width: implicitWidth
    height: implicitHeight

    Behavior on implicitWidth { SpanTravel {} }
    Behavior on implicitHeight { SpanTravel {} }
    Behavior on width { SpanTravel {} }
    Behavior on height { SpanTravel {} }

    readonly property real spanW: WidgetGrid.spanX(root.span.cols)
    readonly property real spanH: WidgetGrid.spanY(root.span.rows)

    // Data source seam (defaults to MprisController, can be overridden by harness)
    property var mprisSource: MprisController

    readonly property real playbackProgress:
        (mprisSource.length > 0 ? (mprisSource.position / mprisSource.length) : 0) || 0
    readonly property string artUrl: MediaArt.resolve(
        (mprisSource.activePlayer && mprisSource.activePlayer.trackArtUrl) ? mprisSource.activePlayer.trackArtUrl : (mprisSource.trackArtUrl || ""),
        mprisSource.activePlayer ? mprisSource.activePlayer.metadata : null)

    readonly property var transport: Geometry.transportRects(
        root.spanName, root.spanW, root.spanH, 1)
    readonly property var progressSlot: Geometry.progressRect(
        root.spanName, root.spanW, root.spanH, 1)
    readonly property var timeSlot: Geometry.timeLabelRect(
        root.spanName, root.spanW, root.spanH, 1)
    readonly property var artworkSlot: Geometry.artworkRect(
        root.spanName, root.spanW, root.spanH, 1)

    // 1x1 hover choreography
    HoverHandler { id: cardHover }
    readonly property bool tinyHover: cardHover.hovered
    readonly property bool hasMedia: {
        const rawTitle = (root.mprisSource && root.mprisSource.trackTitle ? root.mprisSource.trackTitle : "").trim().toLowerCase();
        return rawTitle !== "" && rawTitle !== "no media" && rawTitle !== "no music playing";
    }
    readonly property bool hideLargeControls: (root.spanName === "3x2" || root.spanName === "2x1" || root.spanName === "1x1") && !root.tinyHover
    readonly property real tinyDrop: root.spanName === "1x1" && !root.tinyHover ? 22 : 0

    // Shared card background
    DesktopWidgetCard {
        id: bgCard
        anchors.fill: parent
        clipContent: true

        // 3x2 & 2x1: Darkened rounded album art background
        Loader {
            id: largeArtBg
            readonly property bool wanted: (root.spanName === "3x2" || root.spanName === "2x1") && root.artUrl !== ""
            active: wanted || opacity > 0.01
            opacity: wanted ? 1 : 0
            Behavior on opacity { SpanFade {} }
            anchors.fill: parent
            z: 0
            sourceComponent: Item {
                anchors.fill: parent

                Rectangle {
                    id: largeArtMask
                    anchors.fill: parent
                    radius: bgCard.radius
                    color: "black"
                    visible: false
                    layer.enabled: true
                    layer.smooth: true
                }

                Item {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.smooth: true
                    layer.samples: 4
                    layer.effect: OpacityMask {
                        maskSource: largeArtMask
                    }

                    Image {
                        anchors.fill: parent
                        source: root.artUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                        mipmap: true
                        sourceSize.width: Math.max(320, Math.ceil(width * 2))
                        sourceSize.height: Math.max(220, Math.ceil(height * 2))
                    }

                    // Subtle scrim at rest; darkens smoothly on hover for maximum readability
                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(0, 0, 0, root.tinyHover ? 0.55 : 0.18)
                        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }

        // 2x1: Centered music_off icon when no media is playing (and controls are hidden)
        Loader {
            id: mediumPlaceholder
            z: 1
            readonly property bool wanted: root.spanName === "2x1" && !root.hasMedia && root.artUrl === "" && root.hideLargeControls
            active: wanted || opacity > 0.01
            opacity: wanted ? 1 : 0
            Behavior on opacity { SpanFade {} }
            anchors.fill: parent
            sourceComponent: Item {
                anchors.fill: parent
                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "music_off"
                    iconSize: 32
                    color: Appearance.colors.colPrimary
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }

        // 3x2: Title and artist
        Loader {
            id: largeExtras
            z: 1
            objectName: "largeExtras"
            readonly property bool wanted: root.spanName === "3x2"
            active: wanted || opacity > 0.01
            opacity: wanted ? 1 : 0
            Behavior on opacity { SpanFade {} }
            anchors.fill: parent
            sourceComponent: Item {
                anchors.fill: parent
                anchors.margins: 17
                anchors.bottomMargin: 22

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 2

                    StyledText {
                        Layout.fillWidth: true
                        Layout.leftMargin: 48
                        Layout.rightMargin: 48
                        horizontalAlignment: Text.AlignHCenter
                        text: Functions.StringUtils.cleanMusicTitle(root.mprisSource.trackTitle) || "No Music Playing"
                        font.pixelSize: Appearance.font.pixelSize.normal
                        font.weight: Font.DemiBold
                        color: root.artUrl !== "" ? "#ffffff" : Appearance.colors.colPrimary
                        elide: Text.ElideRight
                    }

                    StyledText {
                        Layout.fillWidth: true
                        Layout.leftMargin: 48
                        Layout.rightMargin: 48
                        horizontalAlignment: Text.AlignHCenter
                        text: {
                            let rawTitle = (root.mprisSource.trackTitle || "").trim().toLowerCase();
                            let hasTitle = rawTitle !== "" && rawTitle !== "no media" && rawTitle !== "no music playing";
                            let hasArtist = root.mprisSource.trackArtist && root.mprisSource.trackArtist.trim() !== "";
                            if (hasTitle) {
                                return hasArtist ? root.mprisSource.trackArtist : "Unknown Artist";
                            }
                            return "Play some media";
                        }
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: Font.DemiBold
                        color: root.artUrl !== "" ? Qt.rgba(1, 1, 1, 0.82) : Functions.ColorUtils.applyAlpha(Appearance.colors.colPrimary, 0.75)
                        elide: Text.ElideRight
                    }

                    Item { Layout.fillHeight: true }

                    MaterialSymbol {
                        Layout.alignment: Qt.AlignHCenter
                        visible: !root.hasMedia && root.artUrl === "" && root.hideLargeControls
                        opacity: visible ? 1 : 0
                        Behavior on opacity { SpanFade {} }
                        text: "music_off"
                        iconSize: 40
                        color: Appearance.colors.colPrimary
                    }

                    Item { Layout.fillHeight: true }

                    // Note: If LyricsService is added in Phase 3, a lyrics page and toggle
                    // can be plugged in here with one component and one switch.
                }
            }
        }

        // 1x1: Cover artwork tile
        Loader {
            id: tinyArt
            objectName: "tinyArt"
            readonly property bool wanted: root.spanName === "1x1"
            active: wanted || opacity > 0.01
            opacity: wanted ? 1 : 0
            Behavior on opacity { SpanFade {} }
            anchors.fill: parent
            z: 0.5
            sourceComponent: Item {
                Rectangle {
                    id: tinyArtFrame
                    anchors.fill: parent
                    radius: bgCard.radius
                    color: "transparent"
                    clip: true

                    Rectangle {
                        anchors.fill: parent
                        z: 1
                        opacity: root.tinyHover ? 1 : 0
                        Behavior on opacity { SpanFade {} }
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.55; color: "transparent" }
                            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.55) }
                        }
                        layer.enabled: opacity > 0
                        layer.smooth: true
                        layer.samples: 4
                        layer.effect: OpacityMask {
                            maskSource: tinyArtMask
                        }
                    }

                    Rectangle {
                        id: tinyArtMask
                        anchors.fill: parent
                        radius: bgCard.radius
                        color: "black"
                        visible: false
                        layer.enabled: true
                        layer.smooth: true
                    }

                    Image {
                        anchors.fill: parent
                        source: root.artUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                        mipmap: true
                        sourceSize.width: Math.max(264, Math.ceil(width * 2))
                        sourceSize.height: Math.max(216, Math.ceil(height * 2))
                        visible: root.artUrl !== ""
                        layer.enabled: root.artUrl !== ""
                        layer.smooth: true
                        layer.samples: 4
                        layer.effect: OpacityMask {
                            maskSource: tinyArtMask
                        }
                    }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        visible: root.artUrl === ""
                        text: root.hasMedia ? "music_note" : "music_off"
                        iconSize: 34
                        color: Appearance.colors.colPrimary
                    }
                }
            }
        }

        // ---- Shared elements ----

        MediaTransportButton {
            id: prevButton
            objectName: "prevButton"
            z: root.spanName === "1x1" ? 1 : 4
            role: "prev"
            span: root.spanName
            isPlaying: root.mprisSource ? root.mprisSource.isPlaying : false
            opacity: root.hideLargeControls ? 0 : 1
            Behavior on opacity { SpanFade {} }
            visible: root.transport !== null && opacity > 0.01
            x: root.transport ? root.transport.prev.x : 0
            y: (root.transport ? root.transport.prev.y : 0) + root.tinyDrop
            width: root.transport ? root.transport.prev.width : 0
            height: root.transport ? root.transport.prev.height : 0
            Behavior on x { SpanTravel {} }
            Behavior on y { SpanTravel {} }
            Behavior on width { SpanTravel {} }
            Behavior on height { SpanTravel {} }
        }

        MediaTransportButton {
            id: playButton
            objectName: "playButton"
            isPlaying: root.mprisSource ? root.mprisSource.isPlaying : false
            noMedia: !root.hasMedia
            ringPhase: seeker.phase
            ringWaves: seeker.waves && root.spanName === "2x1"
            ringWaveLevel: root.spanName === "2x1" ? seeker.waveLevel : 0
            coveredHover: seeker.hoveringPlay
            z: root.spanName === "1x1" ? 4 : 1
            role: "play"
            span: root.spanName
            opacity: root.hideLargeControls ? 0 : 1
            Behavior on opacity { SpanFade {} }
            visible: root.transport !== null && opacity > 0.01
            progress: root.playbackProgress
            artUrl: root.artUrl
            x: root.transport ? root.transport.play.x : 0
            y: (root.transport ? root.transport.play.y : 0) + root.tinyDrop
            width: root.transport ? root.transport.play.width : 0
            height: root.transport ? root.transport.play.height : 0
            Behavior on x { SpanTravel {} }
            Behavior on y { SpanTravel {} }
            Behavior on width { SpanTravel {} }
            Behavior on height { SpanTravel {} }
        }

        MediaTransportButton {
            id: nextButton
            objectName: "nextButton"
            z: root.spanName === "1x1" ? 1 : 4
            role: "next"
            span: root.spanName
            isPlaying: root.mprisSource ? root.mprisSource.isPlaying : false
            opacity: root.hideLargeControls ? 0 : 1
            Behavior on opacity { SpanFade {} }
            visible: root.transport !== null && opacity > 0.01
            x: root.transport ? root.transport.next.x : 0
            y: (root.transport ? root.transport.next.y : 0) + root.tinyDrop
            width: root.transport ? root.transport.next.width : 0
            height: root.transport ? root.transport.next.height : 0
            Behavior on x { SpanTravel {} }
            Behavior on y { SpanTravel {} }
            Behavior on width { SpanTravel {} }
            Behavior on height { SpanTravel {} }
        }

        // Seeker
        MediaSeeker {
            id: seeker
            objectName: "progressSlider"
            playItem: playButton
            span: root.spanName
            progress: root.playbackProgress
            playing: root.mprisSource.isPlaying
            behindSpecial: root.behindSpecial
            opacity: (root.progressSlot === null
                || root.spanName === "2x1"
                || ((root.spanName === "1x1" || root.spanName === "3x2") && !root.tinyHover)) ? 0 : 1
            Behavior on opacity { SpanFade {} }
            visible: opacity > 0
            z: 3
            x: root.progressSlot ? root.progressSlot.x : 0
            y: {
                if (!root.progressSlot) return 0;
                if (root.hideLargeControls) {
                    return root.height - root.progressSlot.height - 10;
                }
                return root.progressSlot.y;
            }
            width: root.progressSlot ? root.progressSlot.width : 0
            height: root.progressSlot ? root.progressSlot.height : 0
            Behavior on x { SpanTravel {} }
            Behavior on y { SpanTravel {} }
            Behavior on width { SpanTravel {} }
            Behavior on height { SpanTravel {} }
        }

        // Time label (3x2 only, shown on hover alongside controls)
        StyledText {
            opacity: (root.spanName === "3x2" && root.tinyHover) ? 1 : 0
            visible: opacity > 0 && root.timeSlot !== null
            Behavior on opacity { SpanFade {} }
            x: root.timeSlot ? root.timeSlot.x : 0
            y: root.timeSlot ? root.timeSlot.y : 0
            width: root.timeSlot ? root.timeSlot.width : 0
            height: root.timeSlot ? root.timeSlot.height : 0
            Behavior on x { SpanTravel {} }
            Behavior on y { SpanTravel {} }
            Behavior on width { SpanTravel {} }
            Behavior on height { SpanTravel {} }
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: Functions.StringUtils.friendlyTimeForSeconds(root.mprisSource.position)
                + " / " + Functions.StringUtils.friendlyTimeForSeconds(root.mprisSource.length)
            font.pixelSize: Appearance.font.pixelSize.smallest
            font.family: Appearance.font.family.numbers
            font.features: { "tnum": 1 }
            font.weight: Font.DemiBold
            color: root.artUrl !== "" ? Qt.rgba(1, 1, 1, 0.9) : Appearance.colors.colPrimary
            renderType: Text.QtRendering
        }
    }
}
