<div align="center">

<img src="dots/.config/quickshell/ii/assets/icons/logical-impulse.svg" alt="logical-impulse logo" width="96" height="96" />

# logical-impulse

**A customized Hyprland (Lua) + Quickshell (`ii`) desktop dotfiles repository.**

Built on [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) with a pill-style Dynamic Island bar, native wallpaper transitions, an interactive Learning Paths workspace, live Hyprland cheatsheets, Google Calendar & Tasks sync, and clean per-user overrides.

<p>
  <a href="https://github.com/Nitesh4546/logical-impulse/stargazers">
    <img src="https://img.shields.io/github/stars/Nitesh4546/logical-impulse?style=for-the-badge&logo=github&color=7aa2f7&labelColor=1a1b26" alt="GitHub stars" />
  </a>
  <a href="https://github.com/Nitesh4546/logical-impulse/issues">
    <img src="https://img.shields.io/github/issues/Nitesh4546/logical-impulse?style=for-the-badge&color=f7768e&labelColor=1a1b26" alt="GitHub issues" />
  </a>
  <a href="https://hyprland.org/">
    <img src="https://img.shields.io/badge/Hyprland-Lua-89b4fa?style=for-the-badge&logo=wayland&logoColor=white&labelColor=1a1b26" alt="Hyprland Lua" />
  </a>
  <a href="https://quickshell.outfoxxed.me/">
    <img src="https://img.shields.io/badge/Quickshell-ii-bb9af7?style=for-the-badge&logo=qt&logoColor=white&labelColor=1a1b26" alt="Quickshell ii" />
  </a>
  <a href="https://github.com/Nitesh4546/logical-impulse/wiki">
    <img src="https://img.shields.io/badge/Docs-Wiki-e0af68?style=for-the-badge&logo=bookstack&logoColor=white&labelColor=1a1b26" alt="Documentation Wiki" />
  </a>
  <a href="LICENSE">
    <img src="https://img.shields.io/github/license/Nitesh4546/logical-impulse?style=for-the-badge&color=9ece6a&labelColor=1a1b26" alt="License" />
  </a>
</p>

<p>
  <a href="#-preview">Preview</a> •
  <a href="#-widgets">Widgets</a> •
  <a href="#-highlights">Highlights</a> •
  <a href="#-install">Install</a> •
  <a href="#-update">Update</a> •
  <a href="#-uninstall">Uninstall</a> •
  <a href="#-keybinds">Keybinds</a> •
  <a href="#-repository-structure">Structure</a> •
  <a href="#-customization">Customization</a> •
  <a href="https://github.com/Nitesh4546/logical-impulse/wiki">Wiki</a> •
  <a href="#-credits">Credits</a>
</p>

---

<img src="docs/assets/desktop.png" alt="logical-impulse desktop with pill-style bar, desktop widgets, and live audio visualizer" width="100%" />

</div>

## ✨ Preview

### Live Shell Walkthrough

A full **1080p 60 fps** tour with animations enabled — showcasing the desktop widgets &amp; live audio visualizer, the **Dynamic Island** Performance gauges, the **Cheatsheet** Commands viewer, and the frosted **Session** menu, captured cleanly on an empty workspace with no personal information.

<div align="center">
  <img src="docs/assets/showcase.gif" alt="logical-impulse 720p live shell demo showing widgets, audio visualizer, Dynamic Island, Cheatsheet, and Session menu" width="100%" />
  <br />
  <sub>Want full 1080p 60 fps with sound? <a href="docs/assets/showcase.mp4">Watch / download <code>showcase.mp4</code> (1920×1080, 60 fps H.264 + stereo AAC, 2.8 MB)</a>.</sub>
</div>

