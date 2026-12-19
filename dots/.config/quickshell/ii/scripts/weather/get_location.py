#!/usr/bin/env python3
import json
import sys
import urllib.request

def detect():
    # 1. Try ip-api.com (fast, no api key required)
    try:
        req = urllib.request.Request("http://ip-api.com/json", headers={"User-Agent": "curl/8.0"})
        with urllib.request.urlopen(req, timeout=4) as resp:
            data = json.loads(resp.read().decode())
            if data.get("status") == "success" and data.get("city"):
                return {
                    "success": True,
                    "city": data.get("city"),
                    "region": data.get("regionName", ""),
                    "country": data.get("country", ""),
                    "lat": data.get("lat"),
                    "lon": data.get("lon"),
                    "source": "ip-api"
                }
    except Exception:
        pass

    # 2. Try ipinfo.io
    try:
        req = urllib.request.Request("https://ipinfo.io/json", headers={"User-Agent": "curl/8.0"})
        with urllib.request.urlopen(req, timeout=4) as resp:
            data = json.loads(resp.read().decode())
            if data.get("city"):
                loc = data.get("loc", "").split(",")
                lat = float(loc[0]) if len(loc) > 0 else 0
                lon = float(loc[1]) if len(loc) > 1 else 0
                return {
                    "success": True,
                    "city": data.get("city"),
                    "region": data.get("region", ""),
                    "country": data.get("country", ""),
                    "lat": lat,
                    "lon": lon,
                    "source": "ipinfo"
                }
    except Exception:
        pass

    # 3. Try wttr.in directly
    try:
        req = urllib.request.Request("https://wttr.in/?format=j1", headers={"User-Agent": "curl/8.0"})
        with urllib.request.urlopen(req, timeout=5) as resp:
            data = json.loads(resp.read().decode())
            area = data.get("nearest_area", [{}])[0]
            city = area.get("areaName", [{}])[0].get("value")
            if city:
                lat = float(area.get("latitude", 0))
                lon = float(area.get("longitude", 0))
                region = area.get("region", [{}])[0].get("value", "")
                country = area.get("country", [{}])[0].get("value", "")
                return {
                    "success": True,
                    "city": city,
                    "region": region,
                    "country": country,
                    "lat": lat,
                    "lon": lon,
                    "source": "wttr"
                }
    except Exception:
        pass

    return {"success": False, "error": "Unable to determine location from IP services."}

if __name__ == "__main__":
    result = detect()
    print(json.dumps(result))
    if not result.get("success"):
        sys.exit(1)
