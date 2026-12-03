#!/usr/bin/env python3
"""v0.1.141: Wave Join button, external 90 at the shared post, Express tab removed."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.141.zip")
BASE = "cursor/fabric-straight-follow-v01139-78c3"

LOCKED = [
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
    "isoframe_stand_designer/wall_graph.rb",
    "isoframe_stand_designer/products/lumen/chains.rb",
    "isoframe_stand_designer/products/lumen/feet.rb",
    "isoframe_stand_designer/products/lumen/docking.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
    "isoframe_stand_designer/products/express.rb",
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
    main_rb = read("isoframe_stand_designer/main.rb")
    join = read("isoframe_stand_designer/products/wave/join.rb")
    wave = read("isoframe_stand_designer/products/wave.rb")

    assert_("EXTENSION_VERSION = '0.1.141'" in reg, "version")
    assert_('version = "0.1.141"' in pack, "pack version")
    assert_("run_wave_join" in dialog, "Wave panel Join button")
    assert_('data-tab="express"' not in dialog and "panel-express" not in dialog, "Express tab removed")
    assert_("products/express" in main_rb, "Express product file is still loaded")
    assert_("def run_join!" in wave and "Join.run!" in wave, "Wave facade calls Join")
    assert_("Products::Lumen.run_join!" in join, "Lumen dock is reused")
    assert_(":external" in join and "internal" not in join, "External 90 only, no Internal 90")
    assert_("apply_flex" not in join and "FlexTool" not in join, "flex math is not called")
    assert_("chain_rigid_map" in join, "the corner is a rigid turn about the post")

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
        names = zf.namelist()
        assert_("isoframe_stand_designer/products/wave/join.rb" in names, "zip has Wave Join")
        assert_("isoframe_stand_designer/products/express.rb" in names, "zip still has Express")
        html = zf.read("isoframe_stand_designer/ui/dialog.html").decode()
        assert_("run_wave_join" in html and "panel-express" not in html, "zip panel")
        assert_("0.1.141" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
    print("OK — v0.1.141 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
