#!/usr/bin/env python3
"""v0.1.263 FlexiLink flex, fabric frame name, storage follow, Super Maxi brace, join height."""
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
html = (BASE / "ui/dialog.html").read_text()
menu = (BASE / "ui/menu.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
drawing = (BASE / "products/fabric/storage_drawing.rb").read_text()
fabric = (BASE / "products/fabric/geometry.rb").read_text()
room = (BASE / "products/fabric/storage_room.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
constraints = (BASE / "constraints.rb").read_text()
models = BASE / "models"

check("EXTENSION_VERSION = '0.1.273'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0273" in dialog, "dialog key keeps v0201")
check('version = "0.1.273"' in pack, "the zip is version 0.1.263")

check(md5((models / "RIPPLE-SINGLE-SIDED-MODULE.skp").read_bytes()).hexdigest()
      == "41aacebb448dc85f86feb68075ffe0c2",
      "the single-sided drawing stays")
check(md5((models / "RIPPLE-DOUBLE-SIDED-MODULE.skp").read_bytes()).hexdigest()
      == "f85afa8ce83d9240992d6424444c6384",
      "the double-sided drawing stays")
check(md5((models / "Right-hand Storage Module.skp").read_bytes()).hexdigest()
      == "b1ebce7a4620ae5b792df787997ed222",
      "the right-hand storage drawing stays")
check(md5((models / "ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp").read_bytes()).hexdigest()
      == "0cbd6cd489042112a6167220045b96b6",
      "the FlexiLink drawing stays")

rebuild = ripple.split("def rebuild_link!")[1].split("def flex_link_slab!")[0]
check("copy_flexilink_drawing!" in rebuild and "flex_link_slab!" in ripple.split("def rebuild_link!")[1].split("def copy_flexilink_drawing!")[0],
      "a straight FlexiLink keeps the drawing and a bent FlexiLink flexes")
flex = ripple.split("def flex_link_slab!")[1].split("def copy_flexilink_drawing!")[0]
check("add_continuous_slab_along!" in flex and "link_graphic_path" in flex,
      "a bent FlexiLink uses the earlier Wave flex")
check("seat_link_graphic!" in flex and "PLAIN_GRAPHIC_RGB" in flex,
      "the bent FlexiLink keeps the plain surface and sits on the module plane")
check("split_graphic_stations!" not in ripple.split("def rebuild_link!")[1].split("def copy_flexilink_drawing!")[0],
      "a bent FlexiLink is not split into station lines")
check("v273" in ripple, "FlexiLink definitions rebuild for this flex")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry,
      "Wave bend rules stay")

check(">Place fabric frame</button>" in html and "Place fabric frame" in menu,
      "Place starter module is renamed Place fabric frame")
check("Place starter module" not in html and "Place starter module" not in menu,
      "the old starter name is gone")

check("def join_member?" in fabric and "StorageRoom.room?" in fabric.split("def join_member?")[1].split("def tip_world_for_end")[0],
      "a storage room is a join partner")
check("def follow_walls_beyond!" in room and "follow_walls_beyond!" in room.split("def follow_wall_resize!")[1],
      "a width change carries the fabric wall on the other side of the storage room")
check("snap_floor_sitting_to_floor!" in room.split("def follow_walls_beyond!")[1].split("def walls_joined_to_room")[0],
      "a joined wall may step off the floorspace and stays on the floor plane")
check("follow_wall_resize!" in frame and "follow_connected_walls!" in frame,
      "a resized fabric wall still moves the storage room")

check("def drop_extra_super_maxi_braces!" in drawing and "drop_extra_super_maxi_braces!" in drawing.split("def fill!")[1].split("def copy_attrs!")[0],
      "Super Maxi storage drops a brace that is not at 900 mm or 2100 mm")
check("drop_extra_super_maxi_braces!" in fabric.split("def rebuild!")[1].split("def fixed_definition_name")[0],
      "a Super Maxi fabric wall drops an extra brace")
check("'super_maxi' => [900.0, 2100.0]" in (BASE / "products/fabric/constants.rb").read_text(),
      "Super Maxi keeps the 900 mm and 2100 mm braces")

check("def join_height_key" in fabric and "join_height_key" in fabric.split("def join_min_height_key")[1].split("def persistent_id_str")[0],
      "a joining post uses the lowest module height")
check("sync_joins_for_wall_height!" in room and "sync_joins_for_wall_height!" in drawing,
      "a storage height change updates the joining posts")
check("post_tip_mm(ha) <= post_tip_mm(hb)" in fabric,
      "Midi to Maxi uses Midi, and Super Maxi to Ultra Maxi uses Super Maxi")

check("OUTLINE_PROUD_MM = 1.0" in drawing and "def show_outline!" in drawing,
      "locked door and header outlines stay")
check("show_outline!" in constraints and "show_outline!" in sheet,
      "door and header lines stay visible")
check("def rotate_ceiling!" in rotate and "ceiling_paint_groups" in rotate,
      "locked ceiling panel rotate stays")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check("paint_drawing_roll!" in sheet and "def paint_ceiling!" in sheet,
      "locked storage and ceiling artwork stay")
check("apply_ripple_artwork!(doubles, path, :front)" in ripple,
      "locked double-sided Ripple artwork stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
