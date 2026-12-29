#!/usr/bin/env python3
"""v0.1.218 artwork, fabric external height, and panel height. Source checks."""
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
geo = (BASE / "products/fabric/geometry.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
door = (BASE / "products/fabric/universal_door.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()

check("EXTENSION_VERSION = '0.1.257'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0257" in dialog, "dialog key keeps v0201")
check("Rear graphic artwork" in html and "run_fabric_art_rear" in html,
      "Rear graphic artwork is back on the panel")
check("Clear artwork" in html, "Clear artwork stays")
check("Place artwork" in html and "click the fabric module" in html,
      "Place artwork lets him click the fabric module")
check("Rear graphic artwork" in menu, "the Fabric menu has Rear graphic artwork")
check("SheetArtwork.start_fabric!(:front)" in fabric,
      "Place artwork lets him click the fabric module")
check("SheetArtwork.start_fabric!(:rear)" in fabric,
      "Rear graphic artwork lets him click the back sheet")
check("fabric_external_connected_walls" in geo and "sync_fabric_external_height!" in frame,
      "a Fabric External chain takes one height")
check("Square post, quadrant profile, straight joins, and internal 90" in html,
      "other joins can still have different heights")
check("isoFitPanel" in html and ") + 40;" in html,
      "tab click still fits the panel, about 8 mm taller")
check("WIDTH_MM = 1000.0" in door and "DOOR_HEIGHT_MM = 2000.0" in door,
      "the lower door frame is 1000 mm by 2000 mm")
check("PORTHOLE_DIAMETER_MM = 250.0" in door and "add_upper_fixed_frame!" in door,
      "the porthole is a 250 mm hole and the upper panel is a fixed frame")
hardware = door.split("def add_hardware!")[1].split("def graphic_outer_y")[0]
check("universal_door_leaf.obj" not in door and "place_handle!" in hardware and "place_hinge!" not in hardware,
      "the door uses the counter handle and has no hinges")
check("Universal Door with Window" in html and "run_fabric_door_window" in html and "run_fabric_door_window" in dialog,
      "Universal Door with Window sits with Universal Door")
check("UniversalDoor.start!(false)" in fabric and "UniversalDoor.start!(true)" in fabric,
      "Universal Door has no hole and Universal Door with Window cuts the hole")
check("['Porthole']" not in door, "the porthole is chosen by the button, not a yes or no prompt")
check("DROP_MM = 65.9" in flood, "fabric floodlight placement stays locked")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("18.5 mm left" in geo, "the external-corner overlay stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
