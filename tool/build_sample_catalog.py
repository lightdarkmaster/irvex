#!/usr/bin/env python3
"""Download the pinned Flipper-IRDB sample TV remotes and write the catalog.

Run from the repository root:

    python tool/build_sample_catalog.py

The checked-in output lives under assets/irdb/. The source files are copied
verbatim from a pinned Flipper-IRDB commit; the manifest records provenance and
maps Flipper button names to app action IDs.
"""

from __future__ import annotations

import json
import re
import sys
import urllib.request
from pathlib import Path

COMMIT = "677dcea60a8bcfb4071062bbb6bf518768505628"
REPO = "https://github.com/Lucaslhm/Flipper-IRDB"
RAW_BASE = f"https://raw.githubusercontent.com/Lucaslhm/Flipper-IRDB/{COMMIT}"
OUT_DIR = Path("assets/irdb")
TV_DIR = OUT_DIR / "tv"

DIGITS = {f"digit{i}": str(i) for i in range(10)}


def actions(
    *,
    power: str = "Power",
    input: str | None = None,
    vol_up: str = "Vol_up",
    vol_dn: str = "Vol_dn",
    mute: str = "Mute",
    ch_up: str | None = "Ch_next",
    ch_dn: str | None = "Ch_prev",
    up: str | None = "Up",
    down: str | None = "Down",
    left: str | None = "Left",
    right: str | None = "Right",
    ok: str | None = "Ok",
    back: str | None = None,
    home: str | None = None,
    menu: str | None = None,
    digits: bool = True,
) -> dict[str, str]:
    result: dict[str, str] = {"power": power}
    for key, value in (
        ("input", input),
        ("volumeUp", vol_up),
        ("volumeDown", vol_dn),
        ("mute", mute),
        ("channelUp", ch_up),
        ("channelDown", ch_dn),
        ("dpadUp", up),
        ("dpadDown", down),
        ("dpadLeft", left),
        ("dpadRight", right),
        ("ok", ok),
        ("back", back),
        ("home", home),
        ("menu", menu),
    ):
        if value is not None:
            result[key] = value
    if digits:
        result.update(DIGITS)
    return result


# (id, brand, model, source path inside Flipper-IRDB, action -> Flipper button name)
CODE_SETS = [
    (
        "tv-samsung-bn59-01301a",
        "Samsung",
        "BN59-01301A",
        "TVs/Samsung/Samsung_BN59-01301A.ir",
        actions(
            input="Source",
            ok="Select",
            back="Return",
            home="Home",
            menu="Settings",
        ),
    ),
    (
        "tv-samsung-aa59-00741a",
        "Samsung",
        "AA59-00741A",
        "TVs/Samsung/Samsung_AA59-00741A.ir",
        actions(input="Source", ok="Ctr", back="Return", menu="Menu"),
    ),
    (
        "tv-lg-24lj4840",
        "LG",
        "24LJ4840",
        "TVs/LG/LG_24LJ4840.ir",
        actions(
            input="Input",
            ok="Ok",
            back="Back",
            home="Home",
            menu="Settings",
        ),
    ),
    (
        "tv-lg-akb74915305",
        "LG",
        "AKB74915305",
        "TVs/LG/LG_AKB74915305.ir",
        actions(
            power="POWER",
            vol_up="VOL Up",
            vol_dn="VOL DWN",
            ch_up="Chan Up",
            ch_dn="Chan Down",
            up="UP",
            down="DOWN",
            left="LEFT",
            right="RIGHT",
            ok="OK",
            back="Back",
            home="Home",
            menu="Settings",
            digits=False,
        ),
    ),
    (
        "tv-sony-rm-yd028",
        "Sony",
        "RM-YD028",
        "TVs/Sony/Sony_RM-YD028.ir",
        actions(input="Input", ok="Select", back="Return", menu="Menu"),
    ),
    (
        "tv-sony-rmf-tx500u",
        "Sony",
        "RMF-TX500U",
        "TVs/Sony/Sony_RMF-TX500U.ir",
        actions(
            input="Input",
            ok="Enter",
            back="Back",
            home="Home",
            menu="Settings",
        ),
    ),
    (
        "tv-panasonic-n2qayb001109",
        "Panasonic",
        "N2QAYB001109",
        "TVs/Panasonic/N2QAYB001109_full.ir",
        actions(
            input="Input_TV",
            ok="Ok",
            back="Back",
            home="Home",
            menu="Menu",
        ),
    ),
    (
        "tv-panasonic-tx-42as650e",
        "Panasonic",
        "TX-42AS650E",
        "TVs/Panasonic/Panasonic_TX_42AS650E.ir",
        actions(
            input="Input_tv",
            ok="Ok",
            back="Back",
            home="Home",
            menu="Menu",
        ),
    ),
    (
        "tv-philips-50put6103",
        "Philips",
        "50PUT6103/79",
        "TVs/Philips/Philips_50PUT6103_79.ir",
        actions(
            input="Source",
            ok="OK",
            back="Back",
            home="Home",
            menu="Settings",
        ),
    ),
    (
        "tv-philips-48oled806",
        "Philips",
        "48OLED806",
        "TVs/Philips/Philips_TV_48OLED806.ir",
        actions(
            power="On_off",
            input="Sources",
            ok="Enter",
            back="Back",
            home="Home",
            menu="Menu",
        ),
    ),
    (
        "tv-hisense-32a4hau",
        "Hisense",
        "32A4HAU",
        "TVs/Hisense/Hisense_32A4HAU.ir",
        actions(
            input="Input",
            ok="Ok",
            back="Back",
            home="Home",
            menu="Menu",
        ),
    ),
    (
        "tv-hisense-55u6k",
        "Hisense",
        "55U6K",
        "TVs/Hisense/Hisense_55U6K.ir",
        actions(
            input="Input",
            ok="Ok",
            back="Back",
            home="Home",
            menu="Menu",
            digits=False,
        ),
    ),
    (
        "tv-tcl-50s423",
        "TCL",
        "50S423",
        "TVs/TCL/TCL_50S423.ir",
        actions(
            ch_up=None,
            ch_dn=None,
            ok="Ok",
            back="Back",
            home="Home",
            digits=False,
        ),
    ),
    (
        "tv-tcl-roku-tv",
        "TCL",
        "Roku TV",
        "TVs/TCL/TCL_Roku_TV.ir",
        actions(
            ch_up=None,
            ch_dn=None,
            ok="Ok",
            back="Back",
            home="Home",
            digits=False,
        ),
    ),
    (
        "tv-toshiba-ct-32f2",
        "Toshiba",
        "CT-32F2",
        "TVs/Toshiba/Toshiba_CT-32F2.ir",
        actions(input="Source", ok="Ok", back="Return", menu="Menu"),
    ),
    (
        "tv-toshiba-ct-90325",
        "Toshiba",
        "CT-90325",
        "TVs/Toshiba/Toshiba_CT-90325.ir",
        actions(input="Input", ok="Enter"),
    ),
    (
        "tv-sharp-aquos-32bg3e",
        "Sharp",
        "Aquos 32BG3E",
        "TVs/Sharp/Sharp_Aquos_32BG3E.ir",
        actions(input="Source", ok="Ok", menu="Menu", digits=False),
    ),
    (
        "tv-sharp-lc-42lb261u",
        "Sharp",
        "LC-42LB261U",
        "TVs/Sharp/Sharp_LC-42LB261U.ir",
        actions(
            up=None,
            down=None,
            left=None,
            right=None,
            ok=None,
            digits=False,
        ),
    ),
    (
        "tv-vizio-v705-g1",
        "Vizio",
        "V705-G1",
        "TVs/Vizio/Vizio_V705-G1.ir",
        actions(
            input="Input",
            ok="Ok",
            back="Back",
            home="Home",
            menu="Menu",
        ),
    ),
    (
        "tv-vizio-xrt136",
        "Vizio",
        "XRT136",
        "TVs/Vizio/Vizio_XRT136.ir",
        actions(
            input="Input",
            ok="Ok",
            back="Back",
            home="Smartcast_home",
            menu="Menu",
        ),
    ),
    (
        "tv-insignia-ns-40d510na17",
        "Insignia",
        "NS-40D510NA17",
        "TVs/Insignia/Insignia_NS_40D510NA17.ir",
        actions(input="Input", ok="Enter", menu="Menu"),
    ),
    (
        "tv-insignia-generic",
        "Insignia",
        "Insignia TV",
        "TVs/Insignia/Insignia.ir",
        actions(input="Input", ok="Enter", menu="Menu", digits=False),
    ),
]

