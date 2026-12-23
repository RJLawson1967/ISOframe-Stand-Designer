#!/usr/bin/env python3
"""v0.1.215 universal door module. Source checks."""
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
main = (BASE / "main.rb").read_text()
fabric = (BASE / "products/fabric.rb").read_text()
door = (BASE / "products/fabric/universal_door.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
join = (BASE / "products/fabric/join_tool.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
lights = (BASE / "lights.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
leaf = (BASE / "models/universal_door_leaf.obj").read_text()
handle = (BASE / "models/universal_door_handle.obj").read_text()
hinge = (BASE / "models/universal_door_hinge.obj").read_text()

check("EXTENSION_VERSION = '0.1.221'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0221" in dialog, "dialog key keeps v0201")
check("products/fabric/universal_door" in main, "the door module is loaded")
check("run_place_universal_door!" in fabric and "run_fabric_universal_door" in dialog,
      "the panel and Fabric product place the universal door")
check("Universal Door" in html and "Universal Door" in menu,
      "the panel and menu name it Universal Door")

check("WIDTH_MM = 1000.0" in door and "DOOR_HEIGHT_MM = 2000.0" in door,
      "the module is 1000 mm wide with a 2 m door")
check("Hinge left|Hinge right" in door, "place asks hinge left or hinge right")
check("PORTHOLE_DIAMETER_MM = 250.0" in door and "add_even_holed_sheet!" in door,
      "the optional porthole is a 250 mm hole in the graphic")
check("universal_door_leaf.obj" not in door and "universal_door_handle.obj" in door
      and "universal_door_hinge.obj" in door,
      "the handle and hinges come from the fabric counter door")
check("add_lower_door_frame!" in door and "add_upper_fixed_frame!" in door,
      "the door is a 2 m fabric frame with a fixed frame above it")
check(handle.startswith("# extracted from 1000mm counter with shelf and door.skp"),
      "the handle is the counter door handle")
check(hinge.startswith("# extracted from 1000mm counter with shelf and door.skp"),
      "the hinge is the counter door hinge")
check(leaf.startswith("# extracted from 1000mm counter with shelf and door.skp"),
      "the old counter door leaf stays in the models folder")
check("Fabric External is for standard fabric walls only." in fabric,
      "Fabric External still refuses a door")
check("JOIN_TYPE_FABRIC_EXTERNAL" in join and "UniversalDoor.door?(ent)" in join,
      "the join tool can pick a door except for Fabric External")
check("UniversalDoor.door?(wall)" in frame and "rebuild_instance!" in frame,
      "Frame Size changes height only and does not change the 1000 mm width")
check("UniversalDoor.door?(wall)" in geo, "Fabric External still refuses a door")

check("DROP_MM = 65.9" in flood, "fabric floodlight placement stays locked")
check("PLAN_CCW_UNDO_DEG = 20.1" in lights, "Wave flood yaw stays locked")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("18.5 mm left" in geo and "fabric external corner" in (BASE / "products/fabric/side_feet.rb").read_text(),
      "the v0.1.214 external-corner overlay and foot rule stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
