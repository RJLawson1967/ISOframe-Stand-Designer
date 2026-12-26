#!/usr/bin/env python3
"""v0.1.224 storage room without end connecting posts. Source checks."""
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
room = (BASE / "products/fabric/storage_room.rb").read_text()
door = (BASE / "products/fabric/universal_door.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()

handle = door.split("def handle_transform")[1].split("def load_obj_defn")[0]

check("EXTENSION_VERSION = '0.1.224'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0224" in dialog, "dialog key keeps v0201")
check("place_connecting_post!" not in room and "Storage Connecting Post" not in room,
      "the storage room does not place connecting posts at either end")
check("FRAME_MM = 400.0" in room and "RETURN_MM = 900.0" in room,
      "the 400 mm frame and 900 mm return stay")
check("storage_corner: true" in room and "JOIN_TYPE_STRAIGHT_180" in room,
      "the door, fixed frame, and fabric external corner stay")
check("Right-hand storage room" in html, "the right-hand storage room stays on the panel")
check("Left-hand storage room" not in html, "the left-hand storage room is still not on the panel")
check("A join post is added later when a join is made." in html,
      "the instructions say a join post is added later")
check("Math::PI" in handle, "the door handle turn stays")
check("FrameSize.prompt_door!(inst)" in room and "'No window|Window'" in frame,
      "the window dropdown stays")
check("DROP_MM = 65.9" in flood, "fabric floodlight placement stays locked")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("18.5 mm left" in geo, "the external-corner overlay stays")
check("keep_artwork_colour!" in ripple, "Ripple artwork colour stays")
check("isoFitPanel" in html, "panel resize stays")
check('version = "0.1.224"' in pack, "the zip is version 0.1.224")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
