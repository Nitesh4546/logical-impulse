pragma ComponentBehavior: Bound
pragma Singleton
import qs.modules.common
import qs.modules.common.utils
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Controls
import Qt.labs.synchronizer
import Quickshell

Singleton {
    id: root

    enum Action {
        Copy,
        Edit,
        Search,
        CharRecognition,
        Record,
        RecordWithSound,
        Qr
    }

    property string imageSearchEngineBaseUrl: Config.options.search.imageSearch.imageSearchEngineBaseUrl
    property string fileUploadApiEndpoint: "https://pomf.lain.la/upload.php"

    function getCommand(x, y, width, height, screenshotPath, action, saveDir = "") {
        // Set command for action
        const rx = Math.round(x);
        const ry = Math.round(y);
        const rw = Math.round(width);
        const rh = Math.round(height);
        const escapedPath = StringUtils.shellSingleQuoteEscape(screenshotPath);
        const cropBase = `magick '${escapedPath}' `
            + `-crop ${rw}x${rh}+${rx}+${ry} +repage`
        const cropToStdout = `${cropBase} -`
        const cropInPlace = `${cropBase} '${escapedPath}'`
        const cleanup = `rm -f '${escapedPath}'`
        const slurpRegion = `${rx},${ry} ${rw}x${rh}`
        const annotationCommand = `${Config.options.regionSelector.annotation.useSatty ? "satty" : "swappy"} -f -`;
        switch (action) {
            case ScreenshotAction.Action.Copy:
                if (saveDir === "") {
                    // not saving the screenshot, just copy to clipboard
                    return ["bash", "-c", `${cropToStdout} | wl-copy && ${cleanup}`]
                    break;
                }
                return [
                    "bash", "-c",
                    `mkdir -p '${StringUtils.shellSingleQuoteEscape(saveDir)}' && \
                    saveFileName="screenshot-$(date '+%Y-%m-%d_%H.%M.%S').png" && \
                    savePath="${saveDir}/$saveFileName" && \
                    ${cropToStdout} | tee >(wl-copy) > "$savePath" && \
                    ${cleanup}`
                ]

                break;
            case ScreenshotAction.Action.Edit:
                return ["bash", "-c", `${cropToStdout} | ${annotationCommand} && ${cleanup}`]
                break;
            case ScreenshotAction.Action.Search:
                return ["bash", "-c",
                    `trap "${cleanup}" EXIT; ` +
                    `${cropInPlace} && ` +
                    `url="$(curl -sS -m 15 -F 'files[]=@${escapedPath}' '${root.fileUploadApiEndpoint}' 2>/dev/null | jq -r '.files[0].url // empty' 2>/dev/null)"; ` +
                    `if [[ ! "$url" =~ ^https?:// ]]; then url="$(curl -sS -m 15 -F 'reqtype=fileupload' -F 'fileToUpload=@${escapedPath}' 'https://catbox.moe/user/api.php' 2>/dev/null)"; fi; ` +
                    `if [[ ! "$url" =~ ^https?:// ]]; then url="$(curl -sS -m 15 -F 'files[]=@${escapedPath}' 'https://uguu.se/upload' 2>/dev/null | jq -r '.files[0].url // empty' 2>/dev/null)"; fi; ` +
                    `if [[ "$url" =~ ^https?:// ]]; then encoded="$(printf '%s' "$url" | jq -sRr @uri)"; xdg-open "${root.imageSearchEngineBaseUrl}$encoded"; ` +
                    `else notify-send "Google Lens" "Failed to upload screenshot for image search."; fi`
                ]
                break;
            case ScreenshotAction.Action.CharRecognition:
                return ["bash", "-c",
                    `trap "${cleanup}" EXIT; ` +
                    `${cropInPlace} || { notify-send -a 'OCR' -i document_scanner 'OCR' 'Failed to capture the selected region'; exit 1; }; ` +
                    `langs="$(tesseract --list-langs 2>/dev/null | awk 'NR>1{print $1}' | paste -sd+ -)"; ` +
                    `text="$(tesseract '${escapedPath}' stdout \${langs:+-l "$langs"} 2>/dev/null)" || { notify-send -a 'OCR' -i document_scanner 'OCR' 'Failed to extract text from the selected region'; exit 1; }; ` +
                    `if [ -z "$(printf '%s' "$text" | tr -d '[:space:]')" ]; then notify-send -a 'OCR' -i document_scanner 'OCR' 'No text found in the selected region'; ` +
                    `else printf '%s' "$text" | wl-copy; fi`
                ]
                break;
            case ScreenshotAction.Action.Record:
                return ["bash", "-c", `${Directories.recordScriptPath} --region '${slurpRegion}'`]
                break;
            case ScreenshotAction.Action.RecordWithSound:
                return ["bash", "-c", `${Directories.recordScriptPath} --region '${slurpRegion}' --sound`]
                break;
            case ScreenshotAction.Action.Qr:
                return ["bash", "-c", `${cropInPlace} && '${Directories.scriptPath}/qr/scan-qr.sh' '${StringUtils.shellSingleQuoteEscape(screenshotPath)}'`]
                break;
            default:
                console.warn("[Region Selector] Unknown snip action, skipping snip.");
                return;
        }
    }
}
