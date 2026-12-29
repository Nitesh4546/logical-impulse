#!/usr/bin/env python3
"""
Learning Paths manager and local static-app + progress-API server.
Uses Python 3 standard library only.
"""

from __future__ import annotations

import argparse
import functools
import http.client
import http.server
import json
import mimetypes
import os
import posixpath
import re
import shutil
import signal
import socket
import stat
import subprocess
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile
from datetime import date, datetime, timedelta
from pathlib import Path

BASE_DIR = Path.home() / ".local" / "share" / "learningpaths"
PATHS_DIR = BASE_DIR / "paths"
REGISTRY_PATH = BASE_DIR / "registry.json"
ACTIVITY_PATH = BASE_DIR / "activity.json"
PIDS_DIR = BASE_DIR / "pids"
TMP_DIR = BASE_DIR / "tmp"
APPLICATIONS_DIR = Path.home() / ".local" / "share" / "applications"

ID_PATTERN = re.compile(r"^[a-z0-9-]+$")
PORT_MIN = 8800
PORT_MAX = 8899
MAX_UNCOMPRESSED_BYTES = 100 * 1024 * 1024  # 100 MB
MAX_FILE_COUNT = 2000
MAX_API_BODY_BYTES = 1024 * 1024  # 1 MB


def ensure_dirs() -> None:
    BASE_DIR.mkdir(parents=True, exist_ok=True)
    PATHS_DIR.mkdir(parents=True, exist_ok=True)
    PIDS_DIR.mkdir(parents=True, exist_ok=True)
    TMP_DIR.mkdir(parents=True, exist_ok=True)
    APPLICATIONS_DIR.mkdir(parents=True, exist_ok=True)


