import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.sidebarLeft.aiChat
import "../functions/notes_blocks.js" as NotesBlocks

Item {
    id: root

    property string surface: "sidebar" // "sidebar" or "overlay"
    property bool standalone: false
    property string standaloneText: ""

    readonly property bool markdownEnabled: Boolean(!Config.options || !Config.options.notes || !Config.options.notes.markdown || Config.options.notes.markdown.enable !== false)
    property bool showHelp: false

    property int activeIndex: -1
    property int activeCaret: 0
    property var justConverted: null
    property bool isProgrammaticChange: false

    property var pendingFocus: null
    property int dragAnchorIndex: -1
    property int dragAnchorCaret: 0
    property bool isDragging: false
    property var dragCurrentPos: null

    property int rangeStart: -1
    property int rangeEnd: -1
    property bool isRangeActive: false
    readonly property bool hasRangeSelection: isRangeActive && rangeStart >= 0 && rangeEnd >= 0 && (rangeStart !== rangeEnd)
    readonly property int selectionMin: hasRangeSelection ? Math.min(rangeStart, rangeEnd) : -1
    readonly property int selectionMax: hasRangeSelection ? Math.max(rangeStart, rangeEnd) : -1

    readonly property bool isWide: (width >= 640)

    function isBlockSelected(idx) {
        return hasRangeSelection && idx >= selectionMin && idx <= selectionMax;
    }

    function clearRangeSelection() {
        rangeStart = -1;
        rangeEnd = -1;
        isRangeActive = false;
        if (contextMenuCard) contextMenuCard.visible = false;
    }

    function requestPendingFocus(blockKey, blockIndex, caretPos, preserveX, fromBelow) {
        root.clearRangeSelection();
        if (blockIndex < 0 || blockIndex >= blockListModel.count) {
            root.activeIndex = -1;
            if (persistentEditor) persistentEditor.visible = false;
            return;
        }
        root.activeIndex = blockIndex;
        var block = blockListModel.get(blockIndex);
        var content = (block.type === "code") ? (block.code || block.content) : block.content;
        root.isProgrammaticChange = true;
        if (persistentEditor) persistentEditor.text = content;
        root.isProgrammaticChange = false;
        var pos = (caretPos === -1) ? content.length : Math.min(content.length, Math.max(0, caretPos));
        root.activeCaret = pos;
        if (persistentEditor) {
            persistentEditor.cursorPosition = pos;
            persistentEditor.deselect();
            persistentEditor.forceActiveFocus();
        }
        var del = blockListView.itemAtIndex(blockIndex);
        if (!del) {
            blockListView.positionViewAtIndex(blockIndex, ListView.Contain);
            del = blockListView.itemAtIndex(blockIndex);
        }
        if (del && del.syncEditor) {
            del.syncEditor();
        }
        if (preserveX !== undefined && preserveX >= 0 && persistentEditor) {
            Qt.callLater(function() {
                if (root.activeIndex !== blockIndex || !persistentEditor) return;
                var d = blockListView.itemAtIndex(blockIndex);
                if (d && d.syncEditor) d.syncEditor();
                var targetY = fromBelow ? Math.max(1, persistentEditor.contentHeight - 2) : 1;
                var newPos = persistentEditor.positionAt(Math.max(0, preserveX), targetY);
                if (newPos >= 0) {
                    newPos = Math.min(persistentEditor.text.length, newPos);
                    persistentEditor.cursorPosition = newPos;
                    root.activeCaret = newPos;
                }
            });
        }
    }

    function applyPendingFocus() {
        if (root.activeIndex >= 0 && root.activeIndex < blockListModel.count) {
            var del = blockListView.itemAtIndex(root.activeIndex);
            if (del && del.syncEditor) {
                del.syncEditor();
            }
            if (persistentEditor) persistentEditor.forceActiveFocus();
        }
    }

    function findActiveFieldItem(idx) {
        return persistentEditor;
    }

    function setActiveBlock(blockIndex, charPos, preserveX, fromBelow) {
        if (blockIndex < 0 || blockIndex >= blockListModel.count) {
            saveAndBlur();
            return;
        }
        if (blockIndex === root.activeIndex) {
            if (charPos !== undefined && charPos >= 0 && persistentEditor) {
                persistentEditor.cursorPosition = Math.min(persistentEditor.text.length, charPos);
                persistentEditor.deselect();
            }
            if (persistentEditor) persistentEditor.forceActiveFocus();
            return;
        }
        if (root.activeIndex >= 0 && root.activeIndex < blockListModel.count && persistentEditor) {
            var old = blockListModel.get(root.activeIndex);
            if (old.content !== persistentEditor.text) {
                blockListModel.setProperty(root.activeIndex, "content", persistentEditor.text);
                blockListModel.setProperty(root.activeIndex, "dirty", true);
            }
        }
        requestPendingFocus(null, blockIndex, charPos !== undefined ? charPos : 0, preserveX, fromBelow);
    }

    function copySelection() {
        if (root.hasRangeSelection) {
            var text = NotesBlocks.serializeRange(getBlocksArray(), selectionMin, selectionMax);
            Quickshell.clipboardText = text;
        } else if (persistentEditor && persistentEditor.selectedText.length > 0) {
            Quickshell.clipboardText = persistentEditor.selectedText;
        } else if (root.activeIndex >= 0 && root.activeIndex < blockListModel.count) {
            var cur = blockListModel.get(root.activeIndex);
            if (cur) {
                Quickshell.clipboardText = (cur.type === "code") ? (cur.code || cur.content) : cur.content;
            }
        }
    }

    function cutSelection() {
        if (root.hasRangeSelection) {
            copySelection();
            deleteSelection();
        } else if (persistentEditor && persistentEditor.selectedText.length > 0) {
            pushUndoSnapshot(true);
            Quickshell.clipboardText = persistentEditor.selectedText;
            var s = persistentEditor.selectionStart;
            persistentEditor.remove(persistentEditor.selectionStart, persistentEditor.selectionEnd);
            persistentEditor.cursorPosition = s;
            persistentEditor.deselect();
            scheduleSave();
        } else if (root.activeIndex >= 0 && root.activeIndex < blockListModel.count) {
            copySelection();
            deleteSelection();
        }
    }

    function deleteSelection() {
        if (root.hasRangeSelection) {
            pushUndoSnapshot(true);
            var arr = getBlocksArray();
            var res = NotesBlocks.deleteRange(arr, selectionMin, selectionMax);
            clearRangeSelection();
            updateModelFromArray(arr);
            requestPendingFocus(res.blockKey, res.newIndex, 0);
            scheduleSave();
        } else if (root.activeIndex >= 0 && root.activeIndex < blockListModel.count) {
            pushUndoSnapshot(true);
            var arr = getBlocksArray();
            var res = NotesBlocks.deleteRange(arr, root.activeIndex, root.activeIndex);
            clearRangeSelection();
            updateModelFromArray(arr);
            requestPendingFocus(res.blockKey, res.newIndex, 0);
            scheduleSave();
        }
    }

    function replaceSelectionWithText(txt) {
        if (!root.hasRangeSelection) return;
        pushUndoSnapshot(true);
        var arr = getBlocksArray();
        var res = NotesBlocks.replaceRange(arr, selectionMin, selectionMax, txt);
        clearRangeSelection();
        updateModelFromArray(arr);
        requestPendingFocus(res.blockKey, res.newIndex, res.caretPos);
        scheduleSave();
    }

    function handleEditorKeyPress(event) {
        if (!event) return false;

        // 1. Undo / Redo
        if ((event.modifiers & Qt.ControlModifier) && (event.key === Qt.Key_Z || event.key === Qt.Key_Y)) {
            event.accepted = true;
            if (event.key === Qt.Key_Z) {
                if (event.modifiers & Qt.ShiftModifier) root.performRedo();
                else root.performUndo();
            } else {
                root.performRedo();
            }
            return true;
        }

        // 2. Ctrl+A
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_A) {
            event.accepted = true;
            if (root.hasRangeSelection) {
                root.rangeStart = 0;
                root.rangeEnd = blockListModel.count - 1;
                return true;
            }
            if (persistentEditor && persistentEditor.selectedText.length < persistentEditor.text.length) {
                persistentEditor.selectAll();
                persistentEditor.persistentSelection = true;
            } else {
                root.rangeStart = 0;
                root.rangeEnd = blockListModel.count - 1;
                root.isRangeActive = true;
                if (persistentEditor) persistentEditor.deselect();
            }
            return true;
        }

        // 3. Ctrl+C
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C) {
            event.accepted = true;
            root.copySelection();
            return true;
        }

        // 4. Ctrl+X
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_X) {
            event.accepted = true;
            root.cutSelection();
            return true;
        }

        // 5. Ctrl+V (Url formatting over selection)
        if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
            var cb = Quickshell.clipboardText || "";
            var isUrl = /^((https?|ftp):\/\/[^\s]+|www\.[^\s]+)$/i.test(cb.trim());
            if (isUrl && persistentEditor && persistentEditor.selectedText.length > 0) {
                event.accepted = true;
                var selStart = persistentEditor.selectionStart;
                var selEnd = persistentEditor.selectionEnd;
                var selected = persistentEditor.selectedText;
                var targetUrl = cb.trim().startsWith("www.") ? ("http://" + cb.trim()) : cb.trim();
                var mdLink = "[" + selected + "](" + targetUrl + ")";
                persistentEditor.remove(selStart, selEnd);
                persistentEditor.insert(selStart, mdLink);
                persistentEditor.select(selStart + mdLink.length, selStart + mdLink.length);
                return true;
            }
        }

        // 6. Range Selection Active Keys
        if (root.hasRangeSelection) {
            if (event.key === Qt.Key_Escape) {
                event.accepted = true;
                root.clearRangeSelection();
                return true;
            }
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
                event.accepted = true;
                root.replaceSelectionWithText(Quickshell.clipboardText || "");
                return true;
            }
            if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
                event.accepted = true;
                root.deleteSelection();
                return true;
            }
            if (event.modifiers & Qt.ShiftModifier) {
                if (event.key === Qt.Key_Up) {
                    event.accepted = true;
                    if (root.rangeEnd > 0) root.rangeEnd--;
                    return true;
                }
                if (event.key === Qt.Key_Down) {
                    event.accepted = true;
                    if (root.rangeEnd < blockListModel.count - 1) root.rangeEnd++;
                    return true;
                }
            }
            if (event.modifiers === Qt.NoModifier) {
                if (event.key === Qt.Key_Up) {
                    event.accepted = true;
                    var minIdx = root.selectionMin;
                    root.clearRangeSelection();
                    root.setActiveBlock(Math.max(0, minIdx - 1), 0);
                    return true;
                }
                if (event.key === Qt.Key_Down) {
                    event.accepted = true;
                    var maxIdx = root.selectionMax;
                    root.clearRangeSelection();
                    root.setActiveBlock(Math.min(blockListModel.count - 1, maxIdx + 1), 0);
                    return true;
                }
            }
            // Printable character typed over range selection
            if (event.text && event.text.length > 0 && (event.modifiers === Qt.NoModifier || event.modifiers === Qt.ShiftModifier)) {
                if (event.key !== Qt.Key_Escape && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) {
                    event.accepted = true;
                    root.replaceSelectionWithText(event.text);
                    return true;
                }
            }
            return true;
        }

        // 7. Single Block Selection Active Keys (Delete / Backspace / Typing over text selection)
        if (persistentEditor && persistentEditor.selectedText.length > 0) {
            if (event.key === Qt.Key_Escape) {
                event.accepted = true;
                persistentEditor.deselect();
                return true;
            }
            if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) {
                event.accepted = true;
                root.pushUndoSnapshot(true);
                var sDel = persistentEditor.selectionStart;
                persistentEditor.remove(persistentEditor.selectionStart, persistentEditor.selectionEnd);
                persistentEditor.cursorPosition = sDel;
                persistentEditor.deselect();
                root.scheduleSave();
                return true;
            }
            if (event.text && event.text.length > 0 && (event.modifiers === Qt.NoModifier || event.modifiers === Qt.ShiftModifier)) {
                if (event.key !== Qt.Key_Escape && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) {
                    event.accepted = true;
                    root.pushUndoSnapshot(true);
                    var sIns = persistentEditor.selectionStart;
                    persistentEditor.remove(persistentEditor.selectionStart, persistentEditor.selectionEnd);
                    persistentEditor.insert(sIns, event.text);
                    persistentEditor.cursorPosition = sIns + event.text.length;
                    persistentEditor.deselect();
                    root.scheduleSave();
                    return true;
                }
            }
        }

        // 8. Shift+Arrow at block edges
        if (event.modifiers === Qt.ShiftModifier && persistentEditor) {
            if (event.key === Qt.Key_Up) {
                if (persistentEditor.cursorPosition === 0 && root.activeIndex > 0) {
                    event.accepted = true;
                    root.rangeStart = root.activeIndex;
                    root.rangeEnd = root.activeIndex - 1;
                    root.isRangeActive = true;
                    persistentEditor.deselect();
                    return true;
                }
            }
            if (event.key === Qt.Key_Down) {
                if (persistentEditor.cursorPosition === persistentEditor.text.length && root.activeIndex < blockListModel.count - 1) {
                    event.accepted = true;
                    root.rangeStart = root.activeIndex;
                    root.rangeEnd = root.activeIndex + 1;
                    root.isRangeActive = true;
                    persistentEditor.deselect();
                    return true;
                }
            }
        }

        // 9. Navigation and block editing keys (Enter, Backspace, Delete, Tab, Up, Down, Escape)
        if (event.modifiers === Qt.NoModifier && persistentEditor) {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                event.accepted = true;
                root.doEnter(root.activeIndex, persistentEditor.cursorPosition);
                return true;
            }
            if (event.key === Qt.Key_Backspace) {
                if (persistentEditor.cursorPosition === 0 || (root.justConverted && persistentEditor.text.length === 0)) {
                    event.accepted = true;
                    root.doBackspace(root.activeIndex, persistentEditor.cursorPosition);
                    return true;
                }
            }
            if (event.key === Qt.Key_Delete) {
                if (persistentEditor.cursorPosition === persistentEditor.text.length) {
                    event.accepted = true;
                    root.doDelete(root.activeIndex, persistentEditor.cursorPosition);
                    return true;
                }
            }
            if (event.key === Qt.Key_Tab) {
                event.accepted = true;
                root.doTab(root.activeIndex, false);
                return true;
            }
            if (event.key === Qt.Key_Backtab) {
                event.accepted = true;
                root.doTab(root.activeIndex, true);
                return true;
            }
            if (event.key === Qt.Key_Up) {
                var upRect = persistentEditor.cursorRectangle;
                var onFirstVisualLine = (upRect.y < Math.max(2, upRect.height * 0.5));
                if (onFirstVisualLine) {
                    event.accepted = true;
                    if (root.activeIndex > 0) {
                        root.navigateBlock(root.activeIndex - 1, -1, upRect.x, true);
                    }
                    return true;
                }
                return false;
            }
            if (event.key === Qt.Key_Down) {
                var dnRect = persistentEditor.cursorRectangle;
                var onLastVisualLine = (dnRect.y + dnRect.height >= persistentEditor.contentHeight - Math.max(2, dnRect.height * 0.5));
                if (onLastVisualLine) {
                    event.accepted = true;
                    if (root.activeIndex < blockListModel.count - 1) {
                        root.navigateBlock(root.activeIndex + 1, 0, dnRect.x, false);
                    }
                    return true;
                }
                return false;
            }
            if (event.key === Qt.Key_Escape) {
                event.accepted = true;
                root.saveAndBlur();
                return true;
            }
        }
        return false;
    }

    function showContextMenu(globalX, globalY, blockIdx) {
        if (!root.hasRangeSelection) {
            root.rangeStart = blockIdx;
            root.rangeEnd = blockIdx;
            root.isRangeActive = true;
        }
        var pt = mainContainer.mapFromItem(null, globalX, globalY);
        contextMenuCard.x = Math.max(8, Math.min(mainContainer.width - contextMenuCard.width - 8, pt.x));
        contextMenuCard.y = Math.max(8, Math.min(mainContainer.height - contextMenuCard.height - 8, pt.y));
        contextMenuCard.visible = true;
    }

    property var undoStack: []
    property var redoStack: []
    property double lastTypingSnapshotTime: 0

    readonly property var helpItems: [
        {
            icon: "title",
            title: Translation.tr("Title / Headings"),
            syntax: "# Heading 1\n## Heading 2\n### Heading 3",
            desc: Translation.tr("Type # and space at start of line"),
            snippet: "# New Title\n"
        },
        {
            icon: "check_box",
            title: Translation.tr("Tick Box / Task"),
            syntax: "- [ ] To-do item\n- [x] Completed task",
            desc: Translation.tr("Interactive clickable checkboxes"),
            snippet: "- [ ] Task to do\n"
        },
        {
            icon: "format_list_bulleted",
            title: Translation.tr("Bullet Points"),
            syntax: "- Bullet item\n* Bullet item",
            desc: Translation.tr("Unordered list"),
            snippet: "- Bullet item\n"
        },
        {
            icon: "format_list_numbered",
            title: Translation.tr("Numbered List"),
            syntax: "1. First item\n2. Second item",
            desc: Translation.tr("Ordered sequential numbers"),
            snippet: "1. First item\n"
        },
        {
            icon: "format_bold",
            title: Translation.tr("Bold Text"),
            syntax: "**bold text**",
            desc: Translation.tr("Double asterisks"),
            snippet: "**bold text** "
        },
        {
            icon: "format_italic",
            title: Translation.tr("Italic & Strike"),
            syntax: "*italic* or ~~strike~~",
            desc: Translation.tr("Single asterisk or tildes"),
            snippet: "*italic text* "
        },
        {
            icon: "link",
            title: Translation.tr("Clickable Links"),
            syntax: "[GitHub](https://github.com)\nhttps://duckduckgo.com",
            desc: Translation.tr("Pill highlight, click to open browser"),
            snippet: "[Link](https://) "
        },
        {
            icon: "format_quote",
            title: Translation.tr("Quote & Divider"),
            syntax: "> Blockquote text\n--- (Divider line)",
            desc: Translation.tr("Accent bar quote or horizontal line"),
            snippet: "> Important note\n"
        },
        {
            icon: "code",
            title: Translation.tr("Code Blocks"),
            syntax: "```javascript\nfunction run() {}\n```",
            desc: Translation.tr("Code card with quick-copy button"),
            snippet: "```javascript\n// code here\n```\n"
        }
    ]

    function insertSnippet(snippet) {
        if (!snippet) return;
        insertMarkdownBlocks(snippet);
    }

    function toggleHelp() {
        root.showHelp = !root.showHelp;
    }

    function focusEditor() {
        if (blockListModel.count === 0) {
            appendNewParagraph();
        } else if (root.activeIndex < 0) {
            root.activeIndex = blockListModel.count - 1;
            root.activeCaret = blockListModel.get(root.activeIndex).content.length;
        }
    }

    function saveAndBlur() {
        if (root.activeIndex >= 0 && root.activeIndex < blockListModel.count && persistentEditor) {
            var curText = persistentEditor.text;
            var curBlock = blockListModel.get(root.activeIndex);
            if (curBlock && curBlock.content !== curText) {
                blockListModel.setProperty(root.activeIndex, "content", curText);
                blockListModel.setProperty(root.activeIndex, "dirty", true);
            }
        }
        root.activeIndex = -1;
        saveNow();
    }

    function getBlocksArray() {
        var arr = [];
        for (var i = 0; i < blockListModel.count; i++) {
            var item = blockListModel.get(i);
            arr.push({
                id: item.blockId,
                type: item.type,
                level: item.level,
                content: item.content,
                checked: item.checked,
                number: item.number,
                lang: item.lang,
                code: item.code,
                alt: item.alt,
                url: item.url,
                title: item.title,
                raw: item.raw,
                eol: item.eol,
                dirty: item.dirty
            });
        }
        return arr;
    }

    function serializeModel() {
        if (root.activeIndex >= 0 && root.activeIndex < blockListModel.count && persistentEditor) {
            var curText = persistentEditor.text;
            var curBlock = blockListModel.get(root.activeIndex);
            if (curBlock && curBlock.content !== curText) {
                blockListModel.setProperty(root.activeIndex, "content", curText);
                blockListModel.setProperty(root.activeIndex, "dirty", true);
            }
        }
        var arr = getBlocksArray();
        return NotesBlocks.serialize(arr);
    }

    function scheduleSave() {
        saveDebounceTimer.restart();
    }

    function saveNow() {
        saveDebounceTimer.stop();
        var serialized = serializeModel();
        if (standalone) {
            standaloneText = serialized;
            return;
        }
        NotesService.updateText(serialized, root);
        NotesService.saveNow();
    }

    Timer {
        id: saveDebounceTimer
        interval: 500
        repeat: false
        onTriggered: {
            var serialized = root.serializeModel();
            if (standalone) {
                standaloneText = serialized;
                return;
            }
            NotesService.updateText(serialized, root);
        }
    }

    function loadFromText(text) {
        root.isProgrammaticChange = true;
        blockListModel.clear();
        var parsed = NotesBlocks.parse(text);
        if (parsed.length === 0) {
            parsed.push(NotesBlocks.createNewBlock("paragraph", 0, ""));
        }
        for (var i = 0; i < parsed.length; i++) {
            var b = parsed[i];
            blockListModel.append({
                blockId: b.id,
                type: b.type,
                level: b.level || 0,
                content: b.content || "",
                checked: Boolean(b.checked),
                number: b.number || 1,
                lang: b.lang || "",
                code: b.code || "",
                alt: b.alt || "",
                url: b.url || "",
                title: b.title || "",
                raw: b.raw || "",
                eol: b.eol,
                dirty: Boolean(b.dirty)
            });
        }
        root.isProgrammaticChange = false;
    }

    function refreshNumbers() {
        var arr = getBlocksArray();
        NotesBlocks.renumber(arr);
        for (var i = 0; i < arr.length && i < blockListModel.count; i++) {
            if (blockListModel.get(i).number !== arr[i].number) {
                blockListModel.setProperty(i, "number", arr[i].number);
            }
        }
    }

    function appendNewParagraph() {
        var newBlock = NotesBlocks.createNewBlock("paragraph", 0, "");
        blockListModel.append({
            blockId: newBlock.id,
            type: "paragraph",
            level: 0,
            content: "",
            checked: false,
            number: 1,
            lang: "",
            code: "",
            alt: "",
            url: "",
            title: "",
            raw: "",
            eol: "\n",
            dirty: true
        });
        requestPendingFocus(newBlock.id, blockListModel.count - 1, 0);
    }

    function pushUndoSnapshot(forceImmediate) {
        var now = Date.now();
        if (!forceImmediate && (now - root.lastTypingSnapshotTime < 600)) {
            return;
        }
        root.lastTypingSnapshotTime = now;
        var snap = {
            text: serializeModel(),
            activeIndex: root.activeIndex,
            caret: root.activeCaret
        };
        root.undoStack.push(snap);
        if (root.undoStack.length > 200) {
            root.undoStack.shift();
        }
        root.redoStack = [];
    }

    function performUndo() {
        if (root.undoStack.length === 0) return;
        var currentSnap = {
            text: serializeModel(),
            activeIndex: root.activeIndex,
            caret: root.activeCaret
        };
        root.redoStack.push(currentSnap);
        var prevSnap = root.undoStack.pop();
        loadFromText(prevSnap.text);
        var targetIdx = Math.min(blockListModel.count - 1, Math.max(0, prevSnap.activeIndex));
        var targetBlock = (targetIdx >= 0 && targetIdx < blockListModel.count) ? blockListModel.get(targetIdx) : null;
        requestPendingFocus(targetBlock ? targetBlock.blockId : null, targetIdx, prevSnap.caret);
        if (standalone) {
            standaloneText = prevSnap.text;
        } else {
            NotesService.updateText(prevSnap.text, root);
        }
    }

    function performRedo() {
        if (root.redoStack.length === 0) return;
        var currentSnap = {
            text: serializeModel(),
            activeIndex: root.activeIndex,
            caret: root.activeCaret
        };
        root.undoStack.push(currentSnap);
        var nextSnap = root.redoStack.pop();
        loadFromText(nextSnap.text);
        var targetIdx = Math.min(blockListModel.count - 1, Math.max(0, nextSnap.activeIndex));
        var targetBlock = (targetIdx >= 0 && targetIdx < blockListModel.count) ? blockListModel.get(targetIdx) : null;
        requestPendingFocus(targetBlock ? targetBlock.blockId : null, targetIdx, nextSnap.caret);
        if (standalone) {
            standaloneText = nextSnap.text;
        } else {
            NotesService.updateText(nextSnap.text, root);
        }
    }

    function insertMarkdownBlocks(markdown) {
        if (!markdown || markdown.trim().length === 0) return;
        pushUndoSnapshot(true);
        var newBlocks = NotesBlocks.parse(markdown);
        if (newBlocks.length === 0) return;

        var targetIdx = (root.activeIndex >= 0 && root.activeIndex < blockListModel.count) ? root.activeIndex : (blockListModel.count - 1);
        var cur = (targetIdx >= 0) ? blockListModel.get(targetIdx) : null;
        var replaceCurrent = (cur && cur.type === "paragraph" && cur.content.trim().length === 0);

        if (replaceCurrent) {
            blockListModel.remove(targetIdx);
        } else {
            targetIdx = targetIdx + 1;
        }

        for (var i = 0; i < newBlocks.length; i++) {
            var nb = newBlocks[i];
            blockListModel.insert(targetIdx + i, {
                blockId: nb.id,
                type: nb.type,
                level: nb.level || 0,
                content: nb.content || "",
                checked: Boolean(nb.checked),
                number: nb.number || 1,
                lang: nb.lang || "",
                code: nb.code || "",
                alt: nb.alt || "",
                url: nb.url || "",
                title: nb.title || "",
                raw: "",
                eol: "\n",
                dirty: true
            });
        }

        // Add empty paragraph after media/inserted block so user can continue typing
        var emptyP = NotesBlocks.createNewBlock("paragraph", 0, "");
        var nextFocusIdx = targetIdx + newBlocks.length;
        blockListModel.insert(nextFocusIdx, {
            blockId: emptyP.id,
            type: "paragraph",
            level: 0,
            content: "",
            checked: false,
            number: 1,
            lang: "",
            code: "",
            alt: "",
            url: "",
            title: "",
            raw: "",
            eol: "\n",
            dirty: true
        });

        refreshNumbers();
        requestPendingFocus(emptyP.id, nextFocusIdx, 0);
        scheduleSave();
    }

    Component.onCompleted: {
        loadFromText(standalone ? standaloneText : NotesService.text);
    }

    Connections {
        target: standalone ? null : NotesService
        function onTextModified(source) {
            if (source !== root) {
                var isFocused = (root.activeIndex >= 0);
                if (!isFocused) {
                    loadFromText(NotesService.text);
                }
            }
        }
    }

    Connections {
        target: Qt.application
        function onAboutToQuit() {
            root.saveNow();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        // 1. Slim Toolbar
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            implicitHeight: 28
            spacing: 4

            // Markdown Help / Cheatsheet button ("i" button)
            RippleButton {
                id: helpButton
                visible: root.markdownEnabled
                implicitHeight: 28
                implicitWidth: 28
                toggled: root.showHelp
                padding: 0
                leftPadding: 0
                rightPadding: 0
                topPadding: 0
                bottomPadding: 0
                buttonRadius: height / 2
                colBackground: "transparent"
                colBackgroundHover: Appearance.colors.colLayer2Hover
                colBackgroundToggled: Appearance.colors.colSecondaryContainer
                colBackgroundToggledHover: Appearance.colors.colSecondaryContainerHover
                colRipple: Appearance.colors.colLayer2Active
                colRippleToggled: Appearance.colors.colSecondaryContainerActive
                onClicked: root.showHelp = !root.showHelp

                contentItem: Item {
                    anchors.fill: parent
                    MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        iconSize: Appearance.font.pixelSize.normal
                        text: "info"
                        color: root.showHelp ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                    }
                }
            }

            // Copy All Button
            RippleButton {
                id: copyAllButton
                implicitHeight: 28
                implicitWidth: 28
                padding: 0
                leftPadding: 0
                rightPadding: 0
                topPadding: 0
                bottomPadding: 0
                buttonRadius: height / 2
                colBackgroundHover: Appearance.colors.colLayer2Hover
                colRipple: Appearance.colors.colLayer2Active
                property bool justCopied: false

                Timer {
                    id: copyResetTimer
                    interval: 1000
                    onTriggered: copyAllButton.justCopied = false
                }

                onClicked: {
                    Quickshell.clipboardText = root.serializeModel();
                    justCopied = true;
                    copyResetTimer.restart();
                }

                contentItem: Item {
                    anchors.fill: parent
                    MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        iconSize: Appearance.font.pixelSize.normal
                        text: copyAllButton.justCopied ? "check" : "content_copy"
                        color: copyAllButton.justCopied ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer1
                    }
                }
            }

            Item {
                Layout.fillWidth: true
            }

            // Saved indicator
            StyledText {
                id: statusIndicator
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: (standalone ? false : NotesService.isSaving) ? Translation.tr("Saving...") : Translation.tr("Saved")
            }
        }

        // 2. Main Editor Container
        Rectangle {
            id: mainContainer
            Layout.fillWidth: true
            Layout.fillHeight: true
            color: Appearance.colors.colLayer2
            radius: Appearance.rounding.normal
            border.width: 1
            border.color: (isEditorFocused && (Window.active !== false)) ? Appearance.colors.colPrimary : Appearance.m3colors.m3outlineVariant
            clip: true

            readonly property bool isEditorFocused: (root.activeIndex >= 0)

            Behavior on border.color {
                animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                // A. Live Block View
                Item {
                    id: liveBlockView
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                ListModel {
                    id: blockListModel
                }

                Timer {
                    id: edgeScrollTimer
                    interval: 30
                    repeat: true
                    property int scrollDirection: 0
                    onTriggered: {
                        if (scrollDirection === 0) return;
                        var step = scrollDirection * 40;
                        var maxY = Math.max(0, blockListView.contentHeight - blockListView.height);
                        var targetY = Math.max(0, Math.min(blockListView.contentY + step, maxY));
                        blockListView.contentY = targetY;
                        if (root.dragCurrentPos && listMouseArea.dragStartIndex >= 0) {
                            var listPtY = root.dragCurrentPos.y + blockListView.contentY;
                            var idx = blockListView.indexAt(root.dragCurrentPos.x, listPtY);
                            if (idx >= 0 && idx < blockListModel.count) {
                                if (idx !== listMouseArea.dragStartIndex) {
                                    root.rangeStart = listMouseArea.dragStartIndex;
                                    root.rangeEnd = idx;
                                    root.isRangeActive = true;
                                    if (persistentEditor) persistentEditor.deselect();
                                } else {
                                    root.clearRangeSelection();
                                }
                            }
                        }
                    }
                }

                ListView {
                    id: blockListView
                    anchors.fill: parent
                    anchors.margins: 8
                    clip: true
                    model: blockListModel
                    spacing: 0
                    boundsBehavior: Flickable.StopAtBounds
                    maximumFlickVelocity: 3500
                    ScrollBar.vertical: StyledScrollBar {}

                    Keys.onPressed: (event) => root.handleEditorKeyPress(event)

                    Behavior on contentY {
                        enabled: !edgeScrollTimer.running
                        NumberAnimation {
                            duration: Appearance.animation.scroll.duration
                            easing.type: Appearance.animation.scroll.type
                            easing.bezierCurve: Appearance.animation.scroll.bezierCurve
                        }
                    }

                    MouseArea {
                        id: listMouseArea
                        anchors.fill: parent
                        z: 20
                        preventStealing: true
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton

                        property int dragStartIndex: -1
                        property int dragAnchorChar: 0
                        property real dragStartY: 0
                        property var pressPt: null
                        property bool dragThresholdMet: false
                        property string pressedLink: ""
                        property int pressedCheckboxIdx: -1
                        property int lastClickBlock: -1
                        property double lastClickTime: 0
                        property real lastClickX: 0
                        property real lastClickY: 0
                        property int clickCount: 0
                        property bool dragStartedInDecor: false

                        onWheel: (wheel) => {
                            var threshold = (Config.options && Config.options.interactions && Config.options.interactions.scrolling && Config.options.interactions.scrolling.mouseScrollDeltaThreshold !== undefined) ? Config.options.interactions.scrolling.mouseScrollDeltaThreshold : 120;
                            var mouseFactor = (Config.options && Config.options.interactions && Config.options.interactions.scrolling && Config.options.interactions.scrolling.mouseScrollFactor !== undefined) ? Config.options.interactions.scrolling.mouseScrollFactor : 50;
                            var touchFactor = (Config.options && Config.options.interactions && Config.options.interactions.scrolling && Config.options.interactions.scrolling.touchpadScrollFactor !== undefined) ? Config.options.interactions.scrolling.touchpadScrollFactor : 100;
                            var isMouse = Math.abs(wheel.angleDelta.y) >= threshold;
                            var factor = isMouse ? mouseFactor : touchFactor;
                            var delta = (wheel.angleDelta.y / threshold) * factor;

                            var maxY = Math.max(0, blockListView.contentHeight - blockListView.height);
                            var newY = Math.max(0, Math.min(blockListView.contentY - delta, maxY));
                            blockListView.contentY = newY;
                            wheel.accepted = true;
                        }

                        onPressed: (mouse) => {
                            var ptInContent = listMouseArea.mapToItem(blockListView.contentItem, mouse.x, mouse.y);
                            var clickY = ptInContent.y;
                            var idx = blockListView.indexAt(ptInContent.x, clickY);

                            if (mouse.button === Qt.RightButton) {
                                if (idx >= 0) {
                                    var pt = mapToGlobal(mouse.x, mouse.y);
                                    root.showContextMenu(pt.x, pt.y, idx);
                                }
                                mouse.accepted = true;
                                return;
                            }
                            if (contextMenuCard.visible) contextMenuCard.visible = false;

                            if (idx < 0) {
                                dragStartIndex = -1;
                                if (mouse.button === Qt.LeftButton) {
                                    root.clearRangeSelection();
                                    if (blockListModel.count === 0) {
                                        root.appendNewParagraph();
                                    } else {
                                        var last = blockListModel.get(blockListModel.count - 1);
                                        if (last.type === "code" || last.type === "divider" || last.type === "raw") {
                                            root.appendNewParagraph();
                                        } else {
                                            root.setActiveBlock(blockListModel.count - 1, last.content.length);
                                        }
                                    }
                                }
                                return;
                            }

                            var del = blockListView.itemAtIndex(idx);
                            var m = blockListModel.get(idx);
                            pressedLink = "";
                            pressedCheckboxIdx = -1;

                            // Check task checkbox click
                            if (del && m && m.type === "task" && del.taskCheckRectRef) {
                                var chkPt = del.taskCheckRectRef.mapFromItem(listMouseArea, mouse.x, mouse.y);
                                if (chkPt.x >= -4 && chkPt.x <= del.taskCheckRectRef.width + 4 && chkPt.y >= -4 && chkPt.y <= del.taskCheckRectRef.height + 4) {
                                    pressedCheckboxIdx = idx;
                                    dragStartIndex = idx;
                                    pressPt = { x: mouse.x, y: mouse.y };
                                    dragStartY = clickY;
                                    dragThresholdMet = false;
                                    return;
                                }
                            }

                            // Check code copy button click
                            if (del && m && m.type === "code" && del.codeCopyBtnRef) {
                                var btnPt = del.codeCopyBtnRef.mapFromItem(listMouseArea, mouse.x, mouse.y);
                                if (btnPt.x >= 0 && btnPt.x <= del.codeCopyBtnRef.width && btnPt.y >= 0 && btnPt.y <= del.codeCopyBtnRef.height) {
                                    del.codeCopyBtnRef.clicked();
                                    mouse.accepted = true;
                                    return;
                                }
                            }

                            // Check link in inactive view
                            if (del && del.inactiveTextEditRef && idx !== root.activeIndex) {
                                var localPt = del.inactiveTextEditRef.mapFromItem(listMouseArea, mouse.x, mouse.y);
                                var link = del.inactiveTextEditRef.linkAt(localPt.x, localPt.y);
                                if (link && link.length > 0) pressedLink = link;
                            }

                            // Shift+Click handling
                            if (mouse.modifiers & Qt.ShiftModifier) {
                                if (idx === root.activeIndex && persistentEditor) {
                                    var ptShift = persistentEditor.mapFromItem(listMouseArea, mouse.x, mouse.y);
                                    var charPosShift = Math.max(0, Math.min(persistentEditor.text.length, persistentEditor.positionAt(ptShift.x, ptShift.y)));
                                    persistentEditor.select(root.activeCaret, charPosShift);
                                    persistentEditor.persistentSelection = true;
                                    root.activeCaret = charPosShift;
                                } else {
                                    root.rangeStart = (root.rangeStart >= 0 ? root.rangeStart : (root.activeIndex >= 0 ? root.activeIndex : 0));
                                    root.rangeEnd = idx;
                                    root.isRangeActive = true;
                                    if (persistentEditor) persistentEditor.deselect();
                                }
                                mouse.accepted = true;
                                return;
                            }

                            // Click count tracking (double click, triple click)
                            var now = Date.now();
                            if (now - lastClickTime < 350 && Math.abs(mouse.x - lastClickX) < 10 && Math.abs(mouse.y - lastClickY) < 10 && idx === lastClickBlock) {
                                clickCount++;
                            } else {
                                clickCount = 1;
                            }
                            lastClickTime = now;
                            lastClickX = mouse.x;
                            lastClickY = mouse.y;
                            lastClickBlock = idx;

                            root.clearRangeSelection();

                            var isDecor = false;
                            if (del && del.contentWrapRef) {
                                var contentWrapPt = del.contentWrapRef.mapToItem(listMouseArea, 0, 0);
                                if (mouse.x < contentWrapPt.x) isDecor = true;
                            }
                            dragStartedInDecor = isDecor;

                            // Activate block if not already active — compute char position from the
                            // already-laid-out inactive view (or contentWrap) BEFORE focus/sync changes layout
                            var wasInactive = (idx !== root.activeIndex);
                            var charPos = 0;
                            if (wasInactive) {
                                if (!isDecor && del && del.inactiveTextEditRef) {
                                    var ptInactive = del.inactiveTextEditRef.mapFromItem(listMouseArea, mouse.x, mouse.y);
                                    var rawPos = del.inactiveTextEditRef.positionAt(
                                        Math.max(0, ptInactive.x),
                                        Math.max(0, Math.min(del.inactiveTextEditRef.height - 1, ptInactive.y))
                                    );
                                    charPos = Math.max(0, Math.min(m.content ? m.content.length : 0, rawPos));
                                } else if (!isDecor && del && del.contentWrapRef) {
                                    var ptWrap = del.contentWrapRef.mapFromItem(listMouseArea, mouse.x, mouse.y);
                                    var approxText = (m && m.content) ? m.content : "";
                                    charPos = ptWrap.x > del.contentWrapRef.width * 0.5 ? approxText.length : 0;
                                }
                                root.setActiveBlock(idx, charPos);
                                if (del && del.syncEditor) del.syncEditor();
                                // Refine using persistentEditor once its font/geometry matches the new block
                                if (!isDecor && del && del.contentWrapRef) {
                                    var savedWrapPt = del.contentWrapRef.mapFromItem(listMouseArea, mouse.x, mouse.y);
                                    var savedIdx = idx;
                                    Qt.callLater(function() {
                                        if (root.activeIndex !== savedIdx || !persistentEditor) return;
                                        var d2 = blockListView.itemAtIndex(savedIdx);
                                        if (d2 && d2.syncEditor) d2.syncEditor();
                                        var pos2 = persistentEditor.positionAt(
                                            Math.max(0, savedWrapPt.x),
                                            Math.max(0, Math.min(Math.max(1, persistentEditor.contentHeight - 1), savedWrapPt.y))
                                        );
                                        if (pos2 >= 0) {
                                            pos2 = Math.min(persistentEditor.text.length, pos2);
                                            dragAnchorChar = pos2;
                                            persistentEditor.cursorPosition = pos2;
                                            root.activeCaret = pos2;
                                        }
                                    });
                                }
                            } else {
                                var ptEditor = persistentEditor.mapFromItem(listMouseArea, mouse.x, mouse.y);
                                charPos = isDecor ? 0 : Math.max(0, Math.min(
                                    persistentEditor.text.length,
                                    persistentEditor.positionAt(
                                        Math.max(0, ptEditor.x),
                                        Math.max(0, Math.min(Math.max(1, persistentEditor.contentHeight - 1), ptEditor.y))
                                    )
                                ));
                                persistentEditor.cursorPosition = charPos;
                                root.activeCaret = charPos;
                            }
                            dragAnchorChar = charPos;

                            if (clickCount === 2) {
                                persistentEditor.selectWord();
                                persistentEditor.persistentSelection = true;
                                dragStartIndex = -1;
                                return;
                            } else if (clickCount === 3) {
                                persistentEditor.selectAll();
                                persistentEditor.persistentSelection = true;
                                dragStartIndex = -1;
                                return;
                            } else if (clickCount > 3) {
                                clickCount = 1;
                            }

                            persistentEditor.deselect();
                            dragStartIndex = idx;
                            dragStartY = clickY;
                            pressPt = { x: mouse.x, y: mouse.y };
                            dragThresholdMet = false;
                        }

                        onPositionChanged: (mouse) => {
                            if (hoverEnabled && !(mouse.buttons & Qt.LeftButton)) {
                                var curYHover = mouse.y + blockListView.contentY;
                                var hoverIdx = blockListView.indexAt(mouse.x, curYHover);
                                var shape = Qt.IBeamCursor;
                                if (hoverIdx >= 0) {
                                    var delH = blockListView.itemAtIndex(hoverIdx);
                                    var mH = blockListModel.get(hoverIdx);
                                    if (delH && mH && mH.type === "task" && delH.taskCheckRectRef) {
                                        var chkPtH = delH.taskCheckRectRef.mapFromItem(listMouseArea, mouse.x, mouse.y);
                                        if (chkPtH.x >= -4 && chkPtH.x <= delH.taskCheckRectRef.width + 4 && chkPtH.y >= -4 && chkPtH.y <= delH.taskCheckRectRef.height + 4) shape = Qt.PointingHandCursor;
                                    }
                                    if (delH && delH.inactiveTextEditRef) {
                                        var lPt = delH.inactiveTextEditRef.mapFromItem(listMouseArea, mouse.x, mouse.y);
                                        var lk = delH.inactiveTextEditRef.linkAt(lPt.x, lPt.y);
                                        if (lk && lk.length > 0) shape = Qt.PointingHandCursor;
                                    }
                                }
                                cursorShape = shape;
                                return;
                            }

                            if (!(mouse.buttons & Qt.LeftButton) || dragStartIndex < 0) return;
                            var curY = mouse.y + blockListView.contentY;
                            var dy = curY - dragStartY;
                            var dx = pressPt ? (mouse.x - pressPt.x) : 0;

                            if (!dragThresholdMet && (Math.abs(dy) > 10 || Math.abs(dx) > 10)) {
                                dragThresholdMet = true;
                            }
                            if (!dragThresholdMet) return;

                            root.dragCurrentPos = { x: mouse.x, y: mouse.y };
                            if (mouse.y < 24) {
                                edgeScrollTimer.scrollDirection = -1;
                                if (!edgeScrollTimer.running) edgeScrollTimer.start();
                            } else if (mouse.y > blockListView.height - 24) {
                                edgeScrollTimer.scrollDirection = 1;
                                if (!edgeScrollTimer.running) edgeScrollTimer.start();
                            } else {
                                edgeScrollTimer.stop();
                            }

                            var overIdx = blockListView.indexAt(mouse.x, curY);
                            if (overIdx === -1) {
                                if (mouse.y <= 0) overIdx = 0;
                                else if (mouse.y >= blockListView.height) overIdx = blockListModel.count - 1;
                            }

                            if (overIdx === dragStartIndex) {
                                root.clearRangeSelection();
                                if (persistentEditor && !dragStartedInDecor) {
                                    var ptP = persistentEditor.mapFromItem(listMouseArea, mouse.x, mouse.y);
                                    var curChar = Math.max(0, Math.min(persistentEditor.text.length, persistentEditor.positionAt(ptP.x, ptP.y)));
                                    persistentEditor.select(dragAnchorChar, curChar);
                                    persistentEditor.persistentSelection = true;
                                    root.activeCaret = curChar;
                                } else if (persistentEditor && dragStartedInDecor) {
                                    persistentEditor.deselect();
                                    persistentEditor.cursorPosition = 0;
                                    root.activeCaret = 0;
                                }
                            } else if (overIdx >= 0) {
                                if (persistentEditor) persistentEditor.deselect();
                                root.rangeStart = dragStartIndex;
                                root.rangeEnd = overIdx;
                                root.isRangeActive = true;
                            }
                        }

                        onReleased: (mouse) => {
                            edgeScrollTimer.stop();
                            root.dragCurrentPos = null;
                            if (mouse.button !== Qt.LeftButton) return;

                            if (!dragThresholdMet) {
                                if (pressedCheckboxIdx >= 0) {
                                    root.pushUndoSnapshot(true);
                                    var curChecked = blockListModel.get(pressedCheckboxIdx).checked;
                                    blockListModel.setProperty(pressedCheckboxIdx, "checked", !curChecked);
                                    blockListModel.setProperty(pressedCheckboxIdx, "dirty", true);
                                    root.scheduleSave();
                                    pressedCheckboxIdx = -1;
                                    return;
                                }
                                if (pressedLink && pressedLink.length > 0) {
                                    NotesService.openSafeUrl(pressedLink);
                                    pressedLink = "";
                                    return;
                                }
                                if (clickCount >= 2) {
                                    if (persistentEditor) {
                                        persistentEditor.persistentSelection = true;
                                    }
                                    return;
                                }
                                root.clearRangeSelection();
                                if (persistentEditor) {
                                    persistentEditor.deselect();
                                    persistentEditor.cursorPosition = dragAnchorChar;
                                    root.activeCaret = dragAnchorChar;
                                    persistentEditor.persistentSelection = true;
                                    persistentEditor.forceActiveFocus();
                                }
                            } else {
                                if (!root.isRangeActive && persistentEditor) {
                                    persistentEditor.persistentSelection = true;
                                }
                            }
                            dragStartIndex = -1;
                            pressPt = null;
                            pressedLink = "";
                            pressedCheckboxIdx = -1;
                            dragStartedInDecor = false;
                        }
                    }

                    delegate: Item {
                        id: blockDelegate
                        width: blockListView.width
                        implicitHeight: Math.max(decorItem.visible && model.type !== "quote" ? decorItem.height : 0, contentWrap.implicitHeight) + topMargin + bottomMargin

                        property alias inactiveTextEditRef: inactiveTextEdit
                        property alias contentWrapRef: contentWrap
                        property alias taskCheckRectRef: taskCheckRect
                        property alias codeCopyBtnRef: codeCopyButton
                        readonly property int blockIndex: index
                        readonly property bool isActive: root.activeIndex === index && !root.hasRangeSelection
                        readonly property int singleLineHeight: Math.round(root.getHeadingPixelSize(model.type, model.level) * 1.3)

                        readonly property real topMargin: {
                            if (model.type === "heading") return (index === 0) ? 0 : Math.round(root.getHeadingPixelSize(model.type, model.level) * 0.4);
                            if (model.type === "code") return 4;
                            return 0;
                        }
                        readonly property real bottomMargin: {
                            if (model.type === "heading") return 1;
                            if (model.type === "code") return 4;
                            return 0;
                        }

                        function syncEditor() {
                            if (!isActive || root.hasRangeSelection) return;
                            var pt = contentWrap.mapToItem(blockListView.contentItem, 0, 0);
                            persistentEditor.x = pt.x;
                            persistentEditor.y = pt.y;
                            persistentEditor.width = contentWrap.width;
                            persistentEditor.height = Math.max(blockDelegate.singleLineHeight, persistentEditor.contentHeight);
                            persistentEditor.visible = true;
                        }

                        onIsActiveChanged: if (isActive) syncEditor()
                        onYChanged: if (isActive) syncEditor()
                        onWidthChanged: if (isActive) syncEditor()

                        Rectangle {
                            id: selectionHighlight
                            anchors.fill: parent
                            visible: root.isBlockSelected(index)
                            color: Appearance.colors.colSecondaryContainer
                            opacity: 0.3
                            radius: Appearance.rounding.small
                            z: 8
                        }
                            Item {
                                id: delegateContent
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: blockDelegate.topMargin
                                anchors.bottomMargin: blockDelegate.bottomMargin
                                anchors.leftMargin: Math.min(80, (model.level || 0) * Math.round(Appearance.font.pixelSize.normal * 1.4) + 6)
                                anchors.rightMargin: 6

                                // Block Decoration (bullet, number, task checkbox, quote bar)
                                Item {
                                    id: decorItem
                                    visible: model.type === "bullet" || model.type === "numbered" || model.type === "task" || model.type === "quote"
                                    width: model.type === "quote" ? 4 : (model.type === "numbered" ? 22 : 18)
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: model.type === "quote" ? parent.bottom : undefined
                                    height: model.type === "quote" ? undefined : blockDelegate.singleLineHeight

                                    // Bullet dot
                                    Text {
                                        visible: model.type === "bullet"
                                        anchors.centerIn: parent
                                        text: "•"
                                        renderType: Text.QtRendering
                                        font.family: Appearance.font.family.reading
                                        font.pixelSize: Appearance.font.pixelSize.normal
                                        font.weight: Font.Normal
                                        font.variableAxes: ({ "wght": 400 })
                                        font.hintingPreference: Font.PreferDefaultHinting
                                        color: Appearance.colors.colSubtext
                                    }

                                    // Number label
                                    Text {
                                        visible: model.type === "numbered"
                                        anchors.right: parent.right
                                        anchors.rightMargin: 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: (model.number || (index + 1)) + "."
                                        renderType: Text.QtRendering
                                        font.family: Appearance.font.family.reading
                                        font.pixelSize: Appearance.font.pixelSize.normal
                                        font.weight: Font.Normal
                                        font.variableAxes: ({ "wght": 400 })
                                        font.hintingPreference: Font.PreferDefaultHinting
                                        color: Appearance.colors.colSubtext
                                    }

                                    // Task Checkbox
                                    Rectangle {
                                        id: taskCheckRect
                                        visible: model.type === "task"
                                        width: 14
                                        height: 14
                                        anchors.centerIn: parent
                                        radius: 3.5
                                        color: model.checked ? Appearance.colors.colPrimary : "transparent"
                                        border.width: 1.5
                                        border.color: model.checked ? Appearance.colors.colPrimary : Appearance.m3colors.m3outlineVariant

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            visible: model.checked
                                            iconSize: 11
                                            text: "check"
                                            color: Appearance.colors.colOnPrimary
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            z: 20
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.pushUndoSnapshot(true);
                                                model.checked = !model.checked;
                                                model.dirty = true;
                                                root.scheduleSave();
                                            }
                                        }
                                    }

                                    // Quote bar
                                    Rectangle {
                                        visible: model.type === "quote"
                                        width: 3
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        radius: 1.5
                                        color: Appearance.colors.colPrimary
                                    }
                                }

                                // Content: Active Field vs Inactive Rendered View
                                Item {
                                    id: contentWrap
                                    anchors.left: decorItem.visible ? decorItem.right : parent.left
                                    anchors.leftMargin: decorItem.visible ? 8 : 0
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    implicitHeight: (blockDelegate.isActive && !root.hasRangeSelection) ? Math.max(blockDelegate.singleLineHeight, persistentEditor.contentHeight) : inactiveView.implicitHeight

                                    // Inactive View
                                    Item {
                                        id: inactiveView
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        visible: !blockDelegate.isActive || root.hasRangeSelection
                                        implicitHeight: {
                                            if (model.type === "divider") return blockDelegate.singleLineHeight;
                                            if (model.type === "code") return codeBox.implicitHeight;
                                            return inactiveTextEdit.implicitHeight;
                                        }

                                        // Divider
                                        Item {
                                            id: dividerItem
                                            visible: model.type === "divider"
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            implicitHeight: blockDelegate.singleLineHeight

                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                height: 1
                                                color: Appearance.m3colors.m3outlineVariant
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.IBeamCursor
                                                onClicked: {
                                                    root.activeIndex = blockDelegate.blockIndex;
                                                    root.activeCaret = 0;
                                                }
                                            }
                                        }

                                        // Code block
                                        Rectangle {
                                            id: codeBox
                                            visible: model.type === "code"
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            implicitHeight: codeCol.implicitHeight
                                            radius: Appearance.rounding.small
                                            color: Appearance.colors.colSurfaceContainerLowest ?? Appearance.colors.colLayer1
                                            border.width: 1
                                            border.color: Appearance.m3colors.m3outlineVariant
                                            clip: true

                                            ColumnLayout {
                                                id: codeCol
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                spacing: 0

                                                Rectangle {
                                                    id: codeHeader
                                                    visible: Boolean(model.lang && model.lang.length > 0 && model.lang !== "txt")
                                                    Layout.fillWidth: true
                                                    implicitHeight: visible ? 26 : 0
                                                    color: Appearance.colors.colSurfaceContainerHigh ?? Appearance.colors.colLayer2

                                                    RowLayout {
                                                        anchors.fill: parent
                                                        anchors.leftMargin: 8
                                                        anchors.rightMargin: 6
                                                        spacing: 6

                                                        StyledText {
                                                            text: model.lang || ""
                                                            font.pixelSize: Appearance.font.pixelSize.smaller
                                                            font.weight: Font.DemiBold
                                                            color: Appearance.colors.colSubtext
                                                        }

                                                        Item { Layout.fillWidth: true }

                                                        RippleButton {
                                                            id: codeCopyButton
                                                            implicitHeight: 20
                                                            implicitWidth: 20
                                                            padding: 0
                                                            buttonRadius: height / 2
                                                            colBackgroundHover: Appearance.colors.colLayer2Hover
                                                            colRipple: Appearance.colors.colLayer2Active
                                                            property bool copied: false
                                                            Timer {
                                                                id: codeCopyTimer
                                                                interval: 1000
                                                                onTriggered: parent.copied = false
                                                            }
                                                            onClicked: {
                                                                Quickshell.clipboardText = model.code || model.content || "";
                                                                copied = true;
                                                                codeCopyTimer.restart();
                                                            }
                                                            contentItem: Item {
                                                                anchors.fill: parent
                                                                MaterialSymbol {
                                                                    anchors.centerIn: parent
                                                                    iconSize: 13
                                                                    text: parent.parent.copied ? "check" : "content_copy"
                                                                    color: parent.parent.copied ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                                                                }
                                                            }
                                                        }
                                                    }
                                                }

                                                Item {
                                                    Layout.fillWidth: true
                                                    implicitHeight: codeTextDisplay.implicitHeight + 16

                                                    TextEdit {
                                                        id: codeTextDisplay
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.top: parent.top
                                                        anchors.margins: 8
                                                        readOnly: true
                                                        selectByMouse: false
                                                        cursorVisible: false
                                                        wrapMode: TextEdit.Wrap
                                                        textFormat: TextEdit.PlainText
                                                        color: Appearance.colors.colOnLayer0
                                                        font.family: Appearance.font.family.monospace
                                                        font.pixelSize: Appearance.font.pixelSize.small
                                                        text: model.code || model.content || ""
                                                    }
                                                }
                                            }
                                        }

                                        // Inactive text renderer with inline markdown
                                        TextEdit {
                                            id: inactiveTextEdit
                                            visible: model.type !== "divider" && model.type !== "code"
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            readOnly: true
                                            selectByMouse: false
                                            cursorVisible: false
                                            wrapMode: TextEdit.Wrap
                                            textFormat: TextEdit.RichText
                                            renderType: Text.QtRendering
                                            textMargin: 0
                                            padding: 0
                                            leftPadding: 0
                                            rightPadding: 0
                                            topPadding: 0
                                            bottomPadding: 0
                                            color: Appearance.colors.colOnLayer0
                                            font {
                                                family: Appearance.font.family.reading
                                                pixelSize: root.getHeadingPixelSize(model.type, model.level)
                                                weight: model.type === "heading" ? Font.Bold : Font.Normal
                                                variableAxes: model.type === "heading" ? Appearance.font.variableAxes.title : ({ "wght": 400 })
                                                hintingPreference: Font.PreferDefaultHinting
                                            }
                                            text: root.formatInlineMarkdown(model.content)

                                            onLinkActivated: (link) => {
                                                NotesService.openSafeUrl(link);
                                            }
                                        }
                                    }

                                }
                            }
                        }

                        // Clickable empty area below the list
                        footer: Item {
                            width: blockListView.width
                            height: 40
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.IBeamCursor
                                onClicked: {
                                    root.clearRangeSelection();
                                    if (blockListModel.count === 0) {
                                        root.appendNewParagraph();
                                        return;
                                    }
                                    var last = blockListModel.get(blockListModel.count - 1);
                                    if (last.type === "code" || last.type === "divider" || last.type === "raw") {
                                        root.appendNewParagraph();
                                    } else {
                                        root.requestPendingFocus(last.blockId, blockListModel.count - 1, last.content.length);
                                    }
                                }
                            }
                        }
                    StyledTextArea {
                        id: persistentEditor
                        parent: blockListView.contentItem
                        z: 15
                        visible: root.activeIndex >= 0 && root.activeIndex < blockListModel.count
                        opacity: root.hasRangeSelection ? 0 : 1
                        wrapMode: TextEdit.Wrap
                        implicitHeight: contentHeight
                        selectByMouse: false
                        persistentSelection: true
                        cursorVisible: activeFocus && !root.hasRangeSelection
                        textFormat: TextEdit.PlainText
                        background: null
                        renderType: Text.QtRendering
                        textMargin: 0
                        padding: 0
                        leftPadding: 0
                        rightPadding: 0
                        topPadding: 0
                        bottomPadding: 0
                        color: Appearance.colors.colOnLayer0

                        readonly property var activeModel: (root.activeIndex >= 0 && root.activeIndex < blockListModel.count) ? blockListModel.get(root.activeIndex) : null

                        font {
                            family: (activeModel && activeModel.type === "code") ? Appearance.font.family.monospace : Appearance.font.family.reading
                            pixelSize: activeModel ? root.getHeadingPixelSize(activeModel.type, activeModel.level) : Appearance.font.pixelSize.normal
                            weight: (activeModel && activeModel.type === "heading") ? Font.Bold : Font.Normal
                            variableAxes: (activeModel && activeModel.type === "heading") ? Appearance.font.variableAxes.title : ({ "wght": 400 })
                            hintingPreference: Font.PreferDefaultHinting
                        }

                        onCursorPositionChanged: {
                            if (activeFocus && !root.isProgrammaticChange) {
                                root.activeCaret = cursorPosition;
                            }
                        }

                        onContentHeightChanged: {
                            if (root.activeIndex >= 0 && root.activeIndex < blockListModel.count) {
                                var del = blockListView.itemAtIndex(root.activeIndex);
                                if (del && del.syncEditor) {
                                    del.syncEditor();
                                }
                            }
                        }

                        onTextChanged: {
                            if (root.isProgrammaticChange || root.activeIndex < 0 || root.activeIndex >= blockListModel.count) return;
                            root.pushUndoSnapshot(false);
                            var m = blockListModel.get(root.activeIndex);
                            if (m.type === "code") {
                                blockListModel.setProperty(root.activeIndex, "code", text);
                                blockListModel.setProperty(root.activeIndex, "content", text);
                            } else {
                                blockListModel.setProperty(root.activeIndex, "content", text);
                            }
                            blockListModel.setProperty(root.activeIndex, "dirty", true);

                            // Live input rules check
                            if (cursorPosition <= 5) {
                                var rule = NotesBlocks.checkInputRule(text);
                                if (rule) {
                                    root.justConverted = { typedPrefix: rule.typedPrefix, oldType: m.type };
                                    blockListModel.setProperty(root.activeIndex, "type", rule.type);
                                    blockListModel.setProperty(root.activeIndex, "level", rule.level);
                                    if (rule.checked !== undefined) blockListModel.setProperty(root.activeIndex, "checked", rule.checked);
                                    root.isProgrammaticChange = true;
                                    var newTxt = (rule.content !== undefined ? rule.content : (rule.newContent || ""));
                                    text = newTxt;
                                    cursorPosition = 0;
                                    root.isProgrammaticChange = false;
                                    blockListModel.setProperty(root.activeIndex, "content", newTxt);
                                    root.refreshNumbers();
                                    root.scheduleSave();
                                    return;
                                }
                                if (m.type === "bullet") {
                                    var taskRule = NotesBlocks.checkTaskInBulletRule(text);
                                    if (taskRule) {
                                        root.justConverted = { typedPrefix: taskRule.typedPrefix, oldType: "bullet" };
                                        blockListModel.setProperty(root.activeIndex, "type", "task");
                                        blockListModel.setProperty(root.activeIndex, "checked", taskRule.checked);
                                        root.isProgrammaticChange = true;
                                        text = taskRule.content;
                                        cursorPosition = 0;
                                        root.isProgrammaticChange = false;
                                        blockListModel.setProperty(root.activeIndex, "content", taskRule.content);
                                        root.scheduleSave();
                                        return;
                                    }
                                }
                            }
                            root.scheduleSave();
                        }

                        Keys.onPressed: (event) => root.handleEditorKeyPress(event)
                    }
                    }
                }

            // B. Split View Divider
                Rectangle {
                    Layout.fillHeight: true
                    width: 1
                    visible: root.showHelp && root.isWide
                    color: Appearance.m3colors.m3outlineVariant
                }

                // C. Markdown Guide Split View (Side-by-side for width >= 640)
                Rectangle {
                    id: helpSplitPane
                    visible: root.showHelp && root.isWide
                    Layout.fillHeight: true
                    Layout.preferredWidth: 220
                    color: Appearance.colors.colLayer1
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        // Header Bar
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 34
                            color: "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 4
                                spacing: 4

                                MaterialSymbol {
                                    iconSize: Appearance.font.pixelSize.small
                                    text: "info"
                                    color: Appearance.colors.colPrimary
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    font.weight: Font.DemiBold
                                    color: Appearance.colors.colOnLayer1
                                    text: Translation.tr("Markdown Guide")
                                    elide: Text.ElideRight
                                }

                                RippleButton {
                                    implicitHeight: 24
                                    implicitWidth: 24
                                    buttonRadius: 12
                                    padding: 0
                                    leftPadding: 0
                                    rightPadding: 0
                                    topPadding: 0
                                    bottomPadding: 0
                                    colBackgroundHover: Appearance.colors.colLayer2Hover
                                    colRipple: Appearance.colors.colLayer2Active
                                    onClicked: root.showHelp = false

                                    contentItem: Item {
                                        anchors.fill: parent
                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            iconSize: 14
                                            text: "close"
                                            color: Appearance.colors.colSubtext
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Appearance.m3colors.m3outlineVariant
                        }

                        // Scrollable List of Help Cards with wheel support
                        Flickable {
                            id: helpSplitFlickable
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: width
                            contentHeight: helpSplitCol.implicitHeight + 8
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            ScrollBar.vertical: StyledScrollBar {}

                            Behavior on contentY {
                                NumberAnimation {
                                    duration: Appearance.animation.scroll.duration
                                    easing.type: Appearance.animation.scroll.type
                                    easing.bezierCurve: Appearance.animation.scroll.bezierCurve
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.NoButton
                                onWheel: (wheel) => {
                                    var threshold = (Config.options && Config.options.interactions && Config.options.interactions.scrolling && Config.options.interactions.scrolling.mouseScrollDeltaThreshold !== undefined) ? Config.options.interactions.scrolling.mouseScrollDeltaThreshold : 120;
                                    var mouseFactor = (Config.options && Config.options.interactions && Config.options.interactions.scrolling && Config.options.interactions.scrolling.mouseScrollFactor !== undefined) ? Config.options.interactions.scrolling.mouseScrollFactor : 50;
                                    var touchFactor = (Config.options && Config.options.interactions && Config.options.interactions.scrolling && Config.options.interactions.scrolling.touchpadScrollFactor !== undefined) ? Config.options.interactions.scrolling.touchpadScrollFactor : 100;
                                    var isMouse = Math.abs(wheel.angleDelta.y) >= threshold;
                                    var factor = isMouse ? mouseFactor : touchFactor;
                                    var delta = (wheel.angleDelta.y / threshold) * factor;

                                    var maxY = Math.max(0, helpSplitFlickable.contentHeight - helpSplitFlickable.height);
                                    var newY = Math.max(0, Math.min(helpSplitFlickable.contentY - delta, maxY));
                                    helpSplitFlickable.contentY = newY;
                                    wheel.accepted = true;
                                }
                            }

                            ColumnLayout {
                                id: helpSplitCol
                                x: 6
                                width: Math.max(140, helpSplitPane.width - 12)
                                spacing: 6

                                Item { height: 2; width: 1 }

                                Repeater {
                                    model: root.helpItems
                                    delegate: Rectangle {
                                        id: helpCard
                                        Layout.fillWidth: true
                                        implicitHeight: cardContent.implicitHeight + 12
                                        color: cardMouseArea.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2
                                        radius: Appearance.rounding.small
                                        border.width: 1
                                        border.color: Appearance.m3colors.m3outlineVariant

                                        ColumnLayout {
                                            id: cardContent
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: 6
                                            spacing: 3

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 4

                                                MaterialSymbol {
                                                    iconSize: 14
                                                    text: modelData.icon
                                                    color: Appearance.colors.colPrimary
                                                }

                                                StyledText {
                                                    Layout.fillWidth: true
                                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                                    font.weight: Font.DemiBold
                                                    color: Appearance.colors.colOnLayer0
                                                    text: modelData.title
                                                }
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                implicitHeight: syntaxText.implicitHeight + 6
                                                color: Appearance.colors.colLayer1
                                                radius: 3

                                                StyledText {
                                                    id: syntaxText
                                                    anchors.fill: parent
                                                    anchors.margins: 3
                                                    font.family: Appearance.font.family.monospace
                                                    font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                                    color: Appearance.colors.colPrimary
                                                    text: modelData.syntax
                                                    wrapMode: Text.Wrap
                                                }
                                            }

                                            StyledText {
                                                Layout.fillWidth: true
                                                font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                                color: Appearance.colors.colSubtext
                                                text: modelData.desc
                                                wrapMode: Text.Wrap
                                            }
                                        }

                                        MouseArea {
                                            id: cardMouseArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.insertSnippet(modelData.snippet);
                                            }
                                        }
                                    }
                                }

                                Item { height: 4; width: 1 }
                            }
                        }
                    }
                }
            }

            // Overlay Hints Card for width < 640 (Overlay widget)
            Rectangle {
                id: helpOverlayCard
                visible: root.showHelp && !root.isWide
                anchors.fill: parent
                z: 100
                color: Appearance.colors.colLayer1
                radius: Appearance.rounding.normal
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        color: "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 4
                            spacing: 4

                            MaterialSymbol {
                                iconSize: Appearance.font.pixelSize.small
                                text: "info"
                                color: Appearance.colors.colPrimary
                            }

                            StyledText {
                                Layout.fillWidth: true
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer1
                                text: Translation.tr("Markdown Guide")
                                elide: Text.ElideRight
                            }

                            RippleButton {
                                implicitHeight: 24
                                implicitWidth: 24
                                buttonRadius: 12
                                padding: 0
                                colBackgroundHover: Appearance.colors.colLayer2Hover
                                colRipple: Appearance.colors.colLayer2Active
                                onClicked: root.showHelp = false

                                contentItem: Item {
                                    anchors.fill: parent
                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        iconSize: 14
                                        text: "close"
                                        color: Appearance.colors.colSubtext
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Appearance.m3colors.m3outlineVariant
                    }

                    Flickable {
                        id: helpOverlayFlickable
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: helpOverlayCol.implicitHeight + 8
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: StyledScrollBar {}

                        Behavior on contentY {
                            NumberAnimation {
                                duration: Appearance.animation.scroll.duration
                                easing.type: Appearance.animation.scroll.type
                                easing.bezierCurve: Appearance.animation.scroll.bezierCurve
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            onWheel: (wheel) => {
                                var threshold = (Config.options && Config.options.interactions && Config.options.interactions.scrolling && Config.options.interactions.scrolling.mouseScrollDeltaThreshold !== undefined) ? Config.options.interactions.scrolling.mouseScrollDeltaThreshold : 120;
                                var mouseFactor = (Config.options && Config.options.interactions && Config.options.interactions.scrolling && Config.options.interactions.scrolling.mouseScrollFactor !== undefined) ? Config.options.interactions.scrolling.mouseScrollFactor : 50;
                                var touchFactor = (Config.options && Config.options.interactions && Config.options.interactions.scrolling && Config.options.interactions.scrolling.touchpadScrollFactor !== undefined) ? Config.options.interactions.scrolling.touchpadScrollFactor : 100;
                                var isMouse = Math.abs(wheel.angleDelta.y) >= threshold;
                                var factor = isMouse ? mouseFactor : touchFactor;
                                var delta = (wheel.angleDelta.y / threshold) * factor;

                                var maxY = Math.max(0, helpOverlayFlickable.contentHeight - helpOverlayFlickable.height);
                                var newY = Math.max(0, Math.min(helpOverlayFlickable.contentY - delta, maxY));
                                helpOverlayFlickable.contentY = newY;
                                wheel.accepted = true;
                            }
                        }

                        ColumnLayout {
                            id: helpOverlayCol
                            x: 6
                            width: helpOverlayFlickable.width - 12
                            spacing: 6

                            Item { height: 2; width: 1 }

                            Repeater {
                                model: root.helpItems
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: cardContentOverlay.implicitHeight + 12
                                    color: Appearance.colors.colLayer2
                                    radius: Appearance.rounding.small
                                    border.width: 1
                                    border.color: Appearance.m3colors.m3outlineVariant

                                    ColumnLayout {
                                        id: cardContentOverlay
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 6
                                        spacing: 3

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            MaterialSymbol {
                                                iconSize: 14
                                                text: modelData.icon
                                                color: Appearance.colors.colPrimary
                                            }
                                            StyledText {
                                                Layout.fillWidth: true
                                                font.pixelSize: Appearance.font.pixelSize.smaller
                                                font.weight: Font.DemiBold
                                                color: Appearance.colors.colOnLayer0
                                                text: modelData.title
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            implicitHeight: syntaxOverlayText.implicitHeight + 6
                                            color: Appearance.colors.colLayer1
                                            radius: 3
                                            StyledText {
                                                id: syntaxOverlayText
                                                anchors.fill: parent
                                                anchors.margins: 3
                                                font.family: Appearance.font.family.monospace
                                                font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                                color: Appearance.colors.colPrimary
                                                text: modelData.syntax
                                                wrapMode: Text.Wrap
                                            }
                                        }

                                        StyledText {
                                            Layout.fillWidth: true
                                            font.pixelSize: Appearance.font.pixelSize.smaller - 1
                                            color: Appearance.colors.colSubtext
                                            text: modelData.desc
                                            wrapMode: Text.Wrap
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.insertSnippet(modelData.snippet);
                                            root.showHelp = false;
                                        }
                                    }
                                }
                            }

                            Item { height: 4; width: 1 }
                        }
                    }
                }
            }

            // Context Menu Card for Right Click (Copy, Cut, Delete)
            Rectangle {
                id: contextMenuCard
                visible: false
                z: 999
                width: 130
                implicitHeight: contextCol.implicitHeight + 8
                color: Appearance.colors.colLayer2
                radius: Appearance.rounding.small
                border.width: 1
                border.color: Appearance.m3colors.m3outlineVariant
                StyledRectangularShadow { target: contextMenuCard }

                ColumnLayout {
                    id: contextCol
                    anchors.fill: parent
                    anchors.margins: 4
                    spacing: 2

                    RippleButton {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        buttonRadius: Appearance.rounding.small
                        colBackgroundHover: Appearance.colors.colLayer1Hover
                        colRipple: Appearance.colors.colLayer1Active
                        onClicked: {
                            contextMenuCard.visible = false;
                            root.copySelection();
                        }
                        contentItem: RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            spacing: 8
                            MaterialSymbol {
                                iconSize: 14
                                text: "content_copy"
                                color: Appearance.colors.colOnLayer1
                            }
                            StyledText {
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colOnLayer1
                                text: Translation.tr("Copy")
                            }
                        }
                    }

                    RippleButton {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        buttonRadius: Appearance.rounding.small
                        colBackgroundHover: Appearance.colors.colLayer1Hover
                        colRipple: Appearance.colors.colLayer1Active
                        onClicked: {
                            contextMenuCard.visible = false;
                            root.cutSelection();
                        }
                        contentItem: RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            spacing: 8
                            MaterialSymbol {
                                iconSize: 14
                                text: "content_cut"
                                color: Appearance.colors.colOnLayer1
                            }
                            StyledText {
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colOnLayer1
                                text: Translation.tr("Cut")
                            }
                        }
                    }

                    RippleButton {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        buttonRadius: Appearance.rounding.small
                        colBackgroundHover: Appearance.colors.colLayer1Hover
                        colRipple: Appearance.colors.colLayer1Active
                        onClicked: {
                            contextMenuCard.visible = false;
                            root.deleteSelection();
                        }
                        contentItem: RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            spacing: 8
                            MaterialSymbol {
                                iconSize: 14
                                text: "delete"
                                color: Appearance.colors.colError || Appearance.m3colors.m3error
                            }
                            StyledText {
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colError || Appearance.m3colors.m3error
                                text: Translation.tr("Delete")
                            }
                        }
                    }
                }
            }
        }
    }

    function doEnter(index, cursorPosition) {
        pushUndoSnapshot(true);
        if (index >= 0 && index < blockListModel.count && persistentEditor) {
            blockListModel.setProperty(index, "content", persistentEditor.text);
            blockListModel.setProperty(index, "dirty", true);
        }
        var arr = getBlocksArray();
        var res = NotesBlocks.handleEnter(arr, index, cursorPosition);
        if (res) {
            updateModelFromArray(arr);
            requestPendingFocus(res.blockKey, res.newIndex, res.caretPos);
            scheduleSave();
        }
    }

    function doBackspace(index, cursorPosition) {
        pushUndoSnapshot(true);
        if (index >= 0 && index < blockListModel.count && persistentEditor) {
            blockListModel.setProperty(index, "content", persistentEditor.text);
            blockListModel.setProperty(index, "dirty", true);
        }
        var arr = getBlocksArray();
        var res = NotesBlocks.handleBackspace(arr, index, cursorPosition, root.justConverted);
        root.justConverted = null;
        if (res) {
            updateModelFromArray(arr);
            requestPendingFocus(res.blockKey, res.newIndex, res.caretPos);
            scheduleSave();
        }
    }

    function doDelete(index, cursorPosition) {
        pushUndoSnapshot(true);
        if (index >= 0 && index < blockListModel.count && persistentEditor) {
            blockListModel.setProperty(index, "content", persistentEditor.text);
            blockListModel.setProperty(index, "dirty", true);
        }
        var arr = getBlocksArray();
        var res = NotesBlocks.handleDelete(arr, index, cursorPosition);
        if (res) {
            updateModelFromArray(arr);
            requestPendingFocus(res.blockKey, res.newIndex, res.caretPos);
            scheduleSave();
        }
    }

    function doTab(index, isShift) {
        pushUndoSnapshot(true);
        if (index >= 0 && index < blockListModel.count && persistentEditor) {
            blockListModel.setProperty(index, "content", persistentEditor.text);
            blockListModel.setProperty(index, "dirty", true);
        }
        var arr = getBlocksArray();
        var res = NotesBlocks.handleTab(arr, index, isShift);
        if (res) {
            updateModelFromArray(arr);
            requestPendingFocus(res.blockKey, res.newIndex, root.activeCaret);
            scheduleSave();
        }
    }

    function navigateBlock(targetIndex, caretPos, preserveX, fromBelow) {
        if (targetIndex < 0 || targetIndex >= blockListModel.count) return;
        setActiveBlock(targetIndex, caretPos, preserveX, fromBelow);
    }

    function updateModelFromArray(arr) {
        root.isProgrammaticChange = true;
        while (blockListModel.count > arr.length) {
            blockListModel.remove(blockListModel.count - 1);
        }
        for (var i = 0; i < arr.length; i++) {
            var b = arr[i];
            var obj = {
                blockId: b.id,
                type: b.type,
                level: b.level || 0,
                content: b.content || "",
                checked: Boolean(b.checked),
                number: b.number || 1,
                lang: b.lang || "",
                code: b.code || "",
                alt: b.alt || "",
                url: b.url || "",
                title: b.title || "",
                raw: (b.raw !== undefined && b.raw !== null) ? b.raw : "",
                eol: b.eol !== undefined ? b.eol : "\n",
                dirty: Boolean(b.dirty)
            };
            if (i < blockListModel.count) {
                var cur = blockListModel.get(i);
                if (cur.blockId !== obj.blockId) blockListModel.setProperty(i, "blockId", obj.blockId);
                if (cur.type !== obj.type) blockListModel.setProperty(i, "type", obj.type);
                if (cur.level !== obj.level) blockListModel.setProperty(i, "level", obj.level);
                if (cur.content !== obj.content) blockListModel.setProperty(i, "content", obj.content);
                if (cur.checked !== obj.checked) blockListModel.setProperty(i, "checked", obj.checked);
                if (cur.number !== obj.number) blockListModel.setProperty(i, "number", obj.number);
                if (cur.lang !== obj.lang) blockListModel.setProperty(i, "lang", obj.lang);
                if (cur.code !== obj.code) blockListModel.setProperty(i, "code", obj.code);
                if (cur.alt !== obj.alt) blockListModel.setProperty(i, "alt", obj.alt);
                if (cur.url !== obj.url) blockListModel.setProperty(i, "url", obj.url);
                if (cur.title !== obj.title) blockListModel.setProperty(i, "title", obj.title);
                if (cur.raw !== obj.raw) blockListModel.setProperty(i, "raw", obj.raw);
                if (cur.eol !== obj.eol) blockListModel.setProperty(i, "eol", obj.eol);
                if (cur.dirty !== obj.dirty) blockListModel.setProperty(i, "dirty", obj.dirty);
            } else {
                blockListModel.append(obj);
            }
        }
        root.isProgrammaticChange = false;
    }

    function getHeadingPixelSize(type, level) {
        var base = Appearance.font.pixelSize.normal;
        if (type !== "heading") return base;
        var lvl = level || 1;
        if (lvl === 1) return Math.round(base * 1.6);
        if (lvl === 2) return Math.round(base * 1.4);
        if (lvl === 3) return Math.round(base * 1.2);
        return Math.round(base * 1.1);
    }

    function formatInlineMarkdown(content) {
        var linkCol = (Appearance.colors.colPrimary ? Appearance.colors.colPrimary.toString() : "#4a9eff");
        return NotesBlocks.inlineMarkdownToHtml(content, linkCol);
    }
}
