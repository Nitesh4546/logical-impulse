# This script is meant to be sourced.
# It builds and installs optional Hyprland plugins used by logical-impulse:
#   - hypr-window-rotate (SUPER + O / SUPER + SHIFT + O)
#   - hypr-appguard      (SUPER + U, Settings -> Advanced -> Privacy)

printf "${STY_CYAN}[$0]: 4. Installing Hyprland plugins...${STY_RST}\n"

if ! command -v pkg-config >/dev/null 2>&1 || ! pkg-config --exists hyprland; then
  printf "${STY_YELLOW}[$0]: Hyprland development headers not found (pkg-config hyprland). Skipping plugin builds.${STY_RST}\n"
  printf "${STY_YELLOW}      You can install them later and run: ./setup install-plugins${STY_RST}\n"
  return 0 2>/dev/null || exit 0
fi

if ! command -v git >/dev/null 2>&1 || ! command -v make >/dev/null 2>&1; then
  printf "${STY_YELLOW}[$0]: git or make not found. Skipping Hyprland plugin builds.${STY_RST}\n"
  return 0 2>/dev/null || exit 0
fi

# ---------------------------------------------------------------------------
# 1. hypr-window-rotate
# ---------------------------------------------------------------------------
install_hypr_window_rotate() {
  local src_dir="${HOME}/.local/src/hypr-window-rotate"
  local out_so="${HOME}/.config/hypr/custom/plugins/hypr-window-rotate.so"
  local repo_url="https://github.com/dox187/hypr-window-rotate.git"

  printf "${STY_CYAN}[$0]: Building hypr-window-rotate...${STY_RST}\n"
  mkdir -p "$(dirname "${src_dir}")" "$(dirname "${out_so}")"

  if [[ -d "${src_dir}/.git" ]]; then
    git -C "${src_dir}" pull --ff-only || {
      printf "${STY_YELLOW}[$0]: Could not update hypr-window-rotate; building existing checkout.${STY_RST}\n"
    }
  else
    git clone "${repo_url}" "${src_dir}" || return 1
  fi

  make -C "${src_dir}" clean all || return 1
  install -Dm755 "${src_dir}/hypr-window-rotate.so" "${out_so}" || return 1
  printf "${STY_GREEN}[$0]: Installed hypr-window-rotate -> ${out_so}${STY_RST}\n"
}

# ---------------------------------------------------------------------------
# 2. hypr-appguard
# ---------------------------------------------------------------------------
install_hypr_appguard() {
  local src_dir="${HOME}/.local/src/hypr-appguard"
  local out_so="${HOME}/.local/lib/hypr-appguard/hypr-appguard.so"
  local repo_url="https://github.com/Nitesh4546/hypr-appguard.git"
  local missing_deps=()

  for pc in libsodium pangocairo librsvg-2.0 gdk-pixbuf-2.0 wayland-client xkbcommon; do
    if ! pkg-config --exists "${pc}"; then
      missing_deps+=("${pc}")
    fi
  done
  if ! command -v wayland-scanner >/dev/null 2>&1; then
    missing_deps+=("wayland-scanner")
  fi

  if (( ${#missing_deps[@]} > 0 )); then
    printf "${STY_YELLOW}[$0]: Skipping hypr-appguard (missing deps: ${missing_deps[*]}).${STY_RST}\n"
    return 1
  fi

  printf "${STY_CYAN}[$0]: Building hypr-appguard...${STY_RST}\n"
  mkdir -p "$(dirname "${src_dir}")" "$(dirname "${out_so}")" "${HOME}/.local/bin"

  if [[ -d "${src_dir}/.git" ]]; then
    git -C "${src_dir}" pull --ff-only || {
      printf "${STY_YELLOW}[$0]: Could not update hypr-appguard; building existing checkout.${STY_RST}\n"
    }
  else
    git clone "${repo_url}" "${src_dir}" || return 1
  fi

  make -C "${src_dir}" clean all || return 1
  make -C "${src_dir}" install PREFIX="${HOME}/.local" || return 1
  install -Dm755 "${src_dir}/hypr-appguard.so" "${out_so}" || return 1
  printf "${STY_GREEN}[$0]: Installed hypr-appguard -> ${out_so}${STY_RST}\n"
}

if ! install_hypr_window_rotate; then
  printf "${STY_YELLOW}[$0]: hypr-window-rotate build failed (non-fatal). Retry later with: ./setup install-plugins${STY_RST}\n"
fi

if ! install_hypr_appguard; then
  printf "${STY_YELLOW}[$0]: hypr-appguard build failed (non-fatal). Retry later with: ./setup install-plugins${STY_RST}\n"
fi
