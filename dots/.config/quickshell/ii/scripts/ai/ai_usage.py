#!/usr/bin/env python3
"""Fetch read-only AI usage quota limits for Claude Code, Codex, and Antigravity.

Outputs clean JSON to stdout without ever exposing tokens or credentials.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


HOME = Path.home()
TIMEOUT_SEC = 6
CACHE_PATH = HOME / ".local" / "state" / "quickshell" / "user" / "ai_usage_cache.json"


def _load_cache() -> dict[str, dict[str, Any]]:
    try:
        if CACHE_PATH.is_file():
            raw = json.loads(CACHE_PATH.read_text(encoding="utf-8"))
            items = raw.get("providers") or []
            return {str(p.get("id")): p for p in items if isinstance(p, dict) and p.get("id")}
    except Exception:
        pass
    return {}


def _save_cache(payload: dict[str, Any]) -> None:
    try:
        CACHE_PATH.parent.mkdir(parents=True, exist_ok=True)
        tmp = CACHE_PATH.with_suffix(".json.tmp")
        tmp.write_text(json.dumps(payload), encoding="utf-8")
        tmp.replace(CACHE_PATH)
    except Exception:
        pass


def _clamp_percent(val: Any) -> float | None:
    try:
        num = float(val)
    except (TypeError, ValueError):
        return None
    if num < 0:
        return 0.0
    if num > 100:
        return 100.0
    return round(num, 1)


def _format_reset_iso(value: Any) -> str:
    if value is None or value == "":
        return ""
    try:
        if isinstance(value, (int, float)):
            dt = datetime.fromtimestamp(float(value), tz=timezone.utc)
        else:
            s = str(value).strip()
            if s.endswith("Z"):
                s = s[:-1] + "+00:00"
            dt = datetime.fromisoformat(s)
            if dt.tzinfo is None:
                dt = dt.replace(tzinfo=timezone.utc)
        return dt.isoformat()
    except (ValueError, OSError, OverflowError):
        return ""


def _http_get_json(url: str, headers: dict[str, str]) -> dict[str, Any]:
    req = urllib.request.Request(url, headers=headers, method="GET")
    with urllib.request.urlopen(req, timeout=TIMEOUT_SEC) as resp:
        data = resp.read().decode("utf-8", errors="replace")
        return json.loads(data)


def check_claude() -> dict[str, Any]:
    installed = shutil.which("claude") is not None
    creds_path = HOME / ".claude" / ".credentials.json"
    env_key = bool(os.environ.get("ANTHROPIC_API_KEY"))

    result: dict[str, Any] = {
        "id": "claude",
        "name": "Claude Code",
        "installed": installed,
        "configured": False,
        "authType": "none",
        "status": "placeholder",
        "plan": "",
        "fiveHour": None,
        "weekly": None,
        "note": "",
        "error": "",
    }

    token = ""
    if creds_path.is_file():
        try:
            raw = json.loads(creds_path.read_text(encoding="utf-8"))
            oauth = raw.get("claudeAiOauth") or {}
            token = str(oauth.get("accessToken") or "").strip()
            sub_type = str(oauth.get("subscriptionType") or "").strip()
            if sub_type:
                result["plan"] = sub_type.capitalize()
            if token:
                result["configured"] = True
                result["authType"] = "oauth"
        except Exception:
            result["error"] = "Could not read Claude credentials"

    if not result["configured"] and env_key:
        result["configured"] = True
        result["authType"] = "api_key"
        result["status"] = "placeholder"
        result["note"] = "API key detected (no 5h/weekly cap)"
        return result

    if not result["configured"]:
        result["note"] = "Sign in with Claude Code to track limits" if installed else "Install Claude Code to track limits"
        return result

    if token:
        try:
            data = _http_get_json(
                "https://api.anthropic.com/api/oauth/usage",
                {
                    "Authorization": f"Bearer {token}",
                    "anthropic-beta": "oauth-2025-04-20",
                    "Accept": "application/json",
                },
            )
            five = data.get("five_hour") or {}
            week = data.get("seven_day") or {}
            five_used = _clamp_percent(five.get("utilization"))
            week_used = _clamp_percent(week.get("utilization"))
            if five_used is not None:
                result["fiveHour"] = {
                    "percentLeft": round(100.0 - five_used, 1),
                    "usedPercent": five_used,
                    "resetsAt": _format_reset_iso(five.get("resets_at")),
                }
            if week_used is not None:
                result["weekly"] = {
                    "percentLeft": round(100.0 - week_used, 1),
                    "usedPercent": week_used,
                    "resetsAt": _format_reset_iso(week.get("resets_at")),
                }
            if result["fiveHour"] is not None or result["weekly"] is not None:
                result["status"] = "live"
            else:
                result["note"] = "Connected (no window limits reported)"
        except urllib.error.HTTPError as e:
            if e.code == 401:
                result["error"] = "Session expired — sign in again"
            else:
                result["error"] = f"Usage API returned HTTP {e.code}"
        except Exception:
            result["error"] = "Could not reach Claude usage API"

    return result


def check_codex() -> dict[str, Any]:
    installed = shutil.which("codex") is not None
    auth_path = HOME / ".codex" / "auth.json"
    env_key = bool(os.environ.get("OPENAI_API_KEY"))

    result: dict[str, Any] = {
        "id": "codex",
        "name": "Codex",
        "installed": installed,
        "configured": False,
        "authType": "none",
        "status": "placeholder",
        "plan": "",
        "fiveHour": None,
        "weekly": None,
        "note": "",
        "error": "",
    }

    token = ""
    account_id = ""
    if auth_path.is_file():
        try:
            raw = json.loads(auth_path.read_text(encoding="utf-8"))
            tokens = raw.get("tokens") or {}
            token = str(tokens.get("access_token") or "").strip()
            account_id = str(tokens.get("account_id") or "").strip()
            if token:
                result["configured"] = True
                result["authType"] = "oauth"
            elif raw.get("OPENAI_API_KEY"):
                result["configured"] = True
                result["authType"] = "api_key"
        except Exception:
            result["error"] = "Could not read Codex auth file"

    if not result["configured"] and env_key:
        result["configured"] = True
        result["authType"] = "api_key"
        result["note"] = "API key detected (no 5h/weekly cap)"
        return result

    if not result["configured"]:
        result["note"] = "Sign in with Codex to track limits" if installed else "Install Codex CLI to track limits"
        return result

    if token:
        headers = {
            "Authorization": f"Bearer {token}",
            "Accept": "application/json",
        }
        if account_id:
            headers["ChatGPT-Account-Id"] = account_id
        try:
            data = _http_get_json("https://chatgpt.com/backend-api/wham/usage", headers)
            plan = str(data.get("plan_type") or "").strip()
            if plan:
                result["plan"] = plan.capitalize()
            rl = data.get("rate_limit") or {}
            primary = rl.get("primary_window") or {}
            secondary = rl.get("secondary_window") or {}
            p_used = _clamp_percent(primary.get("used_percent"))
            s_used = _clamp_percent(secondary.get("used_percent"))
            if p_used is not None:
                result["fiveHour"] = {
                    "percentLeft": round(100.0 - p_used, 1),
                    "usedPercent": p_used,
                    "resetsAt": _format_reset_iso(primary.get("reset_at")),
                }
            if s_used is not None:
                result["weekly"] = {
                    "percentLeft": round(100.0 - s_used, 1),
                    "usedPercent": s_used,
                    "resetsAt": _format_reset_iso(secondary.get("reset_at")),
                }
            if result["fiveHour"] is not None or result["weekly"] is not None:
                result["status"] = "live"
            else:
                result["note"] = "Connected (no window limits reported)"
        except urllib.error.HTTPError as e:
            if e.code == 401:
                result["error"] = "Session expired — sign in again"
            else:
                result["error"] = f"Usage API returned HTTP {e.code}"
        except Exception:
            result["error"] = "Could not reach Codex usage API"
    elif result["authType"] == "api_key":
        result["note"] = "API key detected (no 5h/weekly cap)"

    return result


def check_antigravity() -> dict[str, Any]:
    agy_bin = shutil.which("agy")
    installed = (agy_bin is not None) or (shutil.which("antigravity") is not None)
    agy_dir = HOME / ".gemini" / "antigravity"

    result: dict[str, Any] = {
        "id": "antigravity",
        "name": "Antigravity",
        "installed": installed,
        "configured": False,
        "authType": "none",
        "status": "placeholder",
        "plan": "",
        "fiveHour": None,
        "weekly": None,
        "note": "",
        "error": "",
    }

    if not installed:
        result["note"] = "Install Antigravity to track limits"
        return result

    if agy_bin is None:
        result["configured"] = agy_dir.is_dir()
        result["note"] = "CLI (agy) not found — run 'agy login'"
        return result

    try:
        proc = subprocess.run(
            [agy_bin, "usage", "--json"],
            capture_output=True,
            text=True,
            timeout=12,
        )
        if proc.returncode != 0:
            err_txt = (proc.stderr or proc.stdout or "").strip()
            if "login" in err_txt.lower() or "sign in" in err_txt.lower() or "auth" in err_txt.lower() or "unauth" in err_txt.lower():
                result["note"] = "Sign in with Antigravity to track limits"
            else:
                result["error"] = "Sign in with 'agy login' to view quota"
            return result

        data = json.loads(proc.stdout)
        groups = (((data.get("command") or {}).get("data") or {}).get("groups")) or []
        if groups:
            grp = groups[0]
            # agy usage --json only reports model group names (e.g. "Gemini Models"), not account tier/plan
            tier = str(((data.get("command") or {}).get("data") or {}).get("plan") or ((data.get("command") or {}).get("data") or {}).get("tier") or "").strip()
            if tier:
                result["plan"] = tier
            for bucket in (grp.get("buckets") or []):
                window = str(bucket.get("window") or "").lower()
                rem_frac = bucket.get("remaining_fraction")
                if rem_frac is None:
                    continue
                try:
                    left_pct = _clamp_percent(float(rem_frac) * 100.0)
                except (TypeError, ValueError):
                    continue
                if left_pct is None:
                    continue
                entry = {
                    "percentLeft": left_pct,
                    "usedPercent": round(100.0 - left_pct, 1),
                    "resetsAt": _format_reset_iso(bucket.get("reset_time")),
                }
                if window in ("5h", "five_hour", "fivehour"):
                    result["fiveHour"] = entry
                elif window in ("weekly", "7d", "seven_day"):
                    result["weekly"] = entry

        if result["fiveHour"] is not None or result["weekly"] is not None:
            result["configured"] = True
            result["authType"] = "oauth"
            result["status"] = "live"
        else:
            result["configured"] = agy_dir.is_dir()
            result["note"] = "Connected (no window limits reported)"
    except subprocess.TimeoutExpired:
        result["error"] = "Timed out querying agy usage"
    except Exception:
        result["error"] = "Could not parse agy usage output"

    return result


def _load_custom_tools() -> list[dict[str, Any]]:
    cfg_path = HOME / ".config" / "logical-impulse" / "config.json"
    try:
        if cfg_path.is_file():
            raw = json.loads(cfg_path.read_text(encoding="utf-8"))
            tools = (((raw.get("bar") or {}).get("island") or {}).get("aiUsage") or {}).get("customTools")
            if isinstance(tools, list):
                return [t for t in tools if isinstance(t, dict) and t.get("id") and t.get("name")]
    except Exception:
        pass
    return []


def _check_copilot_via_gh(result: dict[str, Any]) -> dict[str, Any]:
    if shutil.which("gh") is None:
        result["note"] = "Install & sign in to GitHub CLI ('gh auth login') for live quota"
        return result
    try:
        proc = subprocess.run(
            ["gh", "api", "/copilot_internal/user"],
            capture_output=True,
            text=True,
            timeout=10,
        )
        if proc.returncode != 0:
            result["note"] = "Run 'gh auth login' to track live Copilot limits"
            return result
        data = json.loads(proc.stdout)
        if not isinstance(data, dict):
            result["note"] = "Unexpected response from GitHub Copilot API"
            return result
        plan = str(data.get("copilot_plan") or "").strip()
        if plan:
            result["plan"] = plan.replace("_", " ").title()
        reset_iso = _format_reset_iso(data.get("quota_reset_date") or data.get("quota_reset_date_utc"))
        snaps = data.get("quota_snapshots") or {}
        prem = snaps.get("premium_interactions") if isinstance(snaps, dict) else None
        chat = snaps.get("chat") if isinstance(snaps, dict) else None
        if isinstance(chat, dict) and chat.get("percent_remaining") is not None and not chat.get("unlimited"):
            pct = _clamp_percent(chat.get("percent_remaining"))
            if pct is not None:
                result["fiveHour"] = {
                    "percentLeft": pct,
                    "usedPercent": round(100.0 - pct, 1),
                    "resetsAt": reset_iso,
                }
        elif isinstance(chat, dict) and chat.get("unlimited"):
            result["fiveHour"] = {
                "percentLeft": 100.0,
                "usedPercent": 0.0,
                "resetsAt": reset_iso,
            }
        if isinstance(prem, dict) and prem.get("percent_remaining") is not None and not prem.get("unlimited"):
            pct = _clamp_percent(prem.get("percent_remaining"))
            if pct is not None:
                result["weekly"] = {
                    "percentLeft": pct,
                    "usedPercent": round(100.0 - pct, 1),
                    "resetsAt": reset_iso,
                }
        elif isinstance(prem, dict) and prem.get("unlimited"):
            result["weekly"] = {
                "percentLeft": 100.0,
                "usedPercent": 0.0,
                "resetsAt": reset_iso,
            }
        if result["fiveHour"] is not None or result["weekly"] is not None:
            result["status"] = "live"
            result["configured"] = True
        else:
            result["note"] = "Connected — no quota snapshots returned"
    except subprocess.TimeoutExpired:
        result["error"] = "GitHub Copilot quota request timed out"
    except Exception:
        result["error"] = "Failed to parse GitHub Copilot quota"
    return result


def check_custom_tool(tool: dict[str, Any]) -> dict[str, Any]:
    tid = str(tool.get("id") or "").strip()
    name = str(tool.get("name") or tid).strip()
    check_cmd = str(tool.get("checkCmd") or tid).strip().split()[0] if str(tool.get("checkCmd") or tid).strip() else ""
    usage_cmd = str(tool.get("usageCmd") or "").strip()
    icon = str(tool.get("icon") or "terminal").strip()
    login_cmd = str(tool.get("loginCmd") or "").strip()
    installed = bool(check_cmd and shutil.which(check_cmd) is not None)

    result: dict[str, Any] = {
        "id": tid,
        "name": name,
        "icon": icon,
        "isCustom": True,
        "checkCmd": str(tool.get("checkCmd") or tid).strip(),
        "loginCmd": login_cmd,
        "installed": installed,
        "configured": installed,
        "authType": "custom" if installed else "none",
        "status": "placeholder",
        "plan": "",
        "fiveHour": None,
        "weekly": None,
        "note": "",
        "error": "",
    }

    if not installed:
        result["note"] = f"Install '{check_cmd}' to connect" if check_cmd else "Command not set"
        return result

    if usage_cmd == "__copilot_gh__" or check_cmd == "copilot":
        return _check_copilot_via_gh(result)

    if not usage_cmd:
        result["note"] = "Connected — add a usage command for live rings"
        return result

    try:
        proc = subprocess.run(
            ["bash", "-lc", usage_cmd],
            capture_output=True,
            text=True,
            timeout=10,
        )
        if proc.returncode != 0:
            result["error"] = "Usage command failed"
            return result
        data = json.loads(proc.stdout)
        if isinstance(data, dict):
            if data.get("plan"):
                result["plan"] = str(data.get("plan")).strip()
            for key_src, key_dst in (("fiveHour", "fiveHour"), ("weekly", "weekly")):
                win = data.get(key_src)
                if isinstance(win, dict) and win.get("percentLeft") is not None:
                    pct = _clamp_percent(win.get("percentLeft"))
                    if pct is not None:
                        result[key_dst] = {
                            "percentLeft": pct,
                            "usedPercent": round(100.0 - pct, 1),
                            "resetsAt": _format_reset_iso(win.get("resetsAt")),
                        }
            if result["fiveHour"] is not None or result["weekly"] is not None:
                result["status"] = "live"
            else:
                result["note"] = "No window limits in command output"
    except subprocess.TimeoutExpired:
        result["error"] = "Usage command timed out"
    except Exception:
        result["error"] = "Usage command must output valid JSON"

    return result


def main() -> None:
    cached = _load_cache()
    providers = [
        check_claude(),
        check_codex(),
        check_antigravity(),
    ]
    for tool in _load_custom_tools():
        providers.append(check_custom_tool(tool))
    # Keep last live reading if a provider hit a transient timeout/network error
    for idx, p in enumerate(providers):
        pid = str(p.get("id") or "")
        prev = cached.get(pid)
        if prev and prev.get("status") == "live" and p.get("status") != "live":
            err = str(p.get("error") or "").lower()
            if p.get("configured") and "expired" not in err and "sign in" not in err:
                merged = dict(prev)
                merged["note"] = p.get("note") or prev.get("note") or ""
                providers[idx] = merged
    payload = {
        "updatedAt": datetime.now(timezone.utc).isoformat(),
        "providers": providers,
    }
    _save_cache(payload)
    print(json.dumps(payload))


if __name__ == "__main__":
    main()
