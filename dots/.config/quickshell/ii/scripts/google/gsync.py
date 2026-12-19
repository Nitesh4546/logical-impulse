#!/usr/bin/env -S /bin/sh -c "source \$(eval echo \${ILLOGICAL_IMPULSE_VIRTUAL_ENV:-~/.local/state/quickshell/.venv})/bin/activate&&exec python -E \"\$0\" \"\$@\""
"""
Unified Google Calendar + Tasks OAuth2 & Sync CLI for Quickshell.
Stdout contract:
  - Success: one line of JSON
  - Failure: ERROR: <message> (exit code 1)
"""

import argparse
import datetime
import json
import os
import shutil
import sys

from google.auth.exceptions import RefreshError
from google.auth.transport.requests import Request
from google.oauth2.credentials import Credentials
from google_auth_oauthlib.flow import InstalledAppFlow
from googleapiclient.discovery import build
from googleapiclient.errors import HttpError

DEFAULT_CONFIG_DIR = os.path.expanduser("~/.local/state/google")
CALENDAR_SCOPE = "https://www.googleapis.com/auth/calendar"
TASKS_SCOPE = "https://www.googleapis.com/auth/tasks"
SCOPES = [CALENDAR_SCOPE, TASKS_SCOPE]

GCAL_COLOR_ID_TO_HEX = {
    "1": "#7986cb",
    "2": "#33b679",
    "3": "#8e24aa",
    "4": "#e67c73",
    "5": "#f6bf26",
    "6": "#f4511e",
    "7": "#039be5",
    "8": "#616161",
    "9": "#3f51b5",
    "10": "#0b8043",
    "11": "#d50000",
}
DEFAULT_EVENT_COLOR = "#6d83f2"


def get_paths(config_dir: str) -> tuple[str, str]:
    base = os.path.expanduser(config_dir)
    return (
        os.path.join(base, "credentials.json"),
        os.path.join(base, "token.json"),
    )


def load_client_config(credentials_path: str) -> dict:
    with open(credentials_path, "r", encoding="utf-8") as f:
        data = json.load(f)
    if not isinstance(data, dict) or ("installed" not in data and "web" not in data):
        raise ValueError("Invalid Google OAuth credentials.json (missing 'installed' or 'web' key).")
    return data.get("installed") or data.get("web")


