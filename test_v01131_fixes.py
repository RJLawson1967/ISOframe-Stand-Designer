#!/usr/bin/env python3
"""v0.1.131: Lumen chains (group moves, multi-select Straight, bend long rows); feet + Internal 90 locked."""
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
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.131.zip")
BASE_BRANCH = "cursor/lumen-feet-pivot-v01130-78c3"  # stack parent (PR #62)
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
    consts = read("isoframe_stand_designer/products/lumen/constants.rb")
    place = read("isoframe_stand_designer/products/lumen/place_tool.rb")
    html = read("isoframe_stand_designer/ui/dialog.html")

    feet = read("isoframe_stand_designer/products/lumen/feet.rb")
    jt = read("isoframe_stand_designer/products/lumen/join_tool.rb")
    dlg = read("isoframe_stand_designer/ui/dialog.rb")
    menu = read("isoframe_stand_designer/ui/menu.rb")
    main = read("isoframe_stand_designer/main.rb")

    chains = read("isoframe_stand_designer/products/lumen/chains.rb")
    facade = read("isoframe_stand_designer/products/lumen.rb")
    jt = read("isoframe_stand_designer/products/lumen/join_tool.rb")
    main = read("isoframe_stand_designer/main.rb")

    assert_("EXTENSION_VERSION = '0.1.131'" in reg, "version")
    assert_('version = "0.1.131"' in pack, "pack version")
    assert_("products/lumen/chains.rb" in pack and "products/lumen/chains" in main, "chains packed + loaded")
    assert_("Chains.join!" in func_body(geo, "join_walls_with_feet!"), "join call-site is chain aware")
    assert_("join_walls!(" in func_body_mod(chains, "join!"), "chain join still poses through the locked join_walls!")
    assert_("Feet.refresh_all!" in func_body(geo, "join_walls_with_feet!"), "feet recomputed after every join")
    # One undo step: only the multi-select entry opens an operation; join! never does.
    assert_("start_operation" not in func_body_mod(chains, "join!"), "join! opens no operation (caller's single step)")
    assert_("start_operation" not in func_body_mod(chains, "join_selected_straight!"), "multi join opens no operation of its own")
    assert_(chains.count("start_operation") == 1, "exactly one start_operation in chains.rb")
    assert_(chains.count("commit_operation") == 1, "exactly one commit_operation")
    for obs in ("Observer", "add_observer"):
        assert_(obs not in chains, f"no {obs} in chains")
    assert_("Fabric" not in chains and "Wave" not in chains, "chains.rb references no Wave/Fabric code")
    # 3+ selected: Straight only (no join-type prompt on that path).
    body = func_body_mod(facade, "run_join!")
    assert_(body.index("run_multi_join!") < body.index("prompt_join_type!"), "3+ selected skips the join-type dialog")
    assert_("walls.size >= 3" in body, "multi-select threshold is 3")
    assert_("Chains.failure_message" in jt, "join tool shows the reason")

    # Locked: feet constants unchanged (foot geometry / fold logic).
    sh("git", "fetch", "-q", "origin", BASE_BRANCH, check=False)
    base0 = "origin/" + BASE_BRANCH
    if sh("git", "rev-parse", "--verify", "-q", base0, check=False).returncode != 0:
        base0 = "HEAD"
    old_c = sh("git", "show", f"{base0}:isoframe_stand_designer/products/lumen/constants.rb").stdout
    pick = lambda t: [ln for ln in t.splitlines() if re.search(r"FOOT_|ARM_|FOLD_|KEY_FEET|DEFN_FOOT", ln)]
    assert_(pick(old_c) == pick(consts), "feet constants changed (LOCKED)")
    jd = sh("git", "diff", "-U0", base0, "--", "isoframe_stand_designer/products/lumen/join_tool.rb").stdout
    changed = [ln for ln in jd.splitlines() if ln[:1] in "+-" and not ln.startswith(("+++", "---"))]
    assert_(len(changed) == 4 and all("messagebox" in ln for ln in changed), f"join_tool change must be the 2 failure messages only: {changed}")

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
        assert_("0.1.131" in zf.read("isoframe_stand_designer.rb").decode(), "zip loader version")
        assert_("isoframe_stand_designer/products/lumen/chains.rb" in names, "zip has chains.rb")
    print("OK — v0.1.131 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
