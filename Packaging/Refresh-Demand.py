"""Build PadChat's optional, expiring demand table from public market data.
Run from the source checkout. No account data, add-ons or credentials needed.
"""
import argparse
from datetime import datetime, timezone
from pathlib import Path
import json
import re
import time
import math
import tempfile
from urllib.request import Request, urlopen

URL = "https://auctionhouse.tk.gg/api/m/us-2-113"
DEST = Path(__file__).resolve().parents[1] / "PadChat" / "Demand.lua"


def search_index(names):
    # Bucket on the first two letters of each word. An auction keystroke
    # need only look at one bucket, without creating thousands of tables.
    buckets = {}
    for name, _ in sorted(names.items(), key=lambda pair: (-pair[1], pair[0])):
        words = re.findall("[a-z0-9]+", name.lower().replace("'", ""))
        for key in set("".join(words[i:])[:2] for i in range(len(words))):
            if len(key) == 2:
                buckets.setdefault(key, []).append(name)
    out = ["-- English item names only. Neither availability nor prices.", "P.auctionNames={"]
    for key in sorted(buckets):
        out.append(" ['%s']=[[" % key)
        group = buckets[key]
        out.extend("|".join(group[i:i+6]) for i in range(0, len(group), 6))
        out.append("]],")
    return out + ["}"]


def valid_name(name):
    return (isinstance(name, str) and re.fullmatch(r"""[A-Za-z0-9 "':.,()-]{2,80}""", name)
            and name.strip() == name and re.search("[A-Za-z]", name))


PRIMARY = "us-2-113"
MARKETS = {}
for region in ("us", "eu"):
    for group, mode, houses in ((1, "PvP", (110, 113, 116)), (2, "Normal", (111, 114, 117))):
        for number, side in zip(houses, ("alliance", "horde", "neutral")):
            label = "Blackwater" if side == "neutral" else side.title()
            key = f"{region}-2-{number}"
            MARKETS[key] = (group, side, region, number, f"{region.upper()} {mode} {label}")


def render(data, now, previous="", key=PRIMARY, report_only=False):
    if not isinstance(data, dict) or not isinstance(data.get("house"), dict):
        raise ValueError("Missing market")
    house = data["house"]
    # The public feed uses ruleset 2 in every URL. Check the region, group and faction together.
    group, side, region, number, label = MARKETS[key]
    if ((house.get("key"), house.get("grp"), house.get("faction"), house.get("region"), house.get("house"))
            != (key, group, side, region, number) or type(house["grp"]) is not int or type(house["house"]) is not int):
        raise ValueError("Wrong market")
    stamp_ms = data.get("t")
    if (type(stamp_ms) is not int or stamp_ms <= 0 or stamp_ms != house.get("snapshot")
            or not 0 <= now - stamp_ms // 1000 < 3600*36 or data.get("hours") != 24
            or house.get("hours", 24) != 24):
        raise ValueError("Missing, partial or stale market")
    at = stamp_ms // 1000
    prior = re.search(r"\{at=(\d+),house='" + re.escape(label) + "'", previous)
    if prior and int(prior[1]) > at:
        raise ValueError("Newer report already installed")
    stamp = datetime.fromtimestamp(at, timezone.utc).strftime("%d %b %H:%M UTC")
    fields, rows = data.get("f"), data.get("items")
    if (not isinstance(fields, list) or not all(isinstance(k, str) for k in fields)
            or "vol24" not in fields or len(fields) != len(set(fields))
            or not isinstance(rows, list) or house.get("items", len(rows)) != len(rows)):
        raise ValueError("Incomplete market or ambiguous fields")
    index = fields.index("vol24")
    hours = fields.index("flowHours") if "flowHours" in fields else None
    sure = fields.index("sure24") if "sure24" in fields else None
    items, names, confirmed, seen = {}, {}, {}, set()
    for row in rows:
        if not isinstance(row, dict) or not isinstance(row.get("o"), list) or len(row["o"]) != len(fields):
            raise ValueError("Incomplete item row")
        item, vol = row.get("id"), row["o"][index]
        if type(item) is not int or not 0 < item < 100000000 or item in seen:
            raise ValueError("Invalid or duplicate item")
        seen.add(item)
        if vol is not None and (type(vol) is not int or not 0 <= vol < 1000000000):
            raise ValueError("Invalid volume")
        coverage = row["o"][hours] if hours is not None else 24
        if coverage is not None and (type(coverage) is not int or not 0 <= coverage <= 24):
            raise ValueError("Invalid coverage")
        # An item with no or partial observations still belongs in autocomplete.
        daily = vol if coverage == 24 else None
        name = row.get("name")
        if not report_only and valid_name(name):
            names[name] = max(daily or 0, names.get(name, 0))
        if daily is None:
            continue
        items[item] = daily
        if sure is not None:
            count = row["o"][sure]
            if count is not None:
                if type(count) is not int or not 0 <= count <= daily:
                    raise ValueError("Invalid purchase subset")
                if count:
                    confirmed[item] = count
    if len(items) < 100:
        raise ValueError("Missing volume data")
    # Keep previously seen English names for unlisted items. Revalidate every
    # string, never execute an old Lua file or carry its prices or demand over.
    for group in re.findall(r"\['[a-z0-9]{2}'\]=\[\[\n(.*?)\]\],", '' if report_only else previous, re.S):
        for name in group.replace("|", "\n").splitlines():
            if valid_name(name):
                names.setdefault(name, 0)
    out = ["local _,P=...", "-- Inferred 24h volume from https://auctionhouse.tk.gg/data/ via Battle.net.",
           "P.marketReport={at=%d,house='%s',stamp='%s',units={" % (at, label, stamp)]

    def append_pairs(values):
        pairs = ["[%d]=%d," % v for v in sorted(values.items())]
        out.extend(" " + "".join(pairs[i:i+10]) for i in range(0,len(pairs),10))

    append_pairs(items)
    if confirmed:
        out.append("},confirmed={")
        append_pairs(confirmed)
    if report_only:
        return "\n".join(out[2:] + ["}}"]).replace("P.marketReport=", "", 1)
    return "\n".join(out + ["}}"] + search_index(names) + [""])


