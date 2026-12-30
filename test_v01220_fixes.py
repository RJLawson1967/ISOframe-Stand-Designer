#!/usr/bin/env python3
"""v0.1.226 Ripple artwork colour, door joins, door beams, and door face. Source checks."""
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
fabric = (BASE / "products/fabric.rb").read_text()
door = (BASE / "products/fabric/universal_door.rb").read_text()
join = (BASE / "products/fabric/join_tool.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()

check("EXTENSION_VERSION = '0.1.267'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0267" in dialog, "dialog key keeps v0201")
check("keep_artwork_colour!" in ripple and "colorize_deltas" in ripple,
      "Ripple artwork stays full colour")
check("mat.color = Sketchup::Color.new(*sheet_rgb)" not in ripple.split("def ripple_slice_material!")[1].split("def keep_artwork_colour!")[0],
      "Ripple artwork is not tinted with the plain sheet colour")
check("stays standalone and is not joined" not in fabric, "a door can join a fabric wall")
check("Fabric External is for standard fabric walls only." in fabric,
      "Fabric External is refused on a door")
check("return @join_type != Fabric::Constants::JOIN_TYPE_FABRIC_EXTERNAL" in join,
      "the join tool picks a door for Internal 90, External 90, and Straight")
check("UniversalDoor.door?(wall)" in geo, "Fabric External still refuses a door in geometry")
check("add_door_beams!" in door and "DOOR_BEAM_MM = 37.0" in door,
      "the door uses 37 mm square beams")
check("DOOR_BEAM_ABOVE_BASE_MM = 300.0" in door, "one beam is about 300 mm above the base beam")
check("UniversalDoorBeamBelow" in door and "UniversalDoorBeamAbove" in door and "UniversalDoorBeamLow" in door,
      "beams sit just below the window, just above the window, and above the base")
check("Geometry.add_brace!" not in door.split("def add_lower_door_frame!")[1].split("def add_door_beams!")[0],
      "the door no longer uses the round horizontal braces")
check("flatten_sheet!" in door and "edge.smooth = false" in door,
      "the door face is flattened, including around the porthole")
check("PORTHOLE_DIAMETER_MM = 250.0" in door, "the hole stays 250 mm")
check("ISOframe Universal Door v222" in door, "the door definition is rebuilt for this version")
check(">Place single sided module</button>" in html and "Place double-sided module" in html,
      "the double-sided Ripple buttons stay")
check("DOUBLE_SKP = 'RIPPLE-DOUBLE-SIDED-MODULE.skp'" in ripple,
      "the double-sided module file stays")
check("DROP_MM = 65.9" in flood, "fabric floodlight placement stays locked")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("18.5 mm left" in geo, "the external-corner overlay stays")
check('version = "0.1.267"' in pack, "the zip is version 0.1.226")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
