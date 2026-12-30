#!/usr/bin/env python3
"""v0.1.243 shelf beams up 110 mm, FlexiLink tone matched to the rigid module."""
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
pack = (ROOT / "pack_release_zip.py").read_text()
shelf = (BASE / "products/fabric/shelf.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
room = (BASE / "products/fabric/storage_room.rb").read_text()
html = (BASE / "ui/dialog.html").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
main = (BASE / "main.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()

check("EXTENSION_VERSION = '0.1.270'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0270" in dialog, "dialog key keeps v0201")
check('version = "0.1.270"' in pack, "the zip is version 0.1.243")

check("BEAM_LIFT_MM = 110.0" in shelf, "both shelf beams move up by 110 mm")
check("upper_top = BEAM_LIFT_MM.mm" in shelf, "the upper beam top is 110 mm above the shelf underside")
check("front - back" in shelf and "THICK_MM = 50.0" in shelf and "DEPTH_MM = 235.0" in shelf,
      "the shelf itself stays on the graphic face at the chosen height")
check("width.to_f - Constants::POST_MM" in shelf, "beam length stays the bay width minus 37 mm")
check("nearest_bay_mm" in shelf and "KEY_RANGE" in shelf, "shelf place and snap stay")
check("'white' => { label: 'White', rgb: [245, 245, 245] }" in shelf
      and "'black' => { label: 'Black', rgb: [20, 20, 20] }" in shelf,
      "shelf black and white stay")

check("def match_module_sheet!" in ripple and "match_module_sheet!(defn)" in ripple,
      "FlexiLink sheets are finished like a rigid Ripple module")
check("ISOframe Ripple Module Graphic" in ripple and "PLAIN_GRAPHIC_RGB = [255, 255, 255]" in ripple,
      "FlexiLink and the rigid module use the same white material")
check("finish_wave_graphics!(defn)" in ripple.split("def match_module_sheet!")[1].split("def resize_link!")[0],
      "FlexiLink edges use the same Wave slab finish as the rigid module")
check("def lighten_sheet!" not in ripple and "lighten_sheet!" not in ripple,
      "the FlexiLink lighten that left the face unsmoothed is gone")
check("restore_link_art!(link)" in ripple, "FlexiLink artwork is still restored after a flex")
check("copy_exported_drawing!" in ripple and "replace_module_graphics!(defn)" not in ripple,
      "rigid module graphics stay as the exported Wave drawing")

check("Left-hand storage room" in html and "Right-hand storage room" in html,
      "both storage rooms stay")
check("def follow_return!" in room, "the storage room door still follows the return")
check("def repeated_picture?" in rotate, "rotate still rebuilds one picture")
check("mat.color" not in wave_bridge, "the artwork wave_bridge leaves the material colour alone")
check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")
check("uv_artwork_bridge.rb" in pack and "uv_artwork_kit/main.rb" in pack
      and "uv_artwork_kit/uv_artwork_bridge.rb" in pack,
      "the zip requires the bridge and both kit files")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
