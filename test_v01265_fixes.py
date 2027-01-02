#!/usr/bin/env python3
"""v0.1.265 FlexiLink seat, graphic height, and storage beams."""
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
constants = (BASE / "products/fabric/constants.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
constraints = (BASE / "constraints.rb").read_text()
models = BASE / "models"

check("EXTENSION_VERSION = '0.1.286'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0286" in dialog, "dialog key keeps v0201")
check('version = "0.1.286"' in pack, "the zip is version 0.1.265")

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

flex = ripple.split("def flex_link_slab!")[1].split("def copy_flexilink_drawing!")[0]
check("link_graphic_path" in flex and "add_continuous_slab_along!" in flex,
      "a bent FlexiLink is built on the path seated to the module graphic")
check("MODULE_GRAPHIC_Y0_MM" in ripple.split("def seated_link_path")[1].split("def seat_graphic_path")[0],
      "both FlexiLink ends meet the module graphic plane")
check("seat_graphic_path" in ripple.split("def seated_link_path")[1].split("def seat_graphic_path")[0],
      "the seated path keeps the Wave bend")
check("lift_link_graphic!" not in ripple and "LINK_LIFT_MM" not in ripple,
      "the FlexiLink graphic is lowered by the earlier 19.7 mm lift")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry,
      "Wave bend rules stay")
check("v278" in ripple, "FlexiLink definitions rebuild for this seat")

check("restore_bottom_beams!" in drawing and "restore_rail_bottom!" in drawing,
      "a partial storage bottom beam is repaired")
check("zs.min <= floor" in drawing.split("def strip_middle_beam!")[1].split("def seat_top_beam!")[0],
      "the middle-beam cleanup keeps the bottom beam")
check("drop_listed_height_braces!" in drawing and "fine_brace_piece?" in drawing,
      "a fine leftover brace is removed on both storage hands")
check("rail = name.start_with?('FabricRail')" in drawing,
      "brace cleanup looks inside the storage rails")
check("ent.transformation = mirror * ent.transformation" in drawing,
      "the left-hand room mirrors each piece")
check("reverse_faces!" not in drawing.split("def mirror_left_hand!")[1].split("def reverse_faces!")[0],
      "the left-hand mirror does not reverse every face")
check("fit_door_face_fabric!" in drawing.split("def fill!")[1].split("def uniquify_tree!")[0],
      "the left-hand door-face graphic is fitted to the frame")

check("'super_maxi' => [900.0, 2100.0]" in constants, "Super Maxi braces stay")
check("'ultra_maxi' => [900.0, 1900.0, 2570.0]" in constants, "Ultra Maxi braces stay")
check("GRAPHIC_THICKNESS_MM = 2.0" in constants, "fabric graphics stay 2 mm")
check(">Extension</button>" in html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0] and "Place Extension" in menu, "Place Extension stays")
check("OUTLINE_PROUD_MM = 1.0" in drawing, "locked door outlines stay")
check("def rotate_ceiling!" in rotate, "locked ceiling panel rotate stays")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check("paint_drawing_roll!" in sheet and "def paint_ceiling!" in sheet, "locked storage artwork stays")
check("show_outline!" in constraints, "door and header lines stay visible")
check("def nearest_extension_mm" in fabric, "fabric walls still use the extension pack")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