### Screenshots

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/assets/island-performance.png" alt="Dynamic Island Performance tab" width="100%" />
      <br />
      <sub><b>Dynamic Island — Performance</b><br />Live CPU, RAM, Swap, and Disk liquid shape gauges</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/assets/cheatsheet-commands.png" alt="Cheatsheet Commands tab" width="100%" />
      <br />
      <sub><b>Cheatsheet — Commands</b><br />Built-in &amp; saved commands with search and JSON bulk import</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/assets/desktop.png" alt="Clean desktop with pill bar and clock widget" width="100%" />
      <br />
      <sub><b>Pill Bar &amp; Desktop Widgets</b><br />Weather, Media Player, Screen Time, System Monitor, Clock &amp; live visualizer</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/assets/session.png" alt="Session power menu" width="100%" />
      <br />
      <sub><b>Session Menu</b><br />Frosted blur lock, suspend, logout, hibernate, reboot, and power actions</sub>
    </td>
  </tr>
</table>

#### Dynamic Island Tabs

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/assets/island-dashboard.png" alt="Dynamic Island Dashboard tab" width="100%" />
      <br />
      <sub><b>Dashboard</b><br />Weather, system info, network speed, calendar, quick meters &amp; mini player</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/assets/island-media.png" alt="Dynamic Island Media tab" width="100%" />
      <br />
      <sub><b>Media</b><br />Circular audio visualizer, playback controls &amp; Bongo Cat</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/assets/island-performance.png" alt="Dynamic Island Performance tab" width="100%" />
      <br />
      <sub><b>Performance</b><br />Live CPU, RAM, Swap, and Disk liquid shape gauges</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/assets/island-tasks.png" alt="Dynamic Island Tasks tab" width="100%" />
      <br />
      <sub><b>Tasks</b><br />Quick task creation, due dates, priority flags &amp; filtering</sub>
    </td>
  </tr>
</table>

#### Cheatsheet Tabs (`Super + /`)

<table>
  <tr>
    <td width="33%" align="center">
      <img src="docs/assets/cheatsheet-keybinds.png" alt="Cheatsheet Keybinds tab" width="100%" />
      <br />
      <sub><b>Keybinds</b><br />Live <code>hyprctl binds -j</code> viewer</sub>
    </td>
    <td width="33%" align="center">
      <img src="docs/assets/cheatsheet-commands.png" alt="Cheatsheet Commands tab" width="100%" />
      <br />
      <sub><b>Commands</b><br />Built-in, saved &amp; JSON bulk import</sub>
    </td>
    <td width="33%" align="center">
      <img src="docs/assets/cheatsheet-timetable.png" alt="Cheatsheet Timetable tab" width="100%" />
      <br />
      <sub><b>Timetable</b><br />Weekly schedule &amp; event view</sub>
    </td>
  </tr>
</table>

---

## 🧩 Widgets

`logical-impulse` ships with three layers of modular Quickshell widgets that work seamlessly across both **Classic** and **Pill** bar styles.

### Desktop (Background) Widgets
Located in `dots/.config/quickshell/ii/modules/ii/background/widgets/` — configurable from Settings:

| Widget | Description |
| --- | --- |
| **Clock** | Three styles: **Digital**, **Stacked Digital**, and **Cookie** (analog clock with quote & date indicator) |
| **System Monitor** | Live CPU, memory, and system resource readout directly on the desktop |
| **App Usage (Screen Time)** | Daily app usage tracker with top apps and activity breakdown |
| **Media Player** | Compact desktop playback card with track info and controls |
| **Weather** | Current conditions and forecast widget |
| **Audio Visualizer** | Reactive desktop visualizer bars |
| **Custom Image** | Pin any custom image or graphic onto the wallpaper layer |

### Overlay Widgets (`Super + G`)
Floating, toggleable widgets in `dots/.config/quickshell/ii/modules/ii/overlay/` that appear above windows on demand:

| Widget | Description |
| --- | --- |
| **Notes** | Quick scratchpad notes without leaving your current workspace |
| **Resources** | Live CPU, RAM, Swap, and system telemetry card |
| **Volume Mixer** | Per-application audio volume and mute controls |
| **Recorder** | Screen recording quick controls |
| **Floating Image** | Pin a reference image above active windows |
| **Crosshair** | Configurable screen crosshair overlay |
| **FPS Limiter** | Quick FPS limiter overlay control |

