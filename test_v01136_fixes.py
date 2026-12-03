#!/usr/bin/env python3
"""v0.1.136: join guard so live follow cannot rewrite a Wave/Lumen join; follow_live.rb now LOCKED."""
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
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.136.zip")
BASE_BRANCH = "cursor/lumen-live-follow-v01135-78c3"  # stack parent (PR #68)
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
    "isoframe_stand_designer/products/lumen/frame_size.rb",
    "isoframe_stand_designer/products/lumen/place_tool.rb",
    "isoframe_stand_designer/products/lumen/feet.rb",
    "isoframe_stand_designer/products/lumen/chains.rb",
    "isoframe_stand_designer/products/lumen/look.rb",
    "isoframe_stand_designer/products/lumen/join_tool.rb",
    "isoframe_stand_designer/products/lumen/constants.rb",
    "isoframe_stand_designer/products/lumen/docking.rb",
    "isoframe_stand_designer/products/lumen/follow.rb",
    "isoframe_stand_designer/products/lumen/follow_live.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
    "isoframe_stand_designer/tools/flex_tool.rb", "isoframe_stand_designer/wall_graph.rb",
    "isoframe_stand_designer/screens.rb",
    "isoframe_stand_designer/ui/menu.rb", "isoframe_stand_designer/ui/dialog.rb",
    "isoframe_stand_designer/models/lumen_foot.obj",
]
# Lumen functions that must not change (Richard: Internal 90 perfect in v0.1.127).
LOCKED_FUNCS = [
    "pose_internal_90!", "pose_straight!", "join_walls!", "join_post_definition!",
    "join_frame_at_end", "rh_wall_axes_for_graphic", "rh_wall_axes_along",
    "resize_join_height!", "sync_joins_for_wall_height!", "join_min_height_key",
    "add_frame!", "add_graphic!", "erase_stale_joins!", "find_snap_target",
    "straight_snap_transform", "snap_end_free?", "snap_scene", "plan_distance",
    "write_attrs!", "add_prism!", "add_box!", "build!", "definition_for!",
    "apply_size!", "place_module!", "snap_module!", "definition_name",
]


FILE_MD5 = {
    "chains": "535f448ffe7dad0387b22fdeef0087d9",
    "feet": "9b342877cef72dcd0e428eb8b9d72e59",
    "look": "1c008f7299d42af6cdf677fad54b7c28",
    "join_tool": "1817238e7cc6ddd5b4bc1cf03db0aa9f",
    "docking": "ea7503a58a36993b1f495e6db450b7a2",
    "follow": "f08876322c2044cfe9729d83e22d36ad",
    "geometry": "513ed0200541fd6feedea4aeb708e426",
    "constants": "00931fcd4d829c8b866dfdcdfb7c2e01",
    "frame_size": "a990ba8add63e51e1a3dcf2395317d99",
    "place_tool": "2b0beec3c24bdfa442ca4c4dc591b6e8",
}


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


def func_body_mod(src, name):
    m = re.search(r"^( +)def " + re.escape(name) + r"(?=[\s(]).*?^\1end\n", src, re.S | re.M)
    return m.group(0) if m else ''


def func_body(src, name):
    m = re.search(r"^( +)def " + re.escape(name) + r"(?=[\s(]).*?^\1end\n", src, re.S | re.M)
    return m.group(0) if m else None


