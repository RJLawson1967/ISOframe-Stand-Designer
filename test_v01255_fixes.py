#!/usr/bin/env python3
"""v0.1.255 door hinges, extension top beams, window, and height."""
from pathlib import Path
import hashlib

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
drawing = (BASE / "products/fabric/storage_drawing.rb").read_text()
door = (BASE / "products/fabric/universal_door.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
skp = BASE / "models/Right-hand Storage Module.skp"

check("EXTENSION_VERSION = '0.1.270'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0270" in dialog, "dialog key keeps v0201")
check('version = "0.1.270"' in pack, "the zip is version 0.1.255")
check(hashlib.md5(skp.read_bytes()).hexdigest() == "b1ebce7a4620ae5b792df787997ed222",
      "the third right-hand storage drawing stays")

roll = sheet.split("def paint_drawing_roll!")[1].split("def storage_panels")[0]
check("corner_u = front_len / total" in roll, "corner artwork still rolls from the front face")
check("rebuild_braces!" in drawing and "Geometry.brace_z_list" in drawing,
      "the horizontal base braces stay")

hardware = door.split("def add_hardware!")[1].split("def graphic_outer_y")[0]
check("place_hinge!" not in hardware and "place_handle!" in hardware,
      "the door module has no hinges")
check("erase_hinges!" in drawing, "the storage room door has no hinges")

check("def add_extension_top_beams!" in drawing and "StorageReturnTop_" in drawing,
      "each return extension gets a 37 mm top beam")
check("C::POST_MM" in drawing.split("def add_extension_top_beams!")[1].split("def strip_copied_top_beam!")[0],
      "the extension top beam is 37 mm square")

check("seat_top_beam!" in drawing, "the overhead top beam is seated on the module top")
check("bake_group!" in drawing and "cut_window!" in drawing, "the window is cut after the height change")
check("def apply_door_height!" in drawing and "stretch_to_top!" in drawing,
      "the overhead panel follows a reduced storage height")
check("DOOR_TOP_MM" in drawing or "2000" in drawing, "the door stays 2000 mm")
check("SKP_NAME = 'RIPPLE-SINGLE-SIDED-MODULE.skp'" in ripple, "the Ripple drawings stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
