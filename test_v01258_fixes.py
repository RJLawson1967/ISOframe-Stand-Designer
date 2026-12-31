#!/usr/bin/env python3
"""v0.1.259 Wave-style Ripple drawings, FlexiLink flex, and kit artwork."""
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
sheet = (BASE / "products/sheet_artwork.rb").read_text()
models = BASE / "models"

check("EXTENSION_VERSION = '0.1.273'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0273" in dialog, "dialog key keeps v0201")
check('version = "0.1.273"' in pack, "the zip is version 0.1.259")

single = models / "RIPPLE-SINGLE-SIDED-MODULE.skp"
double = models / "RIPPLE-DOUBLE-SIDED-MODULE.skp"
check(md5(single.read_bytes()).hexdigest() == "41aacebb448dc85f86feb68075ffe0c2",
      "the single-sided drawing is Richard's Wave-style file")
check(md5(double.read_bytes()).hexdigest() == "f85afa8ce83d9240992d6424444c6384",
      "the double-sided drawing is Richard's Wave-style file")
check("copy_exported_drawing!" in ripple and "replace_module_graphics!(defn)" not in ripple,
      "the drawings are placed as exported, including GraphicHint")
check("scale_drawing_height!" in ripple and "MINI_DEF_NAME" in ripple and "DOUBLE_MINI_DEF_NAME" in ripple,
      "2.0 m versions are the 2.2 m drawings scaled in height")

rebuild = ripple.split("def rebuild_link!")[1].split("def place_link_drawing!")[0]
check("copy_flexilink_drawing!" in rebuild and "Geometry::GROUP_GRAPHIC" in rebuild,
      "FlexiLink flex rebuilds the module front GraphicHint")
check("Geometry.face_path" in ripple and "flat_segs = 4" in geometry,
      "FlexiLink flex uses the Wave path and the Wave arc")
check("graphic_arc_point" in ripple.split("def sheet_end_local")[1].split("def straight_on_end")[0],
      "FlexiLink joining follows the 800 mm graphic arc")
check("run_flex!" in ripple and "FlexTool" in ripple,
      "only a FlexiLink is flexed")
check("DOUBLE_FLEX_JOIN_MSG" in ripple and "cannot join flexible modules" in ripple,
      "double-sided modules cannot join flexible modules")
check("apply_double_height!" in ripple, "double-sided modules stay rigid and can change height")

check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check("def ripple_kit_strip" in wave_bridge and "graphic_strip(hint" in wave_bridge,
      "Ripple artwork uses the Wave GraphicHint rules")
check("ripple_kit_draw!" in ripple, "FlexiLink artwork is reapplied with the Wave kit after a flex")
check("paint_drawing_roll!" in sheet, "locked storage artwork stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
