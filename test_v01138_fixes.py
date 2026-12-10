#!/usr/bin/env python3
"""v0.1.138: Fabric graphic +10 mm, 10x20 mm feet, Lumen joins through the Fabric path."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.138.zip")
BASE = "cursor/strip-185-follow-16ms-v01137-78c3"

# Byte-identical to v0.1.137. Fabric geometry changes are the graphic lift,
# the feet, and the join-post sole. The pose functions are checked on their own.
LOCKED = [
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/constraints.rb",
    "isoframe_stand_designer/floorspace.rb",
    "isoframe_stand_designer/constants.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
    "isoframe_stand_designer/products/fabric/place_tool.rb",
    "isoframe_stand_designer/products/fabric/frame_size.rb",
    "isoframe_stand_designer/products/lumen/chains.rb",
    "isoframe_stand_designer/products/lumen/feet.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
    "isoframe_stand_designer/products/lumen/follow.rb",
    "isoframe_stand_designer/products/lumen/follow_live.rb",
    "isoframe_stand_designer/products/lumen/docking.rb",
    "isoframe_stand_designer/products/lumen/join_tool.rb",
    "isoframe_stand_designer/products/lumen/join_guard.rb",
    "isoframe_stand_designer/products/lumen/look.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
]

POSE_FUNCS = [
    "pose_wall_for_join_type!",
    "pose_straight_180_dynamic!",
    "join_walls_at_type!",
    "join_type_dirs",
    "origin_for_straight_opposite_face",
    "rh_wall_axes_for_graphic",
    "normalize_join_type",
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


def function_source(text, name):
    needle = f"def {name}"
    i = text.find(needle)
    assert_(i >= 0, f"missing {name}")
    lines = text[i:].splitlines(True)
    out = [lines[0]]
    for line in lines[1:]:
        if line.startswith("          def "):
            break
        out.append(line)
    return "".join(out)


def method_source(text, name):
    needle = f"def {name}"
    i = text.find(needle)
    assert_(i >= 0, f"missing {name}")
    j = text.find("\n          def ", i + len(needle))
    return text[i:j if j > 0 else None]


def main():
    reg = read("isoframe_stand_designer.rb")
    pack = read("pack_release_zip.py")
    fabric = read("isoframe_stand_designer/products/fabric/constants.rb")
    geom = read("isoframe_stand_designer/products/fabric/geometry.rb")
    bridges = read("isoframe_stand_designer/products/lumen/bridges.rb")
    live = read("isoframe_stand_designer/products/lumen/follow_live.rb")
    consts = read("isoframe_stand_designer/products/lumen/constants.rb")
    dialog = read("isoframe_stand_designer/ui/dialog.html")

    assert_("EXTENSION_VERSION = '0.1.138'" in reg, "version")
    assert_('version = "0.1.138"' in pack, "pack version")
    assert_("FOOT_HEIGHT_MM = 10.0" in fabric, "feet are 10 mm high")
    assert_("FOOT_DIAMETER_MM = 20.0" in fabric, "feet are 20 mm across")
    assert_("FOOT_PITCH_MM = 500.0" in fabric, "feet every 500 mm")
    assert_("GRAPHIC_Z_BOT_MM = FOOT_HEIGHT_MM" in fabric, "graphic bottom is the foot height")
    assert_("z_top = (g_h + sole).mm" in geom, "the sheet is translated, not shortened")
    assert_("z_top = (height_mm(hkey) + sole).mm" in geom, "rear sheet uses the same lift")
    assert_("def add_foot!" in geom and "def foot_centres_mm" in geom, "feet are built with the wall")
    join = method_source(bridges, "join_lumen_fabric!(wall_a, end_a, wall_b, end_b, kind)")
    assert_("join_walls_at_type!" in join, "Lumen to Fabric calls the Fabric join")
    assert_("build_strip!" not in join and "lumen_from_fabric" not in join, "that join has no separate pose and no strip")
    assert_("JOIN_TYPE_EXTERNAL" not in join, "External 90 is not passed to the Fabric join")
    prompt = method_source(bridges, "prompt_lumen_fabric_type!")
    assert_("External" not in prompt, "the Lumen-Fabric dropdown has no External 90")
    assert_("External 90° is not offered" in dialog, "the panel says External is not offered")
    assert_("WAVE_STRIP_WIDTH_MM = 18.5" in consts, "the 18.5 mm strip is unchanged")
    assert_("TICK_SECONDS = 0.016" in live, "the 16 ms follow is unchanged")

    parent = sh("git", "rev-parse", "--verify", "-q", BASE, check=False)
    base = BASE if parent.returncode == 0 else "origin/" + BASE
    old = sh("git", "show", f"{base}:isoframe_stand_designer/products/fabric/geometry.rb").stdout
    for name in POSE_FUNCS:
        assert_(function_source(geom, name) == function_source(old, name), f"pose function changed: {name}")

    diff = sh("git", "diff", "--name-only", base, "--", *LOCKED).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")

    if subprocess.run(["ruby", "-v"], capture_output=True).returncode == 0:
        r = sh("ruby", "test_v01127_lumen_stub.rb", check=False)
        assert_(r.returncode == 0, "stub math:\n" + r.stdout[-2500:])
        print("stub math OK")

    assert_(os.path.isfile(ZIP_PATH), "zip missing")
    with zipfile.ZipFile(ZIP_PATH) as zf:
        assert_(zf.testzip() is None, "testzip")
        names = zf.namelist()
        assert_("isoframe_stand_designer/products/lumen/bridges.rb" in names, "zip has bridges")
        assert_("isoframe_stand_designer/products/fabric/geometry.rb" in names, "zip has fabric geometry")
        assert_("0.1.138" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        assert_(not any("reinstall" in n.lower() for n in names), "no reinstall")
    print("OK — v0.1.138 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
