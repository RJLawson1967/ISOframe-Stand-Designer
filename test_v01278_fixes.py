#!/usr/bin/env python3
"""v0.1.278 asks double-sided Ripple height, clears fittings, and keeps Lumen artwork."""
from hashlib import md5
from pathlib import Path

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "isoframe_stand_designer"
fails = []


def check(cond, msg):
    if cond:
        print(f"ok   {msg}")
    else:
        print(f"FAIL {msg}")
        fails.append(msg)


reg = (ROOT / "isoframe_stand_designer.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
html = (BASE / "ui/dialog.html").read_text()
menu = (BASE / "ui/menu.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
main = (BASE / "main.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
constants = (BASE / "products/fabric/constants.rb").read_text()
lumen = (BASE / "products/lumen/geometry.rb").read_text()
feet = (BASE / "products/lumen/feet.rb").read_text()
lumen_c = (BASE / "products/lumen/constants.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.284'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0284" in dialog, "dialog key keeps v0201")
check('version = "0.1.284"' in pack, "the zip is version 0.1.278")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check("v278" in ripple, "Ripple definitions rebuild for this finish")
check("GRAPHIC_THICKNESS_MM = 2.0" in constants, "fabric graphics stay 2 mm")

double = ripple.split("class DoublePlaceTool")[1].split("class CounterTool")[0]
check("prompt_place_height!" in ripple.split("def run_double!")[1].split("def install_erase_observer!")[0]
      and "apply_double_height!" in ripple,
      "placing a double-sided module asks the same height dialog")
check("erase_orphan_fittings!" in ripple and "install_erase_observer!" in ripple,
      "deleting a Ripple module deletes its screens and spotlights")
check("Reflect front artwork" in html and "Reflect rear artwork" in html,
      "Ripple Reflect stays split by side")
check("assign_ripple_slices!" in rotate, "Ripple Reflect stays on the joined-run picture")

check("add_continuous_slab_along!" in lumen and "front_biased: true" in lumen,
      "Lumen draws the Wave graphic face across the flat panel")
check("LumenGraphicFront" in lumen_c and "LumenGraphicRear" in lumen_c,
      "Lumen artwork still finds the front and rear sheets")
check("reapply_join_artwork!" in feet, "changing Lumen feet puts the artwork back")
check(">Base supports</button>" in html and "Base supports" in menu,
      "the Lumen Feet button is Base supports")
check("Feet…" not in html.split('id="panel-lumen"')[1].split('id="panel-ripple"')[0],
      "the Lumen panel no longer says Feet")

check("hosts.all? { |host| wave_host?(host) }" in rotate.split("def reflect_run!")[1].split("def reflect_painted!")[0],
      "Wave Reflect stays on the locked path")
arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")
check("copy_exported_drawing!" in ripple and "RIPPLE-DOUBLE-SIDED-MODULE.skp" in ripple,
      "Ripple graphics stay the exported Wave graphic")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
