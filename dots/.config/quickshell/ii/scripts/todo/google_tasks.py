#!/usr/bin/env -S /bin/sh -c "source \$(eval echo \${ILLOGICAL_IMPULSE_VIRTUAL_ENV:-~/.local/state/quickshell/.venv})/bin/activate&&exec python -E \"\$0\" \"\$@\""
"""
Google Tasks OAuth2 & CRUD/Sync helper for Quickshell Todo service.
Uses google-auth-oauthlib and google-api-python-client from $ILLOGICAL_IMPULSE_VIRTUAL_ENV.
"""

import argparse
import json
import os
import sys

from google.auth.transport.requests import Request
from google.oauth2.credentials import Credentials
from google_auth_oauthlib.flow import InstalledAppFlow
from googleapiclient.discovery import build
from googleapiclient.errors import HttpError

DEFAULT_CLIENT_SECRET = os.path.expanduser(
    "~/.local/state/google/credentials.json"
)
DEFAULT_TOKEN_PATH = os.path.expanduser(
    "~/.local/state/quickshell/user/google_tasks_token.json"
)
TASKS_SCOPE = "https://www.googleapis.com/auth/tasks"
SCOPES = [
    TASKS_SCOPE,
    "https://www.googleapis.com/auth/userinfo.email",
]


def load_client_config(path: str) -> dict:
    with open(path, "r", encoding="utf-8") as f:
        data = json.load(f)
    return data.get("installed") or data.get("web") or data


