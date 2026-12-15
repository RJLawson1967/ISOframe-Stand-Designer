#!/usr/bin/env python3
"""v0.1.157: Ripple sheet seam, hinge angle, spotlight, and small screen."""
from __future__ import annotations

import hashlib
import os
import re
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.157.zip")
BASE = "cursor/ripple-place-v01156-78c3"
ART_149 = "48a290d452ac054ad35f661ab44bf081ad738293"
OVAL_MD5 = "9752573dd6938729c806516041cdff0c"
SKP = "Ripple with Graphic 2200mm.skp"
SKP_MD5 = "8f5f3b22eaff32a468910841d4c2fadd"
SPOT_MD5 = "b6a0030fcbe3df3cbfaff6dd655ec4ff"
SCREEN_MD5 = "32d16f55e0851154b07239c4b6ae735c"

LOCKED = [
    "isoframe_stand_designer/artwork.rb",
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/wall_graph.rb",
    "isoframe_stand_designer/screens.rb",
    "isoframe_stand_designer/lights.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
    "isoframe_stand_designer/tools/add_screen.rb",
    "isoframe_stand_designer/tools/add_light.rb",
    "isoframe_stand_designer/tools/place_starter.rb",
    "isoframe_stand_designer/tools/place_extension.rb",
    "isoframe_stand_designer/tools/height_swap.rb",
    "isoframe_stand_designer/products/wave.rb",
    "isoframe_stand_designer/products/sheet_artwork.rb",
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
    "isoframe_stand_designer/products/fabric/side_feet.rb",
    "isoframe_stand_designer/products/fabric/mid_feet.rb",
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


def const(src, name):
    m = re.search(rf"{name}\s*=\s*([0-9.]+)", src)
    assert_(m, name)
    return float(m.group(1))


def main():
    reg = read("isoframe_stand_designer.rb")
    pack = read("pack_release_zip.py")
    ripple = read("isoframe_stand_designer/products/ripple.rb")
    flex = read("isoframe_stand_designer/tools/flex_tool.rb")
    screens = read("isoframe_stand_designer/screens.rb")
    dialog = read("isoframe_stand_designer/ui/dialog.html")
    menu = read("isoframe_stand_designer/ui/menu.rb")
    sheet = read("isoframe_stand_designer/products/sheet_artwork.rb")

    assert_("EXTENSION_VERSION = '0.1.157'" in reg, "version")
    assert_('version = "0.1.157"' in pack, "pack version")
    art = sh("git", "show", f"{ART_149}:isoframe_stand_designer/products/sheet_artwork.rb").stdout
    assert_(sheet == art, "sheet artwork matches v0.1.149")

    assert_("GRAPHIC_PLANE_FROM_FRONT_MM = 189.6" in ripple, "189.6 mm plane")
    assert_("SHEET_UP_MM = 21.5" in ripple, "sheet rise")
    assert_("def onUserText" in ripple and "vcb_value" in ripple and "enableVCB?" in ripple, "typed angle")
    assert_("face_path" in ripple and "apply_flex_with_hinge!" not in ripple, "Wave bend reused, not called")
    assert_("LINK_ONLY_MSG" in ripple and "ACC_SPOT" in ripple and "ACC_SCREEN" in ripple, "fittings")
    assert_("Spotlight" in dialog and "Media Screen" in dialog, "buttons")
    assert_("Spotlight" in menu and "Media Screen" in menu, "menu")
    assert_(const(ripple, "SCREEN_IN_FRONT_MM") == const(screens, "SCREEN_IN_FRONT_OF_GRAPHIC_MM"), "screen gap")
    assert_(const(ripple, "SCREEN_Z_MM") == const(screens, "SCREEN_CENTER_Z_MM"), "screen height")
    assert_("apply_flex_with_hinge!" in flex and "vcb_value" in flex and "def onUserText" in flex, "Wave flex untouched")
    assert_("Media_screen_-_Large" not in ripple, "no large screen on Ripple")

    models = os.path.join(ROOT, "isoframe_stand_designer", "models")
    assert_(md5(os.path.join(models, SKP)) == SKP_MD5, "Ripple SKP bytes changed")
    assert_(md5(os.path.join(models, "Ripple Spotlight.skp")) == SPOT_MD5, "spotlight SKP bytes")
    assert_(md5(os.path.join(models, "Media_screen_-_small.skp")) == SCREEN_MD5, "small screen SKP bytes")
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
        assert_("0.1.157" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        body = zf.read("isoframe_stand_designer/products/ripple.rb").decode()
        assert_("sheet_shift_y_mm" in body and "onUserText" in body, "zip ripple")
        spot = zf.read("isoframe_stand_designer/models/Ripple Spotlight.skp")
        h = hashlib.md5(spot).hexdigest()
        assert_(h == SPOT_MD5, "zip spotlight")
    print("OK — v0.1.157 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