def save_credentials(token_path: str, creds: Credentials, email: str = "") -> None:
    os.makedirs(os.path.dirname(token_path), exist_ok=True)
    data = json.loads(creds.to_json())
    if email:
        data["email"] = email
    with open(token_path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
    os.chmod(token_path, 0o600)


def load_token_raw(token_path: str) -> dict | None:
    if not os.path.exists(token_path):
        return None
    try:
        with open(token_path, "r", encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return None


def get_credentials(config_dir: str) -> tuple[Credentials, str]:
    cred_path, token_path = get_paths(config_dir)
    if not os.path.exists(cred_path):
        raise RuntimeError("No credentials.json found.")
    raw = load_token_raw(token_path)
    if not raw:
        raise RuntimeError("Not authorized yet.")

    client_cfg = load_client_config(cred_path)
    info = dict(raw)
    if "token" not in info and "access_token" in info:
        info["token"] = info["access_token"]
    info.setdefault("client_id", client_cfg["client_id"])
    info.setdefault("client_secret", client_cfg["client_secret"])
    info.setdefault("token_uri", client_cfg.get("token_uri", "https://oauth2.googleapis.com/token"))

    token_scopes = info.get("scopes") or []
    if token_scopes and not set(SCOPES).issubset(set(token_scopes)):
        raise RuntimeError("re-authorization required (token lacks Calendar or Tasks scope)")

    creds = Credentials.from_authorized_user_info(info, scopes=SCOPES)
    if not creds.has_scopes(SCOPES):
        raise RuntimeError("re-authorization required (token lacks Calendar or Tasks scope)")

    if not creds.valid:
        if creds.expired and creds.refresh_token:
            try:
                creds.refresh(Request())
            except RefreshError as exc:
                raise RuntimeError(f"re-authorization required ({exc})") from exc
            save_credentials(token_path, creds, raw.get("email", ""))
        else:
            raise RuntimeError("re-authorization required (session expired)")

    return creds, raw.get("email", "")


def cmd_status(args: argparse.Namespace) -> None:
    cred_path, token_path = get_paths(args.config_dir)
    has_creds = os.path.exists(cred_path)
    raw = load_token_raw(token_path)
    authenticated = bool(
        has_creds
        and raw
        and (raw.get("refresh_token") or raw.get("token") or raw.get("access_token"))
    )
    print(json.dumps({
        "hasCredentials": has_creds,
        "authenticated": authenticated,
        "email": (raw or {}).get("email", "") if authenticated else "",
    }))


def cmd_setup_credentials(args: argparse.Namespace) -> None:
    src = os.path.expanduser(args.path.strip())
    if not src:
        raise ValueError("Please enter a path to credentials.json.")
    if not os.path.isfile(src):
        raise ValueError(f"File not found: {src}")

    # Validate Google OAuth client JSON structure before copying
    try:
        load_client_config(src)
    except json.JSONDecodeError as exc:
        raise ValueError(f"Invalid JSON file: {exc}") from exc

    cred_path, _ = get_paths(args.config_dir)
    os.makedirs(os.path.dirname(cred_path), exist_ok=True)
    if os.path.abspath(src) != os.path.abspath(cred_path):
        shutil.copy2(src, cred_path)
    os.chmod(cred_path, 0o600)
    print(json.dumps({"ok": True, "credentialsPath": cred_path}))


def cmd_auth(args: argparse.Namespace) -> None:
    cred_path, token_path = get_paths(args.config_dir)
    if not os.path.exists(cred_path):
        raise RuntimeError("No credentials.json found.")

    os.environ["OAUTHLIB_RELAX_TOKEN_SCOPE"] = "1"
    flow = InstalledAppFlow.from_client_secrets_file(cred_path, SCOPES)
    creds = flow.run_local_server(
        port=0,
        open_browser=True,
        timeout_seconds=180,
        access_type="offline",
        prompt="consent",
        authorization_prompt_message="",
        success_message="Google Sync connected! You can close this tab and return to Quickshell.",
    )
    if not creds.has_scopes(SCOPES):
        raise RuntimeError(
            "re-authorization required: both Calendar and Tasks permissions must be granted."
        )

    cal_svc = build("calendar", "v3", credentials=creds, cache_discovery=False)
    cal = cal_svc.calendars().get(calendarId="primary").execute()
    email = cal.get("id") or cal.get("summary") or ""
    save_credentials(token_path, creds, email)
    print(json.dumps({"ok": True, "email": email}))


def cmd_account(args: argparse.Namespace) -> None:
    creds, cached_email = get_credentials(args.config_dir)
    cal_svc = build("calendar", "v3", credentials=creds, cache_discovery=False)
    cal = cal_svc.calendars().get(calendarId="primary").execute()
    email = cal.get("id") or cal.get("summary") or cached_email or ""
    _, token_path = get_paths(args.config_dir)
    if email and email != cached_email:
        save_credentials(token_path, creds, email)
    print(json.dumps({"email": email}))


def cmd_reset(args: argparse.Namespace) -> None:
    cred_path, token_path = get_paths(args.config_dir)
    for p in (token_path, cred_path):
        if os.path.exists(p):
            os.remove(p)
    print(json.dumps({"ok": True}))


# ---------------- Calendar helpers ----------------

def parse_local_dt(iso_str: str) -> datetime.datetime:
    dt = datetime.datetime.fromisoformat(iso_str)
    if dt.tzinfo is None:
        dt = dt.astimezone()
    return dt


def to_local_iso(dt: datetime.datetime) -> str:
    return dt.astimezone().isoformat(timespec="seconds")


def local_event_to_google_payload(ev: dict) -> dict:
    all_day = bool(ev.get("allDay", False))
    start_dt = parse_local_dt(ev["start"])
    end_dt = parse_local_dt(ev["end"]) if ev.get("end") else (start_dt + datetime.timedelta(hours=1))

    payload: dict = {
        "summary": ev.get("title") or "Calendar Event",
        "description": ev.get("description") or "",
    }

    if all_day:
        start_date = start_dt.date()
        end_date = end_dt.date()
        if end_date <= start_date:
            end_date = start_date + datetime.timedelta(days=1)
        else:
            end_date = end_date + datetime.timedelta(days=1)
        payload["start"] = {"date": start_date.isoformat()}
        payload["end"] = {"date": end_date.isoformat()}
    else:
        if end_dt <= start_dt:
            end_dt = start_dt + datetime.timedelta(hours=1)
        tz_name = str(start_dt.astimezone().tzinfo) or "UTC"
        payload["start"] = {"dateTime": to_local_iso(start_dt)}
        payload["end"] = {"dateTime": to_local_iso(end_dt)}
        if "/" in tz_name:
            payload["start"]["timeZone"] = tz_name
            payload["end"]["timeZone"] = tz_name

    repeat = ev.get("repeat") or "none"
    repeat_until = (ev.get("repeatUntil") or "").strip()
    if repeat != "none":
        rule_parts = []
        if repeat == "daily":
            rule_parts.append("FREQ=DAILY")
        elif repeat == "weekdays":
            rule_parts.append("FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR")
        elif repeat == "weekly":
            rule_parts.append("FREQ=WEEKLY")
        elif repeat == "monthly":
            rule_parts.append("FREQ=MONTHLY")

        if rule_parts:
            if repeat_until:
                until_clean = repeat_until.replace("-", "")
                rule_parts.append(f"UNTIL={until_clean}T235959Z")
            payload["recurrence"] = ["RRULE:" + ";".join(rule_parts)]
    else:
        payload["recurrence"] = []

    rem = ev.get("reminder", -1)
    try:
        rem_int = int(rem)
    except Exception:
        rem_int = -1

    if rem_int >= 0:
        payload["reminders"] = {
            "useDefault": False,
            "overrides": [{"method": "popup", "minutes": rem_int}],
        }
    else:
        payload["reminders"] = {"useDefault": True}

    return payload


def parse_rrule(recurrence_list: list | None) -> tuple[str, str]:
    if not recurrence_list:
        return "none", ""
    for item in recurrence_list:
        if not isinstance(item, str) or not item.upper().startswith("RRULE:"):
            continue
        parts = {}
        for seg in item[6:].split(";"):
            if "=" in seg:
                k, v = seg.split("=", 1)
                parts[k.upper()] = v.upper()

        freq = parts.get("FREQ", "")
        byday = parts.get("BYDAY", "")
        until_raw = parts.get("UNTIL", "")

        repeat_mode = "none"
        if freq == "DAILY":
            repeat_mode = "daily"
        elif freq == "WEEKLY":
            repeat_mode = "weekdays" if byday == "MO,TU,WE,TH,FR" else "weekly"
        elif freq == "MONTHLY":
            repeat_mode = "monthly"

        repeat_until = ""
        if len(until_raw) >= 8 and until_raw[:8].isdigit():
            repeat_until = f"{until_raw[:4]}-{until_raw[4:6]}-{until_raw[6:8]}"
        return repeat_mode, repeat_until
    return "none", ""


def google_event_to_local(g_ev: dict, existing_local: dict | None = None) -> dict | None:
    if g_ev.get("status") == "cancelled":
        return None
    start_obj = g_ev.get("start") or {}
    end_obj = g_ev.get("end") or {}
    local_tz = datetime.datetime.now().astimezone().tzinfo

    if "date" in start_obj:
        all_day = True
        s_date = datetime.date.fromisoformat(start_obj["date"])
        e_raw = end_obj.get("date")
        if e_raw:
            e_date = datetime.date.fromisoformat(e_raw) - datetime.timedelta(days=1)
            if e_date < s_date:
                e_date = s_date
        else:
            e_date = s_date
        start_dt = datetime.datetime(s_date.year, s_date.month, s_date.day, 0, 0, 0, tzinfo=local_tz)
        end_dt = datetime.datetime(e_date.year, e_date.month, e_date.day, 23, 59, 59, tzinfo=local_tz)
    elif "dateTime" in start_obj:
        all_day = False
        start_dt = parse_local_dt(start_obj["dateTime"])
        end_dt = parse_local_dt(end_obj["dateTime"]) if "dateTime" in end_obj else (start_dt + datetime.timedelta(hours=1))
    else:
        return None

    repeat_mode, repeat_until = parse_rrule(g_ev.get("recurrence"))

    reminder_min = -1
    rem_obj = g_ev.get("reminders") or {}
    if not rem_obj.get("useDefault", True):
        overrides = rem_obj.get("overrides") or []
        if overrides:
            try:
                reminder_min = int(overrides[0].get("minutes", -1))
            except Exception:
                reminder_min = -1

    color_id = str(g_ev.get("colorId") or "")
    color = (
        (existing_local.get("color") if existing_local else None)
        or GCAL_COLOR_ID_TO_HEX.get(color_id)
        or DEFAULT_EVENT_COLOR
    )
    local_id = (existing_local.get("id") if existing_local else None) or f"gcal-{g_ev['id']}"

    return {
        "id": local_id,
        "googleId": g_ev["id"],
        "title": g_ev.get("summary") or "(No title)",
        "description": g_ev.get("description") or "",
        "start": to_local_iso(start_dt),
        "end": to_local_iso(end_dt),
        "allDay": all_day,
        "color": color,
        "repeat": repeat_mode,
        "repeatUntil": repeat_until,
        "reminder": reminder_min,
    }


def cmd_cal_sync(args: argparse.Namespace) -> None:
    raw_in = sys.stdin.read().strip()
    local_events = json.loads(raw_in) if raw_in else []
    if not isinstance(local_events, list):
        local_events = []

    creds, email = get_credentials(args.config_dir)
    service = build("calendar", "v3", credentials=creds, cache_discovery=False)

    existing_by_gid = {
        ev["googleId"]: ev for ev in local_events if isinstance(ev, dict) and ev.get("googleId")
    }

    pushed_count = 0
    unpushed_fallback = []
    for ev in local_events:
        if not isinstance(ev, dict) or ev.get("googleId") or not ev.get("start"):
            continue
        try:
            payload = local_event_to_google_payload(ev)
            created = service.events().insert(calendarId="primary", body=payload).execute()
            if created.get("id"):
                ev_copy = dict(ev)
                ev_copy["googleId"] = created["id"]
                existing_by_gid[created["id"]] = ev_copy
                pushed_count += 1
            else:
                unpushed_fallback.append(ev)
        except Exception:
            unpushed_fallback.append(ev)

    all_google_items = []
    page_token = None
    while True:
        resp = service.events().list(
            calendarId="primary",
            singleEvents=False,
            showDeleted=False,
            maxResults=250,
            pageToken=page_token,
        ).execute()
        all_google_items.extend(resp.get("items") or [])
        page_token = resp.get("nextPageToken")
        if not page_token:
            break

    merged = []
    pulled_count = 0
    for g_ev in all_google_items:
        gid = g_ev.get("id")
        if not gid:
            continue
        converted = google_event_to_local(g_ev, existing_by_gid.get(gid))
        if converted:
            merged.append(converted)
            pulled_count += 1

    merged.extend(unpushed_fallback)
    print(json.dumps({
        "events": merged,
        "pushed": pushed_count,
        "pulled": pulled_count,
        "email": email,
    }))


def cmd_cal_add(args: argparse.Namespace) -> None:
    ev = json.loads(sys.stdin.read())
    creds, _ = get_credentials(args.config_dir)
    service = build("calendar", "v3", credentials=creds, cache_discovery=False)
    created = service.events().insert(calendarId="primary", body=local_event_to_google_payload(ev)).execute()
    print(json.dumps({"localId": ev.get("id", ""), "googleId": created["id"]}))


def cmd_cal_update(args: argparse.Namespace) -> None:
    ev = json.loads(sys.stdin.read())
    google_id = ev.get("googleId") or args.google_id
    if not google_id:
        raise ValueError("Missing googleId for calendar update.")
    creds, _ = get_credentials(args.config_dir)
    service = build("calendar", "v3", credentials=creds, cache_discovery=False)
    updated = service.events().patch(
        calendarId="primary", eventId=google_id, body=local_event_to_google_payload(ev)
    ).execute()
    print(json.dumps({"localId": ev.get("id", ""), "googleId": updated["id"]}))


def cmd_cal_delete(args: argparse.Namespace) -> None:
    creds, _ = get_credentials(args.config_dir)
    service = build("calendar", "v3", credentials=creds, cache_discovery=False)
    try:
        service.events().delete(calendarId="primary", eventId=args.google_id).execute()
    except HttpError as e:
        if e.resp.status not in (404, 410):
            raise
    print(json.dumps({"googleId": args.google_id}))


# ---------------- Tasks helpers ----------------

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


def cmd_tasks_sync(args: argparse.Namespace) -> None:
    raw_in = sys.stdin.read().strip()
    local_tasks = json.loads(raw_in) if raw_in else []
    if not isinstance(local_tasks, list):
        local_tasks = []

    creds, email = get_credentials(args.config_dir)
    service = build("tasks", "v1", credentials=creds, cache_discovery=False)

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

    existing_by_gid = {
        t["googleId"]: t for t in local_tasks if isinstance(t, dict) and t.get("googleId")
    }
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
            created = service.tasks().insert(
                tasklist="@default", body=local_task_to_google_payload(task)
            ).execute()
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
        "tasks": merged,
        "pushed": pushed_count,
        "pulled": pulled_count,
        "email": email,
    }))


