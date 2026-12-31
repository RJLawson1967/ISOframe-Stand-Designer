#!/usr/bin/env python3
"""v0.1.259 Ultra Maxi storage, FlexiLink plane, and rear Ripple artwork."""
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
sheet = (BASE / "products/sheet_artwork.rb").read_text()
models = BASE / "models"

check("EXTENSION_VERSION = '0.1.275'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0275" in dialog, "dialog key keeps v0201")
check('version = "0.1.275"' in pack, "the zip is version 0.1.259")

check(md5((models / "RIPPLE-SINGLE-SIDED-MODULE.skp").read_bytes()).hexdigest()
      == "41aacebb448dc85f86feb68075ffe0c2",
      "the single-sided drawing stays")
check(md5((models / "RIPPLE-DOUBLE-SIDED-MODULE.skp").read_bytes()).hexdigest()
      == "f85afa8ce83d9240992d6424444c6384",
      "the double-sided drawing stays")
check(md5((models / "Right-hand Storage Module.skp").read_bytes()).hexdigest()
      == "b1ebce7a4620ae5b792df787997ed222",
      "the right-hand storage drawing stays")

check("remove_thin_poles!" in drawing and "fill_room!" in drawing,
      "Ultra Maxi drops thin poles and retries a height change")
check("BRACE_DIAMETER_MM" in (BASE / "products/fabric/constants.rb").read_text(),
      "storage braces stay 12.5 mm")
check("paint_drawing_roll!" in sheet and "def paint_ceiling!" in sheet,
      "locked storage and ceiling artwork stay")

rebuild = ripple.split("def rebuild_link!")[1].split("def place_link_drawing!")[0]
check("copy_flexilink_drawing!" in rebuild and "flex_link_slab!" in rebuild,
      "a straight FlexiLink keeps the drawing and a bent FlexiLink flexes")
check("MODULE_GRAPHIC_Y0_MM = 186.462" in ripple and "MODULE_GRAPHIC_Z0_MM = 29.69" in ripple,
      "FlexiLink uses the module graphic plane and bottom")
path = ripple.split("def link_graphic_path")[1].split("def module_graphic_z_mm")[0]
check("sheet_end_local" in path and "flat_segs" not in path,
      "FlexiLink sheet meets the modules with no 18.5 mm end flats")
check("flat_segs = 4" in geometry, "Wave bend rules stay")

check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check("link_graphic_strip" in wave_bridge and "graphic_strip(hint" in wave_bridge,
      "FlexiLink artwork uses the module GraphicHint rules")
check("ripple_run_strip" in wave_bridge and "ripple_align_strip" in wave_bridge,
      "rear artwork is one picture across the joined modules")
check("apply_ripple_span!" in wave_bridge and "side.to_s == 'rear'" in wave_bridge,
      "rear artwork uses the same span as the front")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