POPULAR_BRANDS = {
    "tv": ["Samsung", "LG", "Sony", "Panasonic", "Philips", "Hisense"],
}


def fetch(url: str) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": "irvex-catalog-builder"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    TV_DIR.mkdir(parents=True, exist_ok=True)

    manifest_sets = []
    seen_ids: set[str] = set()
    for code_set_id, brand, model, source_path, action_map in CODE_SETS:
        if code_set_id in seen_ids:
            raise SystemExit(f"Duplicate code set id: {code_set_id}")
        seen_ids.add(code_set_id)

        data = fetch(f"{RAW_BASE}/{source_path}")
        text = data.decode("utf-8-sig")
        if not re.search(r"^Filetype:\s*IR signals file\s*$", text, re.M):
            raise SystemExit(f"{source_path}: not an IR signals file")
        names = {m.group(1).strip() for m in re.finditer(r"^name:\s*(.+)$", text, re.M)}
        missing = sorted(set(action_map.values()) - names)
        if missing:
            raise SystemExit(f"{source_path}: mapped buttons missing from file: {missing}")

        source_name = source_path.rsplit("/", 1)[-1]
        asset_rel = f"assets/irdb/tv/{brand}__{source_name}"
        (Path(asset_rel)).write_bytes(data)

        manifest_sets.append(
            {
                "id": code_set_id,
                "categoryId": "tv",
                "brand": brand,
                "model": model,
                "sourcePath": source_path,
                "sourceUrl": f"{REPO}/blob/{COMMIT}/{source_path}",
                "asset": asset_rel,
                "actionCount": len(action_map),
                "actions": action_map,
            }
        )
        print(f"ok  {code_set_id:34s} {len(action_map):2d} actions  {asset_rel}")

    license_bytes = fetch(f"{RAW_BASE}/LICENSE")
    (OUT_DIR / "LICENSE-Flipper-IRDB.txt").write_bytes(license_bytes)

    manifest = {
        "schemaVersion": 1,
        "database": {
            "name": "Flipper-IRDB",
            "repository": REPO,
            "commit": COMMIT,
            "license": "CC0-1.0",
            "licenseFile": "assets/irdb/LICENSE-Flipper-IRDB.txt",
            "licenseNotice": (
                "Flipper-IRDB's LICENSE is CC0 1.0 Universal. Its README states that "
                "submissions are licensed under CC0-1.0, while commits prior to "
                "2319685f2cbf0cd3f809609622cade14d24fb819 are not covered by that "
                f"statement. Every file in this sample is copied from pinned commit {COMMIT}."
            ),
        },
        "categoriesWithCodes": ["tv"],
        "popularBrands": POPULAR_BRANDS,
        "codeSets": manifest_sets,
    }
    (OUT_DIR / "sample_catalog.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    print(f"\nWrote {len(manifest_sets)} code sets to {OUT_DIR / 'sample_catalog.json'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
