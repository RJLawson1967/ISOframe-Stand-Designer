#!/usr/bin/env python3
"""v0.1.146: a Lumen joins the free end of a Wave wall. Oval shelving stays locked."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.146.zip")
BASE = "cursor/post-strip-spin-v01145-78c3"
OVAL_MD5 = "9752573dd6938729c806516041cdff0c"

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
    join = read("isoframe_stand_designer/products/wave/join.rb")
    shelf = read("isoframe_stand_designer/products/wave/oval_shelving.rb")
    bridges = read("isoframe_stand_designer/products/lumen/bridges.rb")
    dock = read("isoframe_stand_designer/products/lumen/docking.rb")
    constants = read("isoframe_stand_designer/products/lumen/constants.rb")

    assert_("EXTENSION_VERSION = '0.1.146'" in reg, "version")
    assert_('version = "0.1.146"' in pack, "pack version")
    assert_(md5(os.path.join(ROOT, "isoframe_stand_designer/products/wave/oval_shelving.rb")) == OVAL_MD5,
            "oval shelving bytes")
    assert_("PLAN_SPIN_DEG = -4.7" in shelf and "def upright_rotation" in shelf, "upright spin stays")
    assert_("soften_definition_edges!" in shelf and "PELMET_BAND_MM = 180.0" in shelf, "soft edges and pelmet stay")
    assert_("def wall_free_dock" in join, "free end of the wall")
    assert_("def turn_target" in join and "def pose_external!" in join and "def back_vector" in join,
            "External 90 untouched")
    assert_("Products::Lumen.run_join!" in join and "Products::Fabric.run_join!" in join, "both docks still called")
    assert_("Docking.join!" in join, "the locked strip is still placed")
    assert_("def free_lumen_mate" in bridges and "def line_member?" in bridges, "Lumen free ends untouched")
    assert_("def carry_join_posts!" in bridges, "joining posts still travel")
    assert_("WAVE_STRIP_WIDTH_MM = 18.5" in constants, "strip width stays 18.5 mm")
    assert_("continues into the next Wave" in dock, "a real continuation is still refused")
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
        assert_("0.1.146" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        assert_("def wall_free_dock" in zf.read("isoframe_stand_designer/products/wave/join.rb").decode(),
                "zip join")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/products/wave/oval_shelving.rb")).hexdigest() == OVAL_MD5,
                "zip oval")
    print("OK — v0.1.146 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
