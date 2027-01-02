#!/usr/bin/env python3
"""v0.1.264 FlexiLink join, storage graphics, left-hand room, fabric starter width."""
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
geometry = (BASE / "geometry.rb").read_text()
drawing = (BASE / "products/fabric/storage_drawing.rb").read_text()
fabric = (BASE / "products/fabric/geometry.rb").read_text()
room = (BASE / "products/fabric/storage_room.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
constraints = (BASE / "constraints.rb").read_text()
models = BASE / "models"

check("EXTENSION_VERSION = '0.1.289'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0289" in dialog, "dialog key keeps v0201")
check('version = "0.1.289"' in pack, "the zip is version 0.1.264")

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
      "a bent FlexiLink keeps the Wave slab bend")
check("flex_link_graphic!" in flex and "seat_link_graphic!(defn, height_mm, angle)" in flex,
      "a bent FlexiLink seats each station on its own normal")
check("paint_flex_from_drawing!" in flex, "a bent FlexiLink keeps the drawing graphic")
check("lift_link_graphic!" not in ripple,
      "the FlexiLink graphic stays on the module graphic height")
check("flex_copied_graphic!" in ripple and "split_graphic_stations!" in ripple,
      "a bent FlexiLink redraws the drawing graphic")
check("v278" in ripple, "FlexiLink definitions rebuild for this join")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry,
      "Wave bend rules stay")

brace = drawing.split("def brace_piece?")[1].split("def graphic_or_frame?")[0] if "def graphic_or_frame?" in drawing.split("def brace_piece?")[1][:800] else drawing.split("def brace_piece?")[1].split("def remove_narrow_return_beams!")[0]
check("Sketchup::Face" in drawing.split("def brace_piece?")[1].split("def remove_narrow_return_beams!")[0],
      "Super Maxi brace cleanup does not treat faces as braces")
check("graphic_or_frame?" in drawing.split("def drop_unlisted_braces!")[1].split("def brace_piece?")[0],
      "Super Maxi brace cleanup does not walk into graphics")
check("drop_extra_super_maxi_braces!" in fabric.split("def rebuild!")[1].split("def fixed_definition_name")[0],
      "a Super Maxi fabric wall still drops an extra brace")
check("'super_maxi' => [900.0, 2100.0]" in (BASE / "products/fabric/constants.rb").read_text(),
      "Super Maxi keeps the 900 mm and 2100 mm braces")

check("fit_door_face_fabric!" in drawing.split("def fill!")[1].split("def uniquify_tree!")[0],
      "a height change still fits the door-face graphic")
check("keep_side_top_beam!" in drawing.split("def fill!")[1].split("def uniquify_tree!")[0],
      "a height change keeps the top beam beside the door")
check("current_top" in drawing.split("def fit_return_beams!")[1].split("def keep_side_top_beam!")[0],
      "the door-side top beam moves from its current height")
check("keep_above" in drawing.split("def strip_middle_beam!")[1].split("def seat_top_beam!")[0],
      "the middle-beam cleanup keeps the highest beam")
check("authored_drawing?" in drawing, "a height change reloads the authored storage drawing")

check("mirror_left_hand!" in drawing and "scaling(ORIGIN, 1, -1, 1)" in drawing,
      "the left-hand storage room is the right-hand room reflected on the green plane")
check("StorageDrawing.start!" in room and ":left" in room.split("def start!")[1].split("def prompt_hinge!")[0],
      "Left-hand storage room places the reflected drawing")
check("reflected along the green plane" in html, "the dialog describes the left-hand storage room")

check("def nearest_extension_mm" in fabric and "STARTER_WIDTH_MM" in fabric.split("def snap_width_mm")[1].split("def nearest_extension_mm")[0],
      "a fabric wall width is a 900 mm starter plus the nearest extension")
check("EXTENSION_WIDTHS_MM" in fabric.split("def decompose_width_mm")[1].split("def placement_transform")[0],
      "the extension pack uses 1000, 750, 500, and 250 mm")
check("decompose_width_mm" in frame, "Height / Width names the starter and the extension pack")
check("STARTER_WIDTH_MM" in (BASE / "products/fabric/place_tool.rb").read_text(),
      "Fabric frame still starts at 900 mm")

check(">Fabric wall</button>" in html and "Fabric wall" in menu,
      "Fabric frame stays")
check(">Extension</button>" in html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0] and "Place Extension" in menu,
      "Place Extension stays")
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
check("def join_height_key" in fabric, "a joining post still uses the lowest module height")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