def atomic_write_bytes(target: Path, data: bytes) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{target.name}.", dir=str(target.parent))
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(data)
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp_name, target)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def atomic_write_json(target: Path, obj: object) -> None:
    payload = (json.dumps(obj, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    atomic_write_bytes(target, payload)


def read_json(target: Path, default: object) -> object:
    if not target.exists():
        return default
    try:
        with target.open("r", encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return default


def load_registry() -> dict:
    data = read_json(REGISTRY_PATH, {"paths": {}})
    if not isinstance(data, dict) or not isinstance(data.get("paths"), dict):
        return {"paths": {}}
    return data


def save_registry(registry: dict) -> None:
    atomic_write_json(REGISTRY_PATH, registry)


def load_activity() -> dict:
    data = read_json(ACTIVITY_PATH, {"days": {}})
    if not isinstance(data, dict) or not isinstance(data.get("days"), dict):
        return {"days": {}}
    return data


def record_activity(units: int = 1) -> None:
    if units <= 0:
        return
    data = load_activity()
    today_key = date.today().isoformat()
    cur = int(data["days"].get(today_key, 0) or 0)
    data["days"][today_key] = cur + units
    atomic_write_json(ACTIVITY_PATH, data)


def compute_activity_stats() -> dict:
    data = load_activity()
    days_raw = data.get("days", {})
    days: dict[str, int] = {}
    for k, v in days_raw.items():
        try:
            iv = int(v)
            if iv > 0:
                days[str(k)] = iv
        except Exception:
            pass

    today = date.today()
    today_key = today.isoformat()
    today_count = days.get(today_key, 0)

    # Current streak: consecutive active days ending today (or yesterday if today has 0 yet)
    current_streak = 0
    cursor = today if today_count > 0 else (today - timedelta(days=1))
    while days.get(cursor.isoformat(), 0) > 0:
        current_streak += 1
        cursor -= timedelta(days=1)

    # Longest streak across all recorded dates
    longest_streak = 0
    if days:
        sorted_dates = sorted(date.fromisoformat(d) for d in days.keys())
        run = 0
        prev_d: date | None = None
        for d in sorted_dates:
            if prev_d is not None and (d - prev_d).days == 1:
                run += 1
            else:
                run = 1
            if run > longest_streak:
                longest_streak = run
            prev_d = d

    return {
        "days": days,
        "today": today_key,
        "todayCount": today_count,
        "currentStreak": current_streak,
        "longestStreak": longest_streak,
        "activeDaysTotal": len(days),
    }


def emit(ok: bool, message: str = "", **extra: object) -> None:
    out: dict[str, object] = {"ok": ok}
    if message:
        out["message"] = message
    out.update(extra)
    print(json.dumps(out, indent=2, ensure_ascii=False))


def fail(message: str, code: int = 1, **extra: object) -> None:
    emit(False, message=message, **extra)
    sys.exit(code)


def is_port_free(port: int) -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        try:
            s.bind(("127.0.0.1", port))
            return True
        except OSError:
            return False


def is_port_listening(port: int) -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.settimeout(0.25)
        try:
            s.connect(("127.0.0.1", port))
            return True
        except OSError:
            return False


def find_free_port(used_ports: set[int]) -> int | None:
    for port in range(PORT_MIN, PORT_MAX + 1):
        if port not in used_ports and is_port_free(port):
            return port
    for port in range(PORT_MIN, PORT_MAX + 1):
        if is_port_free(port):
            return port
    return None


def unit_name(path_id: str) -> str:
    return f"learningpath-{path_id}"


def pid_file_path(path_id: str) -> Path:
    return PIDS_DIR / f"{path_id}.pid"


def is_systemd_unit_active(path_id: str) -> bool:
    if not shutil.which("systemctl"):
        return False
    res = subprocess.run(
        ["systemctl", "--user", "is-active", "--quiet", f"{unit_name(path_id)}.service"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=False,
    )
    return res.returncode == 0


def is_pid_running(path_id: str) -> bool:
    pf = pid_file_path(path_id)
    if not pf.exists():
        return False
    try:
        pid = int(pf.read_text(encoding="utf-8").strip())
        os.kill(pid, 0)
        return True
    except Exception:
        try:
            pf.unlink(missing_ok=True)
        except OSError:
            pass
        return False


def is_server_running(path_id: str, port: int | None = None) -> bool:
    if is_systemd_unit_active(path_id) or is_pid_running(path_id):
        return True
    if port is not None and is_port_listening(port):
        return True
    return False


def stop_server(path_id: str) -> bool:
    stopped = False
    if shutil.which("systemctl") and is_systemd_unit_active(path_id):
        subprocess.run(
            ["systemctl", "--user", "stop", f"{unit_name(path_id)}.service"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=False,
        )
        stopped = True
    pf = pid_file_path(path_id)
    if pf.exists():
        try:
            pid = int(pf.read_text(encoding="utf-8").strip())
            os.kill(pid, signal.SIGTERM)
            for _ in range(20):
                try:
                    os.kill(pid, 0)
                    time.sleep(0.05)
                except OSError:
                    break
            stopped = True
        except Exception:
            pass
        try:
            pf.unlink(missing_ok=True)
        except OSError:
            pass
    return stopped


def safe_rel_member(name: str) -> Path | None:
    if not name or "\x00" in name:
        return None
    if name.startswith("/") or name.startswith("\\"):
        return None
    if re.match(r"^[A-Za-z]:", name):
        return None
    norm = posixpath.normpath(name.replace("\\", "/"))
    if norm in ("", "."):
        return Path(".")
    parts = norm.split("/")
    if any(part in ("..", "") for part in parts):
        return None
    return Path(*parts)


def desktop_file_path(path_id: str) -> Path:
    return APPLICATIONS_DIR / f"learningpath-{path_id}.desktop"


def write_desktop_entry(path_id: str, manifest: dict, app_dir: Path) -> Path:
    script_abs = str(Path(__file__).resolve())
    name = str(manifest.get("name", path_id)).replace("\n", " ").strip() or path_id
    icon_rel = str(manifest.get("icon", "") or "").strip()
    icon_value = "applications-education"
    if icon_rel:
        rel = safe_rel_member(icon_rel)
        if rel is not None:
            candidate = (app_dir / rel).resolve()
            try:
                candidate.relative_to(app_dir.resolve())
                if candidate.is_file():
                    icon_value = str(candidate)
            except ValueError:
                pass

    content = (
        "[Desktop Entry]\n"
        "Type=Application\n"
        f"Name={name}\n"
        f"Comment=Learning Path: {name}\n"
        f"Exec=python3 {script_abs} launch {path_id}\n"
        f"Icon={icon_value}\n"
        "Terminal=false\n"
        "Categories=Education;\n"
    )
    df = desktop_file_path(path_id)
    atomic_write_bytes(df, content.encode("utf-8"))
    if shutil.which("update-desktop-database"):
        subprocess.run(
            ["update-desktop-database", str(APPLICATIONS_DIR)],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=False,
        )
    return df


def cmd_import(zip_arg: str) -> None:
    ensure_dirs()
    zip_path = Path(zip_arg).expanduser()
    if not zip_path.is_file():
        fail(f"Zip file not found: {zip_path}")

    try:
        zf_ctx = zipfile.ZipFile(zip_path, "r")
    except zipfile.BadZipFile:
        fail(f"Invalid zip archive: {zip_path}")

    with zf_ctx as zf:
        infos = zf.infolist()
        if len(infos) > MAX_FILE_COUNT:
            fail(f"Zip exceeds file count limit ({len(infos)} > {MAX_FILE_COUNT})")

        manifest_info = None
        total_declared = 0
        for info in infos:
            mode = info.external_attr >> 16
            if stat.S_ISLNK(mode):
                fail(f"Symlinks are not allowed in zip: {info.filename}")
            rel = safe_rel_member(info.filename)
            if rel is None:
                fail(f"Unsafe path in zip: {info.filename}")
            total_declared += max(0, info.file_size)
            if total_declared > MAX_UNCOMPRESSED_BYTES:
                fail("Zip exceeds 100 MB uncompressed size limit")
            if rel == Path("manifest.json") and not info.is_dir():
                manifest_info = info

        if manifest_info is None:
            fail("Zip root must contain manifest.json")

        try:
            manifest_raw = zf.read(manifest_info).decode("utf-8")
            manifest = json.loads(manifest_raw)
        except Exception as e:
            fail(f"Invalid manifest.json: {e}")

        if not isinstance(manifest, dict):
            fail("manifest.json must be a JSON object")

        path_id = str(manifest.get("id", "")).strip()
        if not ID_PATTERN.match(path_id):
            fail("manifest.json 'id' must match ^[a-z0-9-]+$")

        name = str(manifest.get("name", "")).strip()
        if not name:
            fail("manifest.json must include a non-empty 'name'")

        entry = str(manifest.get("entry", "index.html")).strip()
        app_type = str(manifest.get("type", "static")).strip().lower()
        if app_type not in ("static", "dynamic"):
            fail("manifest.json 'type' must be 'static' or 'dynamic'")
        start_cmd = str(manifest.get("start", "")).strip()
        if app_type == "dynamic" and not start_cmd:
            fail("manifest.json with type 'dynamic' must include a 'start' command")

        entry_rel = safe_rel_member(entry)
        if app_type == "static" and (not entry or entry_rel is None or entry_rel == Path(".")):
            fail("manifest.json 'entry' must be a valid relative file path")

        tmp_extract = Path(tempfile.mkdtemp(prefix=f"import-{path_id}-", dir=str(TMP_DIR)))
        try:
            tmp_app = tmp_extract / "app"
            tmp_app.mkdir(parents=True, exist_ok=True)
            tmp_app_resolved = tmp_app.resolve()

            actual_bytes = 0
            for info in infos:
                rel = safe_rel_member(info.filename)
                if rel is None or rel == Path("."):
                    continue
                dest = (tmp_app / rel).resolve()
                try:
                    dest.relative_to(tmp_app_resolved)
                except ValueError:
                    fail(f"Path escapes target directory: {info.filename}")

                if info.is_dir():
                    dest.mkdir(parents=True, exist_ok=True)
                    continue

                dest.parent.mkdir(parents=True, exist_ok=True)
                with zf.open(info, "r") as src, dest.open("wb") as dst:
                    while True:
                        chunk = src.read(65536)
                        if not chunk:
                            break
                        actual_bytes += len(chunk)
                        if actual_bytes > MAX_UNCOMPRESSED_BYTES:
                            fail("Zip exceeds 100 MB uncompressed size limit during extraction")
                        dst.write(chunk)

            if app_type == "static":
                entry_file = (tmp_app / entry_rel).resolve()
                if not entry_file.is_file():
                    fail(f"Entry file '{entry}' not found in zip")

            target_root = PATHS_DIR / path_id
            target_root.mkdir(parents=True, exist_ok=True)
            target_app = target_root / "app"

            # Atomically swap app/ while preserving state.json and summary.json
            old_backup = None
            if target_app.exists():
                old_backup = target_root / f".app.old.{os.getpid()}"
                if old_backup.exists():
                    shutil.rmtree(old_backup)
                os.replace(target_app, old_backup)
            try:
                os.replace(tmp_app, target_app)
            except Exception:
                if old_backup and old_backup.exists() and not target_app.exists():
                    os.replace(old_backup, target_app)
                raise
            if old_backup and old_backup.exists():
                shutil.rmtree(old_backup, ignore_errors=True)

            atomic_write_json(target_root / "manifest.json", manifest)

            data_dir = target_root / "data"
            data_dir.mkdir(parents=True, exist_ok=True)

            if app_type == "dynamic":
                env = os.environ.copy()
                env["DATA_DIR"] = str(data_dir)
                manifest_env = manifest.get("env")
                if isinstance(manifest_env, dict):
                    for ek, ev in manifest_env.items():
                        env[str(ek)] = str(ev).replace("{data}", str(data_dir))
                for step_key in ("install", "build"):
                    step_cmd = str(manifest.get(step_key, "") or "").strip()
                    if step_cmd:
                        res = subprocess.run(
                            ["bash", "-c", step_cmd],
                            cwd=str(target_app),
                            env=env,
                            capture_output=True,
                            text=True,
                            check=False,
                        )
                        if res.returncode != 0:
                            err_detail = (res.stderr or res.stdout or "").strip()
                            fail(f"Dynamic '{step_key}' step failed: {err_detail[-400:]}")

            state_file = target_root / "state.json"
            if not state_file.exists():
                atomic_write_json(state_file, {})

            summary_file = target_root / "summary.json"
            if not summary_file.exists():
                atomic_write_json(
                    summary_file,
                    {"percent": 0, "completed": 0, "total": 0, "next": ""},
                )
        finally:
            shutil.rmtree(tmp_extract, ignore_errors=True)

    registry = load_registry()
    existing = registry["paths"].get(path_id)
    used_ports = {
        int(v["port"])
        for k, v in registry["paths"].items()
        if k != path_id and isinstance(v, dict) and isinstance(v.get("port"), int)
    }

    if isinstance(existing, dict) and isinstance(existing.get("port"), int):
        port = int(existing["port"])
    else:
        port = find_free_port(used_ports)
        if port is None:
            fail(f"No free ports available in range {PORT_MIN}-{PORT_MAX}")

    df = write_desktop_entry(path_id, manifest, PATHS_DIR / path_id / "app")

    registry["paths"][path_id] = {
        "id": path_id,
        "name": name,
        "type": app_type,
        "entry": entry if app_type == "static" else "/",
        "icon": manifest.get("icon", ""),
        "version": manifest.get("version", 1),
        "port": port,
        "desktop_file": str(df),
        "updated_at": int(time.time()),
    }
    save_registry(registry)

    emit(
        True,
        message=f"Imported learning path '{name}' ({path_id})",
        id=path_id,
        port=port,
        updated=existing is not None,
    )


def build_path_status(path_id: str, meta: dict) -> dict:
    target_root = PATHS_DIR / path_id
    summary = read_json(
        target_root / "summary.json",
        {"percent": 0, "completed": 0, "total": 0, "next": ""},
    )
    manifest = read_json(target_root / "manifest.json", meta)
    port = int(meta.get("port", 0))
    running = is_server_running(path_id, port if port > 0 else None)

    icon_path = ""
    icon_rel = str(manifest.get("icon", "") or "").strip() if isinstance(manifest, dict) else ""
    if icon_rel:
        rel = safe_rel_member(icon_rel)
        if rel is not None:
            app_dir = (target_root / "app").resolve()
            cand = (app_dir / rel).resolve()
            try:
                cand.relative_to(app_dir)
                if cand.is_file():
                    icon_path = str(cand)
            except ValueError:
                pass

    return {
        "id": path_id,
        "name": meta.get("name", path_id),
        "entry": meta.get("entry", "index.html"),
        "version": meta.get("version", 1),
        "port": port,
        "url": f"http://127.0.0.1:{port}/{meta.get('entry', 'index.html').lstrip('/')}",
        "running": running,
        "iconPath": icon_path,
        "storagePath": str(target_root),
        "summary": summary,
    }


def cmd_list() -> None:
    ensure_dirs()
    registry = load_registry()
    items = [build_path_status(pid, meta) for pid, meta in registry["paths"].items()]
    items.sort(key=lambda x: x["name"].lower())
    emit(True, paths=items, registry=registry["paths"], activity=compute_activity_stats())


def cmd_status() -> None:
    ensure_dirs()
    registry = load_registry()
    statuses = {}
    for pid, meta in registry["paths"].items():
        statuses[pid] = build_path_status(pid, meta)
    emit(True, paths=statuses, activity=compute_activity_stats())


def start_server_process(path_id: str, port: int) -> None:
    script_abs = str(Path(__file__).resolve())
    cmd = [sys.executable, script_abs, "serve", path_id, "--port", str(port)]

    if shutil.which("systemd-run") and shutil.which("systemctl"):
        # Clean up any failed unit of the same name first
        subprocess.run(
            ["systemctl", "--user", "reset-failed", f"{unit_name(path_id)}.service"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=False,
        )
        res = subprocess.run(
            [
                "systemd-run",
                "--user",
                f"--unit={unit_name(path_id)}",
                "--collect",
                "--property=Restart=no",
                *cmd,
            ],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
            text=True,
            check=False,
        )
        if res.returncode == 0:
            return

    # Fallback: detached subprocess with PID file
    proc = subprocess.Popen(
        cmd,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        stdin=subprocess.DEVNULL,
        start_new_session=True,
        close_fds=True,
    )
    atomic_write_bytes(pid_file_path(path_id), f"{proc.pid}\n".encode("utf-8"))


def open_browser(url: str) -> str:
    firefox = shutil.which("firefox")
    if firefox:
        subprocess.Popen(
            [firefox, "--new-window", url],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            stdin=subprocess.DEVNULL,
            start_new_session=True,
            close_fds=True,
        )
        return "firefox"
    xdg = shutil.which("xdg-open")
    if xdg:
        subprocess.Popen(
            [xdg, url],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            stdin=subprocess.DEVNULL,
            start_new_session=True,
            close_fds=True,
        )
        return "xdg-open"
    fail("No supported browser or xdg-open found")
    return ""


def cmd_launch(path_id: str, no_open: bool = False) -> None:
    ensure_dirs()
    registry = load_registry()
    meta = registry["paths"].get(path_id)
    if not meta:
        fail(f"Unknown learning path: {path_id}")

    app_dir = PATHS_DIR / path_id / "app"
    if not app_dir.is_dir():
        fail(f"App directory missing for '{path_id}'")

    port = int(meta.get("port", 0))
    if not is_server_running(path_id, port if port > 0 else None):
        if port < PORT_MIN or port > PORT_MAX or not is_port_free(port):
            used_ports = {
                int(v["port"])
                for k, v in registry["paths"].items()
                if k != path_id and isinstance(v, dict) and isinstance(v.get("port"), int)
            }
            new_port = find_free_port(used_ports)
            if new_port is None:
                fail(f"No free ports available in range {PORT_MIN}-{PORT_MAX}")
            port = new_port
            meta["port"] = port
            registry["paths"][path_id] = meta
            save_registry(registry)

        start_server_process(path_id, port)
        wait_secs = 15.0 if meta.get("type") == "dynamic" else 3.0
        deadline = time.monotonic() + wait_secs
        while time.monotonic() < deadline:
            if is_port_listening(port):
                break
            time.sleep(0.05)
        if not is_port_listening(port):
            fail(f"Server for '{path_id}' failed to listen on 127.0.0.1:{port}")

    entry = str(meta.get("entry", "index.html")).lstrip("/")
    url = f"http://127.0.0.1:{port}/{entry}"
    launcher = ""
    if not no_open:
        launcher = open_browser(url)

    emit(
        True,
        message=f"Launched '{meta.get('name', path_id)}'",
        id=path_id,
        port=port,
        url=url,
        launcher=launcher,
    )


def cmd_stop(path_id: str) -> None:
    ensure_dirs()
    registry = load_registry()
    if path_id not in registry["paths"]:
        fail(f"Unknown learning path: {path_id}")
    stopped = stop_server(path_id)
    emit(
        True,
        message=f"Stopped '{path_id}'" if stopped else f"'{path_id}' was not running",
        id=path_id,
        stopped=stopped,
    )


def cmd_remove(path_id: str) -> None:
    ensure_dirs()
    registry = load_registry()
    if path_id not in registry["paths"]:
        fail(f"Unknown learning path: {path_id}")

    stop_server(path_id)

    target_root = PATHS_DIR / path_id
    if target_root.exists():
        shutil.rmtree(target_root)

    df = desktop_file_path(path_id)
    if df.exists():
        df.unlink()
        if shutil.which("update-desktop-database"):
            subprocess.run(
                ["update-desktop-database", str(APPLICATIONS_DIR)],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                check=False,
            )

    del registry["paths"][path_id]
    save_registry(registry)

    emit(True, message=f"Removed learning path '{path_id}'", id=path_id)


def make_handler(path_root: Path, entry_rel: Path, backend_port: int | None = None):
    app_dir = (path_root / "app").resolve()
    state_file = path_root / "state.json"
    summary_file = path_root / "summary.json"
    entry_file = (app_dir / entry_rel).resolve()

    class LearningPathHandler(http.server.BaseHTTPRequestHandler):
        server_version = "LearningPathsHTTP/1.0"

        def log_message(self, format: str, *args: object) -> None:
            return

        def _send_json(self, status: int, obj: object) -> None:
            body = json.dumps(obj, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def _read_json_body(self) -> tuple[object | None, str | None]:
            try:
                length = int(self.headers.get("Content-Length", "0"))
            except ValueError:
                return None, "Invalid Content-Length"
            if length < 0 or length > MAX_API_BODY_BYTES:
                return None, "Request body exceeds 1 MB limit"
            raw = self.rfile.read(length)
            try:
                return json.loads(raw.decode("utf-8")), None
            except Exception as e:
                return None, f"Invalid JSON body: {e}"

        def _proxy_request(self, method: str) -> None:
            if backend_port is None:
                self.send_error(404, "Not Found")
                return
            try:
                length = int(self.headers.get("Content-Length", "0") or "0")
            except ValueError:
                length = 0
            body = self.rfile.read(length) if length > 0 else None

            fwd_headers = {}
            for k, v in self.headers.items():
                lk = k.lower()
                if lk in ("host", "connection", "content-length"):
                    continue
                fwd_headers[k] = v
            if body is not None:
                fwd_headers["Content-Length"] = str(len(body))

            conn = http.client.HTTPConnection("127.0.0.1", backend_port, timeout=30)
            try:
                conn.request(method, self.path, body=body, headers=fwd_headers)
                resp = conn.getresponse()
                resp_body = resp.read()
                self.send_response(resp.status, resp.reason)
                for k, v in resp.getheaders():
                    lk = k.lower()
                    if lk in ("transfer-encoding", "connection", "content-length"):
                        continue
                    self.send_header(k, v)
                self.send_header("Content-Length", str(len(resp_body)))
                self.end_headers()
                if method != "HEAD":
                    self.wfile.write(resp_body)
            except Exception as e:
                self._send_json(502, {"ok": False, "error": f"Backend error: {e}"})
            finally:
                conn.close()

        def do_GET(self) -> None:
            parsed = urllib.parse.urlsplit(self.path)
            req_path = parsed.path

            if req_path == "/api/state":
                self._send_json(200, read_json(state_file, {}))
                return
            if req_path == "/api/summary":
                if backend_port is not None:
                    try:
                        conn = http.client.HTTPConnection("127.0.0.1", backend_port, timeout=5)
                        conn.request("GET", req_path)
                        resp = conn.getresponse()
                        raw_body = resp.read()
                        conn.close()
                        if resp.status == 200:
                            try:
                                parsed_sum = json.loads(raw_body.decode("utf-8"))
                                prev_sum = read_json(summary_file, {})
                                if prev_sum != parsed_sum:
                                    atomic_write_json(summary_file, parsed_sum)
                                    record_activity(1)
                            except Exception:
                                pass
                            self.send_response(200)
                            self.send_header("Content-Type", "application/json; charset=utf-8")
                            self.send_header("Content-Length", str(len(raw_body)))
                            self.send_header("Cache-Control", "no-store")
                            self.end_headers()
                            self.wfile.write(raw_body)
                            return
                    except Exception:
                        pass
                self._send_json(
                    200,
                    read_json(
                        summary_file,
                        {"percent": 0, "completed": 0, "total": 0, "next": ""},
                    ),
                )
                return

            if backend_port is not None:
                self._proxy_request("GET")
                return

            rel_str = urllib.parse.unquote(req_path.lstrip("/"))
            if not rel_str:
                rel = entry_rel
            else:
                rel = safe_rel_member(rel_str)
            if rel is None:
                self.send_error(403, "Forbidden")
                return

            candidate = (app_dir / rel).resolve()
            try:
                candidate.relative_to(app_dir)
            except ValueError:
                self.send_error(403, "Forbidden")
                return

            if candidate.is_dir():
                candidate = (candidate / "index.html").resolve()
                try:
                    candidate.relative_to(app_dir)
                except ValueError:
                    self.send_error(403, "Forbidden")
                    return

            if not candidate.is_file() or candidate.is_symlink():
                # SPA fallback for extensionless client-side routes
                if not req_path.startswith("/api/") and "." not in Path(rel_str).name and entry_file.is_file():
                    candidate = entry_file
                else:
                    self.send_error(404, "Not Found")
                    return

            ctype, _ = mimetypes.guess_type(str(candidate))
            if not ctype:
                ctype = "application/octet-stream"
            data = candidate.read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def do_PUT(self) -> None:
            req_path = urllib.parse.urlsplit(self.path).path
            if req_path in ("/api/state", "/api/summary"):
                obj, err = self._read_json_body()
                if err is not None:
                    self._send_json(400, {"ok": False, "error": err})
                    return
                target = state_file if req_path == "/api/state" else summary_file
                prev = read_json(target, None)
                atomic_write_json(target, obj)
                if req_path == "/api/summary" and prev != obj:
                    record_activity(1)
                self._send_json(200, {"ok": True})
                return
            self._proxy_request("PUT")

        def do_POST(self) -> None:
            self._proxy_request("POST")

        def do_DELETE(self) -> None:
            self._proxy_request("DELETE")

        def do_PATCH(self) -> None:
            self._proxy_request("PATCH")

        def do_HEAD(self) -> None:
            self._proxy_request("HEAD")

        def do_OPTIONS(self) -> None:
            self._proxy_request("OPTIONS")

    return LearningPathHandler


class LocalHTTPServer(http.server.ThreadingHTTPServer):
    allow_reuse_address = True


def find_free_backend_port() -> int | None:
    for port in range(18800, 19000):
        if is_port_free(port):
            return port
    return None


def cmd_serve(path_id: str, port: int) -> None:
    target_root = PATHS_DIR / path_id
    app_dir = (target_root / "app").resolve()
    if not app_dir.is_dir():
        fail(f"App directory missing for '{path_id}'")

    manifest = read_json(target_root / "manifest.json", {})
    if not isinstance(manifest, dict):
        manifest = {}

    entry_rel = safe_rel_member(str(manifest.get("entry", "index.html")).strip() or "index.html") or Path("index.html")
    app_type = str(manifest.get("type", "static")).strip().lower()
    backend_port: int | None = None
    backend_proc: subprocess.Popen | None = None

    if app_type == "dynamic":
        start_cmd = str(manifest.get("start", "")).strip()
        if not start_cmd:
            fail(f"Dynamic app '{path_id}' is missing 'start' in manifest.json")
        backend_port = find_free_backend_port()
        if backend_port is None:
            fail("No free internal backend port available")
        data_dir = (target_root / "data").resolve()
        data_dir.mkdir(parents=True, exist_ok=True)
        rendered_cmd = start_cmd.replace("{port}", str(backend_port))
        env = os.environ.copy()
        env["HOST"] = "127.0.0.1"
        env["PORT"] = str(backend_port)
        env["DATA_DIR"] = str(data_dir)
        env["LEARNINGPATH_PORT"] = str(port)
        manifest_env = manifest.get("env")
        if isinstance(manifest_env, dict):
            for ek, ev in manifest_env.items():
                env[str(ek)] = str(ev).replace("{data}", str(data_dir))
        backend_proc = subprocess.Popen(
            ["bash", "-c", rendered_cmd],
            cwd=str(app_dir),
            env=env,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            stdin=subprocess.DEVNULL,
            start_new_session=True,
            close_fds=True,
        )
        deadline = time.monotonic() + 14.0
        while time.monotonic() < deadline:
            if backend_proc.poll() is not None:
                fail(f"Dynamic backend exited early for '{path_id}'")
            if is_port_listening(backend_port):
                break
            time.sleep(0.1)
        if not is_port_listening(backend_port):
            try:
                os.killpg(os.getpgid(backend_proc.pid), signal.SIGTERM)
            except Exception:
                pass
            fail(f"Dynamic backend for '{path_id}' failed to listen on 127.0.0.1:{backend_port}")

    handler_cls = make_handler(target_root, entry_rel, backend_port=backend_port)
    server = LocalHTTPServer(("127.0.0.1", port), handler_cls)

    def handle_sig(signum: int, frame: object) -> None:
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, handle_sig)
    signal.signal(signal.SIGINT, handle_sig)

    try:
        server.serve_forever()
    finally:
        server.server_close()
        if backend_proc is not None and backend_proc.poll() is None:
            try:
                os.killpg(os.getpgid(backend_proc.pid), signal.SIGTERM)
                backend_proc.wait(timeout=3)
            except Exception:
                try:
                    os.killpg(os.getpgid(backend_proc.pid), signal.SIGKILL)
                except Exception:
                    pass
        pid_file_path(path_id).unlink(missing_ok=True)


def main() -> None:
    parser = argparse.ArgumentParser(prog="learningpaths.py")
    sub = parser.add_subparsers(dest="command", required=True)

    p_import = sub.add_parser("import", help="Validate and import a learning path zip")
    p_import.add_argument("zip_path", help="Path to the .zip file")

    sub.add_parser("list", help="List registered learning paths as JSON")

    p_launch = sub.add_parser("launch", help="Start server and open the learning path")
    p_launch.add_argument("id", help="Learning path ID")
    p_launch.add_argument("--no-open", action="store_true", help="Start server without opening browser")

    p_stop = sub.add_parser("stop", help="Stop the learning path server")
    p_stop.add_argument("id", help="Learning path ID")

    p_remove = sub.add_parser("remove", help="Stop and delete a learning path")
    p_remove.add_argument("id", help="Learning path ID")

    sub.add_parser("status", help="Show running status, ports, and summaries")

    p_serve = sub.add_parser("serve", help="Run the HTTP server for a learning path")
    p_serve.add_argument("id", help="Learning path ID")
    p_serve.add_argument("--port", type=int, required=True, help="Port on 127.0.0.1")

    args = parser.parse_args()
    if args.command == "import":
        cmd_import(args.zip_path)
    elif args.command == "list":
        cmd_list()
    elif args.command == "launch":
        cmd_launch(args.id, no_open=args.no_open)
    elif args.command == "stop":
        cmd_stop(args.id)
    elif args.command == "remove":
        cmd_remove(args.id)
    elif args.command == "status":
        cmd_status()
    elif args.command == "serve":
        cmd_serve(args.id, args.port)


if __name__ == "__main__":
    main()
