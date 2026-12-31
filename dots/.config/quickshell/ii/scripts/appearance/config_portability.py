#!/usr/bin/env python3
"""Privacy-safe export and import for logical-impulse config.json."""

from __future__ import annotations

import json
import os
import re
import shutil
import sys
import tempfile
from pathlib import Path
from typing import Any

CONFIG_PATH = Path.home() / ".config" / "logical-impulse" / "config.json"
BACKUP_PATH = Path.home() / ".config" / "logical-impulse" / "config.json.pre-import.bak"

# Top-level sections that are private or machine-specific and never exported/overwritten
EXCLUDED_TOP_LEVEL = {
    "appLock",
    "googleSync",
    "networking",
    "notes",
    "ai",
}

# Specific dotted paths excluded from export and preserved locally on import
EXCLUDED_PATHS = {
    "appearance.autoTheme.lightWallpaper",
    "appearance.autoTheme.darkWallpaper",
    "bar.island.dashboard.avatarPath",
    "bar.island.customGifPath",
    "search.engineBaseUrl",
}

# Sensitive key names matched case-insensitively anywhere in nested objects
SENSITIVE_KEY_RE = re.compile(
    r"(password|passwd|pinhash|pin_hash|^pin$|secret|token|api[_-]?key|credential|auth|email|account|cookie|session|private)",
    re.IGNORECASE,
)

# Common secret value prefixes stripped even if stored under an unexpected key
SECRET_VALUE_RE = re.compile(
    r"^(sk-[A-Za-z0-9_-]{12,}|ghp_[A-Za-z0-9]{12,}|gho_[A-Za-z0-9]{12,}|github_pat_[A-Za-z0-9_]{12,}|hf_[A-Za-z0-9]{12,}|AIza[A-Za-z0-9_-]{12,}|ya29\.[A-Za-z0-9_-]{12,})$"
)


def _is_sensitive_path(path: str, key: str) -> bool:
    if path in EXCLUDED_PATHS:
        return True
    if SENSITIVE_KEY_RE.search(key):
        return True
    return False


def sanitize_obj(obj: Any, prefix: str = "") -> Any:
    if isinstance(obj, dict):
        out: dict[str, Any] = {}
        for k, v in obj.items():
            full_path = f"{prefix}.{k}" if prefix else k
            if not prefix and k in EXCLUDED_TOP_LEVEL:
                continue
            if _is_sensitive_path(full_path, k):
                continue
            cleaned = sanitize_obj(v, full_path)
            if cleaned is not None:
                out[k] = cleaned
        return out
    if isinstance(obj, list):
        out_list = []
        for item in obj:
            cleaned = sanitize_obj(item, prefix)
            if cleaned is not None:
                out_list.append(cleaned)
        return out_list
    if isinstance(obj, str) and SECRET_VALUE_RE.match(obj.strip()):
        return None
    return obj


def deep_merge(base: dict[str, Any], incoming: dict[str, Any], prefix: str = "") -> dict[str, Any]:
    result = dict(base)
    for k, v in incoming.items():
        full_path = f"{prefix}.{k}" if prefix else k
        if not prefix and k in EXCLUDED_TOP_LEVEL:
            continue
        if _is_sensitive_path(full_path, k):
            continue
        if isinstance(v, dict) and isinstance(result.get(k), dict):
            result[k] = deep_merge(result[k], v, full_path)
        else:
            result[k] = v
    return result


def cmd_export(raw_dest: str) -> None:
    if not CONFIG_PATH.is_file():
        print(json.dumps({"ok": False, "error": f"Config file not found: {CONFIG_PATH}"}))
        return
    dest = Path(raw_dest.strip()).expanduser()
    if dest.suffix.lower() != ".json":
        dest = dest.with_suffix(".json")
    try:
        data = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))
        sanitized = sanitize_obj(data)
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_text(json.dumps(sanitized, indent=2) + "\n", encoding="utf-8")
        print(json.dumps({"ok": True, "path": str(dest), "sections": len(sanitized)}))
    except Exception as e:
        print(json.dumps({"ok": False, "error": str(e)}))


def cmd_import(raw_src: str) -> None:
    src = Path(raw_src.strip()).expanduser()
    if not src.is_file():
        print(json.dumps({"ok": False, "error": f"File not found: {src}"}))
        return
    try:
        incoming_raw = json.loads(src.read_text(encoding="utf-8"))
        if not isinstance(incoming_raw, dict):
            print(json.dumps({"ok": False, "error": "Invalid config file (expected a JSON object)."}))
            return
        sanitized_incoming = sanitize_obj(incoming_raw)
        if not sanitized_incoming:
            print(json.dumps({"ok": False, "error": "No shareable settings found in the selected file."}))
            return

        current: dict[str, Any] = {}
        if CONFIG_PATH.is_file():
            shutil.copy2(CONFIG_PATH, BACKUP_PATH)
            current = json.loads(CONFIG_PATH.read_text(encoding="utf-8"))

        merged = deep_merge(current, sanitized_incoming)
        CONFIG_PATH.parent.mkdir(parents=True, exist_ok=True)
        fd, tmp_name = tempfile.mkstemp(prefix="config_import_", suffix=".json", dir=str(CONFIG_PATH.parent))
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                json.dump(merged, f, indent=4)
                f.write("\n")
            os.replace(tmp_name, CONFIG_PATH)
        finally:
            if os.path.exists(tmp_name):
                os.unlink(tmp_name)

        print(json.dumps({
            "ok": True,
            "sections": len(sanitized_incoming),
            "backup": str(BACKUP_PATH) if BACKUP_PATH.exists() else "",
        }))
    except json.JSONDecodeError as e:
        print(json.dumps({"ok": False, "error": f"Invalid JSON: {e}"}))
    except Exception as e:
        print(json.dumps({"ok": False, "error": str(e)}))


def main() -> None:
    if len(sys.argv) < 3:
        print(json.dumps({"ok": False, "error": "Usage: config_portability.py <export|import> <path>"}))
        sys.exit(1)
    cmd = sys.argv[1]
    path = sys.argv[2]
    if cmd == "export":
        cmd_export(path)
    elif cmd == "import":
        cmd_import(path)
    else:
        print(json.dumps({"ok": False, "error": f"Unknown command: {cmd}"}))
        sys.exit(1)


if __name__ == "__main__":
    main()
