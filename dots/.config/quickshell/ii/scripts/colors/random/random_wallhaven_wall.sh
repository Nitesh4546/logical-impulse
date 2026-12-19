#!/usr/bin/env bash
set -euo pipefail

get_pictures_dir() {
    if command -v xdg-user-dir &> /dev/null; then
        xdg-user-dir PICTURES
        return
    fi

    local config_file="${XDG_CONFIG_HOME:-$HOME/.config}/user-dirs.dirs"
    if [ -f "$config_file" ]; then
        local pictures_path
        pictures_path=$(source "$config_file" >/dev/null 2>&1; echo "$XDG_PICTURES_DIR")
        echo "${pictures_path/#\$HOME/$HOME}"
        return
    fi

    echo "$HOME/Pictures"
}

QUICKSHELL_CONFIG_NAME="ii"
XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
PICTURES_DIR=$(get_pictures_dir)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "$PICTURES_DIR/Wallpapers"
illogicalImpulseConfigPath="$XDG_CONFIG_HOME/illogical-impulse/config.json"
userAgent=$(jq -r '.networking.userAgent // empty' "$illogicalImpulseConfigPath" 2>/dev/null || true)
userAgent="${userAgent:-Mozilla/5.0}"

genres=("landscape" "abstract")
genre="${genres[$((RANDOM % ${#genres[@]}))]}"
seed=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 6 || true)

apiUrl="https://wallhaven.cc/api/v1/search?q=${genre}&categories=100&purity=100&ratios=landscape&atleast=1920x1080&sorting=random&seed=${seed}"
response=$(curl -fsSL -m 15 -A "$userAgent" "$apiUrl")

count=$(printf '%s' "$response" | jq '.data | length')
if [[ -z "$count" || "$count" -eq 0 ]]; then
    notify-send "Wallpaper" "No matching Wallhaven wallpapers found ($genre)." -a "Shell" || true
    exit 1
fi

idx=$((RANDOM % count))
link=$(printf '%s' "$response" | jq -r ".data[$idx].path // empty")
wallId=$(printf '%s' "$response" | jq -r ".data[$idx].id // empty")

if [[ -z "$link" || "$link" == "null" ]]; then
    notify-send "Wallpaper" "Failed to get wallpaper URL from Wallhaven." -a "Shell" || true
    exit 1
fi

ext="${link##*.}"
ext="${ext%%\?*}"
ext="${ext:-jpg}"
downloadPath="$PICTURES_DIR/Wallpapers/wallhaven_${wallId:-random}.${ext}"
currentWallpaperPath=$(jq -r '.background.wallpaperPath // empty' "$illogicalImpulseConfigPath" 2>/dev/null || true)
if [[ "$downloadPath" == "$currentWallpaperPath" ]]; then
    downloadPath="$PICTURES_DIR/Wallpapers/wallhaven_${wallId:-random}-1.${ext}"
fi

curl -fsSL -m 30 -A "$userAgent" "$link" -o "$downloadPath"
if [[ ! -s "$downloadPath" ]]; then
    rm -f "$downloadPath"
    notify-send "Wallpaper" "Downloaded Wallhaven image was empty." -a "Shell" || true
    exit 1
fi

"$SCRIPT_DIR/../switchwall.sh" --image "$downloadPath"
