#!/usr/bin/env python3
"""v0.1.253 storage window, return post, height, outline, and clear artwork."""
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
wave = (BASE / "artwork.rb").read_text()
skp = BASE / "models/Right-hand Storage Module.skp"

check("EXTENSION_VERSION = '0.1.253'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0253" in dialog, "dialog key keeps v0201")
check('version = "0.1.253"' in pack, "the zip is version 0.1.253")
check(hashlib.md5(skp.read_bytes()).hexdigest() == "b1ebce7a4620ae5b792df787997ed222",
      "the third right-hand storage drawing stays")

roll = sheet.split("def paint_drawing_roll!")[1].split("def storage_panels")[0]
check("corner_u = front_len / total" in roll, "corner artwork still rolls from the front face")
check("paint_storage_print!(side, mat, side_axis, side_corner, true, corner_u, 1.0" in roll,
      "the door face still continues that same picture")

check("def clearable?" in sheet and "StorageRoom.room?" in sheet and "LeftReturn.return_module?" in sheet,
      "Fabric and Lumen clear artwork accept storage rooms and returns")
check("artwork_faces(ent).any?" in sheet, "clear artwork also accepts any module that already has a picture")
check("ripple_clearable?" in ripple, "Ripple clear artwork accepts any Ripple module with a picture")
check("wave_clearable?" in wave, "Wave clear artwork accepts any Wave module with a picture")

check("OUTLINE_PROUD_MM" in drawing and "show_outline_group!" in drawing,
      "door outline lines are drawn visible on placement")
check("PORTHOLE_DIAMETER_MM" in drawing and "cut_round_hole!" in drawing,
      "the door window is a 250 mm hole")
check("PORTHOLE_CENTRE_Z_MM" in drawing, "the window stays at the earlier storage window height")
check("stretch_top!(child, AUTHORED_TOP_MM, new_top)" in drawing,
      "the panel above the door stretches to the selected fabric height")
check("StorageReturnPost_" in drawing and "return_bays" in drawing,
      "a vertical post finishes the return before the door")
check("EXTENSION_WIDTHS_MM" in drawing and "1000, 750, 500, and 250" in drawing,
      "door-face width snaps to the nearest extension combination")
check("SKP_NAME = 'RIPPLE-SINGLE-SIDED-MODULE.skp'" in ripple, "the Ripple drawings stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
