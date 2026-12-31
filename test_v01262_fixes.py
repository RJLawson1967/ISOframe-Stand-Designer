#!/usr/bin/env python3
"""v0.1.263 FlexiLink drawing, Super Maxi brace, group height, panel order, ceiling rotate."""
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
frame = (BASE / "products/fabric/frame_size.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
constraints = (BASE / "constraints.rb").read_text()
models = BASE / "models"

check("EXTENSION_VERSION = '0.1.276'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0276" in dialog, "dialog key keeps v0201")
check('version = "0.1.276"' in pack, "the zip is version 0.1.263")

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
      "the FlexiLink drawing is Richard's Wave-style file")
check("ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp" in pack,
      "the zip ships the FlexiLink drawing")

rebuild = ripple.split("def rebuild_link!")[1].split("def flex_link_slab!")[0]
check("copy_flexilink_drawing!" in rebuild and "flex_link_slab!" in ripple.split("def rebuild_link!")[1].split("def copy_flexilink_drawing!")[0],
      "FlexiLink uses the supplied drawing and still flexes")
check("LINK_SKP = 'ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp'" in ripple,
      "the FlexiLink drawing name is the supplied file")
check("rename_flexilink_tree!" in ripple and "hold_flexilink_names!" in ripple,
      "the FlexiLink drawing cannot reuse the module Wave starter")
check("scale_link_graphic_height!(copy, height_mm) unless seat" in ripple,
      "a 2000 mm FlexiLink is scaled once")
check("seat_link_graphic!" in ripple and "link_graphic_path" in ripple,
      "a bent FlexiLink keeps both joins")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry,
      "Wave bend rules stay")

check("def fit_upper_braces!" in drawing and "fit_upper_braces!(door, choice[:height])" in drawing,
      "Super Maxi storage puts the door-header brace back")
check("brace_z_list" in drawing.split("def fit_upper_braces!")[1].split("def apply_door_height!")[0],
      "the storage header brace follows the fabric brace heights")

check("OUTLINE_PROUD_MM = 1.0" in drawing and "def show_outline!" in drawing,
      "door and header outline lines stay 1 mm off the face")
check("add_outline_rect!" in drawing and "DOOR_TOP_MM" in drawing,
      "the door rectangle and the header rectangle stay drawn")
check("show_outline!" in constraints and "show_outline!" in sheet,
      "door and header lines stay visible after soften and artwork")

check("def prompt_group_height!" in frame and "apply_height_only!" in frame,
      "walls and a storage room change height together")
group = frame.split("def prompt_group_height!")[1].split("def apply_group_height!")[0]
check("Window" not in group and "Width" not in group,
      "the group height prompt asks only for height")

check("def rotate_ceiling!" in rotate and "ceiling_paint_groups" in rotate,
      "ceiling panel, front, and rear rotate as separate pictures")
check("face.normal.z.to_f.abs > 0.55" in rotate,
      "an upright ceiling face keeps V up the face")

fabric = html.split('id="panel-fabric"')[1].split('id="panel-lumen"')[0]
check(">Place fabric frame</button>" in fabric, "Place fabric wall is Place fabric frame")
check(fabric.index("Place fabric frame") < fabric.index("Left-hand return")
      < fabric.index("Right-hand return") < fabric.index("Left and right hand return")
      < fabric.index("Place fixed frame module")
      < fabric.index("Join…") < fabric.index("Height / Width…")
      < fabric.index("Left-hand storage room") < fabric.index("Floating shelf")
      < fabric.index("Floodlight") < fabric.index("Mid Single")
      < fabric.index("Apply artwork") < fabric.index("Clear artwork")
      < fabric.index("Rotate artwork") < fabric.index(">Apply rear artwork</button>")
      < fabric.index("Rear Graphic"),
      "returns stay in order, Join sits under the wall buttons, and Rear Graphic sits with Rear artwork")
check("<h2>Counters</h2>" in fabric, "Counter is renamed Counters")
check("Place fabric frame" in menu and "Left-hand return" in menu and "<h2>Counters</h2>" not in menu,
      "the Fabric menu uses the new starter and return names")
check("add_submenu('Counters')" in menu, "the Fabric menu names Counters")

check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check("paint_drawing_roll!" in sheet and "def paint_ceiling!" in sheet,
      "locked storage and ceiling artwork stay")
check("apply_ripple_artwork!(doubles, path, :front)" in ripple,
      "locked double-sided Ripple artwork stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
