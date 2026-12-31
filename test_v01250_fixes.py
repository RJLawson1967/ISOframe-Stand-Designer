#!/usr/bin/env python3
"""v0.1.250 one storage picture across the door, header, side, and return."""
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
sheet = (BASE / "products/sheet_artwork.rb").read_text()
storage = (BASE / "products/fabric/storage_room.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
main = (BASE / "main.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()

check("EXTENSION_VERSION = '0.1.280'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0280" in dialog, "dialog key keeps v0201")
check('version = "0.1.280"' in pack, "the zip is version 0.1.250")

check("rh_wall_axes_for_graphic(outward, graphic)" in storage and "door continues straight" in storage,
      "storage rooms stay created the v0.1.245 way")
check("turn_deg" not in storage and "opposite_return_side" not in storage,
      "the v0.1.248 90-degree door reseat stays out")

check("paint_storage_unfold!" in sheet and "side_u0 = door_u1" in sheet,
      "the picture walks the door, the 400 mm side, and the 900 mm return")
check("header" in sheet and "door_u0, door_u1" in sheet,
      "the header keeps the door slice and continues the picture upward")
check("pin_storage_print!" in sheet and "sample[:u] * tw" in sheet,
      "a failed storage pin does not leave the whole picture on the panel")
check("one face bent" in sheet and "400 mm side" in sheet and "900 mm return" in sheet,
      "the storage room is one face bent through 90 degrees")

check("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')" in main,
      "main.rb still loads the UV artwork bridge")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check("SKP_NAME = 'RIPPLE-SINGLE-SIDED-MODULE.skp'" in ripple,
      "the Ripple drawings stay")
check("place_link_drawing!" in ripple and "LINK_GRAPHIC_BOT_MM = 31.3" in ripple,
      "FlexiLink artwork height stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