def cmd_tasks_add(args: argparse.Namespace) -> None:
    task = json.loads(sys.stdin.read())
    creds, _ = get_credentials(args.config_dir)
    service = build("tasks", "v1", credentials=creds, cache_discovery=False)
    created = service.tasks().insert(tasklist="@default", body=local_task_to_google_payload(task)).execute()
    print(json.dumps({"localId": task.get("id", ""), "googleId": created["id"]}))


def cmd_tasks_update(args: argparse.Namespace) -> None:
    task = json.loads(sys.stdin.read())
    google_id = task.get("googleId") or args.google_id
    if not google_id:
        raise ValueError("Missing googleId for task update.")
    creds, _ = get_credentials(args.config_dir)
    service = build("tasks", "v1", credentials=creds, cache_discovery=False)
    updated = service.tasks().patch(
        tasklist="@default", task=google_id, body=local_task_to_google_payload(task)
    ).execute()
    print(json.dumps({"localId": task.get("id", ""), "googleId": updated["id"]}))


def cmd_tasks_delete(args: argparse.Namespace) -> None:
    creds, _ = get_credentials(args.config_dir)
    service = build("tasks", "v1", credentials=creds, cache_discovery=False)
    try:
        service.tasks().delete(tasklist="@default", task=args.google_id).execute()
    except HttpError as e:
        if e.resp.status not in (404, 410):
            raise
    print(json.dumps({"googleId": args.google_id}))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--config-dir", default=DEFAULT_CONFIG_DIR)
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("status")

    p_setup = sub.add_parser("setup-credentials")
    p_setup.add_argument("--path", required=True)

    sub.add_parser("auth")
    sub.add_parser("account")
    sub.add_parser("reset")

    sub.add_parser("cal-sync")
    sub.add_parser("cal-add")
    p_cal_upd = sub.add_parser("cal-update")
    p_cal_upd.add_argument("--google-id", default="")
    p_cal_del = sub.add_parser("cal-delete")
    p_cal_del.add_argument("--google-id", required=True)

    sub.add_parser("tasks-sync")
    sub.add_parser("tasks-add")
    p_task_upd = sub.add_parser("tasks-update")
    p_task_upd.add_argument("--google-id", default="")
    p_task_del = sub.add_parser("tasks-delete")
    p_task_del.add_argument("--google-id", required=True)

    args = parser.parse_args()
    try:
        dispatch = {
            "status": cmd_status,
            "setup-credentials": cmd_setup_credentials,
            "auth": cmd_auth,
            "account": cmd_account,
            "reset": cmd_reset,
            "cal-sync": cmd_cal_sync,
            "cal-add": cmd_cal_add,
            "cal-update": cmd_cal_update,
            "cal-delete": cmd_cal_delete,
            "tasks-sync": cmd_tasks_sync,
            "tasks-add": cmd_tasks_add,
            "tasks-update": cmd_tasks_update,
            "tasks-delete": cmd_tasks_delete,
        }
        dispatch[args.cmd](args)
    except HttpError as exc:
        msg = str(exc)
        try:
            err_data = json.loads(exc.content.decode("utf-8"))
            msg = err_data.get("error", {}).get("message", msg)
        except Exception:
            pass
        if exc.resp.status in (401, 403) and ("insufficient" in msg.lower() or "scope" in msg.lower()):
            msg = f"re-authorization required: {msg}"
        print(f"ERROR: {msg}")
        sys.exit(1)
    except Exception as exc:
        print(f"ERROR: {exc}")
        sys.exit(1)


if __name__ == "__main__":
    main()
