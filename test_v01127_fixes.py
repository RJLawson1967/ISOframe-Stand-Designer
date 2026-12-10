#!/usr/bin/env python3
"""v0.1.127: Lumen product (Place Midi 800, Height/Width, Join Straight + Internal 90)."""
from __future__ import annotations

import hashlib
import os
import shutil
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.127.zip")
BASE_BRANCH = "cursor/fabric-counter-ui-v01126-1a7b"

# Locked / other-product files: must be byte-identical to the stack base.
LOCKED = [
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/counters.rb",
    "isoframe_stand_designer/tables.rb",
    "isoframe_stand_designer/artwork.rb",
    "isoframe_stand_designer/constraints.rb",
    "isoframe_stand_designer/mesh_import.rb",
    "isoframe_stand_designer/floorspace.rb",
    "isoframe_stand_designer/constants.rb",
    "isoframe_stand_designer/models/wave_foot.obj",
    "isoframe_stand_designer/products/wave.rb",
    "isoframe_stand_designer/products/fabric.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
    "isoframe_stand_designer/products/fabric/frame_size.rb",
    "isoframe_stand_designer/products/fabric/place_tool.rb",
    "isoframe_stand_designer/products/fabric/constants.rb",
    "isoframe_stand_designer/products/fabric/counter.rb",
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


def main() -> int:
    reg = read("isoframe_stand_designer.rb")
    pack = read("pack_release_zip.py")
    main_rb = read("isoframe_stand_designer/main.rb")
    menu = read("isoframe_stand_designer/ui/menu.rb")
    dialog = read("isoframe_stand_designer/ui/dialog.rb")
    html = read("isoframe_stand_designer/ui/dialog.html")
    facade = read("isoframe_stand_designer/products/lumen.rb")
    geo = read("isoframe_stand_designer/products/lumen/geometry.rb")
    consts = read("isoframe_stand_designer/products/lumen/constants.rb")
    frame = read("isoframe_stand_designer/products/lumen/frame_size.rb")
    join = read("isoframe_stand_designer/products/lumen/join_tool.rb")

    assert_("EXTENSION_VERSION = '0.1.127'" in reg, "version")
    assert_('version = "0.1.127"' in pack, "pack version")

    # Load order: Lumen files before the facade, after Fabric.
    order = ["products/lumen/constants", "products/lumen/geometry", "products/lumen/place_tool",
             "products/lumen/frame_size", "products/lumen/join_tool", "        products/lumen\n"]
    idx = [main_rb.index(o) for o in order]
    assert_(idx == sorted(idx), "lumen load order")
    assert_(main_rb.index("products/fabric\n") < idx[0], "lumen after fabric")

    # Firewall: no Wave / Fabric references from Lumen code.
    for name, src in (("geometry", geo), ("frame_size", frame), ("join_tool", join), ("facade", facade)):
        assert_("Products::Fabric" not in src and "Fabric::" not in src, f"{name}: no Fabric use")
        assert_("Products::Wave" not in src, f"{name}: no Wave facade use")
        assert_("Tools::" not in src and "Counters." not in src and "Tables." not in src, f"{name}: no Wave modules")
    assert_("::Geometry" not in geo.replace("Lumen::Geometry", ""), "no Wave Geometry")

    # Spec constants.
    for needle in ("WIDTHS_MM = [800.0, 900.0, 1000.0]", "'midi' => 2270.0", "'maxi' => 2470.0",
                   "FRAME_DEPTH_MM = 74.0", "FRAME_THICK_MM = 15.0", "FOOT_INSET_MM = 75.0",
                   "POST_MM = 37.0", "DEFAULT_FRONT_GRAPHIC = true", "DEFAULT_REAR_GRAPHIC = true",
                   "FRAME_RGB = [196, 200, 204]"):
        assert_(needle in consts, f"const {needle}")
    assert_("super_maxi" not in consts and "ultra" not in consts.lower(), "no Super-Maxi/Ultra")
    assert_("extension" not in geo.lower().replace("extension_", ""), "no extension logic")

    # Speed: cached definitions, no face scans.
    assert_("if defn.entities.size == 0" in geo and "definition_for!" in geo, "cached defs")
    assert_("grep(Sketchup::Face)" not in geo.replace("defn.entities.grep(Sketchup::Face).each do |f|", ""),
            "no face scans (only foot outline fallback)")

    # Floor lock: additive (KEY_FLOOR_SLIDE), no constraints.rb edit.
    assert_("Constraints.mark_floor_slide!" in geo and "snap_floor_sitting_to_floor!" in geo, "floor lock")

    # Join dialog: only Straight + Internal 90.
    assert_("Internal 90°" in facade and "Straight" in facade, "join options")
    assert_("External" not in facade and "external" not in facade.lower(), "no external")
    assert_("Static" in join and "Dynamic" in join, "Static / Dynamic wording")

    # Wiring.
    for fn in ("run_lumen_place", "run_lumen_frame_size", "run_lumen_join"):
        assert_(fn in dialog and fn in html, f"wired {fn}")
    assert_("install_lumen_submenu!" in menu and "Place Midi 800" in menu, "menu")
    lumen_panel = html[html.index('id="panel-lumen"'):html.index('id="panel-ripple"')]
    assert_("Place Midi 800" in lumen_panel and "Height / Width" in lumen_panel and "Join" in lumen_panel, "panel")
    assert_("coming soon" not in lumen_panel, "lumen no longer a shell")

    # Foot mesh copied from Wave (identical vertices/faces).
    wave = [l for l in open(os.path.join(ROOT, "isoframe_stand_designer/models/wave_foot.obj")) if l[0] in "vf"]
    lumen = [l for l in open(os.path.join(ROOT, "isoframe_stand_designer/models/lumen_foot.obj")) if l[0] in "vf"]
    assert_(wave == lumen, "lumen_foot.obj geometry == wave_foot.obj")

    # Locked files untouched vs stack base.
    subprocess.run(["git", "fetch", "-q", "origin", BASE_BRANCH], cwd=ROOT, check=False)
    base = "origin/" + BASE_BRANCH
    if subprocess.run(["git", "rev-parse", "--verify", "-q", base], cwd=ROOT,
                      capture_output=True).returncode != 0:
        base = "HEAD"
    diff = subprocess.run(["git", "diff", "--name-only", base, "--"] + LOCKED, cwd=ROOT,
                          capture_output=True, text=True, check=True).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")

    # Ruby: syntax + stub math (skipped if ruby missing).
    if shutil.which("ruby"):
        for dp, _, fs in os.walk(os.path.join(ROOT, "isoframe_stand_designer")):
            for f in fs:
                if f.endswith(".rb"):
                    r = subprocess.run(["ruby", "-c", os.path.join(dp, f)], capture_output=True, text=True)
                    assert_(r.returncode == 0, f"ruby -c {f}: {r.stderr}")
        r = subprocess.run(["ruby", "test_v01127_lumen_stub.rb"], cwd=ROOT, capture_output=True, text=True)
        assert_(r.returncode == 0, "stub math:\n" + r.stdout[-2000:])
        print("ruby -c + stub math OK")

    # Release zip.
    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    with zipfile.ZipFile(ZIP_PATH) as zf:
        assert_(zf.testzip() is None, "testzip")
        names = zf.namelist()
        for need in ("products/lumen/constants.rb", "products/lumen/geometry.rb", "products/lumen/place_tool.rb",
                     "products/lumen/frame_size.rb", "products/lumen/join_tool.rb", "models/lumen_foot.obj"):
            assert_(f"isoframe_stand_designer/{need}" in names, f"zip has {need}")
        assert_(not any("reinstall" in n.lower() for n in names), "no reinstall.md")
        assert_(not any(n.endswith((".whl", ".pyc", ".py")) for n in names), "no stray python files")
        assert_(not any(n.endswith("Keyboard_with_Extension.skp") for n in names), "lean omit")
        assert_(zf.getinfo("isoframe_stand_designer.rb").compress_type == zipfile.ZIP_DEFLATED, "deflated")
        assert_("0.1.127" in zf.read("isoframe_stand_designer.rb").decode(), "zip loader version")

    print("OK — v0.1.127 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
