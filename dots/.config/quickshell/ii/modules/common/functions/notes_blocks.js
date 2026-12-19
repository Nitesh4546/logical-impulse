.pragma library

/**
 * notes_blocks.js
 * Pure JavaScript block parser, serializer, and input rule engine for Notes.
 * Lossless round-tripping for untouched text.
 */

var VIDEO_EXTENSIONS = ["mp4", "mkv", "webm", "mov", "avi", "m4v", "ogv", "ogg"];

function isVideoUrl(url) {
    if (!url) return false;
    var clean = url.split("?")[0].split("#")[0].toLowerCase();
    if (clean.indexOf("media/vid-") !== -1) return true;
    var ext = clean.split(".").pop();
    return VIDEO_EXTENSIONS.indexOf(ext) !== -1;
}

function generateBlockId() {
    return "b_" + Date.now().toString(36) + "_" + Math.random().toString(36).substr(2, 6);
}

/**
 * Split text into array of { text, eol } lines.
 * Handles \r\n, \n, standalone \r, and no trailing newline losslessly.
 */
function splitLines(text) {
    if (!text || text.length === 0) return [];
    var lines = [];
    var regex = /([^\r\n]*)(\r\n|\r|\n|$)/g;
    var match;
    while ((match = regex.exec(text)) !== null) {
        if (match.index === text.length) break;
        lines.push({
            text: match[1],
            eol: match[2]
        });
        if (match[2] === "") break;
    }
    return lines;
}

/**
 * Parse markdown text into a list of block objects.
 * Lossless: untouched blocks retain their original clean raw text and line endings.
 */
