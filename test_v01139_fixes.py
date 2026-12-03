#!/usr/bin/env python3
"""v0.1.139: straight frames meet, feet start at 250 mm, joined length follows."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.139.zip")
BASE = "cursor/fabric-graphic-feet-v01138-78c3"

# Unchanged from v0.1.138. Fabric geometry is the file that changes, and only
# for Straight (no post), the pair-post clean-up, and the foot start.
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

# These stay the v0.1.138 text. Internal 90 and External 90 still use them.
UNCHANGED_FUNCS = [
    "pose_wall_for_join_type!",
    "join_type_dirs",
    "origin_for_straight_opposite_face",
    "rh_wall_axes_for_graphic",
    "normalize_join_type",
]

CHANGED_FUNCS = [
    "pose_straight_180_dynamic!",
    "join_walls_at_type!",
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
    start = text.rfind("\n", 0, i) + 1
    lines = text[start:].splitlines(True)
    indent = lines[0][: len(lines[0]) - len(lines[0].lstrip())]
    out = []
    for line in lines:
        out.append(line)
        if line.startswith(indent + "end") and line.strip() == "end":
            break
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

    assert_("EXTENSION_VERSION = '0.1.139'" in reg, "version")
    assert_('version = "0.1.139"' in pack, "pack version")
    assert_("FOOT_START_MM = 250.0" in fabric, "first foot is 250 mm along the wall")
    assert_("FOOT_HEIGHT_MM = 10.0" in fabric and "FOOT_DIAMETER_MM = 20.0" in fabric, "feet stay 10 by 20")
    assert_("GRAPHIC_Z_BOT_MM = FOOT_HEIGHT_MM" in fabric, "the 10 mm graphic lift stays")
    centres = function_source(geom, "foot_centres_mm")
    assert_("FOOT_START_MM" in centres, "foot centres use the 250 mm start")
    straight = function_source(geom, "pose_straight_180_dynamic!")
    assert_("mate_face = Geom::Point3d.new(tip.x, tip.y, z)" in straight, "straight mates on the static tip")
    assert_("outward.x * post.mm" not in straight, "straight no longer offsets by a post")
    joined = function_source(geom, "join_walls_at_type!")
    assert_("return wall_b if type == C::JOIN_TYPE_STRAIGHT_180" in joined, "straight adds no post")
    assert_("join_post_definition!" in joined, "internal and external still place the post")
    assert_("def erase_pair_joins!" in geom, "a moved internal corner does not leave the old post")
    join = method_source(bridges, "join_lumen_fabric!(wall_a, end_a, wall_b, end_b, kind)")
    assert_("join_walls_at_type!" in join and "JOIN_TYPE_EXTERNAL" not in join, "Lumen still uses the Fabric join")
    assert_("def follow_fabric_length!" in bridges and "def follow_lumen_width!" in bridges, "length changes reseat the partner")
    assert_("External 90° is not offered" in dialog, "Lumen External stays unavailable")
    assert_("frames meet, no 37 mm post" in dialog, "the panel says Straight has no post")
    assert_("WAVE_STRIP_WIDTH_MM = 18.5" in consts, "the 18.5 mm strip is unchanged")
    assert_("TICK_SECONDS = 0.016" in live, "the 16 ms follow is unchanged")

    parent = sh("git", "rev-parse", "--verify", "-q", BASE, check=False)
    base = BASE if parent.returncode == 0 else "origin/" + BASE
    old = sh("git", "show", f"{base}:isoframe_stand_designer/products/fabric/geometry.rb").stdout
    for name in UNCHANGED_FUNCS:
        assert_(function_source(geom, name) == function_source(old, name), f"pose function changed: {name}")
    for name in CHANGED_FUNCS:
        assert_(function_source(geom, name) != function_source(old, name), f"expected a change in {name}")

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
        assert_("isoframe_stand_designer/products/fabric/geometry.rb" in names, "zip has fabric geometry")
        assert_("0.1.139" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        assert_(not any("reinstall" in n.lower() for n in names), "no reinstall")
    print("OK — v0.1.139 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