def bundle(load, now, previous):
    # Validate all houses before writing anything. Never interpolate feed
    # strings as Lua. Use one compact English name index for the search box.
    extra = ["P.marketReport.others={"]
    for key in [PRIMARY] + sorted(set(MARKETS) - {PRIMARY}):
        payload = load(key)
        if len(payload) > 16000000:
            raise ValueError("Oversized market response")
        data = json.loads(payload)
        result = render(data, now, previous, key, key != PRIMARY)
        fields = data["f"]
        if "flowHours" not in fields or sum(r["o"][fields.index("flowHours")] == 24 for r in data["items"]) < 1000:
            raise ValueError("Incomplete 24-hour report for " + key)
        if key == PRIMARY:
            main = result
        else:
            extra.append(" ['%s']=%s," % (MARKETS[key][-1], result))
    return main + "\n".join(extra + ["}", ""])


def save(payload, dest, now):
    if len(payload) > 16000000:
        raise ValueError("Oversized market response")
    previous = dest.read_text(encoding="ascii") if dest.exists() else ""
    if "P.marketReport.others={" in previous:
        raise ValueError("Single reports cannot replace the multi-market bundle.")
    result = render(json.loads(payload), now, previous)
    temp = dest.with_suffix(".lua.tmp")
    temp.write_bytes(result.encode("ascii"))
    temp.replace(dest)
    return result.splitlines()[2]


def fetch(key=PRIMARY):
    req = Request(URL.rsplit("/", 1)[0] + "/" + key, headers={"User-Agent": "PadChat/0.2.4 (WoW Forever addon, local snapshot)",
                                "Accept": "application/json"})
    with urlopen(req, timeout=25) as response:
        return response.read(16000001)


