#!/usr/bin/env python3
"""v0.1.223 door handle turn and window choice after placement. Source checks."""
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
door = (BASE / "products/fabric/universal_door.rb").read_text()
room = (BASE / "products/fabric/storage_room.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()

handle = door.split("def handle_transform")[1].split("def load_obj_defn")[0]
hinge = door.split("def hinge_transform")[1].split("def handle_transform")[0]
place_prompt = door.split("def prompt_place!")[1].split("def start!")[0]
room_prompt = room.split("def prompt!")[1].split("def place!")[0]

check("EXTENSION_VERSION = '0.1.223'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0223" in dialog, "dialog key keeps v0201")
check("Math::PI" in handle and "Geom::Vector3d.new(0, 0, 1)" in handle,
      "the door handle rotates 180 degrees when looking from above")
check("HINGE_EDGE_SHIFT_MM = 26.0" in door and "HINGE_BACK_MM = 19.0" in door,
      "the hinge edge shift and back move stay")
check("Math::PI" in hinge and "HINGE_BACK_MM" in hinge,
      "the hinge 180 degree turn stays")
check("ISOframe Universal Door v222" in door, "the door definition is rebuilt for the handle turn")
check("['Window']" not in place_prompt and "No window|Window" not in place_prompt,
      "placing a door does not ask for the window up front")
check("Window" not in room_prompt, "placing a storage room does not ask for the window up front")
check("FrameSize.prompt_door!(inst)" in door, "after a door is placed the window dropdown opens")
check("FrameSize.prompt_door!(inst)" in room, "after a storage room is placed the window dropdown opens")
check("'No window|Window'" in frame and "def prompt_door!" in frame,
      "Height / Width offers Window or No window on a door")
check("UniversalDoor.place!(model, point, height, hinge, false)" in room,
      "the storage room still places the door, and the window is chosen after")
check("PORTHOLE_DIAMETER_MM = 250.0" in door, "the window stays a 250 mm hole")
check("Left-hand storage room" not in html, "the left-hand storage room is still not on the panel")
check("DROP_MM = 65.9" in flood, "fabric floodlight placement stays locked")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("18.5 mm left" in geo, "the external-corner overlay stays")
check("keep_artwork_colour!" in ripple, "Ripple artwork colour stays")
check("isoFitPanel" in html, "panel resize stays")
check('version = "0.1.223"' in pack, "the zip is version 0.1.223")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
