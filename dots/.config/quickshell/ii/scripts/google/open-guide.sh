#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
URL="file://${SCRIPT_DIR}/setup-guide.html"

open_with() {
    local bin="$1"
    if command -v "$bin" >/dev/null 2>&1; then
        nohup "$bin" "$URL" >/dev/null 2>&1 &
        exit 0
    fi
}

# 1. Prefer a browser that already has an open window in Hyprland (most recently focused first)
if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    classes="$(hyprctl clients -j 2>/dev/null | jq -r 'sort_by(.focusHistoryID) | .[].class' || true)"
    while IFS= read -r cls; do
        case "${cls,,}" in
            *firefox*)      open_with firefox ;;
            *librewolf*)    open_with librewolf ;;
            *zen*)          open_with zen-browser || open_with zen ;;
            *brave*)        open_with brave || open_with brave-browser ;;
            *google-chrome*|*chrome*) open_with google-chrome-stable || open_with google-chrome ;;
            *chromium*)     open_with chromium ;;
            *vivaldi*)      open_with vivaldi-stable || open_with vivaldi ;;
            *edge*)         open_with microsoft-edge ;;
            *opera*)        open_with opera ;;
        esac
    done <<< "$classes"
fi

# 2. Fallback to any running browser process
for proc_bin in firefox librewolf zen-browser brave brave-browser google-chrome-stable google-chrome chromium vivaldi-stable microsoft-edge opera; do
    if pgrep -xi "$proc_bin" >/dev/null 2>&1; then
        open_with "$proc_bin"
    fi
done

# 3. Default system handler
nohup xdg-open "$URL" >/dev/null 2>&1 &