### Bar & Dynamic Island Widgets
Built into `dots/.config/quickshell/ii/modules/ii/bar/`:
- **Workspaces**, **Active Window**, **Clock Widget**, **Weather**, and **Next Event** pill
- **Media**, **Resources** (CPU/RAM/Temp), **Battery Indicator**, and **Privacy Indicator** (mic/camera)
- **Notification Unread Count**, **Hyprland XKB Layout Indicator**, **SysTray**, and **Util Buttons**
- Expandable **Dynamic Island** with **Dashboard**, **Media**, **Performance**, and **Tasks** tabs

---

## 🚀 Highlights

### Bar & Dynamic Island
- **Classic or Pill-style bar** with smooth anti-aliased capsule borders (`BarCapsule.qml`).
- **Smart auto-hide**: Stays visible on empty workspaces (even in Game Mode), and Game Mode `Super`-reveal stays open while the pointer hovers over the bar (`Bar.qml`).
- **Expandable Dynamic Island** with **Dashboard**, **Media**, **Performance**, and **Tasks** tabs (`modules/ii/bar/island/`).

### Wallpaper & Visuals
- **Native Quickshell wallpaper transitions**: Choose between `none`, `fade`, `wipe`, `zoom`, and `circle` reveal animations with configurable duration directly in **Quick Settings** and **Background Settings** (`Background.qml`, `Config.qml`, `QuickConfig.qml`, `BackgroundConfig.qml`).
- **Desktop Widgets**: Clock and **System Monitor / Screen Time** widget toggle works cleanly in both classic and pill bar styles.
- **Material You dynamic theming**: Matugen templates keep Hyprland, Quickshell, Kitty, Dolphin, Qt/Kvantum, and more color-matched to your wallpaper.

### Learning Paths
- Import **static**, **SPA**, or **dynamic** `.zip` learning apps right into the shell (`modules/ii/learningPaths/`, `scripts/learningpaths.py`).
- Start/stop per-path local servers or launch paths in a dedicated Firefox window.
- Built-in **progress dashboard** with streaks, calendar grid, activity heatmap, push notifications, inline **"Copied!"** prompt feedback, and a help dialog.

### Cheatsheet (`Super + /`)
- **Keybinds**: Live `hyprctl binds -j` viewer with clean category layout and wrapped descriptions.
- **Commands**: Built-in + saved commands, move items between built-in and custom categories, **JSON bulk import** (`kdialog`/`zenity` picker using `GlobalStates.filePickerOpen` so it renders above the Cheatsheet), JSON format help dialog, and Move/Delete actions gated behind tab settings (`CheatsheetCommands.qml`).
- **Timetable**: Schedule and task creation right inside the shell.

### Google Calendar & Tasks Sync
- Automatically syncs Google Calendar & Tasks every **5 minutes** (`scripts/google/gsync.py`, `services/GoogleSync.qml`).
- Safely **copies** (does not move) `credentials.json` to `~/.local/state/google/credentials.json` and surfaces desktop notifications on sync errors.
- Includes a local HTML setup walkthrough (`scripts/google/setup-guide.html` + `open-guide.sh`).

### Extra Polish & Utilities
- **Sidebars**: Left sidebar (AI chat, Translator, Notes) and Right sidebar (Quick toggles, Notifications, Hotspot).
- **Wi-Fi Hotspot**: One-click management backed by `~/.local/bin/wifi-hotspot`, installed automatically by `sdata/subcmd-install/3.files.sh` and `3.files-exp.yaml`.
- **Kitty terminal**: Tuned configuration including `Ctrl+Backspace` → `\x17` word deletion.
- **Settings → About**: Dedicated **Dotfiles** section for `logical-impulse` with quick **Files** and **Issues** buttons (`modules/settings/About.qml`).
- **Screen tools**: Region screenshot, screen recording (with/without audio), OCR to clipboard, QR code scanner, screen translator, and color picker.

