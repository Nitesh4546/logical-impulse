import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.modules.common.functions

Process {
    id: root

    signal done(string path, int width, int height);
    required property string filePath;
    required property string sourceUrl;
    property string downloadUserAgent: Config.options?.networking.userAgent ?? ""
    
    function processFilePath() {
        return StringUtils.shellSingleQuoteEscape(FileUtils.trimFileProtocol(filePath));
    }

    function processSourceUrl() {
        return StringUtils.shellSingleQuoteEscape(sourceUrl);
    }

    function curlUserAgentArg() {
        if (!downloadUserAgent) {
            return "";
        }
        return ` -H 'User-Agent: ${StringUtils.shellSingleQuoteEscape(downloadUserAgent)}'`;
    }

    function getResolvedPath() {
        if (!sourceUrl) return "";
        let s = sourceUrl.trim();
        if (s.startsWith("~")) {
            s = Directories.home + s.slice(1);
        }
        if (s.startsWith("/") || s.startsWith("file://")) {
            const raw = FileUtils.trimFileProtocol(s);
            return "file://" + raw;
        }
        return root.filePath;
    }

    function reload() {
        running = false;
        running = true;
    }

    onSourceUrlChanged: {
        if (running && sourceUrl) {
            reload();
        }
    }

    running: Boolean(sourceUrl)
    command: ["bash", "-c", 
        `SRC='${processSourceUrl()}'; TARGET='${processFilePath()}'; ` +
        `if [ -z "$SRC" ]; then exit 0; fi; ` +
        `if [[ "$SRC" == ~* ]]; then SRC="\${HOME}\${SRC:1}"; fi; ` +
        `if [[ "$SRC" == file://* ]]; then SRC="\${SRC#file://}"; fi; ` +
        `if [[ "$SRC" == /* ]]; then ` +
        `    TARGET_FILE="$SRC"; ` +
        `else ` +
        `    TARGET_FILE="$TARGET"; ` +
        `    mkdir -p "$(dirname "$TARGET_FILE")"; ` +
        `    if [ ! -f "$TARGET_FILE" ]; then ` +
        `        curl -sSL "$SRC"${curlUserAgentArg()} -o "$TARGET_FILE" || exit 1; ` +
        `    fi; ` +
        `fi; ` +
        `if [ -f "$TARGET_FILE" ]; then ` +
        `    INFO=$(file -b "$TARGET_FILE" 2>/dev/null); ` +
        `    if [[ "$INFO" =~ ([0-9]+)[[:space:]]*x[[:space:]]*([0-9]+) ]]; then ` +
        `        echo "\${BASH_REMATCH[1]}x\${BASH_REMATCH[2]}"; ` +
        `    elif command -v identify >/dev/null 2>&1; then ` +
        `        identify -format "%w x %h\\n" "$TARGET_FILE" 2>/dev/null | head -n 1; ` +
        `    fi; ` +
        `fi`
    ]
    stdout: StdioCollector {
        id: imageSizeOutputCollector
        onStreamFinished: {
            const output = imageSizeOutputCollector.text.trim();
            const match = output.match(/(\d+)\s*x\s*(\d+)/);

            if (match) {
                const width = Number(match[1]);
                const height = Number(match[2]);
                root.done(root.getResolvedPath(), width, height);
            }
        }
    }
}
