#!/usr/bin/env python3
"""Extend the pinned Flipper-IRDB catalog with the other fixed-state devices.

Run tool/build_sample_catalog.py first (it writes the TV catalog), then:

    python tool/build_extra_catalog.py

The script downloads eligible files from the pinned commit, maps their button
names onto the app's logical actions using conservative aliases, keeps only
files whose parsed protocols are supported by IRVEX, and writes curated entries
plus the Midea AC profile into assets/irdb/sample_catalog.json.
"""

from __future__ import annotations

import concurrent.futures
import json
import re
import sys
import urllib.request
from pathlib import Path

COMMIT = "677dcea60a8bcfb4071062bbb6bf518768505628"
REPO = "https://github.com/Lucaslhm/Flipper-IRDB"
RAW_BASE = f"https://raw.githubusercontent.com/Lucaslhm/Flipper-IRDB/{COMMIT}"
OUT_DIR = Path("assets/irdb")
DEVICE_DIR = OUT_DIR / "devices"
MANIFEST = OUT_DIR / "sample_catalog.json"

SUPPORTED_PROTOCOLS = {
    "NEC",
    "NECext",
    "Samsung32",
    "RC5",
    "RC5X",
    "RC6",
    "SIRC",
    "SIRC15",
    "SIRC20",
    "Kaseikyo",
}

DIGITS = {f"digit{i}": [str(i)] for i in range(10)}


def norm(name: str) -> str:
    return re.sub(r"[^a-z0-9]", "", name.lower())


def act(*aliases: str) -> list[str]:
    return [norm(a) for a in aliases]


