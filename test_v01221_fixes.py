#!/usr/bin/env python3
"""v0.1.221 right-hand storage room. Source checks."""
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
fabric = (BASE / "products/fabric.rb").read_text()
main = (BASE / "main.rb").read_text()
room = (BASE / "products/fabric/storage_room.rb").read_text()
door = (BASE / "products/fabric/universal_door.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()

check("EXTENSION_VERSION = '0.1.221'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0221" in dialog, "dialog key keeps v0201")
check("Right-hand storage room" in html and "run_fabric_storage_room" in html,
      "the Fabric panel places a right-hand storage room")
check("Left-hand storage room" not in html and "left-hand storage" not in html.lower(),
      "the left-hand storage room is not on the panel")
check("run_fabric_storage_room" in dialog, "the panel callback places the storage room")
check("fabric.add_item('Right-hand storage room')" in menu, "the Fabric menu places the storage room")
check("products/fabric/storage_room" in main, "the storage room file is loaded")
check("Hinge left|Hinge right" in room, "placing asks hinge left or hinge right")
check("FRAME_MM = 400.0" in room, "the fixed frame is 400 mm")
check("RETURN_MM = 900.0" in room, "the return is 900 mm")
check("end_a: :left" in room and "JOIN_TYPE_STRAIGHT_180" in room,
      "the 400 mm frame joins to the left of the door")
check("storage_corner: true" in room and "pose_fabric_external_dynamic!" in room,
      "the storage room uses the fabric external corner pose")
check("place_connecting_post!(model, door, :right, height)" in room,
      "a connecting post sits on the free side of the door")
check("UniversalDoor.place!(model, point, height, hinge, false)" in room,
      "the storage room places the plain universal door")
check("Fabric External is for standard fabric walls only." in geo,
      "Fabric External still refuses a fixed frame in the ordinary join")
check("unless standard_fabric_wall?(wall_a) && standard_fabric_wall?(wall_b)" in geo,
      "the ordinary Fabric External refusal is unchanged")
check("18.5 mm left" in geo, "the external-corner overlay stays")
check("ISOframe Universal Door v220" in door, "the universal door definition stays")
check("DROP_MM = 65.9" in flood, "fabric floodlight placement stays locked")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("keep_artwork_colour!" in ripple, "Ripple artwork colour stays")
check("storage_room.rb" in pack and 'version = "0.1.221"' in pack,
      "the zip is version 0.1.221 and includes the storage room")
check("isoFitPanel" in html, "panel resize stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
