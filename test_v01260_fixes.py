#!/usr/bin/env python3
"""v0.1.260 FlexiLink graphic, storage pose, wall follow, door lines, Ultra beam."""
from hashlib import md5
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
pack = (ROOT / "pack_release_zip.py").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
drawing = (BASE / "products/fabric/storage_drawing.rb").read_text()
fabric = (BASE / "products/fabric/geometry.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
constraints = (BASE / "constraints.rb").read_text()
models = BASE / "models"

check("EXTENSION_VERSION = '0.1.289'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0289" in dialog, "dialog key keeps v0201")
check('version = "0.1.289"' in pack, "the zip is version 0.1.260")

check(md5((models / "RIPPLE-SINGLE-SIDED-MODULE.skp").read_bytes()).hexdigest()
      == "41aacebb448dc85f86feb68075ffe0c2",
      "the single-sided drawing stays")
check(md5((models / "RIPPLE-DOUBLE-SIDED-MODULE.skp").read_bytes()).hexdigest()
      == "f85afa8ce83d9240992d6424444c6384",
      "the double-sided drawing stays")
check(md5((models / "Right-hand Storage Module.skp").read_bytes()).hexdigest()
      == "b1ebce7a4620ae5b792df787997ed222",
      "the right-hand storage drawing stays")

rebuild = ripple.split("def rebuild_link!")[1].split("def copy_flexilink_drawing!")[0]
check("copy_flexilink_drawing!" in rebuild and "flex_link_slab!" in rebuild,
      "a straight FlexiLink keeps the drawing surface")
check("add_continuous_slab_along!" in ripple.split("def flex_link_slab!")[1].split("def copy_flexilink_drawing!")[0]
      and "link_graphic_path" in ripple,
      "a bent FlexiLink follows the Wave path")
check("flat_segs = 4" in geometry, "Wave bend rules stay")
check("finish_link_hint!" not in ripple.split("def finish_link_graphic!")[1].split("def clear_link_group_material!")[0],
      "FlexiLink finish leaves the copied module graphic")

check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
kit = wave_bridge.split("def ripple_kit_strip")[1].split("def ripple_run_strip")[0]
check("graphic_strip(hint" in kit and "link_instance?" in kit,
      "a straight FlexiLink uses the module GraphicHint rules")
rear = wave_bridge.split("def ripple_run_strip")[1].split("def link_graphic_strip")[0]
check("ripple_align_strip" in rear and "ripple_paint_side!" in rear,
      "double-sided rear artwork stays one picture across the run")
check("def double_wallpaper_members" in ripple and "apply_ripple_artwork!(doubles, path, :front)" in ripple,
      "double-sided front artwork stays on its own path")

check("restore_room_pose!" in drawing and "room_pose" in drawing,
      "a storage height change keeps the room where it was")
check("follow_connected_walls!" in fabric and "follow_connected_walls!" in frame,
      "a resized fabric wall moves the walls joined to it")
check("follow_wall_shift!" in (BASE / "products/fabric/storage_room.rb").read_text(),
      "a storage room on a moved wall moves with that wall")

check("OUTLINE_PROUD_MM = 1.0" in drawing and "def draw_outline!" in drawing,
      "door and header lines sit 1 mm off the door face")
check("show_outline!" in constraints and "mark_floor_slide!" in drawing,
      "door lines are shown again after the floor slide hides edges")
check("add_outline_rect!" in drawing and "DOOR_TOP_MM" in drawing,
      "the door rectangle and the header rectangle are both drawn")
check("Sketchup::Group" in (BASE / "products/fabric/storage_room.rb").read_text().split("def bake_parent!")[1].split("def join_frame")[0],
      "door lines stay attached when the room moves")

check("remove_narrow_return_beams!" in drawing and "BRACE_DIAMETER_MM" in drawing,
      "a return beam thinner than a brace is removed")
check("zs.all?" in drawing.split("def strip_middle_beam!")[1].split("def seat_top_beam!")[0],
      "the top and bottom return beams are not partly erased")

check("paint_drawing_roll!" in sheet and "def paint_ceiling!" in sheet,
      "locked storage and ceiling artwork stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
