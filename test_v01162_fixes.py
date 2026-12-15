#!/usr/bin/env python3
"""v0.1.162: Mini is 2.0 m, the flex sheet drops 33.2 mm and stays joined."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.162.zip")
BASE = "cursor/ripple-width-v01161-78c3"
ART_149 = "48a290d452ac054ad35f661ab44bf081ad738293"
OVAL_MD5 = "9752573dd6938729c806516041cdff0c"
SKP_MD5 = "8f5f3b22eaff32a468910841d4c2fadd"
SPOT_MD5 = "b6a0030fcbe3df3cbfaff6dd655ec4ff"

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


def main():
    reg = read("isoframe_stand_designer.rb")
    ripple = read("isoframe_stand_designer/products/ripple.rb")
    flex = read("isoframe_stand_designer/tools/flex_tool.rb")
    sheet = read("isoframe_stand_designer/products/sheet_artwork.rb")
    assert_("EXTENSION_VERSION = '0.1.162'" in reg, "version")
    assert_('version = "0.1.162"' in read("pack_release_zip.py"), "pack version")
    art = sh("git", "show", f"{ART_149}:isoframe_stand_designer/products/sheet_artwork.rb").stdout
    assert_(sheet == art, "sheet artwork matches v0.1.149")
    assert_("GRAPHIC_PLANE_FROM_FRONT_MM = 189.5" in ripple, "confirmed plane")
    assert_("SHEET_UP_MM = 64.4 - 33.2" in ripple, "flex sheet drops 33.2 mm")
    assert_("SHEET_FORWARD" not in ripple, "flex plane is not shifted forward")
    assert_("kind.to_s == LINK ? '' : '1'" in ripple, "link is not a floor sitter")
    assert_("FLEX_LIMIT_DEG = 180.0" in ripple, "flex clamps at 180")
    assert_("SPOT_FORWARD_MM = 12.0" in ripple and "SPOT_DOWN_MM = 12.0" in ripple, "spotlight nudge")
    assert_("SPOT_BLACK = 0.65" in ripple and "paint_spotlight!" in ripple, "65% black")
    assert_("SCREEN_BACK_MM = 250.0" in ripple, "screen stays 250 mm back")
    assert_("bake_mini_height!" in ripple and "run_place_mini!" in ripple, "Mini is 2000 mm")
    assert_("placed_z_scale" in ripple and "z_scale_for(@height, authored)" not in ripple, "Midi is not rescaled")
    assert_("def linked_run" in ripple and "def move_with_run!" in ripple, "the run stays joined")
    link = ripple.split("def place_link!", 1)[1].split("def rebuild_link!", 1)[0]
    assert_("mark_floor_slide!" not in link, "flex sheet is not floor-clamped")
    assert_("def flex_side_label" in ripple and "color: 'green'" in ripple, "green flexed side")
    assert_("def onUserText" in ripple and "vcb_value" in ripple, "typed angle stays")
    assert_("def plan_points" in ripple and "apply_flex_with_hinge!" not in ripple, "Ripple bend, Wave flex not called")
    assert_("apply_flex_with_hinge!" in flex and "def onUserText" in flex, "Wave flex file unchanged in content")
    models = os.path.join(ROOT, "isoframe_stand_designer", "models")
    assert_(md5(os.path.join(models, "Ripple with Graphic 2200mm.skp")) == SKP_MD5, "panel SKP")
    assert_(md5(os.path.join(models, "Ripple Spotlight.skp")) == SPOT_MD5, "spotlight SKP")
    assert_(md5(os.path.join(ROOT, "isoframe_stand_designer/products/wave/oval_shelving.rb")) == OVAL_MD5, "oval")
    parent = sh("git", "rev-parse", "--verify", "-q", BASE, check=False)
    base = BASE if parent.returncode == 0 else "origin/" + BASE
    diff = sh("git", "diff", "--name-only", base, "--", *LOCKED).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")
    if subprocess.run(["ruby", "-v"], capture_output=True).returncode == 0:
        r = sh("ruby", "test_v01127_lumen_stub.rb", check=False)
        assert_(r.returncode == 0, "stub:\n" + r.stdout[-1500:])
        print("stub math OK")
    assert_(os.path.isfile(ZIP_PATH), "zip missing")
    with zipfile.ZipFile(ZIP_PATH) as zf:
        assert_(zf.testzip() is None, "testzip")
        assert_("0.1.162" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        body = zf.read("isoframe_stand_designer/products/ripple.rb").decode()
        assert_("189.5" in body and "SPOT_FORWARD_MM = 12.0" in body and "bake_mini_height!" in body, "zip ripple")
    print("OK — v0.1.162 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