# Logical actions and conservative button-name aliases. A missing action stays
# missing; it is never replaced with a different key.
CATEGORY_SPECS = {
    "fan": {
        "dirs": ["Fans"],
        "actions": {
            "power": act("power", "power on/off", "on/off", "powerbutton"),
            "speedUp": act("speed up", "speedup", "speed+", "speed", "fan speed", "fanup", "faster", "speedplus"),
            "speedDown": act("speed down", "speeddown", "speed-", "speedminus", "fandown", "slower"),
            "oscillate": act("oscillate", "oscillation", "swing", "rotate", "rotation", "swing l/r", "swinglr", "osc"),
            "timer": act("timer", "time", "set timer", "timer off", "timer on"),
            "windMode": act("wind mode", "windmode", "wind", "mode", "fan mode", "fanmode", "breeze", "natural", "wind type"),
        },
        "primary": ["power"],
        "confirm": ["speedUp", "oscillate", "windMode", "timer"],
        "preferred": ["atomberg", "bionaire", "honeywell", "lasko", "dyson", "xiaomi", "bajaj", "orient", "havells", "crompton", "symphony", "bush", "anko", "kogan", "ecostyle"],
        "limit": 6,
    },
    "light": {
        "dirs": ["LED_Lighting"],
        "actions": {
            "power": act("power", "on/off", "power on/off"),
            "on": act("on", "turn on", "power on"),
            "off": act("off", "turn off", "power off"),
            "brightnessUp": act("bright+", "bright up", "brightness up", "brightness+", "brighter", "bright", "brightness", "dimmer up", "brightnessplus"),
            "brightnessDown": act("bright-", "bright down", "brightness down", "brightness-", "dim", "dimmer", "brightnessminus", "dim-"),
            "colorRed": act("red", "red button", "color red"),
            "colorGreen": act("green", "green button", "color green"),
            "colorBlue": act("blue", "blue button", "color blue"),
            "colorWhite": act("white", "white button", "color white", "w"),
            "colorOrange": act("orange", "orange button", "color orange"),
            "colorYellow": act("yellow", "yellow button", "color yellow"),
            "colorCyan": act("cyan", "cyan button", "color cyan", "light blue"),
            "colorPurple": act("purple", "purple button", "color purple", "violet"),
            "effectFlash": act("flash", "flash button", "effect flash"),
            "effectStrobe": act("strobe", "strobe button", "effect strobe"),
            "effectFade": act("fade", "fade button", "effect fade"),
            "effectSmooth": act("smooth", "smooth button", "effect smooth"),
        },
        "primary": ["power", "on"],
        "confirm": ["brightnessUp", "brightnessDown", "colorWhite", "colorRed", "effectFlash", "effectSmooth", "off"],
        "preferred": ["govee", "philips", "led", "rgb", "bouge", "rgbw", "ledstrip", "led light", "daylight", "wiz", "tuya", "magic", "dream", "lume", "nexlux", "suyoo", "amazon"],
        "limit": 6,
    },
    "stb": {
        "dirs": ["Cable_Boxes", "DVB-T", "Streaming_Devices"],
        "actions": {
            "power": act("power", "power on/off", "on/off"),
            "guide": act("guide", "epg", "tv guide", "program guide"),
            "info": act("info", "display", "status"),
            "channelUp": act("ch next", "chnext", "channel up", "channelup", "ch up", "chup", "chan up", "ch+", "channel+", "program up", "page up"),
            "channelDown": act("ch prev", "chprev", "channel down", "channeldown", "ch down", "chdown", "chan down", "ch-", "channel-", "program down", "page down"),
            "dpadUp": act("up", "up arrow", "arrow up", "cursor up"),
            "dpadDown": act("down", "down arrow", "arrow down", "cursor down"),
            "dpadLeft": act("left", "left arrow", "arrow left", "cursor left"),
            "dpadRight": act("right", "right arrow", "arrow right", "cursor right"),
            "ok": act("ok", "enter", "select", "ok/enter"),
            "back": act("back", "return", "exit", "last"),
            "colorRed": act("red", "red button", "f1"),
            "colorGreen": act("green", "green button", "f2"),
            "colorYellow": act("yellow", "yellow button", "f3"),
            "colorBlue": act("blue", "blue button", "f4"),
            "record": act("record", "rec", "dvr", "pvr", "rec button"),
            **DIGITS,
        },
        "primary": ["power"],
        "confirm": ["channelUp", "guide", "home", "ok", "info", "menu", "playPause"],
        "preferred": ["xfinity", "comcast", "directv", "dish", "sky", "virgin", "roku", "humax", "arris", "motorola", "samsung", "lg", "huawei", "technicolor", "verizon", "at&t", "cox", "bell", "foxtel", "dstv"],
        "limit": 6,
    },
    "projector": {
        "dirs": ["Projectors"],
        "actions": {
            "powerOn": act("power on", "poweron", "on", "power", "turn on", "power on/off"),
            "powerOff": act("power off", "poweroff", "off", "standby", "turn off"),
            "source": act("source", "input", "hdmi", "input select", "signal", "vga", "av", "source select"),
            "menu": act("menu", "setup", "settings", "osd"),
            "dpadUp": act("up", "up arrow", "arrow up"),
            "dpadDown": act("down", "down arrow", "arrow down"),
            "dpadLeft": act("left", "left arrow", "arrow left"),
            "dpadRight": act("right", "right arrow", "arrow right"),
            "ok": act("ok", "enter", "select"),
            "back": act("back", "return", "exit", "esc"),
            "keystoneUp": act("keystone up", "keystoneup", "keystone+", "keystone +", "keystone", "trap up", "keystone plus"),
            "keystoneDown": act("keystone down", "keystonedown", "keystone-", "keystone -", "trap down", "keystone minus"),
            "zoomIn": act("zoom in", "zoomin", "zoom+", "zoom +", "zoom in+"),
            "zoomOut": act("zoom out", "zoomout", "zoom-", "zoom -"),
            "freeze": act("freeze", "freeze image", "image freeze", "hold"),
            "blank": act("blank", "blank screen", "screen blank", "black screen", "av mute", "video mute", "blanking"),
        },
        "primary": ["powerOn", "power"],
        "confirm": ["source", "menu", "zoomIn", "keystoneUp", "freeze", "blank", "ok"],
        "preferred": ["benq", "epson", "optoma", "acer", "viewsonic", "sony", "panasonic", "xiaomi", "anker", "lg", "samsung", "vivitek", "nec", "sharp", "hitachi", "jvc", "inFocus".lower(), "dell"],
        "limit": 6,
    },
    "speaker": {
        "dirs": ["SoundBars", "Speakers", "Audio_and_Video_Receivers"],
        "actions": {
            "power": act("power", "power on/off", "on/off", "powerbutton"),
            "volumeUp": act("vol up", "volup", "volume up", "volumeup", "vol+", "volume+", "vol+", "volume plus", "vol up", "vup"),
            "volumeDown": act("vol down", "voldown", "volume down", "volumedown", "vol-", "volume-", "vol dn", "vol dwn", "voldwn", "volume minus", "vdn"),
            "mute": act("mute", "muting"),
            "input": act("input", "source", "input select", "aux", "bluetooth", "bt", "hdmi", "optical", "tv", "line", "input source", "function"),
            "bassUp": act("bass+", "bass up", "bassup", "bass +", "bass plus", "bass inc"),
            "bassDown": act("bass-", "bass down", "bassdown", "bass -", "bass minus", "bass min"),
            "trebleUp": act("treble+", "treble up", "trebleup", "treble +", "treble plus", "treble inc"),
            "trebleDown": act("treble-", "treble down", "trebledown", "treble -", "treble minus", "treble min"),
            "playPause": act("play/pause", "playpause", "play pause", "pause/play", "play/pause button"),
            "previous": act("previous", "prev", "skip back", "skip previous", "prev track", "previous track"),
            "next": act("next", "skip forward", "skip next", "next track", "forward track"),
        },
        "primary": ["power"],
        "confirm": ["volumeUp", "mute", "playPause", "input", "next"],
        "preferred": ["bose", "samsung", "lg", "sony", "jbl", "yamaha", "denon", "polk", "vizio", "sonos", "edifier", "philips", "panasonic", "onkyo", "pioneer", "harman", "creative", "ultimate"],
        "limit": 6,
    },
    "dvd": {
        "dirs": ["DVD_Players", "Blu-Ray"],
        "actions": {
            "power": act("power", "power on/off", "on/off"),
            "eject": act("eject", "open/close", "open close", "open", "eject button"),
            "play": act("play", "play button"),
            "pause": act("pause", "pause button"),
            "stop": act("stop", "stop button"),
            "rewind": act("rewind", "rew", "rev", "fast rewind", "fast backward", "backward", "skip back"),
            "forward": act("forward", "ff", "fast forward", "fastforward", "fast forwrd", "fast fwd", "skip forward"),
            "menu": act("menu", "dvd menu", "title", "top menu", "disc menu", "main menu"),
            "dpadUp": act("up", "up arrow", "arrow up"),
            "dpadDown": act("down", "down arrow", "arrow down"),
            "dpadLeft": act("left", "left arrow", "arrow left"),
            "dpadRight": act("right", "right arrow", "arrow right"),
            "ok": act("ok", "enter", "select"),
            "back": act("back", "return", "exit", "esc"),
        },
        "primary": ["power"],
        "confirm": ["play", "pause", "ok", "menu", "eject", "stop"],
        "preferred": ["sony", "panasonic", "philips", "pioneer", "lg", "oppo", "magnavox", "toshiba", "samsung", "denon", "insignia"],
        "limit": 6,
    },
}