def refresh_installed(addon, state, now, download=fetch):
    """One manual update, no game automation or account access."""
    addon, state = Path(addon), Path(state)
    dest = addon / "Demand.lua"
    toc = addon / "PadChat.toc"
    if (addon.name != "PadChat" or addon.resolve() != addon.absolute() or dest.is_symlink()
            or toc.is_symlink() or not dest.is_file() or not toc.is_file()):
        raise ValueError("Choose an existing, unredirected PadChat folder.")
    manifest = toc.read_text(encoding="utf-8-sig").splitlines()
    original = dest.read_bytes()
    previous = original.decode("ascii").replace("\r\n", "\n")
    stamp = re.search(r"P\.marketReport=\{at=(\d+),house='US PvP Horde'", previous)
    if ("## Title: PadChat" not in manifest or "Demand.lua" not in manifest or not stamp
            or "P.auctionNames={" not in previous or "tk.gg/data/" not in previous):
        raise ValueError("This installation uses a different market report.")
    if addon.resolve() in (state.resolve(), *state.resolve().parents):
        raise ValueError("Keep backups outside the addon.")
    state.mkdir(parents=True, exist_ok=True)
    # A marker is written even if the provider returns an error. Never loop.
    marker = state / "last-attempt"
    last = max(int(stamp[1]), marker.stat().st_mtime if marker.exists() else 0)
    if now - last < 3600:
        wait = max(1, math.ceil((3600 - now + last) / 60))
        return f"Already checked recently. Try again in {wait} min."
    lockfile = state / "updating.lock"
    if lockfile.is_file() and now - lockfile.stat().st_mtime >= 3600:
        lockfile.unlink()
    with lockfile.open("xb"):
        pass
    try:
        marker.touch()
        multiple = "P.marketReport.others={" in previous
        if multiple:
            new = bundle(download, now, previous)
            if new == previous:
                return "Already up to date. No reload needed."
        else:
            payload = download()
            if len(payload) > 16000000:
                raise ValueError("Oversized market response")
            data = json.loads(payload)
            new = render(data, now, previous)
            day = data["f"].index("flowHours") if "flowHours" in data["f"] else None
            if day is None or sum(r["o"][day] == 24 for r in data["items"]) < 1000:
                raise ValueError("Incomplete day or item catalogue")
            if data["t"] // 1000 == int(stamp[1]):
                return "Already up to date. No reload needed."
        backup = state / ("Demand-" + stamp[1] + "-" + str(int(now)) + ".bak")
        if not backup.exists():
            with backup.open("xb") as f:
                f.write(original)
        if backup.read_bytes() != original:
            raise ValueError("Backup verification failed.")
        updated = new.encode("ascii")
        with tempfile.NamedTemporaryFile(dir=addon, prefix="Demand-", suffix=".tmp", delete=False) as temp:
            temp_name = Path(temp.name)
            temp.write(updated)
        try:
            if temp_name.read_bytes() != updated or dest.read_bytes() != original:
                raise ValueError("Files changed. Check the installation before retrying.")
            temp_name.replace(dest)
        finally:
            if temp_name.exists():
                temp_name.unlink()
        if dest.read_bytes() != updated:
            raise OSError("Verification failed. Previous file saved in " + str(backup))
        if multiple:
            return "12 markets updated. Reload once when safe if WoW is open."
        dt = datetime.fromtimestamp(data["t"] // 1000, timezone.utc).astimezone()
        return ("US PvP Horde updated to " + dt.strftime("%d %b %H:%M local time.")
                + "\nIf WoW is open, reload the UI once when safe. Otherwise launch normally.")
    finally:
        lockfile.unlink()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--snapshot", type=Path, help="Previously downloaded JSON overview")
    parser.add_argument("--installed", type=Path, help="Refresh only this local PadChat installation")
    parser.add_argument("--state", type=Path, help="Folder for hourly limit and backups")
    args = parser.parse_args()
    if args.installed:
        if args.snapshot or not args.state:
            parser.error("--installed requires --state and uses the public report")
        try:
            print(refresh_installed(args.installed, args.state, time.time()))
        except (OSError, ValueError, KeyError, TypeError, RecursionError) as err:
            raise SystemExit("Market update stopped. " + str(err))
        raise SystemExit(0)
    if args.snapshot:
        if DEST.exists() and b"P.marketReport.others={" in DEST.read_bytes():
            parser.error("Single reports cannot replace the multi-market bundle.")
        print(save(args.snapshot.read_bytes(), DEST, time.time()))
    else:
        print(refresh_installed(DEST.parent, DEST.parent.parent / ".market-cache", time.time()))
