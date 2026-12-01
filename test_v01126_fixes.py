#!/usr/bin/env python3
"""v0.1.126: Fabric counter panel redesign (Small|Medium|Large → Enclosed|Shelf|Door)."""
from __future__ import annotations

import hashlib
import os
import re
import struct
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
DOCS = os.path.join(STORE, "docs")
ZIP_PATH = os.path.join(DOCS, "isoframe-sketchup-plugins-v0.1.126.zip")
MODELS = os.path.join(ROOT, "isoframe_stand_designer/models")
SKP_NAME = "Fabric_Counter_Medium_Enclosed.skp"
UPLOAD = os.path.join(STORE, "uploads", "Medium Counter Enclosed.skp")
BASE_BRANCH = "cursor/wave-table-group-v01124-7549"
PR56_BRANCH = "cursor/fabric-medium-counter-v01125-1a7b"

# Locked rules: none of these may differ from the stack base (PR #55).
LOCKED = [
    "isoframe_stand_designer/counters.rb",
    "isoframe_stand_designer/tables.rb",
    "isoframe_stand_designer/artwork.rb",
    "isoframe_stand_designer/constraints.rb",
    "isoframe_stand_designer/mesh_import.rb",
    "isoframe_stand_designer/tools/place_counter.rb",
    "isoframe_stand_designer/tools/add_table.rb",
    "isoframe_stand_designer/products/wave.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
    "isoframe_stand_designer/products/fabric/frame_size.rb",
    "isoframe_stand_designer/products/fabric/place_tool.rb",
    "isoframe_stand_designer/products/fabric/constants.rb",
]


def read(rel: str) -> str:
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def assert_(cond: bool, msg: str) -> None:
    if not cond:
        raise AssertionError(msg)


def md5(path: str) -> str:
    h = hashlib.md5()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def counter_vertices_mm(skp_path: str):
    """Vertex records (tag 0x09c5, 24-byte payload) of model.dat, inches→mm."""
    with zipfile.ZipFile(skp_path) as zf:
        md = zf.read("model.dat")
    pts = []
    for m in re.finditer(rb"\xc5\x09\x18\x00\x00\x00", md):
        pts.append(struct.unpack_from("<3d", md, m.end()))
    return [(x * 25.4, y * 25.4, z * 25.4) for x, y, z in pts], md