SKIP_BRAND_WORDS = (
    "unknown",
    "generic",
    "universal",
    "noname",
    "other",
    "brand",
    "misc",
    "no-name",
)


def fetch(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": "irvex-catalog-builder"})
    with urllib.request.urlopen(req, timeout=60) as response:
        return response.read()


def parse_file(text: str):
    if not re.search(r"^Filetype:\s*IR signals file\s*$", text, re.M):
        return None
    protocols = set(re.findall(r"^protocol:\s*(.+)$", text, re.M))
    if protocols - SUPPORTED_PROTOCOLS:
        return None
    raw_blocks = re.split(r"(?m)^#\s*$", text)
    # Each block of a raw/parsed signal has exactly one name/type. Do a light
    # structural check without duplicating the Dart importer.
    if len(re.findall(r"(?m)^type:\s*raw\s*$", text)) > 0:
        # Raw files are allowed; keep them only if every raw block has data.
        pass
    lines = text.splitlines()
    entries = []
    current = None
    for line in lines:
        s = line.strip()
        if not s:
            continue
        if s.startswith("#"):
            if current:
                entries.append(current)
                current = None
            continue
        if ":" not in s:
            return None
        key, value = [p.strip() for p in s.split(":", 1)]
        if key.lower() == "name":
            if current:
                entries.append(current)
            current = {"name": value}
        elif current is not None:
            current[key.lower()] = value
    if current:
        entries.append(current)
    names = [e["name"] for e in entries if e.get("name")]
    if not names:
        return None
    # Validate raw data sizes and parsed 4-byte fields (mirrors .ir v1 rules).
    for e in entries:
        typ = e.get("type", "").lower()
        if typ == "raw":
            data = e.get("data", "").split()
            if not data or len(data) > 1024:
                return None
            try:
                if any(int(x) <= 0 for x in data):
                    return None
                int(e.get("frequency", "0"))
                float(e.get("duty_cycle", "0.33"))
            except ValueError:
                return None
        elif typ == "parsed":
            for key in ("address", "command"):
                parts = e.get(key, "").split()
                if len(parts) != 4 or any(not re.fullmatch(r"[0-9a-fA-F]{2}", p) for p in parts):
                    return None
        else:
            return None
    return names


def map_actions(names: list[str], aliases: dict[str, list[str]]) -> dict[str, str]:
    normalized = [(name, norm(name)) for name in names]
    used: set[str] = set()
    mapping: dict[str, str] = {}
    for action, alias_list in aliases.items():
        for alias in alias_list:
            for name, n in normalized:
                if name in used:
                    continue
                if n == alias:
                    mapping[action] = name
                    used.add(name)
                    break
            if action in mapping:
                break
    return mapping


def candidate_brands(brand_dir: str) -> bool:
    low = brand_dir.lower()
    return not any(word in low for word in SKIP_BRAND_WORDS)


def main() -> int:
    if not MANIFEST.exists():
        raise SystemExit("Run tool/build_sample_catalog.py first.")
    DEVICE_DIR.mkdir(parents=True, exist_ok=True)

    tree_url = f"https://api.github.com/repos/Lucaslhm/Flipper-IRDB/git/trees/{COMMIT}?recursive=1"
    tree = json.loads(fetch(tree_url))
    if tree.get("truncated"):
        raise SystemExit("GitHub tree is truncated; cannot build full catalog.")

    blobs = [
        (item["path"], item.get("size", 0))
        for item in tree["tree"]
        if item.get("type") == "blob" and item["path"].endswith(".ir")
    ]

    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    # Keep the curated TV entries; rebuild all extra categories and AC.
    code_sets = [c for c in manifest["codeSets"] if c["categoryId"] == "tv"]
    popular = {k: v for k, v in manifest.get("popularBrands", {}).items() if k == "tv"}
    existing_assets = {c["asset"] for c in code_sets}

    extra_outputs: list[dict] = []

    for category, spec in CATEGORY_SPECS.items():
        candidates: list[tuple[str, int, str, str]] = []
        dirs = tuple(d + "/" for d in spec["dirs"])
        for path, size in blobs:
            if not path.startswith(dirs):
                continue
            parts = path.split("/")
            if len(parts) < 3:
                continue
            brand_dir = parts[1]
            if not candidate_brands(brand_dir) or parts[-1].startswith("."):
                continue
            if size < 120 or size > 9000:
                continue
            if "universal" in parts[-1].lower() or "unknown" in parts[-1].lower():
                continue
            candidates.append((path, size, brand_dir, parts[-1]))
        # Up to 3 largest files per brand; largest usually has the most keys.
        by_brand: dict[str, list[tuple[str, int, str, str]]] = {}
        for c in candidates:
            by_brand.setdefault(c[2], []).append(c)
        picks: list[tuple[str, int, str, str]] = []
        for brand, items in by_brand.items():
            items.sort(key=lambda x: x[1], reverse=True)
            picks.extend(items[:3])

        def evaluate(item):
            path, size, brand_dir, filename = item
            try:
                raw = fetch(f"{RAW_BASE}/{path}")
                text = raw.decode("utf-8-sig")
            except Exception:
                return None
            names = parse_file(text)
            if not names:
                return None
            mapping = map_actions(names, spec["actions"])
            if not any(a in mapping for a in spec["primary"]):
                return None
            test_action = next(a for a in spec["primary"] if a in mapping)
            confirm = next(
                (a for a in spec["confirm"] if a in mapping and a != test_action),
                None,
            )
            if confirm is None:
                return None
            preferred = any(p in brand_dir.lower().replace("_", "") for p in spec["preferred"])
            score = len(mapping) + (4 if preferred else 0)
            variant = None
            if category == "light":
                variant = "44_key" if (len(names) >= 32 or "44" in filename.lower()) else "24_key"
            return {
                "path": path,
                "size": size,
                "brand": brand_dir.replace("_", " "),
                "filename": filename,
                "names": names,
                "mapping": mapping,
                "score": score,
                "raw": raw,
                "variant": variant,
            }

        results = []
        with concurrent.futures.ThreadPoolExecutor(max_workers=16) as pool:
            for result in pool.map(evaluate, picks):
                if result is not None:
                    results.append(result)

        # Best file per brand.
        best_by_brand: dict[str, dict] = {}
        display_names: dict[str, str] = {}
        for r in results:
            key = r["brand"].lower()
            display_names.setdefault(key, r["brand"])
            if key not in best_by_brand or r["score"] > best_by_brand[key]["score"]:
                best_by_brand[key] = r

        ranked = sorted(best_by_brand.items(), key=lambda kv: (-kv[1]["score"], kv[0]))
        chosen = [r for _, r in ranked[: spec["limit"]]]

        # Make sure lights include both common controller layouts where the DB
        # has both.
        if category == "light":
            for wanted in ("24_key", "44_key"):
                if not any(c["variant"] == wanted for c in chosen):
                    fallback = next(
                        (r for _, r in ranked if r["variant"] == wanted and r not in chosen),
                        None,
                    )
                    if fallback:
                        chosen[-1] = fallback

        for r in chosen:
            brand = display_names[r["brand"].lower()].title().replace(" And ", " & ")
            brand = r["brand"].title()
            model = Path(r["filename"]).stem.replace("_", " ")
            model = re.sub(r"^" + re.escape(brand) + r"\s*", "", model, flags=re.I).strip() or model
            code_set_id = f"{category}-{re.sub(r'[^a-z0-9]+', '-', brand.lower()).strip('-')}-{re.sub(r'[^a-z0-9]+', '-', model.lower()).strip('-')}"
            asset_path = f"assets/irdb/devices/{category}__{r['brand'].replace(' ', '_')}__{r['filename']}"
            Path(asset_path).write_bytes(r["raw"])
            entry = {
                "id": code_set_id,
                "categoryId": "set_top_box" if category == "stb" else category,
                "brand": r["brand"],
                "model": model,
                "sourcePath": r["path"],
                "sourceUrl": f"{REPO}/blob/{COMMIT}/{r['path']}",
                "asset": asset_path,
                "actionCount": len(r["mapping"]),
                "actions": r["mapping"],
            }
            if r["variant"]:
                entry["layoutVariant"] = r["variant"]
            extra_outputs.append(entry)
            print(f"ok  {code_set_id:52s} {len(r['mapping']):2d} actions  {r['variant'] or ''}")

        # Popular list: preferred brands that made the cut, then top scores.
        popular[category] = [display_names[k] for k, _ in ranked[:3]]

    # Curated common 24-key and 44-key LED controller layouts. These files are
    # copied verbatim from the pinned commit like every other Flipper source.
    curated_lights = [
        (
            "led-lethe-24-key",
            "Lethe",
            "24-key RGB LED controller",
            "LED_Lighting/Lethe/Lethe_RGB_LED_full.ir",
            "24_key",
            {
                "on": "On",
                "off": "Off",
                "brightnessUp": "Light_up",
                "brightnessDown": "Light_dn",
                "colorRed": "Red_0",
                "colorGreen": "Green_0",
                "colorBlue": "Blue_0",
                "colorWhite": "White",
                "effectFlash": "Flash",
                "effectStrobe": "Strobe",
                "effectFade": "Fade",
                "effectSmooth": "Smooth",
            },
        ),
        (
            "led-generic-44-key",
            "Generic",
            "44-key RGB controller",
            "LED_Lighting/Unknown/44_Button_Generic_LED.ir",
            "44_key",
            {
                "power": "POWER",
                "brightnessUp": "Led_UP",
                "brightnessDown": "Led_DOWN",
                "colorRed": "Red",
                "colorGreen": "Green",
                "colorBlue": "Blue",
                "colorWhite": "White",
                "colorOrange": "Orange",
                "colorPurple": "Purple",
                "colorPink": "Pink",
                "effectFlash": "Flash",
                "effectFade": "Fade3",
            },
        ),
    ]
    for code_set_id, brand, model, source_path, variant, mapping in curated_lights:
        raw = fetch(f"{RAW_BASE}/{source_path}")
        filename = source_path.rsplit("/", 1)[-1]
        asset_path = f"assets/irdb/devices/light__{brand}__{filename}"
        Path(asset_path).write_bytes(raw)
        extra_outputs.append(
            {
                "id": code_set_id,
                "categoryId": "light",
                "brand": brand,
                "model": model,
                "sourcePath": source_path,
                "sourceUrl": f"{REPO}/blob/{COMMIT}/{source_path}",
                "asset": asset_path,
                "actionCount": len(mapping),
                "actions": mapping,
                "layoutVariant": variant,
            }
        )
        print(f"ok  {code_set_id:52s} {len(mapping):2d} actions  {variant} (curated)")
    popular["light"] = ["Sylvania", "Lethe", "Generic", "AuraLED"]

    # Air-conditioner profiles that are encoded from full state, not raw files.
    ac_sets = [
        {
            "id": "ac-midea-48bit",
            "categoryId": "air_conditioner",
            "brand": "Midea",
            "model": "Midea 48-bit AC",
            "acProfile": "midea",
            "sourcePath": "Midea 48-bit protocol (IRremoteESP8266 issue #1342 / ir_Midea.h documentation)",
            "sourceUrl": "https://github.com/crankyoldgit/IRremoteESP8266/blob/master/src/ir_Midea.h",
            "actions": {},
        },
        {
            "id": "ac-generic-midea",
            "categoryId": "air_conditioner",
            "brand": "Generic",
            "model": "Midea-compatible AC",
            "acProfile": "midea",
            "sourcePath": "Midea 48-bit protocol (generic Midea-compatible profile)",
            "sourceUrl": "https://github.com/crankyoldgit/IRremoteESP8266/blob/master/src/ir_Midea.h",
            "actions": {},
        },
    ]
    popular["air_conditioner"] = ["Midea", "Generic"]
    popular["set_top_box"] = popular.pop("stb", [])

    manifest["schemaVersion"] = 2
    manifest["codeSets"] = code_sets + extra_outputs + ac_sets
    manifest["popularBrands"] = popular
    manifest["categoriesWithCodes"] = [
        "tv", "air_conditioner", "light", "fan", "set_top_box", "projector", "speaker", "dvd"
    ]
    manifest["acProfiles"] = {
        "midea": {
            "label": "Midea 48-bit full-state",
            "notes": "Every command sends the complete power/mode/temperature/fan/sleep/timer state; swing and turbo changes append Midea's special toggle frames.",
            "sourceUrl": "https://github.com/crankyoldgit/IRremoteESP8266/blob/master/src/ir_Midea.h",
        }
    }
    manifest["database"]["licenseNotice"] = (
        "Flipper-IRDB's LICENSE is CC0 1.0 Universal. Its README states that submissions are "
        "licensed under CC0-1.0, while commits prior to 2319685f2cbf0cd3f809609622cade14d24fb819 "
        f"are not covered by that statement. Every Flipper file bundled here is copied from pinned commit {COMMIT}. "
        "The Midea AC encoder is a clean-room implementation from the publicly documented protocol fields "
        "and does not include code from IRremoteESP8266 (GPL-3.0)."
    )
    MANIFEST.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"\nWrote {len(extra_outputs)} extra Flipper code sets + {len(ac_sets)} AC profiles.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