function parse(text) {
    if (text === null || text === undefined) text = "";
    if (text.length === 0) {
        return [];
    }

    var lines = splitLines(text);
    var totalLines = lines.length;
    var blocks = [];

    var i = 0;
    while (i < totalLines) {
        var lineObj = lines[i];
        var cleanLine = lineObj.text;
        var eol = lineObj.eol;

        // 1. Fenced Code Block: ``` or ~~~
        var codeStartMatch = cleanLine.match(/^(\s*)(```|~~~)(.*)$/);
        if (codeStartMatch) {
            var fenceIndent = codeStartMatch[1];
            var fenceChar = codeStartMatch[2][0];
            var lang = codeStartMatch[3].trim();
            var codeLines = [];
            var codeRawLines = [cleanLine + eol];
            var j = i + 1;
            var closed = false;

            var closeRegex = new RegExp("^\\s*" + fenceChar + "{3,}\\s*$");
            while (j < totalLines) {
                var curObj = lines[j];
                var curClean = curObj.text;
                var curEol = curObj.eol;
                codeRawLines.push(curClean + curEol);

                if (closeRegex.test(curClean)) {
                    closed = true;
                    j++;
                    break;
                } else {
                    codeLines.push(curClean);
                    j++;
                }
            }

            blocks.push({
                id: generateBlockId(),
                type: "code",
                lang: lang,
                code: codeLines.join("\n"),
                content: codeLines.join("\n"),
                raw: codeRawLines.join(""),
                eol: "", // eol is already included in raw for multi-line code blocks
                closed: closed,
                dirty: false
            });

            i = j;
            continue;
        }

        // 2. Table run: consecutive lines starting with '|'
        var trimmed = cleanLine.trim();
        if (trimmed.startsWith("|")) {
            var tableLines = [cleanLine];
            var tableRawLines = [cleanLine + eol];
            var k = i + 1;
            while (k < totalLines) {
                var nextClean = lines[k].text;
                if (nextClean.trim().startsWith("|")) {
                    tableLines.push(nextClean);
                    tableRawLines.push(nextClean + lines[k].eol);
                    k++;
                } else {
                    break;
                }
            }
            blocks.push({
                id: generateBlockId(),
                type: "raw",
                content: tableLines.join("\n"),
                raw: tableRawLines.join(""),
                eol: "", // eol included in raw
                dirty: false
            });
            i = k;
            continue;
        }

        // 3. Divider: ---, ***, ___ (at least 3 characters)
        var divMatch = trimmed.match(/^(?:-{3,}|\*{3,}|_{3,})$/);
        if (divMatch) {
            blocks.push({
                id: generateBlockId(),
                type: "divider",
                content: "",
                raw: cleanLine,
                eol: eol,
                dirty: false
            });
            i++;
            continue;
        }

        // 6. Heading: # to ######
        var headMatch = cleanLine.match(/^(\s*)(#{1,6})\s+(.*)$/);
        if (headMatch) {
            var headLevel = headMatch[2].length;
            blocks.push({
                id: generateBlockId(),
                type: "heading",
                level: headLevel,
                content: headMatch[3],
                indent: headMatch[1],
                marker: headMatch[2] + " ",
                raw: cleanLine,
                eol: eol,
                dirty: false
            });
            i++;
            continue;
        }

        // 7. Task item: - [ ] or - [x] or * [ ] or + [ ]
        var taskMatch = cleanLine.match(/^(\s*)[-*+]\s+\[([ xX])\]\s*(.*)$/);
        if (taskMatch) {
            var taskIndent = taskMatch[1];
            var taskLevel = Math.min(4, Math.floor(taskIndent.length / 2));
            var isChecked = taskMatch[2] === "x" || taskMatch[2] === "X";
            blocks.push({
                id: generateBlockId(),
                type: "task",
                level: taskLevel,
                indent: taskIndent,
                checked: isChecked,
                content: taskMatch[3],
                raw: cleanLine,
                eol: eol,
                dirty: false
            });
            i++;
            continue;
        }

        // 8. Bullet item: - , * , +
        var bulletMatch = cleanLine.match(/^(\s*)([-*+])\s+(.*)$/);
        if (bulletMatch) {
            var bIndent = bulletMatch[1];
            var bLevel = Math.min(4, Math.floor(bIndent.length / 2));
            blocks.push({
                id: generateBlockId(),
                type: "bullet",
                level: bLevel,
                indent: bIndent,
                marker: bulletMatch[2] + " ",
                content: bulletMatch[3],
                raw: cleanLine,
                eol: eol,
                dirty: false
            });
            i++;
            continue;
        }

        // 9. Numbered item: 1. or 1)
        var numMatch = cleanLine.match(/^(\s*)(\d+)[.)]\s+(.*)$/);
        if (numMatch) {
            var nIndent = numMatch[1];
            var nLevel = Math.min(4, Math.floor(nIndent.length / 2));
            var parsedNum = parseInt(numMatch[2], 10);
            blocks.push({
                id: generateBlockId(),
                type: "numbered",
                level: nLevel,
                indent: nIndent,
                number: parsedNum,
                content: numMatch[3],
                raw: cleanLine,
                eol: eol,
                dirty: false
            });
            i++;
            continue;
        }

        // 10. Quote: >
        var quoteMatch = cleanLine.match(/^(\s*)>\s*(.*)$/);
        if (quoteMatch) {
            var qIndent = quoteMatch[1];
            blocks.push({
                id: generateBlockId(),
                type: "quote",
                level: Math.min(4, Math.floor(qIndent.length / 2)),
                indent: qIndent,
                content: quoteMatch[2],
                raw: cleanLine,
                eol: eol,
                dirty: false
            });
            i++;
            continue;
        }

        // 11. Empty line / Paragraph
        blocks.push({
            id: generateBlockId(),
            type: "paragraph",
            content: cleanLine,
            raw: cleanLine,
            eol: eol,
            dirty: false
        });
        i++;
    }

    renumber(blocks);
    return blocks;
}

/**
 * Renumber consecutive numbered list items at the same indent level.
 */
function renumber(blocks) {
    if (!blocks) return;
    var currentLevelCounts = {};

    for (var i = 0; i < blocks.length; i++) {
        var b = blocks[i];
        if (b.type === "numbered") {
            var lvl = b.level || 0;
            // Clear any deeper level counts
            for (var k in currentLevelCounts) {
                if (parseInt(k, 10) > lvl) {
                    delete currentLevelCounts[k];
                }
            }
            if (currentLevelCounts[lvl] === undefined) {
                currentLevelCounts[lvl] = 1;
            } else {
                currentLevelCounts[lvl]++;
            }
            b.number = currentLevelCounts[lvl];
        } else {
            // Non-numbered block resets list counts
            currentLevelCounts = {};
        }
    }
}

/**
 * Serialize a single block to its markdown string representation.
 */
function serializeBlock(block, defaultEol) {
    var eol = block.eol !== undefined ? block.eol : (defaultEol || "\n");
    var indent = block.indent !== undefined ? block.indent : "  ".repeat(Math.max(0, block.level || 0));
    var content = block.content !== undefined ? block.content : "";

    // Untouched lossless raw serialization:
    // Only use raw if block is clean AND raw actually represents this content
    if (!block.dirty && block.raw !== undefined && block.raw !== null && block.raw !== "") {
        if (block.type === "code" || block.type === "raw" || block.type === "divider" || (content.length > 0 && block.raw.indexOf(content) !== -1) || (content.length === 0 && block.raw.trim().length === 0)) {
            return block.raw + (block.eol !== undefined ? block.eol : (defaultEol || "\n"));
        }
    }

    switch (block.type) {
        case "paragraph":
            return content + eol;

        case "heading":
            var hLevel = Math.max(1, Math.min(6, block.level || 1));
            return "#".repeat(hLevel) + " " + content + eol;

        case "bullet":
            return indent + "- " + content + eol;

        case "numbered":
            var num = block.number || 1;
            return indent + num + ". " + content + eol;

        case "task":
            var mark = block.checked ? "x" : " ";
            return indent + "- [" + mark + "] " + content + eol;

        case "quote":
            return "> " + content + eol;

        case "code":
            var lang = block.lang || "";
            var codeBody = block.code !== undefined ? block.code : content;
            return "```" + lang + "\n" + codeBody + "\n```" + eol;

        case "divider":
            return "---" + eol;

        case "raw":
            return content + eol;

        default:
            return content + eol;
    }
}

/**
 * Serialize an entire list of blocks back to text.
 * Untouched blocks serialize byte-identical.
 */
function serialize(blocks, defaultEol) {
    if (!blocks || blocks.length === 0) return "";
    renumber(blocks);
    var parts = [];
    for (var i = 0; i < blocks.length; i++) {
        parts.push(serializeBlock(blocks[i], defaultEol));
    }
    return parts.join("");
}

/**
 * Test if typed text at the start of a paragraph triggers an automatic conversion.
 * Returns an object with the new block properties, or null if no match.
 */
function checkInputRule(text) {
    if (text === null || text === undefined) return null;

    // 1. Task: "- [ ] ", "- [x] " (must be checked before bullet)
    var taskMatch = text.match(/^(\s*)[-*+]\s+\[([ xX])\]\s(.*)$/);
    if (taskMatch) {
        var tIndent = taskMatch[1];
        return {
            type: "task",
            level: Math.min(4, Math.floor(tIndent.length / 2)),
            indent: tIndent,
            checked: taskMatch[2] === "x" || taskMatch[2] === "X",
            content: taskMatch[3],
            typedPrefix: taskMatch[1] + "- [" + taskMatch[2] + "] "
        };
    }

    // 2. Bullet: "- ", "* ", "+ "
    var bulletMatch = text.match(/^(\s*)([-*+])\s(.*)$/);
    if (bulletMatch) {
        var bIndent = bulletMatch[1];
        return {
            type: "bullet",
            level: Math.min(4, Math.floor(bIndent.length / 2)),
            indent: bIndent,
            content: bulletMatch[3],
            typedPrefix: bulletMatch[1] + bulletMatch[2] + " "
        };
    }

    // 3. Numbered: "1. ", "2. ", etc.
    var numMatch = text.match(/^(\s*)(\d+)[.)]\s(.*)$/);
    if (numMatch) {
        var nIndent = numMatch[1];
        return {
            type: "numbered",
            level: Math.min(4, Math.floor(nIndent.length / 2)),
            indent: nIndent,
            number: parseInt(numMatch[2], 10),
            content: numMatch[3],
            typedPrefix: numMatch[1] + numMatch[2] + ". "
        };
    }

    // Heading: "# " to "###### "
    var headMatch = text.match(/^(\s*)(#{1,6})\s(.*)$/);
    if (headMatch) {
        return {
            type: "heading",
            level: headMatch[2].length,
            indent: headMatch[1],
            content: headMatch[3],
            typedPrefix: headMatch[1] + headMatch[2] + " "
        };
    }

    // Quote: "> "
    var quoteMatch = text.match(/^(\s*)>\s(.*)$/);
    if (quoteMatch) {
        return {
            type: "quote",
            level: Math.min(4, Math.floor(quoteMatch[1].length / 2)),
            indent: quoteMatch[1],
            content: quoteMatch[2],
            typedPrefix: quoteMatch[1] + "> "
        };
    }

    return null;
}

/**
 * In a bullet block, check if user typed "[ ] " or "[x] " at start to become a task.
 */
function checkTaskInBulletRule(text) {
    if (!text) return null;
    var m = text.match(/^\[([ xX])\]\s(.*)$/);
    if (m) {
        return {
            checked: m[1] === "x" || m[1] === "X",
            content: m[2],
            typedPrefix: "[" + m[1] + "] "
        };
    }
    return null;
}

/**
 * Create a new blank block of a given type.
 */
function createNewBlock(type, level, content) {
    return {
        id: generateBlockId(),
        type: type || "paragraph",
        level: level || 0,
        content: content || "",
        raw: null,
        eol: "\n",
        dirty: true
    };
}

function makeFocusResult(blocks, newIdx, caretPos, structureChanged) {
    var b = (blocks && newIdx >= 0 && newIdx < blocks.length) ? blocks[newIdx] : null;
    return {
        newIndex: newIdx,
        caretPos: caretPos,
        blockKey: b ? b.id : null,
        structureChanged: Boolean(structureChanged)
    };
}

/**
 * Handle Enter key press on block at activeIdx with cursor at caretPos.
 * Modifies blocks array in place.
 * Returns { newIndex, caretPos, blockKey, structureChanged } or null if unhandled.
 */
function handleEnter(blocks, activeIdx, caretPos) {
    if (!blocks || activeIdx < 0 || activeIdx >= blocks.length) return null;
    var cur = blocks[activeIdx];
    var pos = (caretPos !== undefined && caretPos !== null) ? caretPos : cur.content.length;

    // Check code fence rule: ```lang + Enter on a paragraph
    if (cur.type === "paragraph") {
        var codeMatch = cur.content.match(/^```(.*)$/);
        if (codeMatch) {
            cur.type = "code";
            cur.lang = codeMatch[1].trim();
            cur.code = "";
            cur.content = "";
            cur.dirty = true;
            return makeFocusResult(blocks, activeIdx, 0, true);
        }
        // Divider rule: --- or *** + Enter on a paragraph
        if (/^(?:-{3,}|\*{3,}|_{3,})$/.test(cur.content.trim())) {
            cur.type = "divider";
            cur.content = "";
            cur.dirty = true;
            var newP = createNewBlock("paragraph", 0, "");
            blocks.splice(activeIdx + 1, 0, newP);
            return makeFocusResult(blocks, activeIdx + 1, 0, true);
        }
    }

    // Empty list or quote block: Enter outdents or converts to paragraph
    var isListOrQuote = (cur.type === "bullet" || cur.type === "numbered" || cur.type === "task" || cur.type === "quote");
    if (isListOrQuote && cur.content.trim().length === 0) {
        if (cur.level > 0) {
            cur.level--;
            cur.indent = "  ".repeat(cur.level);
            cur.dirty = true;
            renumber(blocks);
            return makeFocusResult(blocks, activeIdx, 0, true);
        } else {
            cur.type = "paragraph";
            cur.level = 0;
            cur.indent = "";
            cur.dirty = true;
            renumber(blocks);
            return makeFocusResult(blocks, activeIdx, 0, true);
        }
    }

    // Non-empty list or quote: split content and continue block type
    if (isListOrQuote) {
        var left = cur.content.substring(0, pos);
        var right = cur.content.substring(pos);
        cur.content = left;
        cur.dirty = true;

        var nextType = cur.type;
        var nextBlock = createNewBlock(nextType, cur.level, right);
        nextBlock.indent = cur.indent;
        if (nextType === "task") nextBlock.checked = false;

        blocks.splice(activeIdx + 1, 0, nextBlock);
        renumber(blocks);
        return makeFocusResult(blocks, activeIdx + 1, 0, true);
    }

    // Heading: Enter creates a paragraph below
    if (cur.type === "heading") {
        var hLeft = cur.content.substring(0, pos);
        var hRight = cur.content.substring(pos);
        cur.content = hLeft;
        cur.dirty = true;

        var hNext = createNewBlock("paragraph", 0, hRight);
        blocks.splice(activeIdx + 1, 0, hNext);
        return makeFocusResult(blocks, activeIdx + 1, 0, true);
    }

    // Standard paragraph or atomic blocks
    var pLeft = cur.content.substring(0, pos);
    var pRight = cur.content.substring(pos);
    cur.content = pLeft;
    cur.dirty = true;

    var pNext = createNewBlock("paragraph", 0, pRight);
    blocks.splice(activeIdx + 1, 0, pNext);
    return makeFocusResult(blocks, activeIdx + 1, 0, true);
}

/**
 * Handle Backspace key press on block at activeIdx with cursor at caretPos.
 * Modifies blocks array in place.
 * Returns { newIndex, caretPos, blockKey, structureChanged } or null if unhandled (normal backspace).
 */
function handleBackspace(blocks, activeIdx, caretPos, justConvertedInfo) {
    if (!blocks || activeIdx < 0 || activeIdx >= blocks.length) return null;
    var cur = blocks[activeIdx];
    var pos = (caretPos !== undefined && caretPos !== null) ? caretPos : 0;

    // Rule: Backspace right after an automatic conversion while content is still empty
    if (justConvertedInfo && cur.content.length === 0) {
        cur.type = "paragraph";
        cur.level = 0;
        cur.content = justConvertedInfo.typedPrefix;
        cur.dirty = true;
        renumber(blocks);
        return makeFocusResult(blocks, activeIdx, cur.content.length, true);
    }

    // Backspace at position 0 of a list, task, quote, or heading block converts to paragraph
    if (pos === 0) {
        var isSpecial = (cur.type === "bullet" || cur.type === "numbered" || cur.type === "task" || cur.type === "quote" || cur.type === "heading");
        if (isSpecial) {
            cur.type = "paragraph";
            cur.level = 0;
            cur.dirty = true;
            renumber(blocks);
            return makeFocusResult(blocks, activeIdx, 0, true);
        }

        // Backspace at position 0 of a paragraph merges into previous text block
        if (cur.type === "paragraph" && activeIdx > 0) {
            var prev = blocks[activeIdx - 1];
            // Do not merge into atomic/raw blocks
            if (prev.type === "code" || prev.type === "raw" || prev.type === "divider") {
                return makeFocusResult(blocks, activeIdx - 1, 0, false);
            }
            var mergePos = prev.content.length;
            prev.content = prev.content + cur.content;
            prev.dirty = true;
            blocks.splice(activeIdx, 1);
            renumber(blocks);
            return makeFocusResult(blocks, activeIdx - 1, mergePos, true);
        }
    }

    return null;
}

/**
 * Handle Delete key press on block at activeIdx with cursor at caretPos.
 * Modifies blocks array in place.
 */
function handleDelete(blocks, activeIdx, caretPos) {
    if (!blocks || activeIdx < 0 || activeIdx >= blocks.length) return null;
    var cur = blocks[activeIdx];
    var pos = (caretPos !== undefined && caretPos !== null) ? caretPos : 0;

    if (pos === cur.content.length && activeIdx < blocks.length - 1) {
        var next = blocks[activeIdx + 1];
        if (next.type === "code" || next.type === "raw" || next.type === "divider") {
            blocks.splice(activeIdx + 1, 1);
            return makeFocusResult(blocks, activeIdx, pos, true);
        }
        cur.content = cur.content + next.content;
        cur.dirty = true;
        blocks.splice(activeIdx + 1, 1);
        renumber(blocks);
        return makeFocusResult(blocks, activeIdx, pos, true);
    }

    return null;
}

/**
 * Handle Tab or Shift+Tab indent/outdent on list/task blocks.
 */
function handleTab(blocks, activeIdx, isShift) {
    if (!blocks || activeIdx < 0 || activeIdx >= blocks.length) return null;
    var cur = blocks[activeIdx];
    if (cur.type === "bullet" || cur.type === "numbered" || cur.type === "task") {
        if (isShift) {
            if (cur.level > 0) cur.level--;
        } else {
            if (cur.level < 4) cur.level++;
        }
        cur.indent = "  ".repeat(cur.level);
        cur.dirty = true;
        renumber(blocks);
        return makeFocusResult(blocks, activeIdx, null, true);
    }
    return null;
}

/**
 * Serialize a range of blocks [startIdx, endIdx] (inclusive).
 */
function serializeRange(blocks, startIdx, endIdx, defaultEol) {
    if (!blocks || blocks.length === 0) return "";
    var min = Math.max(0, Math.min(startIdx, endIdx));
    var max = Math.min(blocks.length - 1, Math.max(startIdx, endIdx));
    if (min > max || min >= blocks.length) return "";
    var parts = [];
    for (var i = min; i <= max; i++) {
        parts.push(serializeBlock(blocks[i], defaultEol));
    }
    return parts.join("");
}

/**
 * Delete a range of blocks [startIdx, endIdx] (inclusive).
 * If all blocks are deleted, ensures at least one blank paragraph remains.
 * Returns { newIndex, caretPos, blockKey, structureChanged }.
 */
function deleteRange(blocks, startIdx, endIdx) {
    if (!blocks || blocks.length === 0) return null;
    var min = Math.max(0, Math.min(startIdx, endIdx));
    var max = Math.min(blocks.length - 1, Math.max(startIdx, endIdx));
    var count = max - min + 1;
    blocks.splice(min, count);
    if (blocks.length === 0) {
        var blank = createNewBlock("paragraph", 0, "");
        blocks.push(blank);
    }
    renumber(blocks);
    var targetIdx = Math.min(min, blocks.length - 1);
    var targetBlock = blocks[targetIdx];
    return {
        newIndex: targetIdx,
        caretPos: 0,
        blockKey: targetBlock ? targetBlock.id : null,
        structureChanged: true
    };
}

/**
 * Replace a range of blocks [startIdx, endIdx] (inclusive) with text (single char, word, or multi-line markdown).
 * Returns { newIndex, caretPos, blockKey, structureChanged }.
 */
function replaceRange(blocks, startIdx, endIdx, text) {
    if (!blocks) return null;
    var min = Math.max(0, Math.min(startIdx, endIdx));
    var max = Math.min(blocks.length - 1, Math.max(startIdx, endIdx));
    var newBlocks = parse(text);
    if (newBlocks.length === 0) {
        newBlocks = [createNewBlock("paragraph", 0, "")];
    }
    for (var b = 0; b < newBlocks.length; b++) {
        newBlocks[b].dirty = true;
    }
    var args = [min, max - min + 1].concat(newBlocks);
    Array.prototype.splice.apply(blocks, args);
    renumber(blocks);

    var lastInsertedIdx = min + newBlocks.length - 1;
    var lastBlock = blocks[lastInsertedIdx];
    var caretPos = (lastBlock.type === "code") ? (lastBlock.code || "").length : (lastBlock.content || "").length;

    return {
        newIndex: lastInsertedIdx,
        caretPos: caretPos,
        blockKey: lastBlock ? lastBlock.id : null,
        structureChanged: true
    };
}

function inlineMarkdownToHtml(text, linkColor) {
    if (!text) return "";
    var col = linkColor || "#4a9eff";
    var linkStyle = "color: " + col + "; text-decoration: underline; font-weight: 500; background-color: rgba(74, 158, 255, 0.12); border-radius: 3px;";

    // 1. Extract inline code spans first so their content is preserved literally
    var codeSpans = [];
    var s = text.replace(/`([^`]+)`/g, function(match, code) {
        var escapedCode = code
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;");
        codeSpans.push(escapedCode);
        return "\uFFF0CODE" + (codeSpans.length - 1) + "\uFFF1";
    });

    // 2. Escape HTML special characters on the rest of the text
    s = s.replace(/&/g, "&amp;")
         .replace(/</g, "&lt;")
         .replace(/>/g, "&gt;");

    // 3. Extract and convert existing markdown links and autolinks to protect from bare URL matching
    var links = [];
    // Autolinks: &lt;http...&gt;
    s = s.replace(/&lt;((?:https?|ftp|mailto):[^&>]+)&gt;/g, function(match, url) {
        links.push("<a href=\"" + url + "\" style=\"" + linkStyle + "\">" + url + "</a>");
        return "\uFFF0LINK" + (links.length - 1) + "\uFFF1";
    });

    // Markdown links: [text](url)
    s = s.replace(/\[([^\]]+)\]\(([^)]+)\)/g, function(match, title, url) {
        links.push("<a href=\"" + url + "\" style=\"" + linkStyle + "\">" + title + "</a>");
        return "\uFFF0LINK" + (links.length - 1) + "\uFFF1";
    });

    // 4. Match bare URLs: https://..., http://..., ftp://..., www....
    s = s.replace(/\b((?:https?|ftp):\/\/[^\s<>"'\uFFF0\uFFF1]+|www\.[^\s<>"'\uFFF0\uFFF1]+)/gi, function(match, rawUrl) {
        var url = rawUrl;
        var trailing = "";
        while (/[.,!?;:)]$/.test(url)) {
            var openCount = (url.match(/\(/g) || []).length;
            var closeCount = (url.match(/\)/g) || []).length;
            if (url.slice(-1) === ")" && openCount >= closeCount) {
                break;
            }
            trailing = url.slice(-1) + trailing;
            url = url.slice(0, -1);
        }
        var href = url;
        if (/^www\./i.test(href)) {
            href = "http://" + href;
        }
        links.push("<a href=\"" + href + "\" style=\"" + linkStyle + "\">" + url + "</a>");
        return "\uFFF0LINK" + (links.length - 1) + "\uFFF1" + trailing;
    });

    // 5. Bold + Italic: ***text***
    s = s.replace(/\*\*\*(?!\s)([^*]+?)(?<!\s)\*\*\*/g, "<b><i>$1</i></b>");

    // 6. Bold: **text** or __text__
    s = s.replace(/\*\*(?!\s)([^*]+?)(?<!\s)\*\*/g, "<b>$1</b>");
    s = s.replace(/(?:^|\s)__(?!\s)([^_]+?)(?<!\s)__(?=\s|$)/g, " <b>$1</b> ");

    // 7. Italic: *text* or _text_
    s = s.replace(/\*(?!\s)([^*]+?)(?<!\s)\*/g, "<i>$1</i>");
    s = s.replace(/(?:^|\s)_(?!\s)([^_]+?)(?<!\s)_(?=\s|$)/g, " <i>$1</i> ");

    // 8. Strikethrough: ~~text~~
    s = s.replace(/~~(?!\s)([^~]+?)(?<!\s)~~/g, "<s>$1</s>");

    // 9. Restore links
    s = s.replace(/\uFFF0LINK(\d+)\uFFF1/g, function(match, idx) {
        return links[Number(idx)];
    });

    // 10. Restore code spans
    s = s.replace(/\uFFF0CODE(\d+)\uFFF1/g, function(match, idx) {
        return "<span style=\"font-family: monospace; background-color: rgba(128,128,128,0.2); padding: 1px 3px; border-radius: 3px;\">" + codeSpans[Number(idx)] + "</span>";
    });

    return s;
}

// CommonJS export for Node.js unit testing outside Quickshell
if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        parse: parse,
        serialize: serialize,
        serializeBlock: serializeBlock,
        serializeRange: serializeRange,
        deleteRange: deleteRange,
        replaceRange: replaceRange,
        renumber: renumber,
        checkInputRule: checkInputRule,
        checkTaskInBulletRule: checkTaskInBulletRule,
        createNewBlock: createNewBlock,
        handleEnter: handleEnter,
        handleBackspace: handleBackspace,
        handleDelete: handleDelete,
        handleTab: handleTab,
        isVideoUrl: isVideoUrl,
        inlineMarkdownToHtml: inlineMarkdownToHtml
    };
}