def main():
    reg = read("isoframe_stand_designer.rb")
    pack = read("pack_release_zip.py")
    geo = read(GEO)
    main_rb = read("isoframe_stand_designer/main.rb")
    follow = read("isoframe_stand_designer/products/lumen/follow.rb")
    dock = read("isoframe_stand_designer/products/lumen/docking.rb")

    assert_("EXTENSION_VERSION = '0.1.136'" in reg, "version")
    assert_('version = "0.1.136"' in pack, "pack version")
    assert_("products/lumen/follow.rb" in pack and "products/lumen/follow" in main_rb, "follow.rb packed + loaded")
    assert_("'Lumen strip / follow', true, false, true" in follow, "follow is one TRANSPARENT operation (merged into the flex undo step)")
    obs = re.search(r"def onTransactionCommit.*?^\s+end\n", follow, re.S | re.M).group(0)
    assert_("start_operation" not in obs and "schedule!" in obs, "observer callback only schedules (no model edit inside it)")
    assert_("UI.start_timer" in follow, "operation runs from a timer")
    for bad in ("apply_flex", "rebuild_definition!", "FlexTool", "WallGraph", "Tables", "Screens", "force_unique_definition!"):
        assert_(bad not in follow, f"follow.rb must not call Wave code: {bad}")
    live = read("isoframe_stand_designer/products/lumen/follow_live.rb")
    assert_("products/lumen/follow_live.rb" in pack and "products/lumen/follow_live" in main_rb, "follow_live.rb packed + loaded")
    for trig in ("UI.start_timer", "ViewObserver", "EntitiesObserver", "ToolsObserver", "onViewChanged", "onElementModified", "onToolStateChanged"):
        assert_(trig in live, f"live trigger present: {trig}")
    assert_("def report" in live and "debug=" in live, "debug switch + report for Richard")
    assert_(md5(os.path.join(ROOT, "isoframe_stand_designer/products/lumen/follow_live.rb")) == "72b62acdcb41c04f462cee0bc6ae5440",
            "LOCK follow_live.rb md5 (v0.1.135)")
    guard = read("isoframe_stand_designer/products/lumen/join_guard.rb")
    assert_("products/lumen/join_guard.rb" in pack and "products/lumen/join_guard" in main_rb, "join_guard packed + loaded")
    assert_("JoinGuard.activate" in guard and "return 0 if JoinGuard.active?" in guard and "return false if JoinGuard.active?" in guard,
            "join guard wraps run! and poll!")
    assert_("start_operation" not in guard and "erase!" not in guard, "guard opens no operation and erases nothing")
    assert_(not re.search(r"start_operation|abort_operation|erase!|erase_strip!", live), "follow_live never opens an operation / erases")
    for bad in ("apply_flex", "rebuild_definition!", "FlexTool", "WallGraph", "Tables", "Screens", "force_unique_definition!"):
        assert_(bad not in live, f"follow_live.rb must not call Wave code: {bad}")
    # LOCK: md5 of whole files (v0.1.134 contents)
    for name, dig in FILE_MD5.items():
        rel = f"isoframe_stand_designer/products/lumen/{name}.rb"
        assert_(md5(os.path.join(ROOT, rel)) == dig, f"LOCK md5 changed: {rel}")

    sh("git", "fetch", "-q", "origin", BASE_BRANCH, check=False)
    base = "origin/" + BASE_BRANCH
    if sh("git", "rev-parse", "--verify", "-q", base, check=False).returncode != 0:
        base = "cursor/lumen-live-follow-v01135-78c3"
    # chains.rb, feet.rb, Internal 90 etc: byte-identical to v0.1.132 (the follow needs NO chain edit).
    diff = sh("git", "diff", "--name-only", base, "--", *LOCKED).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")
    old = sh("git", "show", f"{base}:{GEO}").stdout
    assert_(old == geo, "lumen/geometry.rb unchanged vs v0.1.132")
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
        assert_("isoframe_stand_designer/products/lumen/follow.rb" in names, "zip has follow.rb")
        assert_("isoframe_stand_designer/products/lumen/follow_live.rb" in names, "zip has follow_live.rb")
        assert_("isoframe_stand_designer/products/lumen/join_guard.rb" in names, "zip has join_guard.rb")
        assert_("isoframe_stand_designer/products/lumen/docking.rb" in names, "zip has docking.rb")
        assert_("isoframe_stand_designer/models/lumen_foot.obj" in names, "zip has foot")
        assert_(not any("reinstall" in n.lower() for n in names), "no reinstall")
        assert_(not any(n.endswith((".whl", ".pyc", ".py")) for n in names), "no stray python")
        assert_(zf.getinfo("isoframe_stand_designer.rb").compress_type == zipfile.ZIP_DEFLATED, "deflated")
        assert_("0.1.136" in zf.read("isoframe_stand_designer.rb").decode(), "zip loader version")
    print("OK — v0.1.136 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
