#!/usr/bin/env python3
"""v0.1.232 Lumen and Ripple artwork stay full colour, the same as Wave."""
from pathlib import Path
import hashlib

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "isoframe_stand_designer"
fails = []


def check(cond, msg):
    if cond:
        print(f"ok   {msg}")
    else:
        print(f"FAIL {msg}")
        fails.append(msg)


def md5(path):
    return hashlib.md5(path.read_bytes()).hexdigest()


reg = (ROOT / "isoframe_stand_designer.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
lumen = (BASE / "products/lumen.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
bridges = (BASE / "products/lumen/bridges.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
wave = (BASE / "products/wave.rb").read_text()
tables = (BASE / "tables.rb").read_text()
main = (BASE / "main.rb").read_text()

check("EXTENSION_VERSION = '0.1.283'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0283" in dialog, "dialog key keeps v0201")
check('version = "0.1.283"' in pack, "the zip is version 0.1.232")

check("uv_colour_material" not in wave_bridge, "Lumen and Ripple no longer paint the textured material white")
check("mat.color" not in wave_bridge, "the artwork wave_bridge leaves the material colour alone after the texture loads")
check(wave_bridge.count("mat = uv_material(ordered.first.model, path)") == 2,
      "Lumen and Ripple load the picture the same way Wave does")
check("uv_span(mods,uv_material(model,image_path),image_path" in wave_bridge,
      "Wave artwork still uses the kit span")
check("def apply_lumen_span!" in wave_bridge and "def apply_ripple_span!" in wave_bridge,
      "the continuous UV placement stays")
check("def lumen_picture_order" in wave_bridge and "last < first ? ordered.reverse : ordered" in wave_bridge,
      "joined Lumen artwork starts at the viewer-left end")
check("def ripple_kit_strip" in wave_bridge and "graphic_strip(hint" in wave_bridge,
      "Ripple FlexiLink artwork uses the Wave GraphicHint strip")
check("def orient_sheet_faces!" in ripple and "v278" in ripple,
      "a new FlexiLink sheet faces the viewer and is not a cached older sheet")
check("Artwork.apply_lumen_artwork!" in lumen, "Lumen Place artwork stays on the continuous UV path")
check("Artwork.apply_ripple_artwork!" in ripple, "Ripple Place artwork stays on the continuous UV path")

check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")
check("Artwork.prompt_and_add!" in wave, "Wave artwork entry stays")
check("shift_right_run!" in bridges, "the right-run width push stays")
check("['Internal 90°', 'Straight 180°']" in bridges,
      "Lumen join choices stay Internal 90 and Straight")
check(md5(BASE / "models/Keyboard_Extension_Module_Grey.skp") == "a13ba80cf90a4af8ee4e48c3fd46806b",
      "the keyboard drawing stays Richard's v2 file")
check("PLACE_CLOSER_MM = 19.5" in tables and "PLACE_LEFT_MM = 19.6" in tables,
      "keyboard position offsets stay locked")
check("18.5 / 25.4" in bridge and "22.5 / 25.4" in bridge, "Wave print origin stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
