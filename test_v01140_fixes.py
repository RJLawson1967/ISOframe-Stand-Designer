#!/usr/bin/env python3
"""v0.1.140: Parts List (read-only scan of Wave/Fabric/Lumen; weights; graphic area; no prices)."""
from __future__ import annotations

import csv
import hashlib
import io
import os
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.140.zip")
TEMPLATE = os.path.join(STORE, "docs", "isoframe-parts-template.csv")
BASE_BRANCH = "cursor/lumen-feet-pivot-v01130-78c3"  # stack parent (PR #62)
PARTS = "isoframe_stand_designer/parts"
IS = "isoframe_stand_designer/"

# The only existing files this release may touch, and the max lines added to each.
WIRING = {
    "isoframe_stand_designer.rb": 1,  # version
    IS + "main.rb": 1,  # load parts/parts
    IS + "ui/menu.rb": 1,  # Parts List menu item
    IS + "ui/dialog.rb": 1,  # run_parts_list callback
    IS + "ui/dialog.html": 1,  # Parts List panel button
}

# Mutating SketchUp calls that must never appear in the read-only scan/report path.
FORBIDDEN = [
    r"\bset_attribute\b", r"\bdelete_attribute\b", r"Attributes\.set", r"\.erase!", r"\.transform!",
    r"\.transformation\s*=", r"\badd_instance\b", r"\badd_group\b", r"\badd_face\b", r"entities\.add",
    r"\bmake_unique\b", r"\bstart_operation\b", r"\bcommit_operation\b", r"\.explode\b",
    r"\.definition\s*=", r"\.name\s*=", r"\.material\s*=", r"\.hidden\s*=", r"\.visible\s*=",
    r"\.move!", r"\.clear!",
]

# Keys constant -> (source file, source constant) it must equal.
DRIFT = {
    "DICT": ("constants.rb", "DICT"),
    "KEY_RANGE": ("constants.rb", "KEY_RANGE"),
    "KEY_TYPE": ("constants.rb", "KEY_TYPE"),
    "KEY_HEIGHT": ("constants.rb", "KEY_HEIGHT"),
    "KEY_LIGHT_LEFT": ("constants.rb", "KEY_LIGHT_LEFT"),
    "KEY_LIGHT_RIGHT": ("constants.rb", "KEY_LIGHT_RIGHT"),
    "KEY_TABLE_KIND": ("constants.rb", "KEY_TABLE_KIND"),
    "KEY_COUNTER_KIND": ("constants.rb", "KEY_COUNTER_KIND"),
    "KEY_SCREEN_KIND": ("constants.rb", "KEY_SCREEN_KIND"),
    "TYPE_STARTER": ("constants.rb", "TYPE_STARTER"),
    "TYPE_EXTENSION": ("constants.rb", "TYPE_EXTENSION"),
    "TYPE_FLOORSPACE": ("constants.rb", "TYPE_FLOORSPACE"),
    "TYPE_COUNTER": ("constants.rb", "TYPE_COUNTER"),
    "TYPE_FABRIC_WALL": ("constants.rb", "TYPE_FABRIC_WALL"),
    "TYPE_FABRIC_JOIN": ("constants.rb", "TYPE_FABRIC_JOIN"),
    "RANGE_FABRIC": ("constants.rb", "RANGE_FABRIC"),
    "TYPE_FABRIC_COUNTER": ("products/fabric/counter.rb", "TYPE_FABRIC_COUNTER"),
    "KEY_FABRIC_COUNTER_SIZE": ("products/fabric/counter.rb", "KEY_SIZE"),
    "KEY_FABRIC_COUNTER_VARIANT": ("products/fabric/counter.rb", "KEY_VARIANT"),
    "KEY_FABRIC_JOIN_KIND": ("products/fabric/constants.rb", "KEY_JOIN_KIND"),
    "FABRIC_POST_PREFIX": ("products/fabric/constants.rb", "GROUP_POST"),
    "FABRIC_RAIL_TOP": ("products/fabric/constants.rb", "GROUP_RAIL_TOP"),
    "FABRIC_RAIL_BOT": ("products/fabric/constants.rb", "GROUP_RAIL_BOT"),
    "FABRIC_BRACE_PREFIX": ("products/fabric/constants.rb", "GROUP_BRACE"),
    "FABRIC_GRAPHIC": ("products/fabric/constants.rb", "GROUP_GRAPHIC"),
    "FABRIC_GRAPHIC_REAR": ("products/fabric/constants.rb", "GROUP_GRAPHIC_REAR"),
    "TYPE_LUMEN_MODULE": ("products/lumen/constants.rb", "TYPE_MODULE"),
    "TYPE_LUMEN_JOIN": ("products/lumen/constants.rb", "TYPE_JOIN"),
    "KEY_LUMEN_WIDTH_MM": ("products/lumen/constants.rb", "KEY_WIDTH_MM"),
    "LUMEN_GRAPHIC_FRONT": ("products/lumen/constants.rb", "GROUP_GRAPHIC_FRONT"),
    "LUMEN_GRAPHIC_REAR": ("products/lumen/constants.rb", "GROUP_GRAPHIC_REAR"),
    "LUMEN_FOOT_PREFIX": ("products/lumen/constants.rb", "GROUP_FOOT"),
    "WAVE_FLEXILINK_NAME": ("geometry.rb", "GROUP_BEAM"),
    "WAVE_GRAPHIC_NAME": ("geometry.rb", "GROUP_GRAPHIC"),
    "WAVE_FOOT_PREFIX": ("geometry.rb", "GROUP_BASE"),
}


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def sh(*a, check=True):
    return subprocess.run(a, cwd=ROOT, capture_output=True, text=True, check=check)


