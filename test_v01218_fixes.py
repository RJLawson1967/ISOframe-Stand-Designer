#!/usr/bin/env python3
"""v0.1.218 even door-window graphic, hinge pose, and button names. Source checks."""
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
door = (BASE / "products/fabric/universal_door.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()

check("EXTENSION_VERSION = '0.1.222'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0222" in dialog, "dialog key keeps v0201")
check(">Universal Door</button>" in html and ">Universal Door with Window</button>" in html,
      "the buttons are named Universal Door and Universal Door with Window")
check("Place universal door module" not in html and "Door window" not in html,
      "the old door button names are gone")
check('class="row compact"' in html and html.find("Universal Door") < html.find("Universal Door with Window"),
      "both door buttons stay on the same row")
check("fabric.add_item('Universal Door')" in menu and "fabric.add_item('Universal Door with Window')" in menu,
      "the Fabric menu uses the same door names")
check("UniversalDoor.start!(false)" in fabric and "UniversalDoor.start!(true)" in fabric,
      "Universal Door has no hole and Universal Door with Window cuts the hole")
check("add_even_holed_sheet!" in door and "cut_porthole!" not in door and "pushpull" not in door,
      "the window door is built from even faces around the hole")
check("PORTHOLE_DIAMETER_MM = 250.0" in door, "the hole stays 250 mm")
check("add_graphic_panel!" in door, "the solid door still uses the even fabric sheet")
check("HINGE_EDGE_SHIFT_MM = 26.0" in door and "HINGE_BACK_MM = 19.0" in door,
      "hinges move 26 mm to the edge and 19 mm back towards the door")
check("Math::PI" in door and "Geom::Vector3d.new(0, 0, 1)" in door,
      "hinges rotate 180 degrees when looking from above")
check("ISOframe Universal Door v222" in door, "the door definition is rebuilt for this version")
check("Rear graphic artwork" in html and "run_fabric_art_rear" in html and "run_fabric_art_rear" in dialog,
      "Rear graphic artwork is back")
check("SheetArtwork.prompt!(:fabric, :rear)" in fabric,
      "Rear graphic artwork paints the selected rear sheets")
check("Place artwork" in html and "Clear artwork" in html, "Place artwork and Clear artwork stay")
check("isoFitPanel" in html and "body.offsetHeight" in html, "panel resize stays")
check("DROP_MM = 65.9" in flood, "fabric floodlight placement stays locked")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("18.5 mm left" in geo, "the external-corner overlay stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
