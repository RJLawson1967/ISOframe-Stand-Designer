#!/usr/bin/env python3
"""v0.1.248 Ripple joins, storage room hand, door upper panel, and door identity."""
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
ripple = (BASE / "products/ripple.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
storage = (BASE / "products/fabric/storage_room.rb").read_text()
join = (BASE / "products/fabric/join_tool.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
door = (BASE / "products/fabric/universal_door.rb").read_text()
main = (BASE / "main.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()

check("EXTENSION_VERSION = '0.1.287'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0287" in dialog, "dialog key keeps v0201")
check('version = "0.1.287"' in pack, "the zip is version 0.1.248")

check("hide_graphic_end_caps!" in ripple, "Ripple hides the thin graphic ends at a join")
check("Geometry.face_path" in ripple and "HALF_POST_MM" in ripple,
      "FlexiLink path uses the Wave 18.5 mm end flats")
check("v278" in ripple, "Ripple definitions are rebuilt for this join finish")
check("flat_segs = 4" in geometry and "HALF_POST_MM" in geometry,
      "the Wave module bend itself is unchanged")
check("sheet_shift_y_mm" in ripple and "SHEET_TOWARD_FRONT_MM = 1.6" in ripple,
      "the locked FlexiLink plane stays")

check("def rh_end_axes" in storage, "a storage join uses right-handed end axes")
check("room.transform!" in storage and "snap[:wall_tip]" in storage,
      "resizing a joined wall slides the storage room and does not re-pose it")
check("One follow per room" in storage, "resize follows one join on each storage room")
check("ensure_door_upper!" in storage and "GROUP_UPPER" in storage,
      "a storage room keeps the panel above the 2000 mm door")
check("UniversalDoor.door?(ent)" in storage and "KEY_HOST" in storage,
      "a universal door is not treated as a storage room")
check("StorageRoom.room?(ent)" in join, "joining a door does not turn it into a storage room")
check("add_upper_fixed_frame!" in door and "DOOR_HEIGHT_MM = 2000.0" in door,
      "the door still builds the overhead panel from the fabric height")
check("piece_from_door_upper" in sheet, "storage artwork includes the panel above the door")

check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
