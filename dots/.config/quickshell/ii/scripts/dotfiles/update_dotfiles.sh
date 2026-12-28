#!/usr/bin/env bash
# Safe updater and rollback helper for logical-impulse dotfiles.
# Emits structured lines:
#   PROGRESS:<0-100>:<message>
#   DONE:<message>
#   ERROR:<message>

set -u

REPO_URL="https://github.com/Nitesh4546/logical-impulse.git"
BRANCH="main"
STATE_DIR="${HOME}/.local/share/logical-impulse-updater"
CACHE_REPO="${STATE_DIR}/repo"
BACKUP_ROOT="${STATE_DIR}/backups"
MAX_BACKUPS=5

QS_TARGET="${HOME}/.config/quickshell/ii"
HYPR_HL_TARGET="${HOME}/.config/hypr/hyprland"

emit_progress() {
    printf 'PROGRESS:%s:%s\n' "$1" "$2"
}

emit_done() {
    printf 'DONE:%s\n' "$1"
}

emit_error() {
    printf 'ERROR:%s\n' "$1"
    exit 1
}

sync_dir() {
    local src="$1"
    local dst="$2"
    mkdir -p "$dst"
    if command -v rsync >/dev/null 2>&1; then
        rsync -a --delete --exclude='__pycache__' --exclude='*.pyc' "$src/" "$dst/"
    else
        rm -rf "$dst"
        mkdir -p "$dst"
        cp -a "$src/." "$dst/"
    fi
}

prune_backups() {
    [ -d "$BACKUP_ROOT" ] || return 0
    local count
    count=$(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d | wc -l)
    while [ "$count" -gt "$MAX_BACKUPS" ]; do
        local oldest
        oldest=$(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d | sort | head -n 1)
        [ -n "$oldest" ] && rm -rf "$oldest"
        count=$((count - 1))
    done
}

cmd_status() {
    mkdir -p "$BACKUP_ROOT"
    local count latest commit
    count=$(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l)
    latest=""
    if [ "$count" -gt 0 ]; then
        latest=$(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d | sort | tail -n 1 | xargs basename)
    fi
    commit=""
    if [ -d "$CACHE_REPO/.git" ]; then
        commit=$(git -C "$CACHE_REPO" rev-parse --short HEAD 2>/dev/null || echo "")
    fi
    local has_backup="false"
    [ "$count" -gt 0 ] && has_backup="true"
    printf '{"hasBackup":%s,"backupCount":%s,"latestBackup":"%s","latestCommit":"%s"}\n' \
        "$has_backup" "$count" "$latest" "$commit"
}

reload_shell() {
    if command -v hyprctl >/dev/null 2>&1; then
        hyprctl reload >/dev/null 2>&1 || true
    fi
    if command -v qs >/dev/null 2>&1; then
        qs -c ii ipc call panelFamily reload >/dev/null 2>&1 || true
    fi
}

cmd_update() {
    command -v git >/dev/null 2>&1 || emit_error "git is not installed"

    mkdir -p "$STATE_DIR" "$BACKUP_ROOT"

    emit_progress 10 "Backing up current config..."
    local ts backup_dir
    ts=$(date +"%Y%m%d-%H%M%S")
    backup_dir="${BACKUP_ROOT}/${ts}"
    mkdir -p "${backup_dir}/quickshell" "${backup_dir}/hypr"

    if [ -d "$QS_TARGET" ]; then
        cp -a "$QS_TARGET" "${backup_dir}/quickshell/ii" || emit_error "Failed to back up Quickshell config"
    fi
    if [ -d "$HYPR_HL_TARGET" ]; then
        cp -a "$HYPR_HL_TARGET" "${backup_dir}/hypr/hyprland" || emit_error "Failed to back up Hyprland config"
    fi
    prune_backups

    emit_progress 30 "Fetching latest dotfiles from GitHub..."
    if [ -d "$CACHE_REPO/.git" ]; then
        git -C "$CACHE_REPO" fetch --depth=1 origin "$BRANCH" >/dev/null 2>&1 || emit_error "Failed to fetch from GitHub (check network)"
        git -C "$CACHE_REPO" reset --hard "origin/${BRANCH}" >/dev/null 2>&1 || emit_error "Failed to reset cached repo"
    else
        rm -rf "$CACHE_REPO"
        git clone --depth=1 --branch "$BRANCH" "$REPO_URL" "$CACHE_REPO" >/dev/null 2>&1 || emit_error "Failed to clone repository from GitHub"
    fi

    local short_sha
    short_sha=$(git -C "$CACHE_REPO" rev-parse --short HEAD 2>/dev/null || echo "latest")

    local src_qs="${CACHE_REPO}/dots/.config/quickshell/ii"
    local src_hypr="${CACHE_REPO}/dots/.config/hypr/hyprland"

    [ -d "$src_qs" ] || emit_error "Quickshell config not found in repo"

    emit_progress 60 "Applying Quickshell config..."
    sync_dir "$src_qs" "$QS_TARGET" || emit_error "Failed to apply Quickshell config"

    if [ -d "$src_hypr" ]; then
        emit_progress 80 "Applying Hyprland config (preserving custom/)..."
        sync_dir "$src_hypr" "$HYPR_HL_TARGET" || emit_error "Failed to apply Hyprland config"
    fi

    emit_progress 93 "Reloading Hyprland and Quickshell..."
    reload_shell

    emit_progress 100 "Updated to ${short_sha}"
    emit_done "Updated dotfiles to ${short_sha} (backup saved: ${ts})"
}

cmd_rollback() {
    mkdir -p "$BACKUP_ROOT"
    emit_progress 15 "Locating previous backup..."

    local latest_dir latest_name
    latest_dir=$(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d | sort | tail -n 1)
    [ -n "$latest_dir" ] || emit_error "No previous backup available to restore"
    latest_name=$(basename "$latest_dir")

    if [ -d "${latest_dir}/quickshell/ii" ]; then
        emit_progress 45 "Restoring Quickshell config (${latest_name})..."
        sync_dir "${latest_dir}/quickshell/ii" "$QS_TARGET" || emit_error "Failed to restore Quickshell config"
    fi

    if [ -d "${latest_dir}/hypr/hyprland" ]; then
        emit_progress 72 "Restoring Hyprland config (${latest_name})..."
        sync_dir "${latest_dir}/hypr/hyprland" "$HYPR_HL_TARGET" || emit_error "Failed to restore Hyprland config"
    fi

    rm -rf "$latest_dir"

    emit_progress 92 "Reloading Hyprland and Quickshell..."
    reload_shell

    emit_progress 100 "Restored backup ${latest_name}"
    emit_done "Backtracked to backup from ${latest_name}"
}

case "${1:-status}" in
    status) cmd_status ;;
    update) cmd_update ;;
    rollback) cmd_rollback ;;
    *) emit_error "Usage: $0 {status|update|rollback}" ;;
esac
