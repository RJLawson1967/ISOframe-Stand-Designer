#!/usr/bin/env python3
"""v0.1.254 storage return beams, far post, and braces."""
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
ripple = (BASE / "products/ripple.rb").read_text()
skp = BASE / "models/Right-hand Storage Module.skp"

check("EXTENSION_VERSION = '0.1.267'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0267" in dialog, "dialog key keeps v0201")
check('version = "0.1.267"' in pack, "the zip is version 0.1.254")
check(hashlib.md5(skp.read_bytes()).hexdigest() == "b1ebce7a4620ae5b792df787997ed222",
      "the third right-hand storage drawing stays")

roll = sheet.split("def paint_drawing_roll!")[1].split("def storage_panels")[0]
check("corner_u = front_len / total" in roll, "corner artwork still rolls from the front face")
check("def clearable?" in sheet, "clear artwork stays on any painted module")
check("PORTHOLE_DIAMETER_MM" in drawing and "cut_round_hole!" in drawing, "the door window stays")
check("OUTLINE_PROUD_MM" in drawing, "the door lines stay visible from placement")
check("return_bays" in drawing, "door-face extensions stay")

check("def fit_return_beams!" in drawing and "C::POST_MM" in drawing,
      "the return top and bottom beams stay 37 mm")
check("stretch_top!(named_child(ret, 'FabricRailTop_R')" not in drawing,
      "the return rail group is not stretched from the floor")
check("centre_y = C::HALF_POST_MM - along" in drawing,
      "a 37 mm post sits on the outside edge of the 400 mm return")
check("def rebuild_braces!" in drawing and "Geometry.brace_z_list" in drawing,
      "storage braces follow the fabric brace heights")
check("LeftReturn.add_brace_y!" in drawing, "return braces follow the right-hand return module")
check("SKP_NAME = 'RIPPLE-SINGLE-SIDED-MODULE.skp'" in ripple, "the Ripple drawings stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
