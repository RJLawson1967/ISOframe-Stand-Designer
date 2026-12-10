#!/usr/bin/env python3
"""v0.1.143: oval post, External 90 toggle, the new module moves, free Lumen ends."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.143.zip")
BASE = "cursor/oval-shelving-v01142-78c3"

LOCKED = [
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
    "isoframe_stand_designer/wall_graph.rb",
    "isoframe_stand_designer/products/lumen/chains.rb",
    "isoframe_stand_designer/products/lumen/feet.rb",
    "isoframe_stand_designer/products/lumen/docking.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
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
    dialog = read("isoframe_stand_designer/ui/dialog.html")
    join = read("isoframe_stand_designer/products/wave/join.rb")
    shelf = read("isoframe_stand_designer/products/wave/oval_shelving.rb")
    bridges = read("isoframe_stand_designer/products/lumen/bridges.rb")

    assert_("EXTENSION_VERSION = '0.1.143'" in reg, "version")
    assert_('version = "0.1.143"' in pack, "pack version")
    assert_("def turn_target" in join and "Straight" in join, "External 90 toggles back to straight")
    assert_("def back_vector" in join, "backwards turn remains")
    assert_("no full-height post" not in shelf and "def post_anchor_mm" in shelf, "oval post check")
    assert_("def post_from_end_cap" in shelf, "foot end is the post")
    assert_("def free_lumen_mate" in bridges and "CORNER_MSG" in bridges, "free Lumen ends")
    assert_("def line_member?" in bridges, "the module already in the line stays")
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
        assert_("0.1.143" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        assert_("def free_lumen_mate" in zf.read("isoframe_stand_designer/products/lumen/bridges.rb").decode(), "zip bridges")
        assert_("def post_anchor_mm" in zf.read("isoframe_stand_designer/products/wave/oval_shelving.rb").decode(), "zip shelf")
    print("OK — v0.1.143 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