---

## 📦 Install

> **Run as a normal user.** `./setup` calls `prevent_sudo_or_root` and exits if run with `sudo` or as `root`. It prompts for `sudo` only on steps that need it.

```bash
cd ~/.cache
git clone https://github.com/Nitesh4546/logical-impulse
cd logical-impulse
./setup install
```

- Do **not** use a shallow clone (`--depth 1`): `1.deps-router.sh` relies on git commit history.
- Install system-level hardware drivers (such as Nvidia drivers) yourself first.
- During setup, you'll be asked whether to confirm each command (`y` default, `n` automatic, `a` abort).

### Supported Distributions

Dependency scripts live under `sdata/` for:
- **Arch Linux** (`sdata/dist-arch/`, primary)
- **Fedora** (`sdata/dist-fedora/`)
- **Gentoo** (`sdata/dist-gentoo/`)
- **Nix** (`sdata/dist-nix/`)

### What `./setup install` Runs

1. **Greeting (`0.greeting.sh`):** detects your distro and asks whether to confirm every command.
2. **Dependencies (`1.deps-router.sh`):** installs required packages for your distro.
3. **System setups (`2.setups.sh`):** configures services, groups, and permissions.
4. **Dotfiles (`3.files.sh`):** backs up conflicting files to `~/ii-original-dots-backup`, copies `dots/.config/`, `dots/.local/bin/wifi-hotspot`, and fonts.
5. **Hyprland plugins (`4.plugins.sh`):** optionally builds and installs `hypr-window-rotate` (`Super + O` / `Super + Shift + O`) and `hypr-appguard` (`Super + U`). Non-fatal if skipped; retry later with `./setup install-plugins`.

> **Note:** Live Quickshell config is stored in `~/.config/logical-impulse/` and the Python virtual environment uses `$LOGICAL_IMPULSE_VIRTUAL_ENV` (defaulting to `~/.local/state/quickshell/.venv`).

### `./setup` Subcommands

| Command | Description |
| --- | --- |
| `./setup install` | Full (re)install (steps 0–4) |
| `./setup install-deps` | Step 1 only: install system dependencies |
| `./setup install-setups` | Step 2 only: configure system services and permissions |
| `./setup install-files` | Step 3 only: copy dotfiles into `~/.config` and `~/.local` |
| `./setup install-plugins` | Step 4 only: install optional Hyprland plugins |
| `./setup exp-update` | *(Experimental)* Sync changed files without a full reinstall |
| `./setup exp-merge` | *(Experimental)* Merge upstream changes using `git rebase` |
| `./setup resetfirstrun` | Reset first-run state so the first-run flow runs again |
| `./setup uninstall` | Interactive uninstaller |
| `./setup checkdeps` | *(Dev)* Check Arch/AUR package availability |
| `./setup help` | Show all available subcommands (`./setup <subcommand> -h` for flags) |

### Common `./setup install` Flags

| Flag | Effect |
| --- | --- |
| `-f`, `--force` | Skip confirmation prompts |
| `-F`, `--firstrun` | Act like it is the first run |
| `-c`, `--clean` | Remove `${REPO_ROOT}/cache` first |
| `-s`, `--skip-sysupdate` | Skip system upgrade (e.g. `sudo pacman -Syu`) |
| `--core` | Skip `plasmaintg`, Fish, fontconfig, and misc configs |
| `--skip-backup` | Do not back up conflicting files |
| `--skip-alldeps` / `--skip-allsetups` / `--skip-allfiles` | Skip a full install step |
| `--skip-hyprland` / `--skip-quickshell` / `--skip-fish` / `--skip-fontconfig` / `--skip-miscconf` | Skip a specific config target |
| `--exp-files` | Use the experimental YAML file-copy script (`3.files-exp.yaml`) |
| `--via-nix` | Experimental Nix/Home-manager dependency setup |

