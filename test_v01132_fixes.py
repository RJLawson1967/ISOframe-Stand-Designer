#!/usr/bin/env python3
"""v0.1.132: Wave filler strip (Lumen docking) + free-end attach + smallest chain moves; feet, Internal 90, chains locked."""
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
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.132.zip")
BASE_BRANCH = "cursor/lumen-chains-v01131-78c3"  # stack parent (PR #63)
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
    main_rb = read("isoframe_stand_designer/main.rb")
    chains = read("isoframe_stand_designer/products/lumen/chains.rb")
    dock = read("isoframe_stand_designer/products/lumen/docking.rb")
    consts = read("isoframe_stand_designer/products/lumen/constants.rb")

    assert_("EXTENSION_VERSION = '0.1.132'" in reg, "version")
    assert_('version = "0.1.132"' in pack, "pack version")
    assert_("products/lumen/docking.rb" in pack and "products/lumen/docking" in main_rb, "docking packed + loaded")
    look = read("isoframe_stand_designer/products/lumen/look.rb")
    assert_("products/lumen/look.rb" in pack and "products/lumen/look" in main_rb, "look.rb packed + loaded")
    assert_("BACKLIT_RGB = [235, 245, 255]" in consts and "BACKLIT_MATERIAL = 'Lumen_Backlit'" in consts, "light-box tint constant")
    assert_("prepend" in look and "materials.add(C::BACKLIT_MATERIAL)" in look and "Fabric::" not in look and "StandDesigner::Geometry" not in look, "look.rb: Lumen material only, locked functions wrapped not edited")
    assert_("WAVE_STRIP_WIDTH_MM = 18.5" in consts, "strip is 18.5 mm")
    assert_("WAVE_FRONT_SHIFT_MM = 18.5" in consts, "Lumen shifted 18.5 behind the Wave centre line (graphics flush)")
    for bad in ("start_operation", "commit_operation", "Observer", "add_observer"):
        assert_(bad not in dock, f"docking.rb has no {bad}")
    # Wave code is only READ: no Wave mutator is called from docking.rb.
    for bad in ("apply_flex", "rebuild_definition!", "force_unique_definition!", "write_extension", "write_starter", "ensure_module_identity!"):
        assert_(bad not in dock, f"docking.rb must not call Wave mutator {bad}")
    assert_("Docking.join_pair!" in read("isoframe_stand_designer/products/lumen/join_tool.rb"), "join tool dispatches Wave+Lumen joins")
    assert_("Docking.sync!" in func_body(geo, "join_walls_with_feet!"), "strips re-synced after every Lumen join")
    assert_("Feet.refresh_all!" in func_body(geo, "join_walls_with_feet!"), "feet recomputed after every join")

    sh("git", "fetch", "-q", "origin", BASE_BRANCH, check=False)
    base = "origin/" + BASE_BRANCH
    if sh("git", "rev-parse", "--verify", "-q", base, check=False).returncode != 0:
        base = "cursor/lumen-chains-v01131-78c3"
    old_c = sh("git", "show", f"{base}:isoframe_stand_designer/products/lumen/constants.rb").stdout
    pick = lambda t: [ln for ln in t.splitlines() if re.search(r"FOOT_(?!THICKNESS)|ARM_|FOLD_|KEY_FEET|DEFN_FOOT", ln)]
    assert_(pick(old_c) == pick(consts), "feet constants changed (LOCKED)")

    diff = sh("git", "diff", "--name-only", base, "--", *LOCKED).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")
    old = sh("git", "show", f"{base}:{GEO}").stdout
    for fn in LOCKED_FUNCS:
        a, b = func_body(old, fn), func_body(geo, fn)
        assert_(a is not None and a == b, f"locked function changed: {fn}")

    # chains.rb is LOCKED: every function identical to v0.1.131 except join!
    # (3 intended edits) + the two new helpers they call.
    old_ch = sh("git", "show", f"{base}:isoframe_stand_designer/products/lumen/chains.rb").stdout
    names = re.findall(r"^ +def (\w+[?!]?)", old_ch, re.M)
    for fn in names:
        if fn == "join!":
            continue
        assert_(func_body(old_ch, fn) == func_body(chains, fn), f"locked chain function changed: {fn}")
    new_names = re.findall(r"^ +def (\w+[?!]?)", chains, re.M)
    assert_(sorted(set(new_names) - set(names)) == ["free_mating_end", "swap_roles?"], f"unexpected new chain functions: {set(new_names) - set(names)}")
    jb = func_body(chains, "join!")
    undone = jb.replace("swap_roles?(model, ga, gb)", "ga.size == 1 && gb.size > 1")
    undone = undone.replace("            end_a = free_mating_end(graph, a, b, end_a) unless adjacent\n", "")
    undone = undone.replace("            if defined?(Docking) && Docking.docked?(model, moving)\n              return fail_with(Docking::MOVE_REFUSAL)\n            end\n", "")
    assert_(undone == func_body(old_ch, "join!"), "join! differs from v0.1.131 by more than the intended edits")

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
        assert_("isoframe_stand_designer/products/lumen/docking.rb" in names, "zip has docking.rb")
        assert_("isoframe_stand_designer/products/lumen/look.rb" in names, "zip has look.rb")
        assert_("isoframe_stand_designer/products/lumen/chains.rb" in names, "zip has chains.rb")
        assert_("isoframe_stand_designer/models/lumen_foot.obj" in names, "zip has foot")
        assert_(not any("reinstall" in n.lower() for n in names), "no reinstall")
        assert_(not any(n.endswith((".whl", ".pyc", ".py")) for n in names), "no stray python")
        assert_(zf.getinfo("isoframe_stand_designer.rb").compress_type == zipfile.ZIP_DEFLATED, "deflated")
        assert_("0.1.132" in zf.read("isoframe_stand_designer.rb").decode(), "zip loader version")
    print("OK — v0.1.132 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
