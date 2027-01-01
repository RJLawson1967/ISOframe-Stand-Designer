#!/usr/bin/env python3
"""v0.1.248 Ripple drawings, FlexiLink graphic height, and storage door side."""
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
main = (BASE / "main.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
storage = (BASE / "products/fabric/storage_room.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
models = BASE / "models"

check("EXTENSION_VERSION = '0.1.284'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0284" in dialog, "dialog key keeps v0201")
check('version = "0.1.284"' in pack, "the zip is version 0.1.248")

check("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')" in main,
      "main.rb still loads the UV artwork bridge")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check("uv_artwork_bridge.rb" in pack, "the zip includes the UV artwork bridge")
check("flat_segs = 4" in geometry and "HALF_POST_MM" in geometry,
      "the Wave module bend itself is unchanged")

check("SKP_NAME = 'RIPPLE-SINGLE-SIDED-MODULE.skp'" in ripple,
      "the single-sided module uses Richard's drawing")
check("DOUBLE_SKP = 'RIPPLE-DOUBLE-SIDED-MODULE.skp'" in ripple,
      "the double-sided module uses Richard's drawing")
check("LINK_SKP = 'ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp'" in ripple,
      "the FlexiLink panel uses Richard's drawing")
check("SKP_MINI = 'RIPPLE-SINGLE-SIDED-MODULE.skp'" in ripple and "scale_drawing_height!" in ripple,
      "the 2000 mm module is the Wave-style drawing scaled in height")
check((models / "RIPPLE-SINGLE-SIDED-MODULE.skp").is_file(), "the single-sided drawing is in models")
check((models / "RIPPLE-DOUBLE-SIDED-MODULE.skp").is_file(), "the double-sided drawing is in models")
check((models / "ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp").is_file(), "the FlexiLink drawing is in models")
check("RIPPLE-SINGLE-SIDED-MODULE.skp" in pack and "ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp" in pack,
      "the zip includes the new Ripple drawings")

check("def place_link_drawing!" in ripple and "LINK_GRAPHIC_BOT_MM = 31.3" in ripple,
      "a straight FlexiLink uses the drawing on the module graphic height")
check("LINK_DRAWING_MM = 2200.0" in ripple and "sheet_span_mm(height_mm)" in ripple,
      "a 2000 mm FlexiLink keeps the drawing bottom and matches the 2000 mm graphic")
check("Geometry.face_path" in ripple and "18.5 mm flats" in ripple,
      "a bent FlexiLink follows the Wave path with the Wave flats")
check("restore_link_art!(link)" in ripple, "artwork stays on the FlexiLink after a flex")
check("SHEET_UP_MM = 64.4 - 33.2" in ripple, "the FlexiLink plane and lift stay")

check("rh_wall_axes_for_graphic(outward, graphic)" in storage and "door continues straight" in storage,
      "the storage room door continues straight from the return, as in v0.1.245")
check("turn_deg" not in storage and "opposite_return_side" not in storage,
      "the v0.1.248 90-degree door reseat is not applied")
check("return :left unless end_joined?(room, :left)" in storage,
      "storage joins still run left to right")
check("paint_storage_unfold!" in (BASE / "products/sheet_artwork.rb").read_text(),
      "storage artwork runs across the door, the 400 mm side, and the 900 mm return")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
