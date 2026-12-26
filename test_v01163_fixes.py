#!/usr/bin/env python3
"""v0.1.163: real Ripple heights, transport cases, artwork, Fabric counters."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.163.zip")
BASE = "cursor/ripple-join-v01162-78c3"
ART_149 = "48a290d452ac054ad35f661ab44bf081ad738293"
OVAL_MD5 = "9752573dd6938729c806516041cdff0c"
OLD_SKP_MD5 = "8f5f3b22eaff32a468910841d4c2fadd"
SPOT_MD5 = "b6a0030fcbe3df3cbfaff6dd655ec4ff"
SKP_2000 = "a28c248f6e6ca2c8b78816c44678b8a4"
SKP_2200 = "fe2de1f1d73a9b4774cd22a788f86d47"
CASE_MD5 = "37b669595a0137b35ed9c2328a3a04e0"
TUBE_MD5 = "ec0ad753962e2b50096b1c37b6bfd6d4"

LOCKED = [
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
    "isoframe_stand_designer/products/wave/oval_shelving.rb",
    "isoframe_stand_designer/counters.rb",
]

FABRIC_SKPS = [
    "500mm counter without shelf.skp",
    "500mm counter with self.skp",
    "500mm counter with door and shelf.skp",
    "800mm counter without shelf.skp",
    "800mm counter with shelf.skp",
    "800mm counter with shelf and door.skp",
    "1000mm counter without shelf.skp",
    "1000mm counter with shelf.skp",
    "1000mm counter with shelf and door.skp",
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
    counter = read("isoframe_stand_designer/products/fabric/counter.rb")
    html = read("isoframe_stand_designer/ui/dialog.html")
    art = read("isoframe_stand_designer/artwork.rb")
    assert_("EXTENSION_VERSION = '0.1.163'" in reg, "version")
    assert_('version = "0.1.163"' in read("pack_release_zip.py"), "pack version")
    shipped = sh("git", "show", f"{ART_149}:isoframe_stand_designer/products/sheet_artwork.rb").stdout
    assert_(sheet == shipped, "sheet artwork matches v0.1.149")
    assert_("GRAPHIC_PLANE_FROM_FRONT_MM = 189.5" in ripple, "confirmed plane")
    assert_("SHEET_UP_MM = 64.4 - 33.2" in ripple, "flex sheet drops 33.2 mm")
    assert_("SHEET_FORWARD" not in ripple, "flex plane is not shifted forward")
    assert_("kind.to_s == LINK ? '' : '1'" in ripple, "link is not a floor sitter")
    assert_("FLEX_LIMIT_DEG = 180.0" in ripple, "flex clamps at 180")
    assert_("SPOT_FORWARD_MM = 12.0" in ripple and "SPOT_DOWN_MM = 12.0" in ripple, "spotlight nudge")
    assert_("SPOT_BLACK = 0.65" in ripple and "paint_spotlight!" in ripple, "65% black")
    assert_("SCREEN_BACK_MM = 250.0" in ripple, "screen stays 250 mm back")
    assert_("bake_mini_height!" not in ripple, "the 2200 file is not scaled")
    assert_("Ripple Module 2000.skp" in ripple and "Ripple Module 2200.skp" in ripple, "both module files")
    assert_("def run_place!" in ripple and "def run_height!" in ripple, "Place and Height")
    assert_("def linked_run" in ripple and "def move_with_run!" in ripple, "the run stays joined")
    assert_("def artwork_windows" in ripple and "Case to Counter" in ripple and "Tube to Counter" in ripple, "artwork and cases")
    assert_("def apply_to_wall!" in art and "def clear_selected!" in art, "Wave clear is beside the paint path")
    assert_("500mm counter without shelf.skp" in counter and "1000mm counter with shelf and door.skp" in counter, "fabric files")
    assert_("'enclosed'" not in counter and "centre_only_transform" in counter, "no enclosed counter and no remodel")
    assert_(">Place</button>" in html and "Place Mini" not in html and "Case to Counter" in html, "panel")
    assert_("run_wave_art_clear" in html and "run_lumen_art_clear" in html and "run_ripple_art_clear" in html, "clear buttons")
    link = ripple.split("def place_link!", 1)[1].split("def rebuild_link!", 1)[0]
    assert_("mark_floor_slide!" not in link, "flex sheet is not floor-clamped")
    assert_("apply_flex_with_hinge!" in flex, "Wave flex file stays")
    models = os.path.join(ROOT, "isoframe_stand_designer", "models")
    assert_(md5(os.path.join(models, "Ripple Module 2000.skp")) == SKP_2000, "2000 skp")
    assert_(md5(os.path.join(models, "Ripple Module 2200.skp")) == SKP_2200, "2200 skp")
    assert_(md5(os.path.join(models, "Ripple Case to Counter.skp")) == CASE_MD5, "case skp")
    assert_(md5(os.path.join(models, "Tube-to-counter.skp")) == TUBE_MD5, "tube skp")
    assert_(md5(os.path.join(models, "Ripple with Graphic 2200mm.skp")) == OLD_SKP_MD5, "old panel left unused")
    assert_(md5(os.path.join(models, "Ripple Spotlight.skp")) == SPOT_MD5, "spotlight SKP")
    assert_(md5(os.path.join(ROOT, "isoframe_stand_designer/products/wave/oval_shelving.rb")) == OVAL_MD5, "oval")
    for name in FABRIC_SKPS:
        assert_(os.path.isfile(os.path.join(models, name)), name)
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
        names = zf.namelist()
        assert_("0.1.163" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        body = zf.read("isoframe_stand_designer/products/ripple.rb").decode()
        assert_("189.5" in body and "SPOT_FORWARD_MM = 12.0" in body and "bake_mini_height!" not in body, "zip ripple")
        for name in FABRIC_SKPS + [
            "Ripple Module 2000.skp",
            "Ripple Module 2200.skp",
            "Ripple Case to Counter.skp",
            "Tube-to-counter.skp",
        ]:
            hit = [n for n in names if n.endswith(name)]
            assert_(hit, f"zip missing {name}")
    print("OK — v0.1.163 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
