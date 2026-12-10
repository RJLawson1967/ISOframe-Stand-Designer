#!/usr/bin/env python3
"""v0.1.149: place dialog, Fabric rear artwork, one-wall paint, internal-to-straight."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.149.zip")
BASE = "cursor/clear-artwork-v01148-78c3"
OVAL_MD5 = "9752573dd6938729c806516041cdff0c"

LOCKED = [
    "isoframe_stand_designer/artwork.rb",
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
    "isoframe_stand_designer/tools/place_starter.rb",
    "isoframe_stand_designer/tools/place_extension.rb",
    "isoframe_stand_designer/tools/height_swap.rb",
    "isoframe_stand_designer/wall_graph.rb",
    "isoframe_stand_designer/products/lumen/chains.rb",
    "isoframe_stand_designer/products/lumen/feet.rb",
    "isoframe_stand_designer/products/lumen/docking.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
    "isoframe_stand_designer/products/lumen/follow.rb",
    "isoframe_stand_designer/products/lumen/follow_live.rb",
    "isoframe_stand_designer/products/lumen/bridges.rb",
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
    art = read("isoframe_stand_designer/artwork.rb")
    fabric_place = read("isoframe_stand_designer/products/fabric/place_tool.rb")
    lumen_place = read("isoframe_stand_designer/products/lumen/place_tool.rb")
    fabric_size = read("isoframe_stand_designer/products/fabric/frame_size.rb")
    lumen_size = read("isoframe_stand_designer/products/lumen/frame_size.rb")
    geom = read("isoframe_stand_designer/products/fabric/geometry.rb")
    wave_place = read("isoframe_stand_designer/tools/place_starter.rb")
    wave_ext = read("isoframe_stand_designer/tools/place_extension.rb")

    assert_("EXTENSION_VERSION = '0.1.149'" in reg, "version")
    assert_('version = "0.1.149"' in pack, "pack version")
    assert_("def prompt_wall!" in fabric_size and "def prompt_wall!" in lumen_size, "frame size takes the placed wall")
    assert_("schedule_frame_size" in fabric_place and "prompt_wall!" in fabric_place, "Fabric place opens the dialog")
    assert_("schedule_frame_size" in lumen_place and "prompt_wall!" in lumen_place, "Lumen place opens the dialog")
    assert_("start_timer" in fabric_place and "start_timer" in lumen_place, "the dialog waits until place has committed")
    assert_("inputbox" not in wave_place and "prompt_wall" not in wave_place, "Wave starter place has no size dialog")
    assert_("inputbox" not in wave_ext and "prompt_wall" not in wave_ext, "Wave extension place has no size dialog")
    assert_("def clear!" in sheet and "def clear_selected!" in sheet, "Clear Artwork stays one action")
    assert_("def effective_side" in sheet and "def rear_sheet_on?" in sheet, "Fabric rear artwork needs the sheet on")
    assert_("ensure_rear_graphic_on_definition!" not in sheet, "artwork does not create a rear sheet")
    assert_("def paint_outward!" in sheet and "face.back_material = material" not in sheet.split("def paint!")[1].split("def ")[0],
            "paint does not put the picture on both sides of the face")
    assert_("inst.make_unique if count.to_i > 1" in sheet, "a shared wall is split before painting")
    assert_("def drop_selected_fabric_joins!" in geom, "a selected post is dropped before a straight join erases it")
    straight = geom.split("erase_straight_join_strays!")[-1].split("else")[0]
    assert_("return wall_b" in straight and "add_instance" not in straight, "straight returns the moving wall and adds no post")
    assert_("def prompt_and_add!" in art, "Wave artwork path stays")
    assert_("Place opens Height / Width" in dialog and "opens immediately" in dialog, "place dialog is described")
    assert_("run_artwork" in dialog, "Wave Apply Artwork stays")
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
        assert_("0.1.149" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        body = zf.read("isoframe_stand_designer/products/sheet_artwork.rb").decode()
        assert_("def paint_outward!" in body, "zip paints one side")
        assert_("ensure_rear_graphic_on_definition!" not in body, "zip does not create a rear sheet")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/artwork.rb")).hexdigest() == md5(
            os.path.join(ROOT, "isoframe_stand_designer/artwork.rb")), "zip wave artwork")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/products/wave/oval_shelving.rb")).hexdigest() == OVAL_MD5,
                "zip oval")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/tools/place_starter.rb")).hexdigest() == md5(
            os.path.join(ROOT, "isoframe_stand_designer/tools/place_starter.rb")), "zip wave place")
    print("OK — v0.1.149 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
