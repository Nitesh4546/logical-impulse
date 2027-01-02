#!/usr/bin/env bash
set -uo pipefail

APP_NAME="Hyprland Plugins"
ICON="settings_suggest"
APPGUARD_DIR="$HOME/GitHub/hypr-appguard"
APPGUARD_SO="$HOME/.local/lib/hypr-appguard/hypr-appguard.so"

notify_msg() {
    local urgency="${1:-normal}"
    local body="$2"
    if [ "$urgency" = "critical" ]; then
        notify-send -a "$APP_NAME" -i "$ICON" -u critical "$APP_NAME" "$body"
    else
        notify-send -a "$APP_NAME" -i "$ICON" "$APP_NAME" "$body"
    fi
}

clean_summary() {
    sed -r 's/\x1B\[[0-9;]*[mK]//g' \
        | tr '\r' '\n' \
        | grep -vE '^[[:space:]]*[╍━]+[[:space:]]+[0-9]+[[:space:]]*/[[:space:]]*[0-9]+' \
        | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' \
        | awk 'NF && !seen[$0]++' \
        | tail -n 6
}

notify_msg normal "Updating and rebuilding Hyprland plugins…"

# Wrap sudo calls made internally by hyprpm with pkexec so Quickshell's
# native Polkit authentication dialog is used.
tmp_bin="$(mktemp -d)"
trap 'rm -rf "$tmp_bin"' EXIT

cat > "$tmp_bin/sudo" << 'EOF'
#!/usr/bin/env bash
# Strip sudo-only flags that pkexec does not understand
args=()
while [ $# -gt 0 ]; do
    case "$1" in
        -A|-n|-H|-E|-S) shift ;;
        -u) shift 2 ;;
        --) shift; break ;;
        -*) shift ;;
        *) break ;;
    esac
done
args+=("$@")
if [ ${#args[@]} -eq 0 ]; then
    exit 0
fi
if [ "${args[0]}" = "-v" ]; then
    exit 0
fi
exec pkexec "${args[@]}"
EOF
chmod +x "$tmp_bin/sudo"

summary_lines=()
overall_status=0

# 1. Update & force-rebuild hyprpm plugins
if command -v hyprpm >/dev/null 2>&1; then
    output="$(PATH="$tmp_bin:$PATH" hyprpm update -f 2>&1)"
    status=$?
    if [ "$status" -eq 0 ]; then
        reload_out="$(PATH="$tmp_bin:$PATH" hyprpm reload -n 2>&1)"
        reload_status=$?
        if [ "$reload_status" -ne 0 ]; then
            overall_status=1
            summary_lines+=("hyprpm reload failed: $(printf '%s\n' "$reload_out" | clean_summary)")
        else
            summary_lines+=("hyprpm: updated and reloaded.")
        fi
    else
        overall_status=1
        summary_lines+=("hyprpm update failed (exit $status): $(printf '%s\n' "$output" | clean_summary)")
    fi
fi

# 2. Rebuild & reload local hypr-appguard if present
if [ -d "$APPGUARD_DIR" ] && [ -f "$APPGUARD_DIR/Makefile" ]; then
    ag_out="$(make -C "$APPGUARD_DIR" clean all 2>&1)"
    ag_status=$?
    if [ "$ag_status" -eq 0 ]; then
        install -Dm755 "$APPGUARD_DIR/hypr-appguard.so" "$APPGUARD_SO"
        [ -f "$APPGUARD_DIR/applock-prompt" ] && install -Dm755 "$APPGUARD_DIR/applock-prompt" "$HOME/.local/bin/applock-prompt"
        [ -f "$APPGUARD_DIR/applock-setpass" ] && install -Dm755 "$APPGUARD_DIR/applock-setpass" "$HOME/.local/bin/applock-setpass"
        hyprctl plugin unload "$APPGUARD_SO" >/dev/null 2>&1 || true
        load_out="$(hyprctl plugin load "$APPGUARD_SO" 2>&1)"
        if [ $? -eq 0 ]; then
            summary_lines+=("hypr-appguard: rebuilt and loaded.")
        else
            overall_status=1
            summary_lines+=("hypr-appguard load failed: $(printf '%s\n' "$load_out" | clean_summary)")
        fi
    else
        overall_status=1
        summary_lines+=("hypr-appguard build failed (exit $ag_status): $(printf '%s\n' "$ag_out" | clean_summary)")
    fi
fi

msg="$(printf '%s\n' "${summary_lines[@]}")"
if [ "$overall_status" -eq 0 ]; then
    notify_msg normal "Update succeeded.\n${msg:-All plugins are up to date.}"
else
    notify_msg critical "Update finished with errors:\n${msg}"
    exit 1
fi
