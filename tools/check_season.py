#!/usr/bin/env python3
"""Semi-automatic upkeep of data/season.json. Runs daily on GitHub.

What it does on its own:
  1. asks Raider.IO which dungeons are in the current M+ season
     - new dungeons are added with an empty spell list
     - dungeons that left the season move to data/archive/<season>.json
  2. reads the raids of the newest expansion (all languages) from the Blizzard Game Data API
     (needs the secrets BLIZZARD_CLIENT_ID and BLIZZARD_CLIENT_SECRET)

The workflow opens a pull request with the changes, so nothing reaches players
without a look from you.
"""
import base64
import csv
import datetime as dt
import io
import json
import os
import pathlib
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "season.json"
ARCHIVE = ROOT / "data" / "archive"
UA = {"User-Agent": "PremadeCompass-data-bot (github actions)"}
# all WoW client languages; mob names are filled in for each of them
LOCALES = ("enUS", "deDE", "frFR", "esES", "esMX", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW")

report = []


def say(msg):
    print(msg)
    report.append(msg)


def get(url, timeout=60):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read().decode("utf-8")


def parse_time(s):
    if not s:
        return None
    return dt.datetime.fromisoformat(s.replace("Z", "+00:00"))


# ---------------------------------------------------------------- Raider.IO
def current_season(expansion_id):
    # also look one expansion ahead, so a new expansion is picked up without a code change
    seasons = []
    for exp in (expansion_id, expansion_id + 1):
        try:
            raw = json.loads(get(f"https://raider.io/api/v1/mythic-plus/static-data?expansion_id={exp}"))
            seasons.extend(raw.get("seasons", []))
        except Exception:
            if exp == expansion_id:
                raise
    now = dt.datetime.now(dt.timezone.utc)
    best = None
    for s in seasons:
        start = parse_time((s.get("starts") or {}).get("eu"))
        if not start or start > now or not s.get("dungeons"):
            continue
        if best is None or start > parse_time(best["starts"]["eu"]):
            best = s
    return best


def sync_dungeons(data):
    exp = data.get("raiderio_expansion_id", 11)
    try:
        season = current_season(exp)
    except Exception as e:  # network or format problem: keep data as it is
        say(f"⚠️ Raider.IO nicht erreichbar ({e}), Dungeon-Liste unverändert.")
        return
    if not season:
        say("⚠️ Raider.IO kennt keine laufende Season, Dungeon-Liste unverändert.")
        return

    slug = season.get("slug")
    prev = data.get("season_slug")
    if prev != slug:
        say(f"🆕 Neue Season erkannt: **{season.get('name')}** ({slug})")
        data["season_slug"] = slug
        data["season"] = {"enUS": season.get("name")}

    wanted = {}
    for d in season["dungeons"]:
        cid = d.get("challenge_mode_id")
        if cid:
            wanted[cid] = d

    keep, gone = [], []
    for d in data.get("dungeons", []):
        (keep if d["id"] in wanted else gone).append(d)

    if gone:
        ARCHIVE.mkdir(parents=True, exist_ok=True)
        path = ARCHIVE / f"{prev or 'old'}.json"
        old = json.loads(path.read_text(encoding="utf-8")) if path.exists() else []
        old.extend(gone)
        path.write_text(json.dumps(old, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        for d in gone:
            say(f"📦 Nicht mehr in der Season, archiviert: {d['name'].get('enUS', d['id'])}")

    have = {d["id"] for d in keep}
    for cid, d in wanted.items():
        if cid not in have:
            keep.append({"id": cid, "name": {"enUS": d.get("name")}})
            say(f"➕ Neuer Dungeon in der Season: **{d.get('name')}** (ID {cid})")
    order = list(wanted)
    keep.sort(key=lambda d: order.index(d["id"]) if d["id"] in order else 999)
    data["dungeons"] = keep


# ---------------------------------------------------------------- raids (Blizzard Game Data API)
BLIZZ_LOCALES = {"en_US": "enUS", "de_DE": "deDE", "fr_FR": "frFR", "es_ES": "esES", "es_MX": "esMX",
                 "it_IT": "itIT", "pt_BR": "ptBR", "ru_RU": "ruRU", "ko_KR": "koKR", "zh_CN": "zhCN", "zh_TW": "zhTW"}
API = "https://eu.api.blizzard.com"


def blizzard_token():
    cid, secret = os.environ.get("BLIZZARD_CLIENT_ID"), os.environ.get("BLIZZARD_CLIENT_SECRET")
    if not (cid and secret):
        return None
    auth = base64.b64encode(f"{cid}:{secret}".encode()).decode()
    req = urllib.request.Request("https://oauth.battle.net/token", data=b"grant_type=client_credentials",
                                 headers={**UA, "Authorization": "Basic " + auth})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode("utf-8"))["access_token"]


def api(path, token):
    # no "locale" parameter: the answer then holds the name in every language
    req = urllib.request.Request(f"{API}{path}{'&' if '?' in path else '?'}namespace=static-eu",
                                 headers={**UA, "Authorization": "Bearer " + token})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode("utf-8"))


def names_of(value):
    if isinstance(value, str):
        return {"enUS": value}
    return {BLIZZ_LOCALES[k]: v for k, v in (value or {}).items() if k in BLIZZ_LOCALES and v}


def sync_raids(data):
    """Raids of the Adventure Guide's \"Current Season\" tier (else the newest expansion) from the Blizzard Game Data API, with names in every language.
    'id' is the Adventure Guide (journal) instance ID; the addon reads the localised name from the client.
    Entries listed in "raid_exclude" (journal IDs, e.g. world boss pseudo-raids) are skipped."""
    try:
        token = blizzard_token()
    except Exception as e:
        say(f"⚠️ Blizzard-Anmeldung fehlgeschlagen ({e}), Raid-Liste unverändert.")
        return
    if not token:
        say("⚠️ BLIZZARD_CLIENT_ID/SECRET fehlen, Raid-Liste unverändert.")
        return
    try:
        index = api("/data/wow/journal-expansion/index", token)
        tiers = index["tiers"]
        # the Adventure Guide has a "Current Season" tier with only this season's raids; else the newest expansion
        seasonal = [t for t in tiers if "current season" in " ".join(names_of(t.get("name")).values()).lower()
                    or "aktuelle saison" in " ".join(names_of(t.get("name")).values()).lower()]
        newest = max(seasonal or tiers, key=lambda t: t["id"])
        exp = api(f"/data/wow/journal-expansion/{newest['id']}", token)
        raids = []
        for r in exp.get("raids", []):
            if r["id"] in data.get("raid_exclude", []):
                continue
            inst = api(f"/data/wow/journal-instance/{r['id']}", token)
            raids.append({"id": r["id"], "name": names_of(inst.get("name") or r.get("name"))})
    except Exception as e:
        say(f"⚠️ Blizzard-API nicht erreichbar ({e}), Raid-Liste unverändert.")
        return
    if not raids:
        say("⚠️ Blizzard-API lieferte keine Raids, Raid-Liste unverändert.")
        return
    if raids != data.get("raids"):
        say("🏰 Raids der Erweiterung " + str(names_of(newest.get("name")).get("enUS", newest["id"])) + ": "
            + ", ".join(r["name"].get("enUS", str(r["id"])) for r in raids))
        data["raids"] = raids


def main():
    data = json.loads(DATA.read_text(encoding="utf-8"))
    before = json.dumps(data, sort_keys=True)
    sync_dungeons(data)
    sync_raids(data)
    if json.dumps(data, sort_keys=True) != before:
        DATA.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        say("Änderungen geschrieben.")
    else:
        say("Keine Änderungen.")

    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write("## PremadeCompass Season-Check\n\n" + "\n".join(f"- {r}" for r in report) + "\n")
    pr_body = ROOT / ".pr-body.md"
    pr_body.write_text("Automatischer Season-Check:\n\n" + "\n".join(f"- {r}" for r in report) +
                       "\n\nBitte prüfen und mergen. Nach dem Merge baut GitHub automatisch eine neue"
                       " Version und lädt sie auf CurseForge hoch.\n", encoding="utf-8")


if __name__ == "__main__":
    main()