def load_token_raw(token_path: str) -> dict | None:
    if not os.path.exists(token_path):
        return None
    try:
        with open(token_path, "r", encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return None


def save_credentials(token_path: str, creds: Credentials, email: str = "") -> None:
    os.makedirs(os.path.dirname(token_path), exist_ok=True)
    data = json.loads(creds.to_json())
    if email:
        data["email"] = email
    with open(token_path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
    os.chmod(token_path, 0o600)


def get_credentials(client_secret_path: str, token_path: str) -> tuple[Credentials, str]:
    raw = load_token_raw(token_path)
    if not raw:
        raise RuntimeError("Google Tasks is not connected.")

    client_cfg = load_client_config(client_secret_path)
    info = dict(raw)
    if "token" not in info and "access_token" in info:
        info["token"] = info["access_token"]
    info.setdefault("client_id", client_cfg["client_id"])
    info.setdefault("client_secret", client_cfg["client_secret"])
    info.setdefault("token_uri", client_cfg.get("token_uri", "https://oauth2.googleapis.com/token"))
    info.setdefault("scopes", SCOPES)

    creds = Credentials.from_authorized_user_info(info, scopes=SCOPES)
    if not creds.valid:
        if creds.expired and creds.refresh_token:
            creds.refresh(Request())
            save_credentials(token_path, creds, raw.get("email", ""))
        else:
            raise RuntimeError("Google Tasks session expired; please reconnect.")
    return creds, raw.get("email", "")


def get_tasks_service(client_secret_path: str, token_path: str):
    creds, email = get_credentials(client_secret_path, token_path)
    service = build("tasks", "v1", credentials=creds, cache_discovery=False)
    return service, email


def cmd_status(args: argparse.Namespace) -> None:
    raw = load_token_raw(args.token_path)
    connected = bool(raw and (raw.get("refresh_token") or raw.get("token") or raw.get("access_token")))
    print(json.dumps({
        "ok": True,
        "connected": connected,
        "email": (raw or {}).get("email", ""),
    }))


def cmd_disconnect(args: argparse.Namespace) -> None:
    if os.path.exists(args.token_path):
        os.remove(args.token_path)
    print(json.dumps({"ok": True, "connected": False}))


def cmd_auth(args: argparse.Namespace) -> None:
    os.environ["OAUTHLIB_RELAX_TOKEN_SCOPE"] = "1"
    flow = InstalledAppFlow.from_client_secrets_file(args.client_secret, SCOPES)
    creds = flow.run_local_server(
        port=0,
        open_browser=True,
        timeout_seconds=180,
        access_type="offline",
        prompt="consent",
        success_message="Google Tasks connected! You can close this tab and return to Quickshell.",
    )
    if not creds.has_scopes([TASKS_SCOPE]):
        raise RuntimeError(
            "Google Tasks permission was not granted. Please check the Google Tasks box during sign-in."
        )

    email = ""
    try:
        oauth_svc = build("oauth2", "v2", credentials=creds, cache_discovery=False)
        info = oauth_svc.userinfo().get().execute()
        email = info.get("email") or ""
    except Exception:
        email = ""

    save_credentials(args.token_path, creds, email)
    print(json.dumps({"ok": True, "connected": True, "email": email}))


def extract_date_prefix(due_str: str) -> str:
    s = (due_str or "").strip()
    if len(s) >= 10 and s[4] == "-" and s[7] == "-":
        return s[:10]
    return ""


def local_task_to_google_payload(task: dict) -> dict:
    done = bool(task.get("done", False))
    payload: dict = {
        "title": (task.get("content") or "").strip() or "Untitled task",
        "status": "completed" if done else "needsAction",
    }
    if not done:
        payload["completed"] = None

    date_part = extract_date_prefix(str(task.get("due") or ""))
    payload["due"] = f"{date_part}T00:00:00.000Z" if date_part else None
    return payload


def google_task_to_local(g_task: dict, existing_local: dict | None = None) -> dict | None:
    if g_task.get("deleted"):
        return None
    title = (g_task.get("title") or "").strip()
    if not title:
        return None

    done = g_task.get("status") == "completed"
    g_due_date = extract_date_prefix(str(g_task.get("due") or ""))

    due = ""
    if g_due_date:
        if existing_local and extract_date_prefix(str(existing_local.get("due") or "")) == g_due_date:
            due = existing_local.get("due") or g_due_date
        else:
            due = g_due_date

    local_id = (existing_local.get("id") if existing_local else None) or f"gtask-{g_task['id']}"
    reminder = existing_local.get("reminder", -1) if existing_local else -1
    priority = existing_local.get("priority", 0) if existing_local else 0

    return {
        "id": local_id,
        "googleId": g_task["id"],
        "content": title,
        "done": done,
        "due": due,
        "reminder": reminder,
        "priority": priority,
    }


def cmd_create(args: argparse.Namespace) -> None:
    task = json.loads(sys.stdin.read())
    service, _ = get_tasks_service(args.client_secret, args.token_path)
    payload = local_task_to_google_payload(task)
    created = service.tasks().insert(tasklist="@default", body=payload).execute()
    print(json.dumps({"ok": True, "localId": task.get("id", ""), "googleId": created["id"]}))


def cmd_update(args: argparse.Namespace) -> None:
    task = json.loads(sys.stdin.read())
    google_id = task.get("googleId") or args.google_id
    if not google_id:
        raise RuntimeError("Missing googleId for update.")
    service, _ = get_tasks_service(args.client_secret, args.token_path)
    payload = local_task_to_google_payload(task)
    updated = service.tasks().patch(tasklist="@default", task=google_id, body=payload).execute()
    print(json.dumps({"ok": True, "localId": task.get("id", ""), "googleId": updated["id"]}))


def cmd_delete(args: argparse.Namespace) -> None:
    google_id = args.google_id
    if not google_id:
        raise RuntimeError("Missing --google-id for delete.")
    service, _ = get_tasks_service(args.client_secret, args.token_path)
    try:
        service.tasks().delete(tasklist="@default", task=google_id).execute()
    except HttpError as e:
        if e.resp.status not in (404, 410):
            raise
    print(json.dumps({"ok": True, "googleId": google_id}))


def cmd_sync(args: argparse.Namespace) -> None:
    raw_in = sys.stdin.read().strip()
    local_tasks = json.loads(raw_in) if raw_in else []
    if not isinstance(local_tasks, list):
        local_tasks = []

    service, email = get_tasks_service(args.client_secret, args.token_path)
    existing_by_gid = {
        t["googleId"]: t for t in local_tasks if isinstance(t, dict) and t.get("googleId")
    }

    all_google_items = []
    page_token = None
    while True:
        resp = service.tasks().list(
            tasklist="@default",
            showCompleted=True,
            showHidden=True,
            maxResults=100,
            pageToken=page_token,
        ).execute()
        all_google_items.extend(resp.get("items") or [])
        page_token = resp.get("nextPageToken")
        if not page_token:
            break

    google_by_title = {}
    for g_task in all_google_items:
        if g_task.get("deleted"):
            continue
        t_key = (g_task.get("title") or "").strip()
        if t_key and t_key not in google_by_title:
            google_by_title[t_key] = g_task

    pushed_count = 0
    unpushed_fallback = []
    for task in local_tasks:
        if not isinstance(task, dict) or task.get("googleId") or not (task.get("content") or "").strip():
            continue
        title_key = (task.get("content") or "").strip()
        if title_key in google_by_title:
            matched_g = google_by_title[title_key]
            t_copy = dict(task)
            t_copy["googleId"] = matched_g["id"]
            existing_by_gid[matched_g["id"]] = t_copy
            continue
        try:
            payload = local_task_to_google_payload(task)
            created = service.tasks().insert(tasklist="@default", body=payload).execute()
            if created.get("id"):
                t_copy = dict(task)
                t_copy["googleId"] = created["id"]
                existing_by_gid[created["id"]] = t_copy
                all_google_items.append(created)
                pushed_count += 1
            else:
                unpushed_fallback.append(task)
        except Exception:
            unpushed_fallback.append(task)

    merged = []
    pulled_count = 0
    for g_task in all_google_items:
        gid = g_task.get("id")
        if not gid:
            continue
        converted = google_task_to_local(g_task, existing_by_gid.get(gid))
        if converted:
            merged.append(converted)
            pulled_count += 1

    merged.extend(unpushed_fallback)

    print(json.dumps({
        "ok": True,
        "tasks": merged,
        "pushed": pushed_count,
        "pulled": pulled_count,
        "email": email,
    }))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--client-secret", default=DEFAULT_CLIENT_SECRET)
    parser.add_argument("--token-path", default=DEFAULT_TOKEN_PATH)
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("status")
    sub.add_parser("auth")
    sub.add_parser("disconnect")
    sub.add_parser("create")

    p_upd = sub.add_parser("update")
    p_upd.add_argument("--google-id", default="")

    p_del = sub.add_parser("delete")
    p_del.add_argument("--google-id", required=True)

    sub.add_parser("sync")

    args = parser.parse_args()
    try:
        if args.cmd == "status":
            cmd_status(args)
        elif args.cmd == "auth":
            cmd_auth(args)
        elif args.cmd == "disconnect":
            cmd_disconnect(args)
        elif args.cmd == "create":
            cmd_create(args)
        elif args.cmd == "update":
            cmd_update(args)
        elif args.cmd == "delete":
            cmd_delete(args)
        elif args.cmd == "sync":
            cmd_sync(args)
    except HttpError as exc:
        msg = str(exc)
        try:
            err_data = json.loads(exc.content.decode("utf-8"))
            msg = err_data.get("error", {}).get("message", msg)
        except Exception:
            pass
        if exc.resp.status == 403 and "insufficient" in msg.lower():
            msg = "Missing Google Tasks permission. Click Disconnect, then Connect and check the Google Tasks box."
        print(json.dumps({"ok": False, "error": msg}))
        sys.exit(1)
    except Exception as exc:
        print(json.dumps({"ok": False, "error": str(exc)}))
        sys.exit(1)


if __name__ == "__main__":
    main()
