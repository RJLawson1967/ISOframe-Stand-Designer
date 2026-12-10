#!/usr/bin/env python3
"""v0.1.128: Lumen auto-snap (Straight) on Place; Internal 90 geometry locked."""
from __future__ import annotations

import hashlib
import os
import re
import shutil
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.128.zip")
BASE_BRANCH = "cursor/lumen-product-v01127-78c3"  # stack parent (PR #58)
GEO = "isoframe_stand_designer/products/lumen/geometry.rb"

# Byte-identical to the stack parent (which was itself identical to #57 here).
LOCKED = [
    "isoframe_stand_designer/geometry.rb", "isoframe_stand_designer/counters.rb",
    "isoframe_stand_designer/tables.rb", "isoframe_stand_designer/artwork.rb",
    "isoframe_stand_designer/constraints.rb", "isoframe_stand_designer/mesh_import.rb",
    "isoframe_stand_designer/floorspace.rb", "isoframe_stand_designer/constants.rb",
    "isoframe_stand_designer/models/wave_foot.obj", "isoframe_stand_designer/models/lumen_foot.obj",
    "isoframe_stand_designer/products/wave.rb", "isoframe_stand_designer/products/fabric.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
    "isoframe_stand_designer/products/fabric/frame_size.rb",
    "isoframe_stand_designer/products/fabric/place_tool.rb",
    "isoframe_stand_designer/products/fabric/constants.rb",
    "isoframe_stand_designer/products/fabric/counter.rb",
    "isoframe_stand_designer/products/lumen/join_tool.rb",
    "isoframe_stand_designer/products/lumen/frame_size.rb",
    "isoframe_stand_designer/products/lumen.rb",
]
# Lumen functions that must not change (Richard: Internal 90 perfect in v0.1.127).
LOCKED_FUNCS = [
    "pose_internal_90!", "pose_straight!", "join_walls!", "join_post_definition!",
    "join_frame_at_end", "rh_wall_axes_for_graphic", "rh_wall_axes_along",
    "resize_join_height!", "sync_joins_for_wall_height!", "join_min_height_key",
    "build!", "add_frame!", "add_graphic!", "add_base_supports!", "foot_definition!",
    "definition_for!", "place_module!", "apply_size!", "erase_stale_joins!",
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


def func_body(src, name):
    m = re.search(r"^( +)def " + re.escape(name) + r"(?=[\s(]).*?^\1end\n", src, re.S | re.M)
    return m.group(0) if m else None


def main():
    reg = read("isoframe_stand_designer.rb")
    pack = read("pack_release_zip.py")
    geo = read(GEO)
    consts = read("isoframe_stand_designer/products/lumen/constants.rb")
    place = read("isoframe_stand_designer/products/lumen/place_tool.rb")
    html = read("isoframe_stand_designer/ui/dialog.html")

    assert_("EXTENSION_VERSION = '0.1.128'" in reg, "version")
    assert_('version = "0.1.128"' in pack, "pack version")
    assert_("SNAP_DISTANCE_MM = 200.0" in consts, "snap distance constant")

    # Snap wiring: Place only, always Straight, same join path as Join button.
    assert_("snap_module!" in place and "snap_preview" in place, "place tool snaps + previews")
    assert_("JOIN_TYPE_STRAIGHT" in func_body(geo, "snap_module!"), "auto snap is always Straight")
    assert_("join_walls!" in func_body(geo, "snap_module!"), "uses join_walls! (Join can correct)")
    assert_("INTERNAL_90" not in func_body(geo, "snap_module!"), "snap never Internal 90")
    for obs in ("Observer", "add_observer"):
        assert_(obs not in geo and obs not in place, f"no {obs} (placement-only snap)")
    assert_("grep(Sketchup::Face)" not in geo.replace("defn.entities.grep(Sketchup::Face).each do |f|", ""),
            "no face scans")
    assert_("Join" in html and "snaps Straight" in html, "panel hint")

    # Locked files + functions identical to v0.1.127.
    sh("git", "fetch", "-q", "origin", BASE_BRANCH, check=False)
    base = "origin/" + BASE_BRANCH
    if sh("git", "rev-parse", "--verify", "-q", base, check=False).returncode != 0:
        base = "HEAD"
    diff = sh("git", "diff", "--name-only", base, "--", *LOCKED).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")
    old = sh("git", "show", f"{base}:{GEO}").stdout
    for fn in LOCKED_FUNCS:
        a, b = func_body(old, fn), func_body(geo, fn)
        assert_(a is not None and a == b, f"locked function changed: {fn}")

    if shutil.which("ruby"):
        for dp, _, fs in os.walk(os.path.join(ROOT, "isoframe_stand_designer")):
            for f in fs:
                if f.endswith(".rb"):
                    r = subprocess.run(["ruby", "-c", os.path.join(dp, f)], capture_output=True, text=True)
                    assert_(r.returncode == 0, f"ruby -c {f}: {r.stderr}")
        r = sh("ruby", "test_v01127_lumen_stub.rb", check=False)
        assert_(r.returncode == 0, "stub math:\n" + r.stdout[-2000:])
        print("ruby -c + stub math OK (" + str(r.stdout.count("\nok ") + 1) + " checks)")

    assert_(os.path.isfile(ZIP_PATH), "zip missing")
    with zipfile.ZipFile(ZIP_PATH) as zf:
        assert_(zf.testzip() is None, "testzip")
        names = zf.namelist()
        assert_("isoframe_stand_designer/products/lumen/geometry.rb" in names, "zip has lumen geometry")
        assert_("isoframe_stand_designer/models/lumen_foot.obj" in names, "zip has foot")
        assert_(not any("reinstall" in n.lower() for n in names), "no reinstall")
        assert_(not any(n.endswith((".whl", ".pyc", ".py")) for n in names), "no stray python")
        assert_(zf.getinfo("isoframe_stand_designer.rb").compress_type == zipfile.ZIP_DEFLATED, "deflated")
        assert_("0.1.128" in zf.read("isoframe_stand_designer.rb").decode(), "zip loader version")
        assert_("SNAP_DISTANCE_MM" in zf.read("isoframe_stand_designer/products/lumen/constants.rb").decode(), "zip has snap")
    print("OK — v0.1.128 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
