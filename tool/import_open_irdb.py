#!/usr/bin/env python3
"""Build the expanded offline IR catalog from open IR databases.

Sources (both pinned by commit so the output is repeatable):
  * Flipper-IRDB  (CC0-1.0)  https://github.com/Lucaslhm/Flipper-IRDB
  * probonopd/irdb (see its LICENSE.md; notice required)
    https://github.com/probonopd/irdb

Run from the repository root:

    python tool/import_open_irdb.py
    python tool/import_open_irdb.py --flipper-dir /path/to/Flipper-IRDB \\
        --irdb-dir /path/to/irdb

Without --flipper-dir/--irdb-dir the script downloads the pinned commit
tarballs into a temporary directory. Existing catalog code sets are preserved
byte-for-byte in meaning (same IDs, actions, assets and provenance); only new
code sets are appended. Existing source files and assets are never overwritten.

The script:
  1. validates every source file against the same rules as the Dart importer;
  2. maps button names onto the app's logical actions with conservative aliases;
  3. canonicalises brand aliases so a brand never appears twice;
  4. removes duplicate code sets and rejects invalid entries;
  5. orders code sets per brand so the most complete are tested first;
  6. marks every imported code set as "untested";
  7. writes assets/irdb/sample_catalog.json, the generated assets and
     docs/brand-coverage.md.
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import json
import os
import re
import shutil
import sys
import tarfile
import tempfile
import urllib.parse
import urllib.request
from collections import Counter, defaultdict
from pathlib import Path

FLIPPER_COMMIT = "677dcea60a8bcfb4071062bbb6bf518768505628"
FLIPPER_REPO = "https://github.com/Lucaslhm/Flipper-IRDB"
IRDB_COMMIT = "3d8325f2e32d3a392220c02ebc1ada29fb03b3e6"
IRDB_REPO = "https://github.com/probonopd/irdb"

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "irdb"
CATALOG_DIR = OUT_DIR / "catalog"
MANIFEST = OUT_DIR / "sample_catalog.json"
REPORT = ROOT / "docs" / "brand-coverage.md"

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

CATEGORY_DIRS = {
    "tv": ["TVs"],
    "air_conditioner": ["ACs"],
    "light": ["LED_Lighting"],
    "fan": ["Fans"],
    "set_top_box": ["Cable_Boxes", "DVB-T", "Streaming_Devices"],
    "projector": ["Projectors"],
    "speaker": ["SoundBars", "Speakers", "Audio_and_Video_Receivers"],
    "dvd": ["DVD_Players", "Blu-Ray"],
}

# Category IDs used in code-set IDs (older entries use "stb-" for set-top box).
ID_PREFIX = {
    "tv": "tv",
    "air_conditioner": "ac",
    "light": "light",
    "fan": "fan",
    "set_top_box": "stb",
    "projector": "projector",
    "speaker": "speaker",
    "dvd": "dvd",
}

CATEGORY_LABELS = {
    "tv": "TV",
    "air_conditioner": "Air Conditioner",
    "light": "Light / LED",
    "fan": "Fan",
    "set_top_box": "Set-top Box",
    "projector": "Projector",
    "speaker": "Speaker / Soundbar",
    "dvd": "DVD Player",
}

REQUESTED_BRANDS = {
    "tv": [
        "Samsung", "LG", "Sony", "TCL", "Hisense", "Panasonic", "Sharp",
        "Toshiba", "Philips", "Skyworth", "Devant", "Coocaa", "Xiaomi",
    ],
    "air_conditioner": [
        "Carrier", "Daikin", "Panasonic", "LG", "Samsung", "Condura",
        "Koppel", "Kolin", "TCL", "Midea", "Haier", "Gree", "Sharp", "Hitachi",
    ],
    "fan": ["Hanabishi", "Asahi", "Standard", "Panasonic", "KDK"],
}

DIGITS = {f"digit{i}": [str(i)] for i in range(10)}


def norm(name: str) -> str:
    """Normalise a button name, keeping '+'/'-' meaningful."""
    low = name.lower().replace("+", "plus").replace("-", "minus")
    low = low.replace("&", "and")
    return re.sub(r"[^a-z0-9]", "", low)


def act(*aliases: str) -> list[str]:
    return [norm(a) for a in aliases]


# Logical actions and conservative button-name aliases. A missing action stays
# missing; it is never replaced with a different key.
CATEGORY_SPECS: dict[str, dict] = {
    "tv": {
        "actions": {
            "power": act("power", "power on/off", "on/off", "powerbutton", "power toggle", "on_off", "pwr"),
            "input": act("input", "source", "sources", "input tv", "tv input", "source select", "hdmi", "tv_input"),
            "volumeUp": act("vol up", "volup", "volume up", "volumeup", "vol+", "volume+", "volume plus", "vol plus", "vol_up"),
            "volumeDown": act("vol down", "voldown", "volume down", "volumedown", "vol-", "volume-", "vol dn", "vol dwn", "vol_down", "volume minus", "vol minus"),
            "mute": act("mute", "muting"),
            "channelUp": act("ch next", "chnext", "channel up", "channelup", "ch up", "chup", "chan up", "ch+", "channel+", "channel plus", "ch plus", "program up", "prog up", "page up", "ch_up"),
            "channelDown": act("ch prev", "chprev", "channel down", "channeldown", "ch down", "chdown", "chan down", "ch-", "channel-", "channel minus", "ch minus", "program down", "prog down", "page down", "ch_down"),
            "dpadUp": act("up", "up arrow", "arrow up", "cursor up", "dpad up"),
            "dpadDown": act("down", "down arrow", "arrow down", "cursor down", "dpad down"),
            "dpadLeft": act("left", "left arrow", "arrow left", "cursor left", "dpad left"),
            "dpadRight": act("right", "right arrow", "arrow right", "cursor right", "dpad right"),
            "ok": act("ok", "enter", "select", "ok/enter", "ctr", "confirm"),
            "back": act("back", "return", "exit", "last", "esc", "recall"),
            "home": act("home", "smart hub", "smarthub", "home button"),
            "menu": act("menu", "settings", "setup", "options", "tools"),
            **DIGITS,
        },
        "primary": ["power"],
        "confirm": ["volumeUp", "volumeDown", "mute", "channelUp", "channelDown", "input", "home", "menu"],
        "preferred": [],
    },
    "air_conditioner": {
        "actions": {
            "power": act("power", "power on/off", "on/off", "power toggle", "powerbutton", "power_on_off"),
            "powerOn": act("power on", "poweron", "on", "turn on", "0n"),
            "powerOff": act("power off", "poweroff", "off", "standby", "turn off"),
            "tempUp": act("temp+", "temp up", "tempup", "temperature up", "temp_plus", "temp plus", "temp up+", "up", "temp_inc"),
            "tempDown": act("temp-", "temp down", "tempdown", "temp dn", "temperature down", "temp_minus", "temp minus", "down", "temp_dn", "dow", "dwn"),
            "mode": act("mode", "mod", "operation mode", "mode select"),
            "fanSpeed": act("fan speed", "fanspeed", "fan_speed", "fan", "fan mode", "fanmode", "speed", "wind speed", "velocidad"),
            "swing": act("swing", "swing l/r", "swing up/down", "swing vertical", "swing horizontal", "air flow", "airflow", "aire"),
            "timer": act("timer", "set timer", "timer on", "timer off", "time", "tiempo"),
            "sleep": act("sleep", "sleep mode", "sleepmode", "night"),
            "turbo": act("turbo", "powerful", "power full", "boost"),
        },
        "primary": ["power", "powerOn"],
        "confirm": ["tempUp", "tempDown", "mode", "fanSpeed", "swing", "timer", "sleep", "turbo", "powerOff"],
        "preferred": [],
    },
    "fan": {
        "actions": {
            "power": act("power", "power on/off", "on/off", "off_on", "off on", "powerbutton", "pwr", "fan power", "fanpower", "power power"),
            "speedUp": act("speed up", "speedup", "speed+", "speed plus", "fan speed", "fan speed up", "fan+", "fanup", "fan up", "faster", "speed", "speedplus", "increase fan speed", "strength up", "strengthup", "strength", "up"),
            "speedDown": act("speed down", "speeddown", "speed-", "speed minus", "speedminus", "fan-", "fandown", "fan down", "fan dn", "slower", "decrease fan speed", "speed dn", "speed dwn", "speeddwn", "strength down", "strengthdown", "down"),
            "oscillate": act("oscillate", "oscillation", "oscillation+", "oscilate", "osc", "swing", "rotate", "rotation", "swivel", "spin", "turn", "swing l/r", "swinglr"),
            "timer": act("timer", "time", "set timer", "timer off", "timer on", "off timer", "on timer", "on_timer", "off_timer", "timer+", "timer-", "sleep timer", "1hr", "3hr", "6hr"),
            "windMode": act("wind mode", "windmode", "wind", "mode", "fan mode", "fanmode", "breeze", "natural", "wind type", "wind_type", "sleep", "sleep mode", "night mode"),
        },
        "primary": ["power"],
        "confirm": ["speedUp", "oscillate", "windMode", "timer", "speedDown"],
        "preferred": [],
    },
    "light": {
        "actions": {
            "power": act("power", "on/off", "power on/off", "powerbutton", "light power", "pwr"),
            "on": act("on", "turn on", "power on", "power_on", "light on", "lamp on"),
            "off": act("off", "turn off", "power off", "power_off", "light off"),
            "brightnessUp": act("bright+", "bright up", "brightness up", "brightness+", "brighter", "bright", "brighten", "brightness", "dimmer up", "brightnessplus", "bright_up", "brightness_up", "dim up", "dim+", "light up", "light_up", "plus", "max", "nebula brightness up", "nebula_brightness_up", "star brightness up"),
            "brightnessDown": act("bright-", "bright down", "brightness down", "brightness-", "dim", "dimmer", "dark", "darker", "brightnessminus", "bright_down", "brightness_down", "dim down", "dim-", "light dn", "light_dn", "minus", "min", "nebula brightness dn", "nebula_brightness_dn", "star brightness dn"),
            "colorRed": act("red", "red button", "color red", "r"),
            "colorGreen": act("green", "green button", "color green", "g", "light green"),
            "colorBlue": act("blue", "blue button", "color blue", "b", "dark blue"),
            "colorWhite": act("white", "white button", "color white", "w"),
            "colorOrange": act("orange", "orange button", "color orange", "amber"),
            "colorYellow": act("yellow", "yellow button", "color yellow"),
            "colorCyan": act("cyan", "cyan button", "color cyan", "light blue", "aqua", "turquoise", "teal"),
            "colorPurple": act("purple", "purple button", "color purple", "violet", "magenta"),
            "colorPink": act("pink", "pink button", "color pink"),
            "effectFlash": act("flash", "flash button", "effect flash"),
            "effectStrobe": act("strobe", "strobe button", "effect strobe"),
            "effectFade": act("fade", "fade button", "effect fade", "fade3", "fade7"),
            "effectSmooth": act("smooth", "smooth button", "effect smooth"),
        },
        "primary": ["power", "on"],
        "confirm": ["brightnessUp", "brightnessDown", "colorWhite", "colorRed", "effectFlash", "effectSmooth", "off"],
        "preferred": [],
    },
    "set_top_box": {
        "actions": {
            "power": act("power", "power on/off", "on/off", "powerbutton", "power toggle", "on_off", "pwr"),
            "guide": act("guide", "epg", "tv guide", "program guide"),
            "info": act("info", "display", "status"),
            "channelUp": act("ch next", "chnext", "channel up", "channelup", "ch up", "chup", "chan up", "ch+", "channel+", "channel plus", "ch plus", "program up", "prog up", "page up", "p+", "p_up", "ch_up"),
            "channelDown": act("ch prev", "chprev", "channel down", "channeldown", "ch down", "chdown", "chan down", "ch-", "channel-", "channel minus", "ch minus", "program down", "prog down", "page down", "p-", "p_dn", "ch_down"),
            "dpadUp": act("up", "up arrow", "arrow up", "cursor up", "dpad up"),
            "dpadDown": act("down", "down arrow", "arrow down", "cursor down", "dpad down"),
            "dpadLeft": act("left", "left arrow", "arrow left", "cursor left", "dpad left"),
            "dpadRight": act("right", "right arrow", "arrow right", "cursor right", "dpad right"),
            "ok": act("ok", "enter", "select", "ok/enter", "confirm"),
            "back": act("back", "return", "exit", "last", "esc", "recall"),
            "colorRed": act("red", "red button", "f1"),
            "colorGreen": act("green", "green button", "f2"),
            "colorYellow": act("yellow", "yellow button", "f3"),
            "colorBlue": act("blue", "blue button", "f4"),
            "record": act("record", "rec", "dvr", "pvr", "rec button"),
            **DIGITS,
        },
        "primary": ["power"],
        "confirm": ["channelUp", "guide", "info", "ok", "record", "channelDown", "back"],
        "preferred": [],
    },
    "projector": {
        "actions": {
            "powerOn": act("power on", "poweron", "on", "power", "turn on", "power on/off", "power_on", "pwr"),
            "powerOff": act("power off", "poweroff", "off", "standby", "turn off", "power_off"),
            "source": act("source", "input", "hdmi", "input select", "signal", "vga", "av", "source select", "hdmi1", "hdmi2", "hdmi 1", "hdmi 2", "computer", "usb", "video", "lan", "network"),
            "menu": act("menu", "setup", "settings", "osd"),
            "dpadUp": act("up", "up arrow", "arrow up", "cursor up", "dpad up"),
            "dpadDown": act("down", "down arrow", "arrow down", "cursor down", "dpad down"),
            "dpadLeft": act("left", "left arrow", "arrow left", "cursor left", "dpad left"),
            "dpadRight": act("right", "right arrow", "arrow right", "cursor right", "dpad right"),
            "ok": act("ok", "enter", "select", "ok/enter"),
            "back": act("back", "return", "exit", "esc", "menu exit"),
            "keystoneUp": act("keystone up", "keystoneup", "keystone+", "keystone +", "keystone", "trap up", "keystone plus"),
            "keystoneDown": act("keystone down", "keystonedown", "keystone-", "keystone -", "trap down", "keystone minus"),
            "zoomIn": act("zoom in", "zoomin", "zoom+", "zoom +", "zoom in+", "zoom_up", "d zoom+"),
            "zoomOut": act("zoom out", "zoomout", "zoom-", "zoom -", "zoom_down", "d zoom-"),
            "freeze": act("freeze", "freeze image", "image freeze", "hold"),
            "blank": act("blank", "blank screen", "screen blank", "black screen", "av mute", "video mute", "blanking"),
        },
        "primary": ["powerOn"],
        "confirm": ["source", "menu", "zoomIn", "keystoneUp", "freeze", "blank", "ok"],
        "preferred": [],
    },
    "speaker": {
        "actions": {
            "power": act("power", "power on/off", "on/off", "powerbutton", "power toggle", "on_off", "pwr"),
            "volumeUp": act("vol up", "volup", "volume up", "volumeup", "vol+", "volume+", "volume plus", "vol plus", "vup", "vol_up"),
            "volumeDown": act("vol down", "voldown", "volume down", "volumedown", "vol-", "volume-", "vol dn", "vol dwn", "voldwn", "volume minus", "vol minus", "vdn", "vol_down"),
            "mute": act("mute", "muting", "volume mute", "volumemute"),
            "input": act("input", "source", "input select", "aux", "bluetooth", "bt", "hdmi", "optical", "opt", "tv", "line", "line1", "line2", "line 01", "line 02", "input source", "function", "inputaux", "bt_pair"),
            "bassUp": act("bass+", "bass up", "bassup", "bass +", "bass plus", "bass inc", "bass_up"),
            "bassDown": act("bass-", "bass down", "bassdown", "bass -", "bass minus", "bass min", "bass_dn", "bass_down"),
            "trebleUp": act("treble+", "treble up", "trebleup", "treble +", "treble plus", "treble inc", "treble_up"),
            "trebleDown": act("treble-", "treble down", "trebledown", "treble -", "treble minus", "treble min", "treble_dn", "treble_down"),
            "playPause": act("play/pause", "playpause", "play pause", "pause/play", "play/pause button", "play_pause"),
            "previous": act("previous", "prev", "skip back", "skip previous", "prev track", "previous track", "prevtrack"),
            "next": act("next", "skip forward", "skip next", "next track", "nexttrack", "skip_fwd"),
        },
        "primary": ["power"],
        "confirm": ["volumeUp", "mute", "playPause", "input", "next", "previous"],
        "preferred": [],
    },
    "dvd": {
        "actions": {
            "power": act("power", "power on/off", "on/off", "powerbutton", "power toggle", "on_off", "pwr"),
            "eject": act("eject", "open/close", "open close", "open", "eject button", "open_close"),
            "play": act("play", "play button"),
            "pause": act("pause", "pause button"),
            "stop": act("stop", "stop button"),
            "rewind": act("rewind", "rew", "rev", "rwd", "fast rewind", "fast backward", "backward", "skip back", "fast_ba"),
            "forward": act("forward", "ff", "ffwd", "fwd", "fast forward", "fastforward", "fast forwrd", "fast fwd", "skip forward", "skip_fwd", "fast_fo", "fast_forward"),
            "menu": act("menu", "dvd menu", "title", "top menu", "disc menu", "main menu", "top_menu", "popup menu", "popupmenu", "pop_up_menu", "setup"),
            "dpadUp": act("up", "up arrow", "arrow up", "cursor up", "dpad up"),
            "dpadDown": act("down", "down arrow", "arrow down", "cursor down", "dpad down"),
            "dpadLeft": act("left", "left arrow", "arrow left", "cursor left", "dpad left"),
            "dpadRight": act("right", "right arrow", "arrow right", "cursor right", "dpad right"),
            "ok": act("ok", "enter", "select", "ok/enter"),
            "back": act("back", "return", "exit", "esc"),
        },
        "primary": ["power"],
        "confirm": ["play", "pause", "ok", "menu", "eject", "stop"],
        "preferred": [],
    },
}

# Placeholder directory names that are not real brands. "Generic" is kept only
# for pre-existing catalog entries and the curated 44-key controller.
SKIP_BRAND_KEYS = {
    "unknown",
    "unknownbrand",
    "brandunknown",
    "genericunknownbrand",
    "genericunknown",
    "nobrand",
    "noname",
    "universal",
    "universalremote",
    "other",
    "misc",
    "miscellaneous",
    "brand",
}

EXISTING_BRAND_ALIASES = {
    "hisense": "Hisense",
    "insignia": "Insignia",
    "lg": "LG",
    "panasonic": "Panasonic",
    "philips": "Philips",
    "samsung": "Samsung",
    "sharp": "Sharp",
    "sony": "Sony",
    "tcl": "TCL",
    "toshiba": "Toshiba",
    "vizio": "Vizio",
    "atomberg": "Atomberg",
    "bionaire": "Bionaire",
    "bush": "Bush",
    "dyson": "Dyson",
    "honeywell": "Honeywell",
    "lasko": "Lasko",
    "airueeksonicledlamp": "AIRUEEK Sonic LED Lamp",
    "auraled": "AuraLED",
    "eambrite": "EAMBRITE",
    "generic": "Generic",
    "lethe": "Lethe",
    "sylvania": "Sylvania",
    "tweenlights": "Tween lights",
    "tween": "Tween lights",
    "tzumi": "Tzumi",
    "arcadyan": "Arcadyan",
    "eurolan": "Eurolan",
    "formuler": "Formuler",
    "lenson": "Lenson",
    "thomson": "Thomson",
    "tilview": "Tilview",
    "benq": "BenQ",
    "epson": "Epson",
    "nec": "NEC",
    "viewsonic": "ViewSonic",
    "vivitek": "Vivitek",
    "creative": "Creative",
    "harmankardon": "Harman Kardon",
    "jbl": "JBL",
    "magnavox": "Magnavox",
    "oppo": "Oppo",
    "midea": "Midea",
}

PREFERRED_BRAND_DISPLAY = {
    "gree": "Gree",
    "kdk": "KDK",
    "xiaomi": "Xiaomi",
    "devant": "Devant",
    "haier": "Haier",
    "carrier": "Carrier",
    "daikin": "Daikin",
    "hitachi": "Hitachi",
    "coocaa": "Coocaa",
    "skyworth": "Skyworth",
    "hanabishi": "Hanabishi",
    "asahi": "Asahi",
    "standard": "Standard",
    "condura": "Condura",
    "koppel": "Koppel",
    "kolin": "Kolin",
    "onkyo": "Onkyo",
    "pioneer": "Pioneer",
    "yamaha": "Yamaha",
    "denon": "Denon",
    "marantz": "Marantz",
    "bose": "Bose",
    "roku": "Roku",
    "humax": "Humax",
    "comcast": "Comcast",
    "xfinity": "Xfinity",
    "directv": "DIRECTV",
    "dishnetwork": "Dish Network",
    "virginmedia": "Virgin Media",
    "sky": "Sky",
    "sennheiser": "Sennheiser",
    "klipsch": "Klipsch",
    "sonos": "Sonos",
    "edifier": "Edifier",
    "anker": "Anker",
    "optoma": "Optoma",
    "acer": "Acer",
    "jvc": "JVC",
    "inFocus".lower(): "InFocus",
    "aws": "AWS",
    "onn": "onn",
    "gpx": "GPX",
    "rca": "RCA",
    "aoc": "AOC",
    "pyle": "Pyle",
    "eiki": "Eiki",
    "barco": "Barco",
    "sanyo": "Sanyo",
    "fujitsu": "Fujitsu",
    "mitubishi": "Mitsubishi",
    "mitsubishi": "Mitsubishi",
    "coby": "Coby",
    "memorex": "Memorex",
    "loewe": "Loewe",
    "denon": "Denon",
    "yamakawa": "Yamakawa",
}

IRDB_TYPE_CATEGORY_RULES = [
    ("tv", {"tv", "lcd tv", "led_tv", "led tv", "plasma", "plasma displays", "rear projection dlp tv"}),
    ("projector", {"projector", "projector_t20", "lcd projector", "dlp projector", "video projector", "sound projector"}),
    ("air_conditioner", {"air conditioner", "airconditioner", "air conditioning"}),
    ("fan", {"fan"}),
    ("light", {"light", "lighting", "lighting controller", "rgb led strip", "led_curtain", "led strip"}),
]

# Protocols from probonopd/irdb whose device/subdevice/function fields map
# exactly onto the Flipper parsed protocol fields / IRVEX encoders. Anything
# outside this table is rejected rather than guessed.
IRDB_PROTOCOL_MAP = {
    "nec1": ("NEC", "standard_nec"),
    "nec2": ("NEC", "standard_nec"),
    "rc5": ("RC5", "rc5"),
    "rc6": ("RC6", "rc6"),
    "sony12": ("SIRC", "sony12"),
    "sony15": ("SIRC15", "sony15"),
    "panasonic": ("Kaseikyo", "panasonic"),
}

IRDB_SKU_TYPE_PATTERNS = [
    ("projector", ("projector",)),
    ("dvd", ("dvd", "blu-ray", "bluray", "blu ray")),
    ("speaker", (
        "sound bar", "soundbar", "speaker", "subwoofer", "receiver",
        "amplifier", "pre-amplifier", "preamplifier", "surround",
        "stereo", "theater", "boombox", "mini system", "music system",
        "audio", "dsp", "tuner", "equalizer", "karaoke",
    )),
    ("set_top_box", (
        "cable box", "cable", "satellite", "sat", "dvb", "set top",
        "tivo", "stream", "dvr", "pvr", "hdtv", "converter",
        "digital decoder", "ip box", "digital cable", "dss", "dish network",
    )),
]


class Rejected(Exception):
    pass


def fetch_bytes(url: str) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": "irvex-catalog-builder"})
    with urllib.request.urlopen(req, timeout=90) as response:
        return response.read()


def download_source(repo: str, commit: str, label: str, temp_root: Path) -> Path:
    url = f"https://codeload.github.com/{repo.split('github.com/')[1]}/tar.gz/{commit}"
    archive = temp_root / f"{label}.tar.gz"
    print(f"Downloading {label} {commit[:12]} ...")
    archive.write_bytes(fetch_bytes(url))
    extract_dir = temp_root / label
    extract_dir.mkdir(parents=True, exist_ok=True)
    with tarfile.open(archive, "r:gz") as tar:
        root_name = tar.getnames()[0].split("/")[0]
        tar.extractall(extract_dir)
    return extract_dir / root_name


def read_manifest() -> dict:
    return json.loads(MANIFEST.read_text(encoding="utf-8"))


def brand_key(name: str) -> str:
    return re.sub(r"[^a-z0-9]", "", name.lower())


def canonical_brand(raw_name: str, existing: dict[str, str]) -> str:
    key = brand_key(raw_name)
    if key in existing:
        return existing[key]
    if key in EXISTING_BRAND_ALIASES:
        return EXISTING_BRAND_ALIASES[key]
    if key in PREFERRED_BRAND_DISPLAY:
        return PREFERRED_BRAND_DISPLAY[key]
    cleaned = re.sub(r"\s+", " ", raw_name.replace("_", " ")).strip()
    if not cleaned:
        cleaned = raw_name
    # Keep CamelCase spellings (AmazonBasics, ContinentalEdison) and short
    # all-uppercase acronyms as-is; otherwise title-case.
    if any(ch.islower() for ch in cleaned) and any(ch.isupper() for ch in cleaned):
        return cleaned
    if cleaned.isupper() and len(cleaned) <= 5:
        return cleaned
    return cleaned.title()


def slugify(value: str) -> str:
    slug = re.sub(r"[^a-z0-9]+", "-", value.lower()).strip("-")
    return slug or "code-set"


def parse_flipper_file(text: str) -> list[dict]:
    """Validate a Flipper .ir v1 file like FlipperIrImporter does.

    Returns a list of signal dicts with name/type/protocol/address/command or
    raw frequency/data. Raises Rejected on malformed or unsupported input.
    """
    header: dict[str, str] = {}
    entries: list[dict] = []
    current: dict | None = None
    signal_seen = False

    def finish() -> None:
        nonlocal current, signal_seen
        if current is not None:
            entries.append(current)
            current = None
            signal_seen = True

    lines = re.split(r"\r\n|\n|\r", text)
    for line_number, raw_line in enumerate(lines, 1):
        trimmed = raw_line.strip()
        if not trimmed:
            continue
        if trimmed.startswith("#"):
            finish()
            continue
        if ":" not in raw_line:
            raise Rejected(f"line {line_number}: missing ':'")
        key, value = raw_line.split(":", 1)
        key = key.strip().lower()
        value = value.strip()
        if not key:
            raise Rejected(f"line {line_number}: empty field")
        if current is None:
            if key in ("filetype", "version"):
                if signal_seen or key in header:
                    raise Rejected(f"line {line_number}: illegal header field {key}")
                header[key] = value
                continue
            if key == "name":
                if "filetype" not in header or "version" not in header:
                    raise Rejected(f"line {line_number}: headers not before first signal")
                if not value:
                    raise Rejected(f"line {line_number}: empty name")
                current = {"name": value, "_line": line_number}
                continue
            raise Rejected(f"line {line_number}: unexpected field {key}")
        if key in ("filetype", "version"):
            raise Rejected(f"line {line_number}: header after signal")
        if key == "name":
            finish()
            if not value:
                raise Rejected(f"line {line_number}: empty name")
            current = {"name": value, "_line": line_number}
            continue
        if key not in (
            "type", "protocol", "address", "command",
            "frequency", "duty_cycle", "data",
        ):
            raise Rejected(f"line {line_number}: unknown field {key}")
        if key in current:
            raise Rejected(f"line {line_number}: duplicate field {key}")
        current[key] = value
    finish()

    if "filetype" not in header:
        raise Rejected("missing Filetype")
    if header["filetype"].lower() not in ("ir signals file", "ir library file"):
        raise Rejected(f"unsupported Filetype {header['filetype']}")
    if header.get("version") != "1":
        raise Rejected("missing/unsupported Version")
    if not entries:
        raise Rejected("no signals")

    result: list[dict] = []
    for entry in entries:
        name = entry["name"]
        typ = entry.get("type", "").lower()
        if typ == "parsed":
            allowed = {"name", "type", "protocol", "address", "command", "_line"}
            if set(entry) - allowed:
                raise Rejected(f"{name}: extra parsed field")
            for required in ("protocol", "address", "command"):
                if not entry.get(required):
                    raise Rejected(f"{name}: missing {required}")
            protocol = entry["protocol"]
            if protocol not in SUPPORTED_PROTOCOLS:
                raise Rejected(f"{name}: unsupported protocol {protocol}")
            address = parse_le_bytes(entry["address"], name)
            command = parse_le_bytes(entry["command"], name)
            validate_parsed(protocol, address, command, name)
            result.append({
                "name": name,
                "type": "parsed",
                "protocol": protocol,
                "address": address,
                "command": command,
            })
        elif typ == "raw":
            allowed = {"name", "type", "frequency", "duty_cycle", "data", "_line"}
            if set(entry) - allowed:
                raise Rejected(f"{name}: extra raw field")
            for required in ("frequency", "duty_cycle", "data"):
                if required not in entry:
                    raise Rejected(f"{name}: missing {required}")
            try:
                frequency = int(entry["frequency"])
                duty = float(entry["duty_cycle"])
            except ValueError as error:
                raise Rejected(f"{name}: bad raw number") from error
            if not (10000 <= frequency <= 1000000):
                raise Rejected(f"{name}: carrier out of range")
            if not (0 < duty <= 1):
                raise Rejected(f"{name}: bad duty cycle")
            tokens = entry["data"].split()
            if not tokens or len(tokens) > 1024:
                raise Rejected(f"{name}: bad raw data size")
            timings: list[int] = []
            for token in tokens:
                try:
                    value = int(token)
                except ValueError as error:
                    raise Rejected(f"{name}: bad timing") from error
                if value <= 0 or value > 0x7FFFFFFF:
                    raise Rejected(f"{name}: timing out of range")
                timings.append(value)
            result.append({
                "name": name,
                "type": "raw",
                "frequency": frequency,
                "duty_cycle": duty,
                "data": timings,
            })
        else:
            raise Rejected(f"{name}: unsupported type {typ}")
    return result


def parse_le_bytes(raw: str, name: str) -> int:
    tokens = raw.split()
    if len(tokens) != 4 or any(not re.fullmatch(r"[0-9a-fA-F]{2}", token) for token in tokens):
        raise Rejected(f"{name}: bad four-byte field")
    value = 0
    for index, token in enumerate(tokens):
        value |= int(token, 16) << (8 * index)
    return value


def validate_parsed(protocol: str, address: int, command: int, name: str) -> None:
    if protocol == "NEC":
        if address > 0xFF or command > 0xFF:
            raise Rejected(f"{name}: NEC value out of range")
    elif protocol == "NECext":
        if address > 0xFFFF or command > 0xFFFF:
            raise Rejected(f"{name}: NECext value out of range")
    elif protocol == "Samsung32":
        if address > 0xFF or command > 0xFF:
            raise Rejected(f"{name}: Samsung32 value out of range")
    elif protocol == "SIRC":
        if address > 0x1F or command > 0x7F:
            raise Rejected(f"{name}: SIRC value out of range")
    elif protocol == "SIRC15":
        if address > 0xFF or command > 0x7F:
            raise Rejected(f"{name}: SIRC15 value out of range")
    elif protocol == "SIRC20":
        if address > 0x1FFF or command > 0x7F:
            raise Rejected(f"{name}: SIRC20 value out of range")
    elif protocol == "RC5":
        if address > 0x1F or command > 0x3F:
            raise Rejected(f"{name}: RC5 value out of range")
    elif protocol == "RC5X":
        if address > 0x1F or command > 0x7F:
            raise Rejected(f"{name}: RC5X value out of range")
    elif protocol == "RC6":
        if address > 0xFF or command > 0xFF:
            raise Rejected(f"{name}: RC6 value out of range")
    elif protocol == "Kaseikyo":
        if address > 0x03FFFFFF or command > 0x3FF:
            raise Rejected(f"{name}: Kaseikyo value out of range")


def signal_signature(signal: dict) -> tuple:
    if signal["type"] == "parsed":
        return ("p", signal["protocol"], signal["address"], signal["command"])
    data_hash = hashlib.sha1(
        ",".join(str(v) for v in signal["data"]).encode("ascii")
    ).hexdigest()
    return ("r", signal["frequency"], round(signal["duty_cycle"], 4), data_hash)


def map_actions(names: list[str], aliases: dict[str, list[str]]) -> dict[str, str]:
    normalized = []
    for name in names:
        n = norm(name)
        variants = [n]
        if n.startswith("key") and len(n) > 3:
            variants.append(n[3:])
        normalized.append((name, variants))
    used: set[str] = set()
    mapping: dict[str, str] = {}
    for action, alias_list in aliases.items():
        for alias in alias_list:
            for name, variants in normalized:
                if name in used:
                    continue
                if alias in variants:
                    mapping[action] = name
                    used.add(name)
                    break
            if action in mapping:
                break
    return mapping


def build_fingerprint(signals: list[dict], mapping: dict[str, str]) -> str:
    by_name = {signal["name"]: signal for signal in signals}
    parts = []
    for action in sorted(mapping):
        name = mapping[action]
        parts.append(f"{action}={signal_signature(by_name[name])}")
    return hashlib.sha1("|".join(parts).encode("utf-8")).hexdigest()


def append_tag(entry: dict, source: str, verification: str = "untested") -> dict:
    entry["addedBy"] = "import_open_irdb.py"
    entry["source"] = source
    entry["verificationStatus"] = verification
    return entry


def scan_flipper(
    flipper_dir: Path,
    existing_entries: list[dict],
    existing_ids: set[str],
    existing_brand_canon: dict[str, str],
    existing_source_paths: set[str],
    generated_assets: list[tuple[Path, bytes]],
) -> tuple[list[dict], dict[str, str], Counter]:
    new_entries: list[dict] = []
    brand_canon = dict(existing_brand_canon)
    rejected = Counter()
    seen_ids = set(existing_ids)
    # Existing fingerprints per (categoryId, canonical brand).
    seen_fingerprints: set[tuple[str, str, str]] = set()
    for entry in existing_entries:
        if entry.get("categoryId") == "air_conditioner":
            continue
        asset = entry.get("asset")
        if not asset:
            continue
        asset_path = ROOT / asset
        if not asset_path.exists():
            continue
        try:
            signals = parse_flipper_file(asset_path.read_text(encoding="utf-8-sig"))
        except Rejected:
            continue
        mapping = entry.get("actions", {})
        if mapping:
            brand = brand_key(entry.get("brand", ""))
            seen_fingerprints.add(
                (entry["categoryId"], brand, build_fingerprint(signals, mapping))
            )

    candidate_files: list[tuple[str, Path, str, str, Path]] = []
    for category, dirs in CATEGORY_DIRS.items():
        for directory in dirs:
            root = flipper_dir / directory
            if not root.is_dir():
                rejected[f"missing-dir:{directory}"] += 1
                continue
            for path in sorted(root.rglob("*.ir")):
                rel_parts = path.relative_to(root).parts
                if len(rel_parts) < 2:
                    continue
                brand_dir = rel_parts[0]
                if path.name.startswith("."):
                    continue
                if brand_key(brand_dir) in SKIP_BRAND_KEYS:
                    rejected["placeholder-brand"] += 1
                    continue
                if "universal" in path.name.lower():
                    rejected["universal-file"] += 1
                    continue
                try:
                    raw = path.read_bytes()
                    if len(raw) < 80 or len(raw) > 250000:
                        rejected["size"] += 1
                        continue
                except OSError:
                    rejected["read"] += 1
                    continue
                source_path = str(path.relative_to(flipper_dir)).replace(os.sep, "/")
                if source_path in existing_source_paths:
                    rejected["already-present"] += 1
                    continue
                candidate_files.append((category, path, brand_dir, source_path, raw))

    for category, path, brand_dir, source_path, raw in candidate_files:
        spec = CATEGORY_SPECS[category]
        try:
            text = raw.decode("utf-8-sig")
            signals = parse_flipper_file(text)
        except (UnicodeDecodeError, Rejected):
            rejected["invalid-file"] += 1
            continue
        names = [signal["name"] for signal in signals]
        mapping = map_actions(names, spec["actions"])
        if len(mapping) < 2:
            rejected["too-few-actions"] += 1
            continue
        primary = next(
            (action for action in spec["primary"] if action in mapping),
            next(iter(mapping)),
        )
        if not any(action in mapping and action != primary for action in spec["confirm"]):
            if not any(action != primary for action in mapping):
                rejected["no-confirm"] += 1
                continue
        display_brand = canonical_brand(brand_dir, brand_canon)
        canonical_key = brand_key(display_brand)
        brand_canon[brand_key(brand_dir)] = display_brand
        fingerprint = build_fingerprint(signals, mapping)
        fp_key = (category, canonical_key, fingerprint)
        if fp_key in seen_fingerprints:
            rejected["duplicate-set"] += 1
            continue
        seen_fingerprints.add(fp_key)

        model = path.stem
        brand_prefix = re.escape(brand_dir.replace("_", " "))
        model = re.sub(r"^" + re.escape(brand_dir) + r"[_\-\s]*", "", model, flags=re.I)
        model = re.sub(r"^" + brand_prefix + r"[_\-\s]*", "", model, flags=re.I)
        model = re.sub(r"[_\s]+", " ", model).strip() or path.stem
        code_set_id = f"{ID_PREFIX[category]}-{slugify(display_brand)}-{slugify(model)}"
        if code_set_id in seen_ids:
            suffix = hashlib.sha1(source_path.encode("utf-8")).hexdigest()[:6]
            code_set_id = f"{code_set_id}-{suffix}"
        while code_set_id in seen_ids:
            code_set_id += "-x"
        seen_ids.add(code_set_id)

        asset_name = (
            f"{ID_PREFIX[category]}__flipper__{slugify(display_brand)}__"
            f"{slugify(path.stem)}.ir"
        )
        asset_rel = f"assets/irdb/catalog/{asset_name}"
        if any(existing_rel.as_posix() == asset_rel for existing_rel, _ in generated_assets):
            suffix = hashlib.sha1(source_path.encode("utf-8")).hexdigest()[:6]
            asset_rel = asset_rel[:-3] + f"-{suffix}.ir"
        generated_assets.append((Path(asset_rel), raw))
        encoded_source = "/".join(
            urllib.parse.quote(part) for part in source_path.split("/")
        )
        entry = {
            "id": code_set_id,
            "categoryId": category,
            "brand": display_brand,
            "model": model,
            "sourcePath": source_path,
            "sourceUrl": f"{FLIPPER_REPO}/blob/{FLIPPER_COMMIT}/{encoded_source}",
            "asset": asset_rel,
            "actionCount": len(mapping),
            "actions": mapping,
        }
        if category == "light":
            entry["layoutVariant"] = (
                "44_key" if len(names) >= 32 or "44" in path.name.lower() else "24_key"
            )
        append_tag(entry, "Flipper-IRDB")
        new_entries.append(entry)

    return new_entries, brand_canon, rejected


def irdb_protocol_fields(
    protocol: str,
    device: str,
    subdevice: str,
    function: str,
) -> tuple[str, int, int] | None:
    """Convert an irdb CSV row to (Flipper protocol, address, command).

    ProbOnOpd/irdb uses protocol names from LIRC/IRDB. Only the protocols below
    have an exact, documented field mapping; everything else returns None.
    """
    key = protocol.strip().lower()
    if key not in IRDB_PROTOCOL_MAP:
        return None
    flipper_protocol, mode = IRDB_PROTOCOL_MAP[key]
    try:
        dev = int(device)
        sub = int(subdevice)
        func = int(function)
    except (TypeError, ValueError):
        return None
    if mode == "standard_nec":
        if sub != -1 or not (0 <= dev <= 0xFF and 0 <= func <= 0xFF):
            return None
        return flipper_protocol, dev, func
    if mode == "rc5":
        if sub != -1 or not (0 <= dev <= 0x1F and 0 <= func <= 0x3F):
            return None
        return flipper_protocol, dev, func
    if mode == "rc6":
        if sub != -1 or not (0 <= dev <= 0xFF and 0 <= func <= 0xFF):
            return None
        return flipper_protocol, dev, func
    if mode == "sony12":
        if sub != -1 or not (0 <= dev <= 0x1F and 0 <= func <= 0x7F):
            return None
        return flipper_protocol, dev, func
    if mode == "sony15":
        if sub != -1 or not (0 <= dev <= 0xFF and 0 <= func <= 0x7F):
            return None
        return flipper_protocol, dev, func
    if mode == "panasonic":
        # irdb Panasonic uses device = genre1 << 4, subdevice = genre2,
        # function = low 6 data bits + 2 id bits (Kaseikyo).
        if dev % 16 != 0 or not (0 <= dev <= 0xFF):
            return None
        if not (0 <= sub <= 0x0F and 0 <= func <= 0xFF):
            return None
        genre1 = dev >> 4
        genre2 = sub
        id_bits = (func >> 6) & 0x03
        data_bits = ((func & 0x3F) << 4) & 0x3FF
        address = (
            (id_bits << 24)
            | (0x2002 << 8)
            | ((genre1 & 0x0F) << 4)
            | (genre2 & 0x0F)
        )
        return flipper_protocol, address, data_bits
    return None


def irdb_type_category(type_name: str) -> str | None:
    low = re.sub(r"\s+", " ", type_name.strip().lower())
    for category, names in IRDB_TYPE_CATEGORY_RULES:
        if low in names:
            return category
    if "air condition" in low:
        return "air_conditioner"
    if "projector" in low:
        return "projector"
    if "light" in low or "led strip" in low or "rgb led" in low:
        return "light"
    if low == "fan":
        return "fan"
    for category, patterns in IRDB_SKU_TYPE_PATTERNS:
        if any(pattern in low for pattern in patterns):
            return category
    return None


def generate_ir_from_irdb(
    source_rel: str,
    rows: list[tuple[str, str, int, int, int, dict]],
) -> str:
    lines = [
        "Filetype: IR signals file",
        "Version: 1",
        "#",
        "# Generated from probonopd/irdb at pinned commit",
        f"# {IRDB_COMMIT}",
        f"# Source: {source_rel}",
        "# Contains/accesses irdb by Simon Peter and contributors, used under permission.",
        "# See https://github.com/probonopd/irdb for licensing details.",
        "#",
    ]
    for name, protocol, address, command, _line, _raw in rows:
        lines.extend([
            f"name: {name}",
            "type: parsed",
            f"protocol: {protocol}",
            "address: "
            + " ".join(f"{b:02X}" for b in [
                address & 0xFF,
                (address >> 8) & 0xFF,
                (address >> 16) & 0xFF,
                (address >> 24) & 0xFF,
            ]),
            "command: "
            + " ".join(f"{b:02X}" for b in [
                command & 0xFF,
                (command >> 8) & 0xFF,
                (command >> 16) & 0xFF,
                (command >> 24) & 0xFF,
            ]),
            "#",
        ])
    return "\n".join(lines) + "\n"


def scan_irdb(
    irdb_dir: Path,
    existing_entries: list[dict],
    existing_ids: set[str],
    existing_brand_canon: dict[str, str],
    generated_assets: list[tuple[Path, bytes]],
    flipper_new_entries: list[dict],
) -> tuple[list[dict], dict[str, str], Counter]:
    new_entries: list[dict] = []
    brand_canon = dict(existing_brand_canon)
    rejected = Counter()
    seen_ids = set(existing_ids)
    codes_root = irdb_dir / "codes"
    if not codes_root.is_dir():
        raise SystemExit(f"irdb codes directory not found: {codes_root}")

    seen_fingerprints: set[tuple[str, str, str]] = set(existing_fingerprint_set(existing_entries))
    for entry in flipper_new_entries:
        try:
            signals = parse_flipper_file(
                (ROOT / entry["asset"]).read_text(encoding="utf-8-sig")
            )
        except (Rejected, OSError, UnicodeDecodeError):
            continue
        seen_fingerprints.add((
            entry["categoryId"],
            brand_key(entry["brand"]),
            build_fingerprint(signals, entry["actions"]),
        ))

    for brand_dir in sorted(codes_root.iterdir(), key=lambda p: p.name.lower()):
        if not brand_dir.is_dir():
            continue
        if brand_key(brand_dir.name) in SKIP_BRAND_KEYS:
            rejected["placeholder-brand"] += 1
            continue
        for type_dir in sorted(brand_dir.iterdir(), key=lambda p: p.name.lower()):
            if not type_dir.is_dir():
                continue
            category = irdb_type_category(type_dir.name)
            if category is None:
                continue
            spec = CATEGORY_SPECS[category]
            for csv_path in sorted(type_dir.glob("*.csv"), key=lambda p: p.name.lower()):
                source_rel = str(csv_path.relative_to(irdb_dir)).replace(os.sep, "/")
                try:
                    with csv_path.open(encoding="utf-8-sig", newline="") as handle:
                        reader = csv.DictReader(handle)
                        if reader.fieldnames is None:
                            rejected["invalid-csv"] += 1
                            continue
                        fieldnames = {name.strip().lower() for name in reader.fieldnames}
                        if not {"functionname", "protocol", "device", "subdevice", "function"} <= fieldnames:
                            rejected["invalid-csv"] += 1
                            continue
                        raw_rows = list(reader)
                except (OSError, UnicodeDecodeError, csv.Error):
                    rejected["invalid-csv"] += 1
                    continue
                if not raw_rows:
                    rejected["empty-csv"] += 1
                    continue

                rows: list[tuple[str, str, int, int, int, dict]] = []
                used_names: set[str] = set()
                row_rejected = 0
                for row_index, row in enumerate(raw_rows, 2):
                    function_name = (row.get("functionname") or "").strip()
                    function_name = re.sub(r"\s+", " ", function_name.replace("\r", " ").replace("\n", " "))
                    if not function_name:
                        row_rejected += 1
                        continue
                    converted = irdb_protocol_fields(
                        row.get("protocol", ""),
                        row.get("device", ""),
                        row.get("subdevice", ""),
                        row.get("function", ""),
                    )
                    if converted is None:
                        row_rejected += 1
                        continue
                    protocol, address, command = converted
                    name = function_name
                    if name in used_names:
                        row_rejected += 1
                        continue
                    used_names.add(name)
                    rows.append((name, protocol, address, command, row_index, row))
                if row_rejected:
                    rejected["irdb-rows-rejected"] += row_rejected
                if len(rows) < 2:
                    rejected["irdb-too-few-valid-rows"] += 1
                    continue

                mapping = map_actions([r[0] for r in rows], spec["actions"])
                if len(mapping) < 2:
                    rejected["too-few-actions"] += 1
                    continue
                primary = next(
                    (action for action in spec["primary"] if action in mapping),
                    next(iter(mapping)),
                )
                if not any(action in mapping and action != primary for action in spec["confirm"]):
                    if not any(action != primary for action in mapping):
                        rejected["no-confirm"] += 1
                        continue

                # Validate generated .ir with the same parser used for Flipper files.
                ir_text = generate_ir_from_irdb(source_rel, rows)
                try:
                    signals = parse_flipper_file(ir_text)
                except Rejected:
                    rejected["invalid-generated-ir"] += 1
                    continue
                display_brand = canonical_brand(brand_dir.name, brand_canon)
                canonical_key = brand_key(display_brand)
                brand_canon[brand_key(brand_dir.name)] = display_brand
                fingerprint = build_fingerprint(signals, mapping)
                fp_key = (category, canonical_key, fingerprint)
                if fp_key in seen_fingerprints:
                    rejected["duplicate-set"] += 1
                    continue
                seen_fingerprints.add(fp_key)

                model = f"{type_dir.name} {csv_path.stem}".replace("_", " ")
                model = re.sub(r"\s+", " ", model).strip()
                code_set_id = f"{ID_PREFIX[category]}-{slugify(display_brand)}-{slugify(model)}"
                if code_set_id in seen_ids:
                    suffix = hashlib.sha1(source_rel.encode("utf-8")).hexdigest()[:6]
                    code_set_id = f"{code_set_id}-{suffix}"
                while code_set_id in seen_ids:
                    code_set_id += "-x"
                seen_ids.add(code_set_id)

                asset_name = (
                    f"{ID_PREFIX[category]}__irdb__{slugify(display_brand)}__"
                    f"{slugify(type_dir.name)}__{slugify(csv_path.stem)}.ir"
                )
                asset_rel = f"assets/irdb/catalog/{asset_name}"
                if any(existing_rel.as_posix() == asset_rel for existing_rel, _ in generated_assets):
                    suffix = hashlib.sha1(source_rel.encode("utf-8")).hexdigest()[:6]
                    asset_rel = asset_rel[:-3] + f"-{suffix}.ir"
                generated_assets.append((Path(asset_rel), ir_text.encode("utf-8")))
                encoded_source = "/".join(
                    urllib.parse.quote(part) for part in source_rel.split("/")
                )
                entry = {
                    "id": code_set_id,
                    "categoryId": category,
                    "brand": display_brand,
                    "model": model,
                    "sourcePath": source_rel,
                    "sourceUrl": f"{IRDB_REPO}/blob/{IRDB_COMMIT}/{encoded_source}",
                    "asset": asset_rel,
                    "actionCount": len(mapping),
                    "actions": mapping,
                    "sourceFormat": "irdb-csv-to-flipper-ir",
                }
                if category == "light":
                    entry["layoutVariant"] = (
                        "44_key" if len(rows) >= 32 or "44" in csv_path.name.lower()
                        else "24_key"
                    )
                append_tag(entry, "probonopd/irdb")
                new_entries.append(entry)

    return new_entries, brand_canon, rejected


def existing_fingerprint_set(existing_entries: list[dict]) -> set[tuple[str, str, str]]:
    result: set[tuple[str, str, str]] = set()
    for entry in existing_entries:
        if entry.get("categoryId") == "air_conditioner":
            continue
        asset = entry.get("asset")
        if not asset:
            continue
        asset_path = ROOT / asset
        if not asset_path.exists():
            continue
        try:
            signals = parse_flipper_file(asset_path.read_text(encoding="utf-8-sig"))
        except (Rejected, OSError, UnicodeDecodeError):
            continue
        mapping = entry.get("actions", {})
        if mapping:
            result.add(
                (
                    entry["categoryId"],
                    brand_key(entry.get("brand", "")),
                    build_fingerprint(signals, mapping),
                )
            )
    return result


def completeness(entry: dict) -> int:
    # Full-state AC profiles cover every AC action, so keep them ahead of
    # discrete raw AC files for the same brand.
    if entry.get("acProfile"):
        return 1000
    return int(entry.get("actionCount") or len(entry.get("actions", {})) or 0)


def sort_code_sets(entries: list[dict]) -> list[dict]:
    """Sort per category/brand so most complete code sets are tested first."""
    category_order = [
        "tv", "air_conditioner", "light", "fan",
        "set_top_box", "projector", "speaker", "dvd",
    ]
    grouped: dict[tuple[str, str], list[dict]] = defaultdict(list)
    for entry in entries:
        grouped[(entry["categoryId"], entry["brand"].lower())].append(entry)
    ordered: list[dict] = []
    for category in category_order:
        brands = sorted(
            (brand for (cat, brand) in grouped if cat == category)
        )
        for brand in brands:
            sets = grouped[(category, brand)]
            # Most complete first. On equal completeness keep pre-existing
            # catalog entries ahead of newly imported ones, then sort by id
            # for repeatability.
            sets.sort(
                key=lambda e: (
                    -completeness(e),
                    0 if e.get("addedBy") is None else 1,
                    e["id"],
                )
            )
            ordered.extend(sets)
    # Keep any unexpected categories at the end rather than dropping them.
    included = {id(entry) for entry in ordered}
    for entry in entries:
        if id(entry) not in included:
            ordered.append(entry)
    return ordered


def write_report(
    before_entries: list[dict],
    after_entries: list[dict],
    requested_missing: dict[str, list[str]],
) -> None:
    def summarize(entries: list[dict]):
        brands: dict[str, dict[str, set[str]]] = defaultdict(lambda: defaultdict(set))
        counts = Counter()
        for entry in entries:
            cat = entry["categoryId"]
            brand = entry["brand"]
            counts[cat] += 1
            brands[cat][brand].add(entry.get("source", "existing catalog"))
        return brands, counts

    before_brands, before_counts = summarize(before_entries)
    after_brands, after_counts = summarize(after_entries)

    lines: list[str] = []
    lines.append("# Brand coverage report")
    lines.append("")
    lines.append("Generated by `tool/import_open_irdb.py` from the pinned open IR databases.")
    lines.append("")
    lines.append("## Sources and licences")
    lines.append("")
    lines.append("| Source | Pinned commit | Licence | Attribution / obligations |")
    lines.append("| --- | --- | --- | --- |")
    lines.append(
        "| [Flipper-IRDB](https://github.com/Lucaslhm/Flipper-IRDB) | "
        f"`{FLIPPER_COMMIT}` | CC0 1.0 Universal | No attribution legally required; "
        "provenance is retained in the manifest and `THIRD_PARTY_NOTICES.md`. "
        "Commits before `2319685` are not covered by the CC0 statement; every "
        "bundled file is from the pinned commit. |"
    )
    lines.append(
        "| [probonopd/irdb](https://github.com/probonopd/irdb) | "
        f"`{IRDB_COMMIT}` | irdb custom licence (`LICENSE.md`) | Must open an issue "
        "with the irdb project before shipping, include the notice "
        "`Contains/accesses irdb by Simon Peter and contributors, used under "
        "permission. For licensing details and for information on how to contribute "
        "to the database, see https://github.com/probonopd/irdb`, and make up to "
        "three licensed copies available to the irdb team on request. |"
    )
    lines.append("")
    lines.append(
        "Every imported code set is marked `verificationStatus: \"untested\"` "
        "until a user confirms it on a real device. Existing catalog entries are "
        "preserved unchanged."
    )
    lines.append("")
    lines.append("## Totals")
    lines.append("")
    lines.append("| Category | Brands before | Brands after | Code sets before | Code sets after |")
    lines.append("| --- | ---: | ---: | ---: | ---: |")
    order = [
        "tv", "air_conditioner", "light", "fan",
        "set_top_box", "projector", "speaker", "dvd",
    ]
    total_before_brands = 0
    total_after_brands = 0
    for category in order:
        b = len(before_brands.get(category, {}))
        a = len(after_brands.get(category, {}))
        total_before_brands += b
        total_after_brands += a
        lines.append(
            f"| {CATEGORY_LABELS[category]} | {b} | {a} | "
            f"{before_counts.get(category, 0)} | {after_counts.get(category, 0)} |"
        )
    lines.append(
        f"| **Total** | **{total_before_brands}** | **{total_after_brands}** | "
        f"**{sum(before_counts.values())}** | **{sum(after_counts.values())}** |"
    )
    lines.append("")
    lines.append("## Requested brands with no usable codes")
    lines.append("")
    lines.append(
        "These requested brands have no valid, testable code sets for the "
        "category in either source and are therefore **not shown as supported** "
        "in the app."
    )
    lines.append("")
    lines.append("| Category | Requested brand | Status |")
    lines.append("| --- | --- | --- |")
    for category, brands in requested_missing.items():
        for brand in brands:
            lines.append(f"| {CATEGORY_LABELS[category]} | {brand} | No usable codes found |")
    lines.append("")
    lines.append("## Full coverage table")
    lines.append("")
    for category in order:
        lines.append(f"### {CATEGORY_LABELS[category]} ({category})")
        lines.append("")
        lines.append("| Brand | Code sets | Source |")
        lines.append("| --- | ---: | --- |")
        brands = after_brands.get(category, {})
        for brand in sorted(brands, key=lambda value: value.lower()):
            source_items = brands[brand]
            parts = []
            for source in sorted(source_items):
                count = sum(
                    1
                    for entry in after_entries
                    if entry["categoryId"] == category
                    and entry["brand"] == brand
                    and entry.get("source", "existing catalog") == source
                )
                label = {
                    "existing catalog": "existing catalog (Flipper-IRDB / Midea profile)",
                    "Flipper-IRDB": "Flipper-IRDB",
                    "probonopd/irdb": "probonopd/irdb",
                }.get(source, source)
                parts.append(f"{label} ({count})")
            total = sum(
                1
                for entry in after_entries
                if entry["categoryId"] == category and entry["brand"] == brand
            )
            lines.append(f"| {brand} | {total} | {'; '.join(parts)} |")
        lines.append("")
    lines.append("## New brands table")
    lines.append("")
    for category in order:
        before_set = {
            brand.lower() for brand in before_brands.get(category, {}).keys()
        }
        new_brands = {
            brand for brand in after_brands.get(category, {}).keys()
            if brand.lower() not in before_set
        }
        lines.append(f"### {CATEGORY_LABELS[category]} ({category}) — {len(new_brands)} new brands")
        lines.append("")
        lines.append("| New brand | Code sets | Source |")
        lines.append("| --- | ---: | --- |")
        for brand in sorted(new_brands, key=lambda value: value.lower()):
            sets = [
                entry for entry in after_entries
                if entry["categoryId"] == category and entry["brand"] == brand
            ]
            sources = Counter(entry.get("source", "existing catalog") for entry in sets)
            source_text = "; ".join(
                f"{source} ({count})" for source, count in sorted(sources.items())
            )
            lines.append(f"| {brand} | {len(sets)} | {source_text} |")
        lines.append("")
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--flipper-dir", type=Path, help="Local Flipper-IRDB checkout at the pinned commit")
    parser.add_argument("--irdb-dir", type=Path, help="Local probonopd/irdb checkout at the pinned commit")
    args = parser.parse_args()

    if not MANIFEST.exists():
        raise SystemExit(f"Missing manifest: {MANIFEST}")

    manifest = read_manifest()
    original_entries = manifest.get("codeSets")
    if not isinstance(original_entries, list):
        raise SystemExit("Manifest has no codeSets list")
    existing_ids = {entry["id"] for entry in original_entries}
    existing_source_paths = {
        entry.get("sourcePath")
        for entry in original_entries
        if isinstance(entry.get("sourcePath"), str)
    }

    existing_brand_canon: dict[str, str] = {}
    for entry in original_entries:
        brand = entry.get("brand")
        if isinstance(brand, str) and brand:
            existing_brand_canon[brand_key(brand)] = brand
    for key, display in EXISTING_BRAND_ALIASES.items():
        existing_brand_canon.setdefault(key, display)

    temp_root = Path(tempfile.mkdtemp(prefix="irvex-irdb-"))
    try:
        flipper_dir = args.flipper_dir
        irdb_dir = args.irdb_dir
        if flipper_dir is None:
            flipper_dir = download_source(FLIPPER_REPO, FLIPPER_COMMIT, "flipper", temp_root)
        if irdb_dir is None:
            irdb_dir = download_source(IRDB_REPO, IRDB_COMMIT, "irdb", temp_root)

        CATALOG_DIR.mkdir(parents=True, exist_ok=True)
        generated_assets: list[tuple[Path, bytes]] = []

        # Preserve existing assets and entries exactly. Generated paths are only
        # new files under assets/irdb/catalog/.
        flipper_entries, brand_canon, flipper_rejected = scan_flipper(
            flipper_dir,
            original_entries,
            existing_ids,
            existing_brand_canon,
            existing_source_paths,
            generated_assets,
        )
        # Stage Flipper assets so cross-source duplicate detection can hash the
        # exact parsed signal set before irdb files are considered.
        for rel_path, data in generated_assets:
            rel_path.parent.mkdir(parents=True, exist_ok=True)
            rel_path.write_bytes(data)
        irdb_entries, brand_canon, irdb_rejected = scan_irdb(
            irdb_dir,
            original_entries,
            existing_ids,
            brand_canon,
            generated_assets,
            flipper_entries,
        )

        # Copy source licences next to the catalog.
        flipper_license = flipper_dir / "LICENSE"
        if flipper_license.exists():
            (OUT_DIR / "LICENSE-Flipper-IRDB.txt").write_bytes(flipper_license.read_bytes())
        irdb_license = irdb_dir / "LICENSE.md"
        if irdb_license.exists():
            (OUT_DIR / "LICENSE-irdb.txt").write_bytes(irdb_license.read_bytes())

        # Write generated assets only (never touch existing source assets).
        for rel_path, data in generated_assets:
            if rel_path.exists():
                # Existing generated files are reproducible; overwrite only
                # paths that are new catalog entries from this script.
                pass
            rel_path.parent.mkdir(parents=True, exist_ok=True)
            rel_path.write_bytes(data)

        new_entries = flipper_entries + irdb_entries
        after_entries = sort_code_sets(original_entries + new_entries)

        source_info = [
            {
                "name": "Flipper-IRDB",
                "repository": FLIPPER_REPO,
                "commit": FLIPPER_COMMIT,
                "license": "CC0-1.0",
                "licenseFile": "assets/irdb/LICENSE-Flipper-IRDB.txt",
                "licenseNotice": (
                    "CC0 1.0 Universal. Attribution is not legally required; "
                    "provenance is retained. Commits prior to 2319685 are not covered "
                    "by the repository's CC0 statement; bundled files come from the "
                    f"pinned commit {FLIPPER_COMMIT}."
                ),
                "attribution": "Flipper-IRDB community project (CC0-1.0)",
            },
            {
                "name": "probonopd/irdb",
                "repository": IRDB_REPO,
                "commit": IRDB_COMMIT,
                "license": "irdb custom license (see LICENSE-irdb.txt)",
                "licenseFile": "assets/irdb/LICENSE-irdb.txt",
                "licenseNotice": (
                    "Contains/accesses irdb by Simon Peter and contributors, used "
                    "under permission. For licensing details and for information on "
                    "how to contribute to the database, see "
                    "https://github.com/probonopd/irdb"
                ),
                "attribution": (
                    "irdb Copyright (c) 2013-15 Simon Peter and contributors. "
                    "Prior issue notification and up to three licensed copies on "
                    "request are required by the irdb license."
                ),
            },
        ]
        manifest["schemaVersion"] = 3
        manifest["sources"] = source_info
        if isinstance(manifest.get("database"), dict):
            notice = manifest["database"].get("licenseNotice", "")
            irdb_notice = (
                " Additional codes are derived from probonopd/irdb at commit "
                f"{IRDB_COMMIT}: Contains/accesses irdb by Simon Peter and "
                "contributors, used under permission. For licensing details and "
                "for information on how to contribute to the database, see "
                "https://github.com/probonopd/irdb"
            )
            if IRDB_REPO not in notice:
                manifest["database"]["licenseNotice"] = notice + irdb_notice
        manifest["codeSets"] = after_entries

        # Determine requested brands that have no codes in the final catalog.
        by_category: dict[str, set[str]] = defaultdict(set)
        for entry in after_entries:
            by_category[entry["categoryId"]].add(entry["brand"].lower())
        alias_lookup = defaultdict(set)
        for entry in after_entries:
            alias_lookup[entry["categoryId"]].add(brand_key(entry["brand"]))
        requested_missing = {}
        for category, brands in REQUESTED_BRANDS.items():
            missing = [
                brand for brand in brands
                if brand_key(brand) not in alias_lookup[category]
            ]
            if missing:
                requested_missing[category] = missing

        MANIFEST.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
        write_report(original_entries, after_entries, requested_missing)

        print()
        print(f"Existing code sets preserved: {len(original_entries)}")
        print(f"New Flipper-IRDB code sets: {len(flipper_entries)}")
        print(f"New probonopd/irdb code sets: {len(irdb_entries)}")
        print(f"Total code sets: {len(after_entries)}")
        print(f"Rejected Flipper entries: {dict(flipper_rejected)}")
        print(f"Rejected irdb entries: {dict(irdb_rejected)}")
        print(f"Requested brands with no codes: {requested_missing}")
        print(f"Wrote {MANIFEST.relative_to(ROOT)} and {REPORT.relative_to(ROOT)}")
        return 0
    finally:
        shutil.rmtree(temp_root, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
