#!/usr/bin/env python3
"""v0.1.155: stand the Ripple graphic, and rear graphic on a straight run."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.155.zip")
BASE = "cursor/ripple-v01154-78c3"
ART_149 = "48a290d452ac054ad35f661ab44bf081ad738293"
OVAL_MD5 = "9752573dd6938729c806516041cdff0c"
SKP = "Ripple with Graphic 2200mm.skp"
SKP_MD5 = "8f5f3b22eaff32a468910841d4c2fadd"

LOCKED = [
    "isoframe_stand_designer/artwork.rb",
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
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


def main():
    reg = read("isoframe_stand_designer.rb")
    pack = read("pack_release_zip.py")
    ripple = read("isoframe_stand_designer/products/ripple.rb")
    flex = read("isoframe_stand_designer/tools/flex_tool.rb")
    dialog = read("isoframe_stand_designer/ui/dialog.html")
    menu = read("isoframe_stand_designer/ui/menu.rb")
    sheet = read("isoframe_stand_designer/products/sheet_artwork.rb")

    assert_("EXTENSION_VERSION = '0.1.155'" in reg, "version")
    assert_('version = "0.1.155"' in pack, "pack version")
    art = sh("git", "show", f"{ART_149}:isoframe_stand_designer/products/sheet_artwork.rb").stdout
    assert_(sheet == art, "sheet artwork matches v0.1.149")

    assert_("SKP_NAME = 'Ripple with Graphic 2200mm.skp'" in ripple, "uses the SketchUp file")
    assert_("GRAPHIC_MM = 2.2" in ripple and "WIDTH_MM = 800.0" in ripple, "sheet size")
    assert_("FRAME_RGB = [178, 178, 178]" in ripple, "frame colour")
    assert_("Geometry::GRAPHIC_PLAIN_RGB" in ripple, "Wave graphic colour")
    assert_("face_path" in ripple and "apply_flex_to_instance!" not in ripple, "reuses the bend")
    assert_("FlexiBeam" not in ripple and "add_bay_panels!" not in ripple, "no aluminium, no flexi-link")
    assert_("-Math::PI / 2" in ripple and "axis: :x" in ripple, "clockwise from the right")
    assert_("def run_rear!" in ripple and "REAR_LINK_MSG" in ripple, "rear graphic")
    assert_("run_ripple_rear" in dialog and "Rear Graphic" in menu, "rear button")
    assert_("apply_flex_with_hinge!" in flex and "TYPE_STARTER" in flex, "Wave flex tool is still the Wave tool")

    path = os.path.join(ROOT, "isoframe_stand_designer", "models", SKP)
    assert_(md5(path) == SKP_MD5, "Ripple SKP bytes changed")
    assert_(md5(os.path.join(ROOT, "isoframe_stand_designer/products/wave/oval_shelving.rb")) == OVAL_MD5,
            "oval shelving bytes")

    parent = sh("git", "rev-parse", "--verify", "-q", BASE, check=False)
    base = BASE if parent.returncode == 0 else "origin/" + BASE
    diff = sh("git", "diff", "--name-only", base, "--", *LOCKED).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")

    if subprocess.run(["ruby", "-v"], capture_output=True).returncode == 0:
        r = sh("ruby", "test_v01127_lumen_stub.rb", check=False)
        assert_(r.returncode == 0, "stub math:\n" + r.stdout[-1500:])
        print("stub math OK")

    assert_(os.path.isfile(ZIP_PATH), "zip missing")
    with zipfile.ZipFile(ZIP_PATH) as zf:
        assert_(zf.testzip() is None, "testzip")
        assert_("0.1.155" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        body = zf.read("isoframe_stand_designer/products/ripple.rb").decode()
        assert_("run_rear!" in body and "apply_flex_to_instance!" not in body, "zip ripple")
        arc = f"isoframe_stand_designer/models/{SKP}"
        assert_(hashlib.md5(zf.read(arc)).hexdigest() == SKP_MD5, "zip skp")
    print("OK — v0.1.155 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
