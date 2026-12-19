#!/usr/bin/env bash
set -euo pipefail

SRC_DIR="${HOME}/.local/src/hypr-window-rotate"
PLUGIN_OUT="${HOME}/.config/hypr/custom/plugins/hypr-window-rotate.so"
REPO_URL="https://github.com/dox187/hypr-window-rotate.git"

if [ ! -d "${SRC_DIR}/.git" ]; then
    mkdir -p "$(dirname "${SRC_DIR}")"
    git clone --depth=1 "${REPO_URL}" "${SRC_DIR}"
fi

make -C "${SRC_DIR}" clean
make -C "${SRC_DIR}" -j"$(nproc)"
install -Dm755 "${SRC_DIR}/hypr-window-rotate.so" "${PLUGIN_OUT}"
echo "Installed ${PLUGIN_OUT}"
