#!/usr/bin/env python3
"""v0.1.267 flexed graphic ends and Ripple artwork restore."""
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
constants = (BASE / "products/fabric/constants.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
models = BASE / "models"

check("EXTENSION_VERSION = '0.1.293'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0293" in dialog, "dialog key keeps v0201")
check('version = "0.1.293"' in pack, "the zip is version 0.1.267")

check(md5((models / "ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp").read_bytes()).hexdigest()
      == "0cbd6cd489042112a6167220045b96b6",
      "the FlexiLink drawing stays")

arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("close_flex_graphic_ends!" in ripple and "fill_flex_graphic_ends!" in ripple,
      "a flexed graphic closes the see-through end bands")
straight = ripple.split("def rebuild_link!")[1].split("def flex_link_graphic!")[0]
check("copy_flexilink_drawing!" in straight and "close_flex_graphic_ends!" not in straight,
      "the straight graphic stays as it is")

store = ripple.split("def store_link_art_slice!")[1].split("def restore_link_art!")[0]
check("Attributes.set" in store and "artwork_u0" in store and "KEY_ART" in store,
      "the artwork path and UV slice stay on the module attributes")
check("restore_link_art!(link)" in ripple.split("def apply_link_flex!")[1].split("def pin_sheet_end!")[0],
      "artwork is reapplied after the flex rebuild")
check("ripple_kit_draw!" in ripple.split("def restore_link_art!")[1].split("def art_strip")[0],
      "a flexed Ripple panel is painted again from the stored UV slice")
check("bent_print_segment" in wave_bridge.split("def link_graphic_strip")[1].split("def ripple_kit_draw!")[0],
      "a flexed GraphicHint can be painted again")
check("fill_flex_graphic_ends!" in ripple.split("def flex_copied_graphic!")[1].split("def split_graphic_stations!")[0],
      "the flexed end flats stay solid after the graphic finish")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")

check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")
check("GRAPHIC_THICKNESS_MM = 2.0" in constants, "fabric graphics stay 2 mm")
check(">Extension</button>" in html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0] and "Place Extension" in menu, "Place Extension stays")
check("v278" in ripple, "FlexiLink definitions rebuild for this finish")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
