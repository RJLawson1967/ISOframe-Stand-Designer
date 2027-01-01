#!/usr/bin/env python3
"""v0.1.243 FlexiLink brightness, one-picture rotate, shelf place and beam length."""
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
shelf = (BASE / "products/fabric/shelf.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
main = (BASE / "main.rb").read_text()
geometry = (BASE / "products/lumen/geometry.rb").read_text()
chains = (BASE / "products/lumen/chains.rb").read_text()

check("EXTENSION_VERSION = '0.1.281'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0281" in dialog, "dialog key keeps v0201")
check('version = "0.1.281"' in pack, "the zip is version 0.1.243")

check("::ISOframe::StandDesigner::Constants::KEY_RANGE" in shelf,
      "placing a shelf writes the plugin range key")
check("\n                Constants::KEY_RANGE => Fabric::PRODUCT_ID" not in shelf,
      "shelf placement does not look up the fabric constants for KEY_RANGE")
check("def beam_length_mm" in shelf and "width.to_f - Constants::POST_MM" in shelf,
      "beam length is the bay width minus 37 mm")
check("def beam_shift_mm" in shelf, "beams stay centred on the bay")

check("def match_module_sheet!" in ripple and "match_module_sheet!(defn)" in ripple,
      "FlexiLink sheets use the rigid module material and soften")
check("ISOframe Ripple Module Graphic" in ripple.split("def paint_sheet!")[1].split("def match_module_sheet!")[0],
      "FlexiLink paint uses the module graphic material")
check("soften_longitudinal_seams!" in ripple.split("def match_module_sheet!")[1].split("def resize_link!")[0],
      "FlexiLink edges use the Wave slab seam finish")
check("def restore_link_art!" in ripple and "restore_link_art!(link)" in ripple,
      "FlexiLink artwork is still restored after a flex")

check("def repeated_picture?" in rotate and "def assign_wave_samples!" in rotate,
      "rotate rebuilds one picture when each face shows the whole image")
check("unless repeated_picture?(painted)" in rotate,
      "a full-image read on every face is not rotated as separate pictures")

check("def reapply_join_artwork!" in geometry and "reapply_join_artwork!" in chains,
      "Lumen artwork after a join change stays as confirmed")
check("mat.color" not in wave_bridge, "the artwork wave_bridge leaves the material colour alone after the texture loads")
check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
