#!/usr/bin/env python3
"""v0.1.145: joining posts travel, the locked Wave-to-Lumen strip is used, oval plan spin."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.145.zip")
BASE = "cursor/oval-upright-v01144-78c3"

LOCKED = [
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
    "isoframe_stand_designer/wall_graph.rb",
    "isoframe_stand_designer/products/lumen/chains.rb",
    "isoframe_stand_designer/products/lumen/feet.rb",
    "isoframe_stand_designer/products/lumen/docking.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
    "isoframe_stand_designer/products/lumen/follow.rb",
    "isoframe_stand_designer/products/lumen/follow_live.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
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
    join = read("isoframe_stand_designer/products/wave/join.rb")
    shelf = read("isoframe_stand_designer/products/wave/oval_shelving.rb")
    bridges = read("isoframe_stand_designer/products/lumen/bridges.rb")
    dock = read("isoframe_stand_designer/products/lumen/docking.rb")
    constants = read("isoframe_stand_designer/products/lumen/constants.rb")

    assert_("EXTENSION_VERSION = '0.1.145'" in reg, "version")
    assert_('version = "0.1.145"' in pack, "pack version")
    assert_("PLAN_SPIN_DEG = -4.7" in shelf, "clockwise 4.7 degrees")
    assert_("def plan_spin" in shelf and "plan_spin *" in shelf, "spin is composed after the upright alignment")
    assert_("soften_definition_edges!" in shelf, "soft edges use the existing walk")
    assert_("got - midi" in shelf and "PELMET_BAND_MM = 180.0" in shelf, "pelmet amounts unchanged")
    assert_("def upright_rotation" in shelf, "upright quarter turn stays")
    assert_("def turn_target" in join and "def back_vector" in join, "External 90 untouched")
    assert_("def pose_external!" in join, "External 90 pose stays")
    assert_("Products::Lumen.run_join!" in join and "Products::Fabric.run_join!" in join, "both docks still called")
    assert_("Docking.join!" in join, "Wave button places the locked strip directly")
    assert_("def carry_join_posts!" in bridges, "joining posts travel")
    assert_("def free_lumen_mate" in bridges and "def line_member?" in bridges, "free ends untouched")
    assert_("WAVE_STRIP_WIDTH_MM = 18.5" in constants, "strip width stays 18.5 mm")
    assert_("def strip_definition!" in dock and "GRAPHIC_Z_BOT_MM" in dock, "locked strip builder stays")
    assert_("apply_flex" not in join and "FlexTool" not in join, "flex math is not called")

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
        assert_("0.1.145" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        assert_("PLAN_SPIN_DEG = -4.7" in zf.read("isoframe_stand_designer/products/wave/oval_shelving.rb").decode(),
                "zip shelf")
        assert_("def carry_join_posts!" in zf.read("isoframe_stand_designer/products/lumen/bridges.rb").decode(),
                "zip posts")
        assert_("def strip_definition!" in zf.read("isoframe_stand_designer/products/lumen/docking.rb").decode(),
                "zip strip")
    print("OK — v0.1.145 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
