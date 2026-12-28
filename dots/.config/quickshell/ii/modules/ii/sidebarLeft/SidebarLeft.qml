import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import Quickshell.Io
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope { // Scope
    id: root
    property bool detach: false
    property bool pin: false
    onPinChanged: {
        GlobalStates.sidebarLeftPinned = root.pin;
        if (sidebarLoader.item) {
            if (root.pin) {
                GlobalFocusGrab.removeDismissable(sidebarLoader.item);
            } else if (GlobalStates.sidebarLeftOpen) {
                GlobalFocusGrab.addDismissable(sidebarLoader.item);
            }
        }
    }
    property Component contentComponent: SidebarLeftContent {}
    property Item sidebarContent

    function computeTargetWidth(screenWidth) {
        var sw = screenWidth;
        if (!sw && sidebarLoader && sidebarLoader.item && sidebarLoader.item.screen) {
            sw = sidebarLoader.item.screen.width;
        }
        if (!sw) sw = 1920;

        var maxAllowed = Math.min(sw * 0.6, sw - (Appearance.sizes.hyprlandGapsOut * 2 + Appearance.sizes.elevationMargin));
        var isNotes = Boolean(root.sidebarContent && root.sidebarContent.isNotesTab);
        var hintsOpen = Boolean(root.sidebarContent && root.sidebarContent.notesHintsOpen);

        if (isNotes) {
            if (hintsOpen) {
                var configured = (Config.options && Config.options.sidebar && Config.options.sidebar.notes && Config.options.sidebar.notes.widthWithHints !== undefined) ? Config.options.sidebar.notes.widthWithHints : 780;
                var clamped = Math.max(520, Math.min(1100, configured));
                return Math.min(clamped, maxAllowed);
            } else {
                var configured = (Config.options && Config.options.sidebar && Config.options.sidebar.notes && Config.options.sidebar.notes.width !== undefined) ? Config.options.sidebar.notes.width : 600;
                var clamped = Math.max(460, Math.min(900, configured));
                return Math.min(clamped, maxAllowed);
            }
        }
        var isExtend = (sidebarLoader && sidebarLoader.item && sidebarLoader.item.extend);
        return isExtend ? Appearance.sizes.sidebarWidthExtended : Appearance.sizes.sidebarWidth;
    }

    function toggleDetach() {
        root.detach = !root.detach;
    }

    Process { // Dodge cursor away, pin, move cursor back
        id: pinWithFunnyHyprlandWorkaroundProc
        property var hook: null
        property int cursorX;
        property int cursorY;
        function doIt() {
            command = ["hyprctl", "cursorpos"]
            hook = (output) => {
                cursorX = parseInt(output.split(",")[0]);
                cursorY = parseInt(output.split(",")[1]);
                doIt2();
            }
            running = true;
        }
        function doIt2(output) {
            command = ["bash", "-c", "hyprctl dispatch 'hl.dsp.cursor.move({x=9999,y=9999})'"];
            hook = () => {
                doIt3();
            }
            running = true;
        }
        function doIt3(output) {
            root.pin = !root.pin;
            command = ["bash", "-c", `sleep 0.01; hyprctl dispatch 'hl.dsp.cursor.move({x=${cursorX},y=${cursorY}})'`];
            hook = null
            running = true;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                pinWithFunnyHyprlandWorkaroundProc.hook(text);
            }
        }
    }

    function togglePin() {
        if (!root.pin) pinWithFunnyHyprlandWorkaroundProc.doIt()
        else root.pin = !root.pin;
    }

    property bool contentPreloaded: false

    Timer {
        id: idlePreloadTimer
        interval: 2000
        running: !root.contentPreloaded
        repeat: false
        onTriggered: {
            root.ensureContentLoaded();
        }
    }

    Connections {
        target: GlobalStates
        function onSidebarLeftOpenChanged() {
            if (GlobalStates.sidebarLeftOpen) {
                root.ensureContentLoaded();
            }
        }
    }

    function ensureContentLoaded() {
        if (!root.sidebarContent) {
            root.sidebarContent = contentComponent.createObject(null, {
                "scopeRoot": root,
            });
            if (sidebarLoader.item && sidebarLoader.item.contentParent) {
                sidebarLoader.item.contentParent.children = [root.sidebarContent];
            } else if (detachedSidebarLoader.item && detachedSidebarLoader.item.contentParent) {
                detachedSidebarLoader.item.contentParent.children = [root.sidebarContent];
            }
            root.contentPreloaded = true;
        }
    }

    onDetachChanged: {
        root.ensureContentLoaded();
        if (root.detach) {
            GlobalFocusGrab.removeDismissable(sidebarLoader.item) // Remove sidebar from the focus grab system
            if (sidebarContent) sidebarContent.parent = null; // Detach content from sidebar
            sidebarLoader.active = false; // Unload sidebar
            detachedSidebarLoader.active = true; // Load detached window
            if (sidebarContent && detachedSidebarLoader.item) {
                detachedSidebarLoader.item.contentParent.children = [sidebarContent];
            }
        } else {
            if (sidebarContent) sidebarContent.parent = null; // Detach content from window
            detachedSidebarLoader.active = false; // Unload detached window
            sidebarLoader.active = true; // Load sidebar
            if (sidebarContent && sidebarLoader.item) {
                sidebarLoader.item.contentParent.children = [sidebarContent];
            }
        }
    }

    Loader {
        id: sidebarLoader
        active: true
        
        sourceComponent: PanelWindow { // Window
            id: panelWindow
            visible: GlobalStates.sidebarLeftOpen
            
            property bool extend: false
            property real sidebarWidth: root.computeTargetWidth(panelWindow.screen ? panelWindow.screen.width : 1920)
            property var contentParent: sidebarLeftBackground

            function hide() {
                GlobalStates.sidebarLeftOpen = false
            }

            exclusionMode: ExclusionMode.Normal
            exclusiveZone: (root.pin && visible) ? sidebarWidth : 0
            implicitWidth: Math.max(Appearance.sizes.sidebarWidthExtended, sidebarWidth) + Appearance.sizes.elevationMargin
            WlrLayershell.namespace: "quickshell:sidebarLeft"
            // Hyprland 0.49: OnDemand is Exclusive, Exclusive just breaks click-outside-to-close
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            color: "transparent"

            anchors {
                top: true
                left: true
                bottom: true
            }

            mask: Region {
                item: sidebarLeftBackground
            }

            onVisibleChanged: {
                if (visible && !root.pin) {
                    GlobalFocusGrab.addDismissable(panelWindow);
                } else {
                    GlobalFocusGrab.removeDismissable(panelWindow);
                }
            }
            Connections {
                target: GlobalFocusGrab
                function onDismissed() {
                    if (!root.pin) panelWindow.hide();
                }
            }

            // Content
            StyledRectangularShadow {
                target: sidebarLeftBackground
                radius: sidebarLeftBackground.radius
            }
            Rectangle {
                id: sidebarLeftBackground
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.topMargin: Appearance.sizes.hyprlandGapsOut
                anchors.leftMargin: Appearance.sizes.hyprlandGapsOut
                width: panelWindow.sidebarWidth - Appearance.sizes.hyprlandGapsOut - Appearance.sizes.elevationMargin
                height: parent.height - Appearance.sizes.hyprlandGapsOut * 2
                color: Appearance.colors.colLayer0
                border.width: 1
                border.color: Appearance.colors.colLayer0Border
                radius: Appearance.rounding.screenRounding - Appearance.sizes.hyprlandGapsOut + 1

                Behavior on width {
                    animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
                }

                Keys.onPressed: (event) => {
                    if (event.key === Qt.Key_Escape) {
                        if (!root.pin) panelWindow.hide();
                    }
                    if (event.modifiers === Qt.ControlModifier) {
                        if (event.key === Qt.Key_O) {
                            panelWindow.extend = !panelWindow.extend;
                        } else if (event.key === Qt.Key_D) {
                            root.toggleDetach();
                        } else if (event.key === Qt.Key_P) {
                            root.togglePin();
                        }
                        event.accepted = true;
                    }
                }
            }
        }
    }

    Loader {
        id: detachedSidebarLoader
        active: false

        sourceComponent: FloatingWindow {
            id: detachedSidebarRoot
            property var contentParent: detachedSidebarBackground
            color: "transparent"
            width: root.computeTargetWidth(1920)

            visible: GlobalStates.sidebarLeftOpen
            onVisibleChanged: {
                if (!visible) GlobalStates.sidebarLeftOpen = false;
            }
            
            Rectangle {
                id: detachedSidebarBackground
                anchors.fill: parent
                color: Appearance.colors.colLayer0

                Keys.onPressed: (event) => {
                    if (event.modifiers === Qt.ControlModifier) {
                        if (event.key === Qt.Key_D) {
                            root.toggleDetach();
                        }
                        event.accepted = true;
                    }
                }
            }
        }
    }

    IpcHandler {
        target: "sidebarLeft"

        function toggle(): void {
            GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen
        }

        function close(): void {
            GlobalStates.sidebarLeftOpen = false
        }

        function open(): void {
            GlobalStates.sidebarLeftOpen = true
        }
    }

    GlobalShortcut {
        name: "sidebarLeftToggle"
        description: "Toggles left sidebar on press"

        onPressed: {
            GlobalStates.sidebarLeftOpen = !GlobalStates.sidebarLeftOpen;
        }
    }

    GlobalShortcut {
        name: "sidebarLeftOpen"
        description: "Opens left sidebar on press"

        onPressed: {
            GlobalStates.sidebarLeftOpen = true;
        }
    }

    GlobalShortcut {
        name: "sidebarLeftClose"
        description: "Closes left sidebar on press"

        onPressed: {
            GlobalStates.sidebarLeftOpen = false;
        }
    }

    GlobalShortcut {
        name: "sidebarLeftToggleDetach"
        description: "Detach left sidebar into a window/Attach it back"

        onPressed: {
            root.detach = !root.detach;
        }
    }

}