---

## 🔄 Update

### Update from Terminal

If `~/.cache/logical-impulse` already exists:

```bash
cd ~/.cache/logical-impulse
git stash && git pull && ./setup install
```

- `git stash` sets aside uncommitted local edits so `git pull` runs cleanly (`git stash pop` restores them afterward if needed).
- If dependencies did not change, you can update only config files with `./setup install-files`.

### Update from Settings

You can also update directly inside Quickshell: open **Settings** (`Super + I`) → **About** → **Dotfiles**, then click **Update dotfiles**. It runs `scripts/dotfiles/update_dotfiles.sh`, saves up to 5 backups under `~/.local/share/logical-impulse-updater/backups`, and provides **Backtrack** to roll back to a previous backup.

<div align="center">
  <img src="docs/assets/settings-update.png" alt="Settings About tab showing Dotfiles section with Files, Issues, Update dotfiles, and Backtrack buttons" width="720" />
  <br />
  <sub><b>Settings → About → Dotfiles</b> — One-click update and backup rollback inside Quickshell.</sub>
</div>

---

## 🗑️ Uninstall

> **Review the deletion list carefully.** The uninstaller warns that it is not fully tested and may not revert every change.

```bash
cd logical-impulse
./setup uninstall
```

For each deletion list (installed targets from the installer listfile and empty config/data directories), the prompt accepts:
- `v` — view the list (`less` or `cat`)
- `e` — edit the list in `$EDITOR` / `nano` / `vim` / `nvim` / `vi`
- `y` — delete every listed path
- `q` — quit without deleting

Paths outside `$HOME` trigger an extra per-path confirmation.

If something misbehaves, run `./diagnose` from the repository root to collect environment diagnostics (press `n` at the upload prompt unless you want to share `diagnose.result`).

---

## ⌨️ Keybinds

Press **`Super + /`** at any time to open the live **Cheatsheet → Keybinds** view.

### Shell & Overlays

| Keybind | Action |
| --- | --- |
| `Super` | Toggle app launcher / search |
| `Super + Tab` | Toggle workspace overview |
| `Super + ,` | Toggle full workspace overview |
| `Super + A` / `Super + N` | Toggle left / right sidebar |
| `Super + /` | Toggle cheatsheet (Keybinds / Commands / Timetable) |
| `Super + J` | Toggle bar |
| `Super + G` | Toggle widget overlay |
| `Super + M` | Toggle media controls |
| `Super + K` | Toggle on-screen keyboard |
| `Ctrl + Alt + Delete` | Toggle session menu |
| `Ctrl + Super + T` | Open wallpaper selector |
| `Ctrl + Super + Alt + T` | Random wallpaper |
| `Ctrl + Super + Shift + D` | Toggle light / dark mode |
| `Ctrl + Super + R` | Restart Quickshell widgets |
| `Ctrl + Super + P` | Cycle panel family |

### Windows, Workspaces & Apps

| Keybind | Action |
| --- | --- |
| `Super + Return` / `T` | Terminal |
| `Super + E` / `W` / `C` | File manager / Browser / Code editor |
| `Super + Q` | Close focused window |
| `Super + D` / `F` | Maximize / Fullscreen |
| `Super + Alt + Space` | Toggle float / tile |
| `Super + P` | Pin window |
| `Super + 1–0` | Focus workspace 1–10 |
| `Super + Alt + 1–0` | Move window to workspace 1–10 |
| `Super + S` / `Super + Alt + S` | Toggle scratchpad / send focused window to scratchpad |
| `Super + L` / `Super + Shift + L` | Lock screen / Suspend |

### Utilities

