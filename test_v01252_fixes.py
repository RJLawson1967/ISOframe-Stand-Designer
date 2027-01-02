#!/usr/bin/env python3
"""v0.1.252 right-hand storage room from Richard's third drawing."""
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
storage = (BASE / "products/fabric/storage_room.rb").read_text()
drawing = (BASE / "products/fabric/storage_drawing.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
main = (BASE / "main.rb").read_text()
skp = BASE / "models/Right-hand Storage Module.skp"

check("EXTENSION_VERSION = '0.1.286'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0286" in dialog, "dialog key keeps v0201")
check('version = "0.1.286"' in pack, "the zip is version 0.1.252")
check("products/fabric/storage_drawing" in main, "the drawing placer is loaded")

check(skp.is_file(), "the third right-hand storage drawing is in models")
digest = hashlib.md5(skp.read_bytes()).hexdigest()
check(digest == "b1ebce7a4620ae5b792df787997ed222", "the shipped drawing is Right-hand Storage Module (3)")
check(digest != "0af2dcfc19dd68316d413d821fcede19", "the first drawing and drawing (2) are not shipped")

check("StorageDrawing.start!" in storage, "the right-hand room is placed from the drawing")
check("KIND_LEFT" in storage and "prompt_hinge!" in storage, "the left-hand storage room is not rebuilt from a drawing")
check("MODULE_NAME = 'Right-hand Storage Module'" in drawing, "the placer reads the module in the third drawing")
check("Hinge left|Hinge right" in drawing and "No window|Window" in drawing, "placement asks hinge and door window")
check("Front width (mm)" in drawing and "Door face (mm)" in drawing, "placement asks both return sides")
check("HEIGHT_CHOICES" in drawing, "placement asks Midi, Maxi, Super Maxi, and Ultra Maxi")
check("DOOR_MM = 1000.0" in drawing and "DOOR_FACE_MM = 1400.0" in drawing, "standard door face is 1400 mm and the door stays 1000 mm")
check("gap = door_face_mm.to_f - DOOR_MM" in drawing, "only the gap between the corner and the door grows")
check("DOOR_TOP_MM = 2000.0" in drawing and "door line stays at 2000" in drawing, "the door stays 2000 mm and the door line stays")
check("prompt_selected!" in drawing, "height stays adjustable after placement")

roll = sheet.split("def paint_drawing_roll!")[1].split("def storage_panels")[0]
check("paint_drawing_storage!" in sheet, "artwork on the drawing room uses the corner roll")
check("corner_u = front_len / total" in roll, "the picture rolls from the front face onto the door face")
check("paint_storage_print!(front, mat, front_axis, front_corner, false, 0.0, corner_u" in roll,
      "the front face takes the first part of the picture")
check("paint_storage_print!(side, mat, side_axis, side_corner, true, corner_u, 1.0" in roll,
      "the door face continues that same picture")
check("GROUP_GRAPHIC_RETURN_RIGHT" in sheet.split("def paint_drawing_storage!")[1].split("def paint_drawing_roll!")[0],
      "artwork paints the front face and the return face that holds the door")
check("show_outline!" in sheet, "door lines stay visible after artwork")
check("GROUP_GRAPHIC, :y, 1.0" in sheet.split("def paint_drawing_storage!")[1].split("def paint_drawing_roll!")[0],
      "the door panel is not given its own copy of the picture")

check("SKP_NAME = 'RIPPLE-SINGLE-SIDED-MODULE.skp'" in ripple, "the Ripple drawings stay")
check("RIPPLE-DOUBLE-SIDED-MODULE.skp" in ripple, "the double-sided Ripple drawing stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
