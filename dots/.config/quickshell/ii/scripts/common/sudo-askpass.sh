#!/usr/bin/env bash
# Reusable Material-themed GUI askpass helper for SUDO_ASKPASS (e.g. sudo -A)
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ASKPASS_QML="$(realpath "$SCRIPT_DIR/../../askpass.qml")"
PROMPT="${1:-Enter your password to continue:}"

if command -v qs >/dev/null 2>&1 && [ -f "$ASKPASS_QML" ]; then
    tmp_out="$(mktemp)"
    chmod 600 "$tmp_out"
    trap 'rm -f "$tmp_out"' EXIT

    ASKPASS_PROMPT="$PROMPT" ASKPASS_OUT_FILE="$tmp_out" \
        qs -p "$ASKPASS_QML" >/dev/null 2>&1
    rc=$?

    if [ "$rc" -eq 0 ] && [ -s "$tmp_out" ]; then
        cat "$tmp_out"
        printf '\n'
        exit 0
    fi
    exit 1
fi

if command -v kdialog >/dev/null 2>&1; then
    exec kdialog --title "Authentication required" --password "$PROMPT"
elif command -v zenity >/dev/null 2>&1; then
    exec zenity --password --title="Authentication required" --text="$PROMPT"
fi
exit 1