def assert_(c, m):
    if not c:
        raise AssertionError(m)


def md5(path):
    h = hashlib.md5()
    with open(path, "rb") as f:
        for ch in iter(lambda: f.read(1 << 20), b""):
            h.update(ch)
    return h.hexdigest()


def str_const(src, name):
    m = re.search(r"^\s*" + re.escape(name) + r"\s*=\s*'([^']*)'", src, re.M)
    return m.group(1) if m else None


def main():
    reg = read("isoframe_stand_designer.rb")
    assert_("EXTENSION_VERSION = '0.1.140'" in reg, "version")

    # --- wiring is minimal -------------------------------------------------
    sh("git", "fetch", "-q", "origin", BASE_BRANCH, check=False)
    base = "origin/" + BASE_BRANCH
    if sh("git", "rev-parse", "--verify", "-q", base, check=False).returncode != 0:
        base = "HEAD"
    numstat = sh("git", "diff", "--numstat", base, "--", "isoframe_stand_designer.rb", "isoframe_stand_designer").stdout
    touched = {}
    for line in numstat.splitlines():
        add, dele, path = line.split("\t")
        if path.startswith(PARTS + "/"):
            continue
        touched[path] = (int(add), int(dele))
    for path, (add, dele) in touched.items():
        assert_(path in WIRING, f"existing file touched beyond wiring: {path}")
        assert_(add <= WIRING[path] and dele <= WIRING[path], f"{path}: more than minimal wiring ({add}+/{dele}-)")
    assert_("parts/parts" in read(IS + "main.rb"), "main.rb loads parts/parts")
    assert_("Parts List…" in read(IS + "ui/menu.rb") and "Parts.show!" in read(IS + "ui/menu.rb"), "menu entry")
    assert_("run_parts_list" in read(IS + "ui/dialog.rb"), "panel callback")
    html = read(IS + "ui/dialog.html")
    assert_("run_parts_list" in html, "panel button")
    assert_(html.index("run_parts_list") > html.index('id="panel-ripple"'), "Parts List button is at the bottom of the panel")
    assert_(html.index("run_publish") > html.index('id="panel-ripple"'), "Publish button is at the bottom of the panel")
    assert_('id="panel-foot"' in html, "Parts List and Publish stay outside the product tabs")

    # --- firewall: read-only module ----------------------------------------
    for name in ("scanner.rb", "report.rb", "table.rb", "keys.rb", "pricing.rb", "csv_lite.rb"):
        src = read(f"{PARTS}/{name}")
        code = "\n".join(l for l in src.splitlines() if not l.strip().startswith("#"))
        for pat in FORBIDDEN:
            assert_(not re.search(pat, code), f"{name}: forbidden mutating call /{pat}/")
    for name in os.listdir(os.path.join(ROOT, PARTS)):
        if name.endswith(".rb"):
            code = re.sub(r"#.*", "", read(f"{PARTS}/{name}"))
            assert_("Products::" not in code, f"{name}: must not reference Products::")
            assert_("Geometry." not in code, f"{name}: must not call product Geometry")

    # --- key literals match their source constants --------------------------
    keys = read(f"{PARTS}/keys.rb")
    for k, (rel, const) in DRIFT.items():
        mine = str_const(keys, k)
        theirs = str_const(read(IS + rel), const)
        assert_(mine is not None and theirs is not None and mine == theirs,
                f"Keys::{k}={mine!r} drifted from {rel}:{const}={theirs!r}")
    geo = read(IS + "geometry.rb")
    for n in ("PostA", "PostB", "PostNew"):
        assert_(n in keys, f"Keys names {n}")
        assert_(re.search(r"GROUP_POST_\w+\s*=\s*'" + n + "'", geo), f"geometry still names {n}")
    wave_h = dict(re.findall(r"'(mini|midi|maxi)'\s*=>\s*([\d.]+)", read(IS + "constants.rb")))
    assert_(set(wave_h) == {"mini", "midi", "maxi"}, "wave heights found")
    for k, v in wave_h.items():
        assert_(re.search(rf"'{k}' => {re.escape(v)}", keys), f"Wave height {k}={v} drifted")
    assert_("GRAPHIC_BAY_MM = 800.0" in read(IS + "constants.rb") and "WAVE_GRAPHIC_BAY_MM = 800.0" in keys, "Wave bay")
    assert_("STARTER_WIDTH_MM = 900.0" in read(IS + "products/fabric/constants.rb") and "FABRIC_STARTER_MM = 900.0" in keys, "Fabric starter")
    for h in ("2270.0", "2470.0", "3000.0", "3470.0"):
        assert_(h in keys, f"Fabric height {h}")
    assert_("WIDTHS_MM = [800.0, 900.0, 1000.0]" in read(IS + "products/lumen/constants.rb")
            and "LUMEN_WIDTHS_MM = [800.0, 900.0, 1000.0]" in keys, "Lumen widths")

    # --- data: no prices, template parity -----------------------------------
    table_text = read(f"{PARTS}/parts_table.csv")
    rows = list(csv.DictReader(io.StringIO(table_text)))
    cols = ["part_code", "product", "count_rule", "weight_kg_per_unit", "price_gbp", "graphic_weight", "graphic_price_gbp", "case_fill", "supplier_part_no", "notes"]
    assert_(list(rows[0].keys()) == cols, "table columns")
    assert_(all(r["count_rule"] in ("each", "per_metre", "per_m2") for r in rows), "rules")
    assert_(all(r["weight_kg_per_unit"] in ("0", "") for r in rows), "no invented weights shipped")
    assert_(all(r["price_gbp"] == "" for r in rows), "shipped GBP prices stay blank")
    assert_(all(r["case_fill"] == "" for r in rows), "shipped case fills stay blank")
    assert_(all(r["graphic_weight"] in ("", "n/a") and r["graphic_price_gbp"] in ("", "n/a") for r in rows),
            "shipped graphic weight and GBP stay blank or n/a")
    assert_(len({r["part_code"] for r in rows}) == len(rows), "unique part codes")
    assert_(not re.search(r"[$£€]", table_text), "no currency symbols in the shipped table")
    dlg = read(f"{PARTS}/dialog.html")
    assert_("price_gbp" in dlg and "parts_set_currency" in dlg and "EUR" in dlg and "SEK" in dlg, "dialog shows the chosen currency")
    assert_("ESTIMATE" not in table_text, "no estimates shipped")
    assert_(os.path.isfile(TEMPLATE), "template csv in Project store docs/")
    with open(TEMPLATE, encoding="utf-8") as f:
        trows = list(csv.DictReader(io.StringIO(f.read())))
    assert_([r["part_code"] for r in trows] == [r["part_code"] for r in rows], "template lists every shipped part row")
    assert_(all(r["weight_kg_per_unit"] == "" for r in trows), "template weights are blank")
    pricing = read(f"{PARTS}/pricing.rb")
    assert_("def lookup(part_code, licence = nil)" in pricing and "return nil unless fn" in pricing, "pricing seam returns nil")

    # --- ruby -------------------------------------------------------------
    if shutil.which("ruby"):
        for dp, _, fs in os.walk(os.path.join(ROOT, "isoframe_stand_designer")):
            for f in fs:
                if f.endswith(".rb"):
                    r = subprocess.run(["ruby", "-c", os.path.join(dp, f)], capture_output=True, text=True)
                    assert_(r.returncode == 0, f"ruby -c {f}: {r.stderr}")
        r = sh("ruby", "test_v01140_parts_stub.rb", check=False)
        assert_(r.returncode == 0 and "ALL OK" in r.stdout, "parts stub test:\n" + r.stdout[-2500:])
        print("ruby -c + parts stub OK (" + str(r.stdout.count("\nok ") + 1) + " checks)")
        r = sh("ruby", "test_v01127_lumen_stub.rb", check=False)
        assert_(r.returncode == 0, "lumen stub math still passes:\n" + r.stdout[-1500:])

    # --- zip ---------------------------------------------------------------
    assert_(os.path.isfile(ZIP_PATH), "zip missing")
    with zipfile.ZipFile(ZIP_PATH) as zf:
        assert_(zf.testzip() is None, "testzip")
        names = zf.namelist()
        for n in ("parts.rb", "scanner.rb", "report.rb", "table.rb", "pricing.rb", "keys.rb",
                  "csv_lite.rb", "dialog.rb", "dialog.html", "parts_table.csv"):
            assert_(f"{PARTS}/{n}" in names, f"zip has parts/{n}")
        assert_(not any("reinstall" in n.lower() for n in names), "no reinstall")
        assert_(not any(n.endswith((".whl", ".pyc", ".py")) for n in names), "no stray python")
        assert_(zf.getinfo("isoframe_stand_designer.rb").compress_type == zipfile.ZIP_DEFLATED, "deflated")
        assert_("0.1.140" in zf.read("isoframe_stand_designer.rb").decode(), "zip loader version")
        with open(os.path.join(ROOT, PARTS, "parts_table.csv"), "rb") as fh:
            assert_(zf.read(f"{PARTS}/parts_table.csv") == fh.read(), "zip table = repo table")
        for banned in ("Keyboard_Extension_Module.skp", "Semi-circular_Table_Attachment.skp", "Square_Table_Attachment.skp"):
            assert_(not any(n.endswith("/" + banned) for n in names), f"banned model {banned}")
    print("OK - v0.1.140 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
