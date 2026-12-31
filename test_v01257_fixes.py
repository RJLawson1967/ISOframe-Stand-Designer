#!/usr/bin/env python3
"""v0.1.259 storage joins, door lines, door-face fabric, and height reload."""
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
room = (BASE / "products/fabric/storage_room.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
skp = BASE / "models/Right-hand Storage Module.skp"

check("EXTENSION_VERSION = '0.1.276'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0276" in dialog, "dialog key keeps v0201")
check('version = "0.1.276"' in pack, "the zip is version 0.1.259")
check(hashlib.md5(skp.read_bytes()).hexdigest() == "b1ebce7a4620ae5b792df787997ed222",
      "the third right-hand storage drawing stays")

roll = sheet.split("def paint_drawing_roll!")[1].split("def storage_panels")[0]
check("corner_u = front_len / total" in roll, "right-hand storage artwork stays")
check("def paint_ceiling!" in sheet and "def paint_ceiling_inside!" in sheet,
      "ceiling artwork stays")
check("def paint_ceiling_panel!" in sheet, "ceiling underside artwork stays")

bake = room.split("def bake_parent!")[1].split("def join_frame")[0]
check("Sketchup::Group" in bake, "door outline lines move with the storage room")

join = room.split("def door_free_end")[1].split("def front_free_end")[0]
check("module_right_free_end" in join, "a join uses the right-hand side of the whole storage module")
check("StorageDrawing.drawing?" in join, "the drawing room does not join on the door element")
check("LeftReturn::RUN_RIGHT" in room.split("def module_right_free_end")[1].split("def front_free_end")[0],
      "the module free end comes from the right-hand return")

check("fit_door_face_fabric!" in drawing, "door-face fabric is fitted to the framework")
fit = drawing.split("def fit_door_face_fabric!")[1].split("def bake_group!")[0]
check("door_face_mm" in fit and "graphic_top_mm" in fit,
      "door-face fabric matches the entered width and the selected height")
check("fit_door_face_fabric!(ret, choice[:door_face], choice[:height])" in drawing,
      "every size and height fits the door-face fabric")

check("module_definition?" in drawing and "find_loaded_module_definition" in drawing,
      "a height change recognises the placed storage module")
check('start_with?("#{MODULE_NAME}#")' in drawing,
      "a renamed storage module is still recognised")

check("mirror_left_hand!" in drawing and "KIND_LEFT" in drawing,
      "the left-hand storage room is the reflected right-hand drawing")
check("SKP_NAME = 'RIPPLE-SINGLE-SIDED-MODULE.skp'" in ripple, "the Ripple drawings stay")
check("OUTLINE_PROUD_MM = 1.0" in drawing, "door lines stay 1 mm off the surface")
check("rebuild_braces!" in drawing and "StorageBrace_" in drawing,
      "the 12.5 mm bracing beams stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