| Keybind | Action |
| --- | --- |
| `Super + V` | Clipboard history |
| `Super + .` | Emoji picker |
| `Super + Shift + S` | Region screenshot (snip) |
| `Print` / `Ctrl + Print` | Fullscreen screenshot (clipboard / clipboard + file) |
| `Super + Shift + R` / `Super + Shift + Alt + R` | Record region / fullscreen with sound |
| `Super + Shift + X` / `T` / `Q` | OCR to clipboard / Translate screen / Scan QR code |
| `Super + Shift + C` | Color picker (`#RRGGBB` → clipboard) |

---

## 📁 Repository Structure

```text
logical-impulse/
├── setup                          # Main installer entrypoint
├── diagnose                       # Environment diagnostic script
├── docs/assets/                   # README screenshots & showcase media
├── sdata/                         # Distro dependency scripts (Arch, Fedora, Gentoo, Nix)
│   └── subcmd-install/            # Install steps (deps, setups, file copying)
└── dots/
    ├── .config/
    │   ├── hypr/                  # Hyprland Lua configuration
    │   │   ├── hyprland/          # Core Hyprland modules (env, execs, general, keybinds, rules)
    │   │   └── custom/            # Clean user-override placeholders (except general.lua)
    │   ├── quickshell/ii/         # Customized Quickshell shell
    │   │   ├── assets/            # Icons (including logical-impulse.svg) & images
    │   │   ├── modules/ii/        # Bar, Dynamic Island, Learning Paths, Cheatsheet, Sidebars, etc.
    │   │   ├── modules/settings/  # Settings pages (including About → Dotfiles)
    │   │   ├── scripts/           # learningpaths.py, google/gsync.py, setup-guide.html, etc.
    │   │   └── services/          # GoogleSync, HotspotService, wallpaper & system services
    │   ├── kitty/                 # Kitty config (includes Ctrl+Backspace word delete)
    │   ├── matugen/               # Dynamic Material You color templates
    │   ├── fish/, zshrc.d/        # Shell configuration
    │   └── ...                    # foot, fuzzel, mpv, starship, wlogout, Kvantum, etc.
    └── .local/
        ├── bin/wifi-hotspot       # Wi-Fi hotspot helper script
        └── share/icons/           # Application & logical-impulse.svg icons
```

---

## 🛠 Customization

All personal Hyprland overrides belong in `~/.config/hypr/custom/` so the base repo stays clean and shareable:

| File | Purpose |
| --- | --- |
| `env.lua` | Environment variables *(empty placeholder)* |
| `execs.lua` | Startup commands *(empty placeholder)* |
| `general.lua` | General layout & input tweaks |
| `keybinds.lua` | Personal keybindings *(empty placeholder)* |
| `rules.lua` | Window and layer rules *(empty placeholder)* |
| `variables.lua` | Custom variables *(empty placeholder)* |

### Google Sync Setup (Optional)

1. Open the local HTML guide shipped with the repo:
   ```bash
   ~/.config/quickshell/ii/scripts/google/open-guide.sh
   ```
2. Provide your own OAuth `credentials.json` — the sync script copies it safely into `~/.local/state/google/credentials.json` (never committed to git).

---

## 🙏 Credits

- Upstream base: [end-4/dots-hyprland](https://github.com/end-4/dots-hyprland)
- Inspiration & features adapted from:
  - [duxlabs-dev/dux-shell](https://github.com/duxlabs-dev/dux-shell)
  - [XephyLon/immaterial-impulse](https://github.com/XephyLon/immaterial-impulse)
  - [pctrade/end4-pC](https://github.com/pctrade/end4-pC)
- Compositor: [Hyprland](https://hyprland.org/)
- Shell framework: [Quickshell](https://quickshell.outfoxxed.me/)
- Theming: [Matugen](https://github.com/InioX/matugen)
- Showcase video music: **Japanese (Royalty Free Music) - "WINDING TIDES" by Kuukiko**

---

<div align="center">

If you find **logical-impulse** useful, consider giving it a ⭐ on GitHub or opening an [issue](https://github.com/Nitesh4546/logical-impulse/issues) with feedback!

Licensed under the [GPL-3.0 License](LICENSE).

</div>
