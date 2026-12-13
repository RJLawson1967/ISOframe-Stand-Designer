#!/usr/bin/env python3
"""v0.1.151: Fabric side feet, panel Select All, artwork mapping restored."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.151.zip")
BASE = "cursor/lumen-wave-mirror-v01150-78c3"
ART_149 = "48a290d452ac054ad35f661ab44bf081ad738293"
OVAL_MD5 = "9752573dd6938729c806516041cdff0c"
SKPS = {
    "Side Base Support Double Sided.skp": "e725721c4c6019ec76398e52807194f9",
    "Side Base Support Single Sided Left.skp": "fcced47e95dcb4ecb1cc521261ae8c0a",
    "Side Base Support Single Sided Right.skp": "8d8a88172196c0a71d631fe8118a631f",
}

LOCKED = [
    "isoframe_stand_designer/artwork.rb",
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
    "isoframe_stand_designer/tools/place_starter.rb",
    "isoframe_stand_designer/tools/place_extension.rb",
    "isoframe_stand_designer/tools/height_swap.rb",
    "isoframe_stand_designer/products/wave.rb",
    "isoframe_stand_designer/products/lumen/place_tool.rb",
    "isoframe_stand_designer/products/lumen/frame_size.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
    "isoframe_stand_designer/products/lumen/follow.rb",
    "isoframe_stand_designer/products/lumen/follow_live.rb",
    "isoframe_stand_designer/products/lumen/docking.rb",
    "isoframe_stand_designer/products/lumen/bridges.rb",
    "isoframe_stand_designer/products/fabric/place_tool.rb",
    "isoframe_stand_designer/products/fabric/frame_size.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
    "isoframe_stand_designer/products/fabric/counter.rb",
    "isoframe_stand_designer/products/wave/oval_shelving.rb",
]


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


def main():
    reg = read("isoframe_stand_designer.rb")
    pack = read("pack_release_zip.py")
    sheet = read("isoframe_stand_designer/products/sheet_artwork.rb")
    dialog = read("isoframe_stand_designer/ui/dialog.html")
    dialog_rb = read("isoframe_stand_designer/ui/dialog.rb")
    feet = read("isoframe_stand_designer/products/fabric/side_feet.rb")
    fabric = read("isoframe_stand_designer/products/fabric.rb")

    assert_("EXTENSION_VERSION = '0.1.151'" in reg, "version")
    assert_('version = "0.1.151"' in pack, "pack version")
    assert_("def orient_u" not in sheet and "orient_u(" not in sheet, "the v0.1.150 UV flip is gone")
    assert_("def paint_outward!" in sheet and "def effective_side" in sheet, "one-face paint stays")
    assert_("ensure_rear_graphic_on_definition!" not in sheet, "rear sheet is not created by artwork")
    art = sh("git", "show", f"{ART_149}:isoframe_stand_designer/products/sheet_artwork.rb").stdout
    assert_(sheet == art, "sheet artwork matches v0.1.149")

    assert_("user-select: none" in dialog and "run_model_select_all" in dialog, "panel text is not selectable")
    assert_("selectstart" in dialog and "preventDefault" in dialog, "Select All does not highlight the panel")
    assert_("def select_model_all!" in dialog_rb, "Select All selects model geometry")
    for name in (
        "run_fabric_side_double_left",
        "run_fabric_side_double_right",
        "run_fabric_side_wall_left",
        "run_fabric_side_wall_right",
    ):
        assert_(name in dialog and name in dialog_rb, f"missing {name}")
    assert_("SKP_DOUBLE" in feet and "SKP_LEFT" in feet and "SKP_RIGHT" in feet, "three side-foot SKPs")
    assert_("place_points" in feet and ":double" in feet and ":single" in feet, "double and close-to-wall placement")
    assert_("def run_side_double_left!" in fabric and "def run_side_wall_right!" in fabric, "fabric entry points")
    for name, digest in SKPS.items():
        path = os.path.join(ROOT, "isoframe_stand_designer", "models", name)
        assert_(md5(path) == digest, f"{name} bytes changed")
    assert_(md5(os.path.join(ROOT, "isoframe_stand_designer/products/wave/oval_shelving.rb")) == OVAL_MD5,
            "oval shelving bytes")

    parent = sh("git", "rev-parse", "--verify", "-q", BASE, check=False)
    base = BASE if parent.returncode == 0 else "origin/" + BASE
    diff = sh("git", "diff", "--name-only", base, "--", *LOCKED).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")

    if subprocess.run(["ruby", "-v"], capture_output=True).returncode == 0:
        r = sh("ruby", "test_v01127_lumen_stub.rb", check=False)
        assert_(r.returncode == 0, "stub math:\n" + r.stdout[-2000:])
        print("stub math OK")

    assert_(os.path.isfile(ZIP_PATH), "zip missing")
    with zipfile.ZipFile(ZIP_PATH) as zf:
        assert_(zf.testzip() is None, "testzip")
        assert_("0.1.151" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        body = zf.read("isoframe_stand_designer/products/sheet_artwork.rb").decode()
        assert_(body == art, "zip artwork matches v0.1.149")
        for name, digest in SKPS.items():
            arc = f"isoframe_stand_designer/models/{name}"
            assert_(hashlib.md5(zf.read(arc)).hexdigest() == digest, f"zip {name}")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/products/wave/oval_shelving.rb")).hexdigest() == OVAL_MD5,
                "zip oval")
    print("OK — v0.1.151 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
