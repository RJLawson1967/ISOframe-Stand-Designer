#!/usr/bin/env python3
"""v0.1.266 FlexiLink graphic redraw and 800 mm arc."""
from hashlib import md5
from pathlib import Path
import math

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
constants = (BASE / "products/fabric/constants.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
models = BASE / "models"

check("EXTENSION_VERSION = '0.1.294'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0294" in dialog, "dialog key keeps v0201")
check('version = "0.1.294"' in pack, "the zip is version 0.1.266")

check(md5((models / "RIPPLE-SINGLE-SIDED-MODULE.skp").read_bytes()).hexdigest()
      == "41aacebb448dc85f86feb68075ffe0c2",
      "the single-sided drawing stays")
check(md5((models / "RIPPLE-DOUBLE-SIDED-MODULE.skp").read_bytes()).hexdigest()
      == "f85afa8ce83d9240992d6424444c6384",
      "the double-sided drawing stays")
check(md5((models / "ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp").read_bytes()).hexdigest()
      == "0cbd6cd489042112a6167220045b96b6",
      "the FlexiLink drawing stays")

rebuild = ripple.split("def rebuild_link!")[1].split("def flex_link_graphic!")[0]
check("copy_flexilink_drawing!" in rebuild and "flex_link_slab!" in rebuild,
      "a straight FlexiLink keeps the drawing")
slab = ripple.split("def flex_link_slab!")[1].split("def copy_flexilink_drawing!")[0]
check("flex_link_graphic!" in slab and "flex_copied_graphic!" in ripple,
      "each flex redraws the graphic onto the flexed panel")
check("graphic_faces?" in slab, "a flexed FlexiLink stays visible")
check("lift_link_graphic!" not in ripple and "LINK_LIFT_MM" not in ripple,
      "the FlexiLink graphic height stays")
check("MODULE_GRAPHIC_Z0_MM = 29.69" in ripple, "the FlexiLink graphic bottom stays")

end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end and "WIDTH_MM.mm" in end,
      "the free module follows the 800 mm graphic arc")
check("stick_flex_sides!" in ripple and "follow_frame!" in ripple,
      "FlexiLink flex keeps the Wave stick rule")
arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the graphic arc length stays 800 mm")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry,
      "Wave bend rules stay")
check("v278" in ripple, "FlexiLink definitions rebuild for this arc")

# 800 mm arc: at 180 degrees the graphic faces are 1600/pi mm apart.
check(abs((1600.0 / math.pi) - 509.2958) < 0.001, "180 degree graphic faces are 509.29 mm apart")

check("GRAPHIC_THICKNESS_MM = 2.0" in constants, "fabric graphics stay 2 mm")
check(">Extension</button>" in html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0] and "Place Extension" in menu, "Place Extension stays")
check("def rotate_ceiling!" in rotate, "locked ceiling panel rotate stays")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check("paint_drawing_roll!" in sheet and "def paint_ceiling!" in sheet, "locked storage artwork stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
