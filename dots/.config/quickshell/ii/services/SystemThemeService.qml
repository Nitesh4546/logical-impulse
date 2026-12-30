pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.modules.common
import qs.modules.common.functions

Singleton {
    id: root

    readonly property string scriptPath: FileUtils.trimFileProtocol(`${Directories.scriptPath}/appearance/theme_manager.py`)

    property bool loading: false
    property bool importing: false
    property string statusMessage: ""
    property bool statusIsError: false

    property var cursorThemes: []
    property var iconThemes: []
    property var fontFamilies: []
    property bool importingFont: false
    property string fontStatusMessage: ""
    property bool fontStatusIsError: false
    property string currentCursorTheme: Config.options?.appearance?.cursorTheme || ""
    property int currentCursorSize: Config.options?.appearance?.cursorSize ?? 24
    property string currentIconTheme: Config.options?.appearance?.iconTheme || ""

    signal themesLoaded()
    signal importFinished(bool ok, string kind, string message)

    function _toFileUrl(p) {
        if (!p || p.length === 0) return "";
        return p.startsWith("file://") ? p : ("file://" + p);
    }

    function findCursorTheme(name) {
        for (let i = 0; i < root.cursorThemes.length; ++i) {
            if (root.cursorThemes[i].name === name) return root.cursorThemes[i];
        }
        return null;
    }

    function findIconTheme(name) {
        for (let i = 0; i < root.iconThemes.length; ++i) {
            if (root.iconThemes[i].name === name) return root.iconThemes[i];
        }
        return null;
    }

    function refresh() {
        if (listProc.running) return;
        root.loading = true;
        listProc.running = true;
    }

    function refreshFonts() {
        if (listFontsProc.running) return;
        listFontsProc.running = true;
    }

    function importFont(rawPath) {
        let p = String(rawPath || "").trim();
        if (p.startsWith("file://")) p = FileUtils.trimFileProtocol(p);
        if (!p) {
            root.fontStatusIsError = true;
            root.fontStatusMessage = Translation.tr("Please choose a valid font file, archive, or folder.");
            return;
        }
        root.importingFont = true;
        root.fontStatusIsError = false;
        root.fontStatusMessage = Translation.tr("Installing font...");
        importFontProc.command = ["python3", root.scriptPath, "import-font", p];
        importFontProc.running = false;
        importFontProc.running = true;
    }

    function applyCursor(themeName, size) {
        const name = String(themeName || "").trim();
        if (!name) return;
        const sz = Math.max(16, Math.min(64, Math.round(Number(size || root.currentCursorSize || 24))));
        root.currentCursorTheme = name;
        root.currentCursorSize = sz;
        if (Config.options?.appearance) {
            Config.options.appearance.cursorTheme = name;
            Config.options.appearance.cursorSize = sz;
        }
        applyCursorProc.command = ["python3", root.scriptPath, "apply-cursor", name, String(sz)];
        applyCursorProc.running = false;
        applyCursorProc.running = true;
    }

    function applyIcon(themeName) {
        const name = String(themeName || "").trim();
        if (!name) return;
        root.currentIconTheme = name;
        if (Config.options?.appearance) {
            Config.options.appearance.iconTheme = name;
        }
        applyIconProc.command = ["python3", root.scriptPath, "apply-icon", name];
        applyIconProc.running = false;
        applyIconProc.running = true;
    }

    function importTheme(kind, rawPath) {
        let p = String(rawPath || "").trim();
        if (p.startsWith("file://")) p = FileUtils.trimFileProtocol(p);
        if (!p) {
            root.statusIsError = true;
            root.statusMessage = Translation.tr("Please choose a valid archive or folder.");
            root.importFinished(false, kind, root.statusMessage);
            return;
        }
        root.importing = true;
        root.statusIsError = false;
        root.statusMessage = Translation.tr("Installing theme...");
        importProc.pendingKind = kind;
        importProc.command = ["python3", root.scriptPath, "import", kind, p];
        importProc.running = false;
        importProc.running = true;
    }

    function deleteTheme(themeName) {
        const name = String(themeName || "").trim();
        if (!name) return;
        deleteProc.command = ["python3", root.scriptPath, "delete", name];
        deleteProc.running = false;
        deleteProc.running = true;
    }

    function _parseList(text) {
        try {
            const data = JSON.parse(text || "{}");
            const cursors = Array.isArray(data.cursors) ? data.cursors : [];
            const icons = Array.isArray(data.icons) ? data.icons : [];
            root.cursorThemes = cursors.map(c => Object.assign({}, c, { previewUrl: root._toFileUrl(c.previewPath) }));
            root.iconThemes = icons.map(i => Object.assign({}, i, { previewUrl: root._toFileUrl(i.previewPath) }));

            const cur = data.current || {};
            if ((!root.currentCursorTheme || root.currentCursorTheme.length === 0) && cur.cursorTheme) {
                root.currentCursorTheme = cur.cursorTheme;
            }
            if ((!root.currentIconTheme || root.currentIconTheme.length === 0) && cur.iconTheme) {
                root.currentIconTheme = cur.iconTheme;
            }
            if (!Config.options?.appearance?.cursorTheme && cur.cursorSize) {
                root.currentCursorSize = cur.cursorSize;
            }
            root.themesLoaded();
        } catch (e) {
            console.warn("[SystemThemeService] Failed to parse theme list:", e);
        }
    }

    Process {
        id: listProc
        command: ["python3", root.scriptPath, "list"]
        stdout: StdioCollector {
            id: listOut
            onStreamFinished: {
                root.loading = false;
                root._parseList(listOut.text);
            }
        }
        onExited: (code) => {
            if (code !== 0) root.loading = false;
        }
    }

    Process {
        id: applyCursorProc
        stdout: StdioCollector { id: applyCursorOut }
    }

    Process {
        id: applyIconProc
        stdout: StdioCollector { id: applyIconOut }
    }

    Process {
        id: importProc
        property string pendingKind: "cursor"
        stdout: StdioCollector {
            id: importOut
            onStreamFinished: {
                root.importing = false;
                try {
                    const res = JSON.parse(importOut.text || "{}");
                    if (res.ok) {
                        const names = Array.isArray(res.installed) ? res.installed : [];
                        root.statusIsError = false;
                        root.statusMessage = Translation.tr("Installed: %1").arg(names.join(", "));
                        root.refresh();
                        if (names.length > 0) {
                            if (importProc.pendingKind === "cursor") {
                                root.applyCursor(names[0], root.currentCursorSize);
                            } else {
                                root.applyIcon(names[0]);
                            }
                        }
                        root.importFinished(true, importProc.pendingKind, root.statusMessage);
                    } else {
                        root.statusIsError = true;
                        root.statusMessage = res.error || Translation.tr("Failed to import theme.");
                        root.importFinished(false, importProc.pendingKind, root.statusMessage);
                    }
                } catch (e) {
                    root.statusIsError = true;
                    root.statusMessage = Translation.tr("Failed to parse import result.");
                    root.importFinished(false, importProc.pendingKind, root.statusMessage);
                }
            }
        }
        onExited: (code) => {
            if (code !== 0 && root.importing) {
                root.importing = false;
                root.statusIsError = true;
                root.statusMessage = Translation.tr("Import command failed.");
            }
        }
    }

    Process {
        id: deleteProc
        stdout: StdioCollector {
            id: deleteOut
            onStreamFinished: {
                root.refresh();
            }
        }
    }

    // Re-apply saved overrides on shell startup so our settings always win over KDE
    Timer {
        interval: 800
        repeat: false
        running: true
        onTriggered: {
            if (Config.options?.appearance?.cursorTheme) {
                root.applyCursor(Config.options.appearance.cursorTheme, Config.options.appearance.cursorSize ?? 24);
            }
            if (Config.options?.appearance?.iconTheme) {
                root.applyIcon(Config.options.appearance.iconTheme);
            }
        }
    }

    Process {
        id: listFontsProc
        command: ["python3", root.scriptPath, "list-fonts"]
        stdout: StdioCollector {
            id: listFontsOut
            onStreamFinished: {
                try {
                    const data = JSON.parse(listFontsOut.text || "{}");
                    if (Array.isArray(data.fonts)) root.fontFamilies = data.fonts;
                } catch (e) {}
            }
        }
    }

    Process {
        id: importFontProc
        stdout: StdioCollector {
            id: importFontOut
            onStreamFinished: {
                root.importingFont = false;
                try {
                    const res = JSON.parse(importFontOut.text || "{}");
                    if (res.ok) {
                        const names = Array.isArray(res.installed) ? res.installed : [];
                        root.fontStatusIsError = false;
                        root.fontStatusMessage = Translation.tr("Installed %1 font file(s). Restart apps to see changes everywhere.").arg(names.length);
                        root.refreshFonts();
                    } else {
                        root.fontStatusIsError = true;
                        root.fontStatusMessage = res.error || Translation.tr("Failed to import font.");
                    }
                } catch (e) {
                    root.fontStatusIsError = true;
                    root.fontStatusMessage = Translation.tr("Failed to parse font import result.");
                }
            }
        }
        onExited: (code) => {
            if (code !== 0 && root.importingFont) {
                root.importingFont = false;
                root.fontStatusIsError = true;
                root.fontStatusMessage = Translation.tr("Font import command failed.");
            }
        }
    }

    Component.onCompleted: {
        root.refresh();
        root.refreshFonts();
    }
}
