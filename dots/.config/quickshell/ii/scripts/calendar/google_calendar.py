#!/usr/bin/env -S /bin/sh -c "source \$(eval echo \${ILLOGICAL_IMPULSE_VIRTUAL_ENV:-~/.local/state/quickshell/.venv})/bin/activate&&exec python -E \"\$0\" \"\$@\""
"""
Google Calendar OAuth2 & CRUD/Sync helper for Quickshell CalendarService.
Uses google-auth-oauthlib and google-api-python-client from $ILLOGICAL_IMPULSE_VIRTUAL_ENV.
"""

import argparse
import datetime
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
    "~/.local/state/quickshell/user/google_calendar_token.json"
)
SCOPES = ["https://www.googleapis.com/auth/calendar"]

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
        raise RuntimeError("Google Calendar is not connected.")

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
            raise RuntimeError("Google Calendar session expired; please reconnect.")
    return creds, raw.get("email", "")


def get_calendar_service(client_secret_path: str, token_path: str):
    creds, email = get_credentials(client_secret_path, token_path)
    service = build("calendar", "v3", credentials=creds, cache_discovery=False)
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
        success_message="Google Calendar connected! You can close this tab and return to Quickshell.",
    )
    if not creds.has_scopes(SCOPES):
        raise RuntimeError(
            "Google Calendar permission was not granted. Please check the Google Calendar box during sign-in."
        )

    service = build("calendar", "v3", credentials=creds, cache_discovery=False)
    email = ""
    try:
        cal = service.calendars().get(calendarId="primary").execute()
        email = cal.get("id") or cal.get("summary") or ""
    except Exception:
        email = ""

    save_credentials(args.token_path, creds, email)
    print(json.dumps({"ok": True, "connected": True, "email": email}))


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


def cmd_create(args: argparse.Namespace) -> None:
    ev = json.loads(sys.stdin.read())
    service, _ = get_calendar_service(args.client_secret, args.token_path)
    payload = local_event_to_google_payload(ev)
    created = service.events().insert(calendarId="primary", body=payload).execute()
    print(json.dumps({"ok": True, "localId": ev.get("id", ""), "googleId": created["id"]}))


def cmd_update(args: argparse.Namespace) -> None:
    ev = json.loads(sys.stdin.read())
    google_id = ev.get("googleId") or args.google_id
    if not google_id:
        raise RuntimeError("Missing googleId for update.")
    service, _ = get_calendar_service(args.client_secret, args.token_path)
    payload = local_event_to_google_payload(ev)
    updated = service.events().patch(calendarId="primary", eventId=google_id, body=payload).execute()
    print(json.dumps({"ok": True, "localId": ev.get("id", ""), "googleId": updated["id"]}))


def cmd_delete(args: argparse.Namespace) -> None:
    google_id = args.google_id
    if not google_id:
        raise RuntimeError("Missing --google-id for delete.")
    service, _ = get_calendar_service(args.client_secret, args.token_path)
    try:
        service.events().delete(calendarId="primary", eventId=google_id).execute()
    except HttpError as e:
        if e.resp.status not in (404, 410):
            raise
    print(json.dumps({"ok": True, "googleId": google_id}))


def cmd_sync(args: argparse.Namespace) -> None:
    raw_in = sys.stdin.read().strip()
    local_events = json.loads(raw_in) if raw_in else []
    if not isinstance(local_events, list):
        local_events = []

    service, email = get_calendar_service(args.client_secret, args.token_path)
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
        "ok": True,
        "events": merged,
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
        print(json.dumps({"ok": False, "error": msg}))
        sys.exit(1)
    except Exception as exc:
        print(json.dumps({"ok": False, "error": str(exc)}))
        sys.exit(1)


if __name__ == "__main__":
    main()
