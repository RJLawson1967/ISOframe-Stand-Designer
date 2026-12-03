#!/usr/bin/env python3
"""v0.1.137: 18.5 mm strip, 16 ms follow, Lumen-Fabric and Fabric-Wave joins."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.137.zip")
BASE_BRANCH = "cursor/lumen-join-guard-v01136-78c3"

# Byte-identical to v0.1.136. The three files Richard allowed for the strip
# width and the timer are checked separately below.
LOCKED = [
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/constraints.rb",
    "isoframe_stand_designer/floorspace.rb",
    "isoframe_stand_designer/constants.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
    "isoframe_stand_designer/products/fabric/constants.rb",
    "isoframe_stand_designer/products/fabric/place_tool.rb",
    "isoframe_stand_designer/products/fabric/frame_size.rb",
    "isoframe_stand_designer/products/lumen/chains.rb",
    "isoframe_stand_designer/products/lumen/feet.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
    "isoframe_stand_designer/products/lumen/follow.rb",
    "isoframe_stand_designer/products/lumen/join_tool.rb",
    "isoframe_stand_designer/products/lumen/join_guard.rb",
    "isoframe_stand_designer/products/lumen/look.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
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
    main_rb = read("isoframe_stand_designer/main.rb")
    bridges = read("isoframe_stand_designer/products/lumen/bridges.rb")
    consts = read("isoframe_stand_designer/products/lumen/constants.rb")
    live = read("isoframe_stand_designer/products/lumen/follow_live.rb")
    dock = read("isoframe_stand_designer/products/lumen/docking.rb")

    assert_("EXTENSION_VERSION = '0.1.137'" in reg, "version")
    assert_('version = "0.1.137"' in pack, "pack version")
    assert_("products/lumen/bridges.rb" in pack and "products/lumen/bridges" in main_rb, "bridges packed and loaded")
    assert_("WAVE_STRIP_WIDTH_MM = 18.5" in consts, "strip is 18.5 mm")
    assert_("TICK_SECONDS = 0.016" in live, "timer is one frame")
    assert_('w#{w}' in dock, "strip definition name includes the width")
    assert_("Lumen to Fabric is Straight or Internal 90 only." in bridges, "no External 90 for Lumen-Fabric")
    assert_("join_walls_at_type!" not in bridges, "does not call the locked Fabric join")
    for bad in ("apply_flex", "FlexTool", "flex_tool"):
        assert_(bad not in bridges, f"bridges must not touch Wave flex: {bad}")

    sh("git", "fetch", "-q", "origin", BASE_BRANCH, check=False)
    base = "origin/" + BASE_BRANCH
    if sh("git", "rev-parse", "--verify", "-q", base, check=False).returncode != 0:
        base = BASE_BRANCH
    diff = sh("git", "diff", "--name-only", base, "--", *LOCKED).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")

    old_live = sh("git", "show", f"{base}:isoframe_stand_designer/products/lumen/follow_live.rb").stdout
    assert_(old_live.replace("TICK_SECONDS = 0.04", "TICK_SECONDS = 0.016") == live,
            "follow_live.rb differs from v0.1.136 by the timer only")

    if shutil_ruby():
        r = sh("ruby", "test_v01127_lumen_stub.rb", check=False)
        assert_(r.returncode == 0, "stub math:\n" + r.stdout[-2500:])
        print("stub math OK")

    assert_(os.path.isfile(ZIP_PATH), "zip missing")
    with zipfile.ZipFile(ZIP_PATH) as zf:
        assert_(zf.testzip() is None, "testzip")
        names = zf.namelist()
        assert_("isoframe_stand_designer/products/lumen/bridges.rb" in names, "zip has bridges.rb")
        assert_("0.1.137" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        assert_(not any("reinstall" in n.lower() for n in names), "no reinstall")
    print("OK — v0.1.137 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


def shutil_ruby():
    return subprocess.run(["ruby", "-v"], capture_output=True).returncode == 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