def main() -> int:
    reg = read("isoframe_stand_designer.rb")
    pack = read("pack_release_zip.py")
    counter = read("isoframe_stand_designer/products/fabric/counter.rb")
    fabric = read("isoframe_stand_designer/products/fabric.rb")
    menu = read("isoframe_stand_designer/ui/menu.rb")
    dialog = read("isoframe_stand_designer/ui/dialog.rb")
    html = read("isoframe_stand_designer/ui/dialog.html")
    main_rb = read("isoframe_stand_designer/main.rb")

    assert_("EXTENSION_VERSION = '0.1.126'" in reg, "version")
    assert_('version = "0.1.126"' in pack, "pack version")
    assert_(SKP_NAME in pack and "products/fabric/counter.rb" in pack, "pack requires counter")
    assert_("products/fabric/counter" in main_rb, "counter loaded")
    assert_(
        main_rb.index("products/fabric/counter") < main_rb.index("        products/fabric\n"),
        "counter loads before fabric facade",
    )

    # No clash with the locked Midi PlaceTool class.
    assert_("class CounterPlaceTool" in counter, "own place tool class")
    assert_(not re.search(r"class PlaceTool\b", counter), "must not reopen Fabric::PlaceTool")

    # Data model: three sizes, three variants, SKP names drive availability.
    for size in ("'small'", "'medium'", "'large'"):
        assert_(size in counter, f"size {size}")
    assert_("SIZE_ORDER = %w[small medium large]" in counter, "size order")
    assert_("VARIANT_ORDER = %w[enclosed shelf lockable_door]" in counter, "variant order")
    assert_(f"'medium' => '{SKP_NAME}'" in counter, "enclosed medium skp")
    for fn in ("Fabric_Counter_Small_Enclosed.skp", "Fabric_Counter_Large_Enclosed.skp",
               "Fabric_Counter_Medium_Door.skp"):
        assert_(fn in counter, f"drop-in name {fn}")
        assert_(not os.path.isfile(os.path.join(MODELS, fn)), f"{fn} must not exist yet")
    assert_("width_mm: nil" in counter and "centre_only_transform" in counter, "unknown sizes not invented")
    assert_("'medium' => 'Fabric_Counter_Medium_Shelf.skp'" in counter, "medium shelf registered")
    assert_("label: 'Shelf'" in counter and "label: 'Door'" in counter and "w/" not in counter, "plain names")
    assert_("w/Shelf" not in html + menu and "w/Door" not in html + menu, "no w/ labels")
    assert_("OPTIONS" not in counter and "VARIANT_BY_OPTIONS" not in counter, "checkbox model removed")
    assert_("front_rot_z_deg" in counter, "front knob")
    assert_("def run_variant!" in counter and "size_available?" in counter, "run_variant/size_available")

    # Speed: cached by name; only top-level SKP items looked at.
    assert_("model.definitions[name]" in counter and "return existing" in counter, "cache hit")
    assert_("grep(Sketchup::Face)" not in counter and "count_faces_deep" not in counter, "no face scans")
    assert_("soften" not in counter.lower().replace("soft/hard", ""), "hard edges kept")
    assert_("explode" not in counter, "keep fabric nested/intact for artwork")

    # Floor / place contract.
    assert_("Constraints.ensure_freestanding_on_floor!" in counter, "floor lock")
    assert_("Floorspace.module_base_z" in counter, "floor top z")
    assert_("RANGE_FABRIC" not in counter and "TYPE_FABRIC_WALL" not in counter, "not a wall")
    assert_("Counters." not in counter.replace("CounterPlaceTool", ""), "no Wave Counters use")

    # Wiring + UI.
    assert_("def run_counter!" in fabric and "def run_counter_variant!" in fabric, "fabric facade")
    assert_("install_fabric_counter_menu!" in menu and "set_validation_proc" in menu, "menu counter submenu")
    assert_("Place Medium Counter" not in menu, "old menu item gone")
    assert_("run_fabric_counter" in dialog and "fabric_counter_state" in dialog, "dialog binds")
    for needle in ('<h2>Counter</h2>', 'id="fc-sizes"', 'id="fc-variants"', "isoCounterPick",
                   "isoCounterPlace", "isoFabricCounterState", "coming soon", "Shelf", "Door",
                   "Enclosed", "Small", "Large"):
        assert_(needle in html, f"html {needle}")
    for gone in ("fc-size\"", "fc-shelf", "fc-door", "<select", "checkbox", "Shelf upgrade",
                 "Lockable rear door", "isoPlaceFabricCounter"):
        assert_(gone not in html, f"old UI removed: {gone}")
    # Wave tab unchanged: counters still only on Wave panel.
    wave_panel = html[html.index('id="panel-wave"'):html.index('id="panel-fabric"')]
    assert_("run_counter_oval" in wave_panel and "fc-sizes" not in wave_panel, "wave panel unchanged")

    # Locked code untouched vs stack base.
    subprocess.run(["git", "fetch", "-q", "origin", BASE_BRANCH], cwd=ROOT, check=False)
    base = "origin/" + BASE_BRANCH
    chk = subprocess.run(["git", "rev-parse", "--verify", "-q", base], cwd=ROOT, capture_output=True)
    if chk.returncode != 0:
        base = "HEAD"
    diff = subprocess.run(
        ["git", "diff", "--name-only", base, "--"] + LOCKED,
        cwd=ROOT, capture_output=True, text=True, check=True,
    ).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")

    # SKP: canonical name, byte-identical to upload, structure facts.
    path = os.path.join(MODELS, SKP_NAME)
    assert_(os.path.isfile(path), "skp present")
    assert_(not re.search(r"[ ~()]", SKP_NAME), "clean name")
    if os.path.isfile(UPLOAD):
        assert_(md5(UPLOAD) == md5(path), "models != upload")
    verts, md = counter_vertices_mm(path)
    counter = [v for v in verts if v[0] <= 801.0 and v[1] <= 501.0]
    floor = [v for v in verts if v[0] > 801.0 or v[1] > 501.0]
    xs, ys, zs = zip(*counter)
    w, d, h = max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)
    assert_(abs(w - 800) < 0.1 and abs(d - 500) < 0.1 and abs(h - 1000) < 0.1, f"size {w}x{d}x{h}")
    assert_(min(xs) == 0 and min(ys) == 0 and min(zs) == 0, "origin at footprint corner, feet z=0")
    assert_(len(counter) > 50000, "counter mesh present")
    assert_(max(v[0] for v in floor) == 5000.0 and max(v[1] for v in floor) == 4000.0, "floorspace slab in scene")
    for s in (b"Medium Counter", b"Group1", b"ISOframe Floorspace"):
        assert_(s in md, f"{s!r} in model.dat")
    with zipfile.ZipFile(path) as zf:
        meta = zf.read("meta/meta.dat")
        assert_(b"Meter" in meta, "metres file")
        assert_(not any("texture" in n.lower() or n.lower().endswith(".png") and "thumbnail" not in n for n in zf.namelist()),
                "no embedded textures")

    # Medium Shelf SKP: same pose facts as Enclosed (size, origin, slab), 3-sided.
    shelf_path = os.path.join(MODELS, "Fabric_Counter_Medium_Shelf.skp")
    shelf_up = os.path.join(STORE, "uploads", "Medium Counter with Shelf.skp")
    assert_(os.path.isfile(shelf_path), "shelf skp present")
    if os.path.isfile(shelf_up):
        assert_(md5(shelf_up) == md5(shelf_path), "shelf != upload")
    sv, smd = counter_vertices_mm(shelf_path)
    sc = [v for v in sv if v[0] <= 801.0 and v[1] <= 501.0]
    sf = [v for v in sv if v[0] > 801.0 or v[1] > 501.0]
    sx, sy, sz = zip(*sc)
    assert_(abs(max(sx) - 800) < 0.1 and abs(max(sy) - 500) < 0.1 and abs(max(sz) - 1000) < 0.1, "shelf size")
    assert_(min(sx) == 0 and min(sy) == 0 and min(sz) == 0, "shelf origin/feet")
    assert_(max(v[0] for v in sf) == 5000.0 and max(v[1] for v in sf) == 4000.0, "shelf floorspace slab")
    assert_(b"ISOframe Floorspace" in smd and b"Group1" in smd, "shelf scene names")

    # Release zip.
    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    size = os.path.getsize(ZIP_PATH)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        assert_(zf.testzip() is None, "testzip")
        names = zf.namelist()
        assert_(f"isoframe_stand_designer/models/{SKP_NAME}" in names, "zip has counter skp")
        assert_("isoframe_stand_designer/products/fabric/counter.rb" in names, "zip has counter.rb")
        assert_(names.count(f"isoframe_stand_designer/models/{SKP_NAME}") == 1, "no dup")
        assert_("isoframe_stand_designer/models/Fabric_Counter_Medium_Shelf.skp" in names, "zip has shelf skp")
        for banned in ("Keyboard_Extension_Module.skp", "Semi-circular_Table_Attachment.skp",
                       "Square_Table_Attachment.skp", "Keyboard_with_Extension.skp"):
            assert_(f"isoframe_stand_designer/models/{banned}" not in names, f"banned {banned}")
        assert_(not any(n.lower().endswith(".skp") and re.search(r"~|\(\d+\)", n) for n in names), "noisy skp")
        assert_(not any("reinstall" in n.lower() for n in names), "no reinstall.md")
        assert_(zf.getinfo("isoframe_stand_designer.rb").compress_type == zipfile.ZIP_DEFLATED, "deflated")
        assert_("0.1.126" in zf.read("isoframe_stand_designer.rb").decode(), "zip loader version")

    print("OK — v0.1.126 checks passed")
    print(f"counter mesh: {w:.1f} x {d:.1f} x {h:.1f} mm, {len(counter)} vertices")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5(ZIP_PATH)}")
    print(f"size={size}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
