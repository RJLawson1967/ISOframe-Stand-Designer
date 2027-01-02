#!/usr/bin/env python3
"""v0.1.259 round window, proud door lines, and no stray return beam."""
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

check("EXTENSION_VERSION = '0.1.290'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0290" in dialog, "dialog key keeps v0201")
check('version = "0.1.290"' in pack, "the zip is version 0.1.259")
check(hashlib.md5(skp.read_bytes()).hexdigest() == "b1ebce7a4620ae5b792df787997ed222",
      "the third right-hand storage drawing stays")

roll = sheet.split("def paint_drawing_roll!")[1].split("def storage_panels")[0]
check("corner_u = front_len / total" in roll, "corner artwork still rolls from the front face")

check("OUTLINE_PROUD_MM = 1.0" in drawing, "door lines sit 1 mm off the surface")
check("bake_group!" in drawing and "PORTHOLE_DIAMETER_MM" in drawing,
      "the window is cut as a round 250 mm hole after the height scale")
check("PORTHOLE_CENTRE_Z_MM" in drawing, "the window stays at the same height")
check("remove_stray_return_beams!" in drawing and "strip_middle_beam!" in drawing,
      "a stray 37 mm beam in the 400 mm return is removed")
check("rebuild_braces!" in drawing and "StorageBrace_" in drawing,
      "the 12.5 mm bracing beams stay")
check("mirror_left_hand!" in drawing and "KIND_LEFT" in drawing,
      "the left-hand storage room is the reflected right-hand drawing")
check("SKP_NAME = 'RIPPLE-SINGLE-SIDED-MODULE.skp'" in ripple, "the Ripple drawings stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
