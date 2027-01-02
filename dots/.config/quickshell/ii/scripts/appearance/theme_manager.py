#!/usr/bin/env python3
"""Manage system & user-installed mouse cursor and app icon themes independently of KDE."""

from __future__ import annotations

import configparser
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tarfile
import tempfile
import zipfile
import zlib
from pathlib import Path

HOME = Path.home()
SYSTEM_ICONS_DIR = Path("/usr/share/icons")
USER_ICONS_DIR = HOME / ".local" / "share" / "icons"
PREVIEW_CACHE_DIR = HOME / ".cache" / "quickshell" / "theme_previews"

SKIP_ICON_THEMES = {
    "default",
    "hicolor",
    "locolor",
    "pixmaps",
    "AdwaitaLegacy",
    "breeze_cursors",
    "Breeze_Light",
    "Bibata-Modern-Classic",
}

ICON_PREVIEW_CANDIDATES = [
    "folder",
    "system-file-manager",
    "org.kde.dolphin",
    "preferences-system",
    "applications-system",
    "preferences-desktop-theme",
    "utilities-terminal",
    "user-home",
    "firefox",
    "text-x-generic",
    "document-open",
    "application-x-executable",
]


def _write_png_rgba(path: Path, width: int, height: int, rgba_bytes: bytes) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw_rows = bytearray()
    stride = width * 4
    for y in range(height):
        raw_rows.append(0)
        raw_rows.extend(rgba_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw_rows), 6)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def _extract_xcursor_preview(cursor_file: Path, out_png: Path, target_size: int = 48) -> bool:
    try:
        data = cursor_file.read_bytes()
        if len(data) < 16 or data[:4] != b"Xcur":
            return False
        header_len, _version, ntoc = struct.unpack_from("<III", data, 4)
        offset = header_len
        images = []
        for _ in range(ntoc):
            if offset + 12 > len(data):
                break
            chunk_type, subtype, pos = struct.unpack_from("<III", data, offset)
            offset += 12
            if chunk_type == 0xFFFD0002:  # XCURSOR_IMAGE_TYPE
                images.append((subtype, pos))
        if not images:
            return False
        # Pick nominal size closest to target_size (preferring >= 24)
        images.sort(key=lambda item: (abs(item[0] - target_size), -item[0]))
        _, pos = images[0]
        if pos + 36 > len(data):
            return False
        _h, _t, _st, _v, width, height, _xhot, _yhot, _delay = struct.unpack_from("<IIIIIIIII", data, pos)
        pixel_start = pos + 36
        pixel_count = width * height
        if width <= 0 or height <= 0 or pixel_start + pixel_count * 4 > len(data):
            return False
        # Xcursor stores premultiplied ARGB little-endian (B, G, R, A)
        rgba = bytearray(pixel_count * 4)
        for i in range(pixel_count):
            b, g, r, a = struct.unpack_from("<BBBB", data, pixel_start + i * 4)
            if a > 0 and a < 255:
                r = min(255, (r * 255) // a)
                g = min(255, (g * 255) // a)
                b = min(255, (b * 255) // a)
            idx = i * 4
            rgba[idx] = r
            rgba[idx + 1] = g
            rgba[idx + 2] = b
            rgba[idx + 3] = a
        _write_png_rgba(out_png, width, height, bytes(rgba))
        return True
    except Exception:
        return False


def _get_cursor_preview(theme_dir: Path, theme_name: str) -> str:
    safe_name = re.sub(r"[^A-Za-z0-9._-]+", "_", theme_name)
    out_png = PREVIEW_CACHE_DIR / f"cursor_{safe_name}.png"
    cursors_dir = theme_dir / "cursors"
    if not cursors_dir.is_dir():
        return ""
    candidates = ["left_ptr", "default", "arrow", "top_left_arrow", "pointer"]
    cursor_file = None
    for cand in candidates:
        p = cursors_dir / cand
        if p.exists():
            cursor_file = p
            break
    if cursor_file is None:
        return ""
    try:
        if out_png.exists() and out_png.stat().st_mtime >= cursor_file.stat().st_mtime:
            return str(out_png)
    except Exception:
        pass
    if _extract_xcursor_preview(cursor_file, out_png):
        return str(out_png)
    return ""


def _read_index_theme(theme_dir: Path) -> tuple[str, list[str]]:
    index_file = theme_dir / "index.theme"
    if not index_file.is_file():
        return theme_dir.name, []
    try:
        text = index_file.read_text(encoding="utf-8", errors="ignore")
    except Exception:
        return theme_dir.name, []
    name = theme_dir.name
    dirs: list[str] = []
    in_section = False
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            in_section = line == "[Icon Theme]"
            continue
        if not in_section or "=" not in line:
            continue
        key, val = line.split("=", 1)
        key = key.strip()
        val = val.strip()
        if key == "Name" and val:
            name = val
        elif key == "Directories" and val:
            dirs = [d.strip() for d in val.split(",") if d.strip()]
    return name, dirs


def _get_icon_preview(theme_dir: Path, dirs: list[str]) -> str:
    # Prioritize places/apps dirs around 48-64px or scalable
    def dir_score(d: str) -> tuple[int, int]:
        dl = d.lower()
        cat_score = 0 if ("places" in dl or "apps" in dl or "categories" in dl) else 1
        if "scalable" in dl:
            size_score = 0
        elif "64" in dl or "48" in dl:
            size_score = 1
        elif "32" in dl or "24" in dl:
            size_score = 2
        else:
            size_score = 3
        return (cat_score, size_score)

    ordered = sorted(dirs, key=dir_score)
    for icon_name in ICON_PREVIEW_CANDIDATES:
        for d in ordered:
            base = theme_dir / d
            if not base.is_dir():
                continue
            for ext in (".svg", ".png"):
                cand = base / f"{icon_name}{ext}"
                if cand.is_file():
                    return str(cand)
    # Fallback: first svg/png found in preferred dirs
    for d in ordered[:10]:
        base = theme_dir / d
        if not base.is_dir():
            continue
        try:
            for entry in sorted(base.iterdir()):
                if entry.is_file() and entry.suffix.lower() in (".svg", ".png"):
                    return str(entry)
        except Exception:
            continue
    return ""


def _read_current_settings() -> dict:
    cursor_theme = ""
    cursor_size = 24
    icon_theme = ""

    # Read GTK-3.0 settings.ini if present
    gtk3 = HOME / ".config" / "gtk-3.0" / "settings.ini"
    if gtk3.is_file():
        cp = configparser.ConfigParser()
        try:
            cp.read(gtk3, encoding="utf-8")
            if cp.has_option("Settings", "gtk-cursor-theme-name"):
                cursor_theme = cp.get("Settings", "gtk-cursor-theme-name").strip()
            if cp.has_option("Settings", "gtk-cursor-theme-size"):
                cursor_size = int(cp.get("Settings", "gtk-cursor-theme-size").strip())
            if cp.has_option("Settings", "gtk-icon-theme-name"):
                icon_theme = cp.get("Settings", "gtk-icon-theme-name").strip()
        except Exception:
            pass

    # Fallback to kdeglobals / kcminputrc
    if not icon_theme:
        kdeglobals = HOME / ".config" / "kdeglobals"
        if kdeglobals.is_file():
            cp = configparser.ConfigParser(interpolation=None)
            try:
                cp.read(kdeglobals, encoding="utf-8")
                if cp.has_option("Icons", "Theme"):
                    icon_theme = cp.get("Icons", "Theme").strip()
            except Exception:
                pass

    if not cursor_theme:
        kcminput = HOME / ".config" / "kcminputrc"
        if kcminput.is_file():
            cp = configparser.ConfigParser(interpolation=None)
            try:
                cp.read(kcminput, encoding="utf-8")
                if cp.has_option("Mouse", "cursorTheme"):
                    cursor_theme = cp.get("Mouse", "cursorTheme").strip()
                if cp.has_option("Mouse", "cursorSize"):
                    cursor_size = int(cp.get("Mouse", "cursorSize").strip())
            except Exception:
                pass

    # Fallback to gsettings (GNOME/GTK)
    if not cursor_theme or not icon_theme:
        for key, target in (("cursor-theme", "cursor"), ("icon-theme", "icon")):
            if (target == "cursor" and cursor_theme) or (target == "icon" and icon_theme):
                continue
            try:
                res = subprocess.run(
                    ["gsettings", "get", "org.gnome.desktop.interface", key],
                    capture_output=True, text=True, timeout=2
                )
                if res.returncode == 0:
                    val = res.stdout.strip().strip("'\"")
                    if val:
                        if target == "cursor":
                            cursor_theme = val
                        else:
                            icon_theme = val
            except Exception:
                pass

    # Fallback to ~/.icons/default/index.theme and XCURSOR_THEME
    if not cursor_theme:
        default_idx = HOME / ".icons" / "default" / "index.theme"
        if default_idx.is_file():
            cp = configparser.ConfigParser(interpolation=None)
            try:
                cp.read(default_idx, encoding="utf-8")
                if cp.has_option("Icon Theme", "Inherits"):
                    cursor_theme = cp.get("Icon Theme", "Inherits").strip()
            except Exception:
                pass
    if not cursor_theme:
        cursor_theme = os.environ.get("XCURSOR_THEME", "").strip()

    return {
        "cursorTheme": cursor_theme,
        "cursorSize": max(16, min(64, cursor_size)),
        "iconTheme": icon_theme,
    }


def cmd_list() -> None:
    cursors: dict[str, dict] = {}
    icons: dict[str, dict] = {}

    # Scan system first, then user (user overrides system with same name)
    for base_dir, user_installed in ((SYSTEM_ICONS_DIR, False), (USER_ICONS_DIR, True)):
        if not base_dir.is_dir():
            continue
        try:
            entries = sorted(base_dir.iterdir(), key=lambda p: p.name.lower())
        except Exception:
            continue
        for entry in entries:
            if not entry.is_dir():
                continue
            name = entry.name
            if name == "default":
                continue
            display_name, dirs = _read_index_theme(entry)
            if (entry / "cursors").is_dir():
                cursors[name] = {
                    "name": name,
                    "displayName": display_name or name,
                    "path": str(entry),
                    "userInstalled": user_installed,
                    "previewPath": _get_cursor_preview(entry, name),
                }
            if dirs and name not in SKIP_ICON_THEMES:
                preview = _get_icon_preview(entry, dirs)
                if preview:
                    icons[name] = {
                        "name": name,
                        "displayName": display_name or name,
                        "path": str(entry),
                        "userInstalled": user_installed,
                        "previewPath": preview,
                    }

    result = {
        "cursors": sorted(cursors.values(), key=lambda x: x["displayName"].lower()),
        "icons": sorted(icons.values(), key=lambda x: x["displayName"].lower()),
        "current": _read_current_settings(),
    }
    print(json.dumps(result))


def _update_ini_file(path: Path, section: str, updates: dict[str, str], create: bool = True) -> None:
    if not path.exists() and not create:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    cp = configparser.ConfigParser(interpolation=None)
    cp.optionxform = str  # preserve exact key casing
    if path.exists():
        try:
            cp.read(path, encoding="utf-8")
        except Exception:
            pass
    if not cp.has_section(section):
        cp.add_section(section)
    for k, v in updates.items():
        cp.set(section, k, str(v))
    with path.open("w", encoding="utf-8") as f:
        cp.write(f, space_around_delimiters=False)


def _run_quiet(args: list[str]) -> None:
    try:
        subprocess.run(args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)
    except Exception:
        pass


def cmd_apply_cursor(theme: str, size_str: str) -> None:
    theme = theme.strip()
    if not theme:
        print(json.dumps({"ok": False, "error": "Empty cursor theme"}))
        return
    try:
        size = max(16, min(64, int(size_str)))
    except Exception:
        size = 24

    # 1. Hyprland live cursor
    _run_quiet(["hyprctl", "setcursor", theme, str(size)])

    # 2. GTK / GNOME gsettings
    _run_quiet(["gsettings", "set", "org.gnome.desktop.interface", "cursor-theme", theme])
    _run_quiet(["gsettings", "set", "org.gnome.desktop.interface", "cursor-size", str(size)])

    # 3. GTK 3 & 4 settings.ini
    gtk_updates = {
        "gtk-cursor-theme-name": theme,
        "gtk-cursor-theme-size": str(size),
    }
    _update_ini_file(HOME / ".config" / "gtk-3.0" / "settings.ini", "Settings", gtk_updates, create=True)
    _update_ini_file(HOME / ".config" / "gtk-4.0" / "settings.ini", "Settings", gtk_updates, create=True)

    # 4. ~/.icons/default/index.theme (X11/XWayland/fallback apps)
    _update_ini_file(HOME / ".icons" / "default" / "index.theme", "Icon Theme", {"Inherits": theme}, create=True)

    # 5. KDE kcminputrc override
    _update_ini_file(
        HOME / ".config" / "kcminputrc",
        "Mouse",
        {"cursorTheme": theme, "cursorSize": str(size)},
        create=True,
    )

    print(json.dumps({"ok": True, "cursorTheme": theme, "cursorSize": size}))


def cmd_apply_icon(theme: str) -> None:
    theme = theme.strip()
    if not theme:
        print(json.dumps({"ok": False, "error": "Empty icon theme"}))
        return

    # 1. GTK / GNOME gsettings
    _run_quiet(["gsettings", "set", "org.gnome.desktop.interface", "icon-theme", theme])

    # 2. GTK 3 & 4 settings.ini
    _update_ini_file(HOME / ".config" / "gtk-3.0" / "settings.ini", "Settings", {"gtk-icon-theme-name": theme}, create=True)
    _update_ini_file(HOME / ".config" / "gtk-4.0" / "settings.ini", "Settings", {"gtk-icon-theme-name": theme}, create=True)

    # 3. KDE kdeglobals override
    _update_ini_file(HOME / ".config" / "kdeglobals", "Icons", {"Theme": theme}, create=True)

    # 4. qt5ct / qt6ct if present
    _update_ini_file(HOME / ".config" / "qt5ct" / "qt5ct.conf", "Appearance", {"icon_theme": theme}, create=False)
    _update_ini_file(HOME / ".config" / "qt6ct" / "qt6ct.conf", "Appearance", {"icon_theme": theme}, create=False)

    print(json.dumps({"ok": True, "iconTheme": theme}))


def _safe_extract_tar(archive: Path, dest: Path) -> None:
    dest_resolved = dest.resolve()
    with tarfile.open(archive, "r:*") as tf:
        for member in tf.getmembers():
            target = (dest / member.name).resolve()
            if not str(target).startswith(str(dest_resolved)):
                raise ValueError(f"Unsafe path in archive: {member.name}")
        tf.extractall(dest)


def _safe_extract_zip(archive: Path, dest: Path) -> None:
    dest_resolved = dest.resolve()
    with zipfile.ZipFile(archive, "r") as zf:
        for info in zf.infolist():
            target = (dest / info.filename).resolve()
            if not str(target).startswith(str(dest_resolved)):
                raise ValueError(f"Unsafe path in archive: {info.filename}")
        zf.extractall(dest)


def _find_valid_themes(root: Path, kind: str) -> list[Path]:
    found: list[Path] = []
    for cur_root, dirs, files in os.walk(root):
        p = Path(cur_root)
        if kind == "cursor":
            if "cursors" in dirs and (p / "cursors").is_dir():
                found.append(p)
                dirs[:] = []  # don't descend inside a found theme
        else:
            if "index.theme" in files:
                _name, idx_dirs = _read_index_theme(p)
                if idx_dirs:
                    found.append(p)
                    dirs[:] = []
    return found


def cmd_import(kind: str, raw_path: str) -> None:
    if kind not in ("cursor", "icon"):
        print(json.dumps({"ok": False, "error": "Invalid theme kind"}))
        return
    src = Path(raw_path.strip()).expanduser()
    if not src.exists():
        print(json.dumps({"ok": False, "error": f"Path not found: {src}"}))
        return

    USER_ICONS_DIR.mkdir(parents=True, exist_ok=True)
    installed: list[str] = []

    with tempfile.TemporaryDirectory(prefix="qs_theme_import_") as tmp:
        tmp_path = Path(tmp)
        scan_root = tmp_path
        if src.is_dir():
            scan_root = src
        else:
            lower = src.name.lower()
            try:
                if lower.endswith(".zip"):
                    _safe_extract_zip(src, tmp_path)
                elif any(lower.endswith(ext) for ext in (".tar.gz", ".tgz", ".tar.xz", ".txz", ".tar.bz2", ".tbz2", ".tar")):
                    _safe_extract_tar(src, tmp_path)
                else:
                    print(json.dumps({"ok": False, "error": "Unsupported format. Use a folder, .zip, .tar.gz, .tar.xz, or .tar.bz2."}))
                    return
            except Exception as e:
                print(json.dumps({"ok": False, "error": f"Failed to extract archive: {e}"}))
                return

        themes = _find_valid_themes(scan_root, kind)
        if not themes:
            expected = "a 'cursors/' directory" if kind == "cursor" else "an 'index.theme' with icon directories"
            print(json.dumps({"ok": False, "error": f"No valid {kind} theme found (missing {expected})."}))
            return

        for theme_dir in themes:
            dest_name = theme_dir.name
            if not dest_name or dest_name in (".", ".."):
                continue
            dest = USER_ICONS_DIR / dest_name
            if dest.exists():
                shutil.rmtree(dest)
            shutil.copytree(theme_dir, dest, symlinks=True)
            installed.append(dest_name)

    print(json.dumps({"ok": len(installed) > 0, "installed": installed, "error": "" if installed else "Nothing installed"}))


def cmd_delete(theme_name: str) -> None:
    name = theme_name.strip()
    if not name or "/" in name or ".." in name:
        print(json.dumps({"ok": False, "error": "Invalid theme name"}))
        return
    base = USER_ICONS_DIR.resolve()
    target = (USER_ICONS_DIR / name).resolve()
    if target.parent != base or not target.exists():
        print(json.dumps({"ok": False, "error": "Theme is not a user-installed theme"}))
        return
    shutil.rmtree(target)
    print(json.dumps({"ok": True, "deleted": name}))


USER_FONTS_DIR = HOME / ".local" / "share" / "fonts"
FONT_EXTS = {".ttf", ".otf", ".ttc", ".otc", ".woff", ".woff2"}


def cmd_list_fonts() -> None:
    families: set[str] = set()
    try:
        proc = subprocess.run(
            ["fc-list", ":", "family"],
            capture_output=True,
            text=True,
            timeout=10,
        )
        for line in proc.stdout.splitlines():
            for part in line.split(","):
                name = part.strip()
                if name:
                    families.add(name)
    except Exception:
        pass
    print(json.dumps({"fonts": sorted(families, key=lambda s: s.lower())}))


def cmd_import_font(raw_path: str) -> None:
    src = Path(raw_path.strip()).expanduser()
    if not src.exists():
        print(json.dumps({"ok": False, "error": f"Path not found: {src}"}))
        return

    USER_FONTS_DIR.mkdir(parents=True, exist_ok=True)
    installed: list[str] = []

    with tempfile.TemporaryDirectory(prefix="qs_font_import_") as tmp:
        tmp_path = Path(tmp)
        scan_root = tmp_path
        if src.is_dir():
            scan_root = src
        elif src.suffix.lower() in FONT_EXTS:
            dest = USER_FONTS_DIR / src.name
            shutil.copy2(src, dest)
            installed.append(src.name)
            _run_quiet(["fc-cache", "-f"])
            print(json.dumps({"ok": True, "installed": installed, "error": ""}))
            return
        else:
            lower = src.name.lower()
            try:
                if lower.endswith(".zip"):
                    _safe_extract_zip(src, tmp_path)
                elif any(lower.endswith(ext) for ext in (".tar.gz", ".tgz", ".tar.xz", ".txz", ".tar.bz2", ".tbz2", ".tar")):
                    _safe_extract_tar(src, tmp_path)
                else:
                    print(json.dumps({"ok": False, "error": "Unsupported format. Use a font file (.ttf/.otf/.ttc), folder, .zip, or .tar.* archive."}))
                    return
            except Exception as e:
                print(json.dumps({"ok": False, "error": f"Failed to extract archive: {e}"}))
                return

        font_files = [
            p for p in scan_root.rglob("*")
            if p.is_file() and p.suffix.lower() in FONT_EXTS and "__MACOSX" not in p.parts
        ]
        if not font_files:
            print(json.dumps({"ok": False, "error": "No valid font files (.ttf, .otf, .ttc) found."}))
            return

        folder_name = re.sub(r"[^A-Za-z0-9._-]+", "_", src.stem).strip("_") or "imported"
        dest_dir = USER_FONTS_DIR / folder_name
        dest_dir.mkdir(parents=True, exist_ok=True)
        for fp in font_files:
            shutil.copy2(fp, dest_dir / fp.name)
            installed.append(fp.name)

    _run_quiet(["fc-cache", "-f"])
    print(json.dumps({"ok": len(installed) > 0, "installed": installed, "error": "" if installed else "Nothing installed"}))


def main() -> None:
    if len(sys.argv) < 2:
        print(json.dumps({"ok": False, "error": "Missing command"}))
        sys.exit(1)
    cmd = sys.argv[1]
    if cmd == "list":
        cmd_list()
    elif cmd == "list-fonts":
        cmd_list_fonts()
    elif cmd == "import-font" and len(sys.argv) >= 3:
        cmd_import_font(sys.argv[2])
    elif cmd == "apply-cursor" and len(sys.argv) >= 4:
        cmd_apply_cursor(sys.argv[2], sys.argv[3])
    elif cmd == "apply-icon" and len(sys.argv) >= 3:
        cmd_apply_icon(sys.argv[2])
    elif cmd == "import" and len(sys.argv) >= 4:
        cmd_import(sys.argv[2], sys.argv[3])
    elif cmd == "delete" and len(sys.argv) >= 3:
        cmd_delete(sys.argv[2])
    else:
        print(json.dumps({"ok": False, "error": f"Unknown or incomplete command: {cmd}"}))
        sys.exit(1)


if __name__ == "__main__":
    main()
