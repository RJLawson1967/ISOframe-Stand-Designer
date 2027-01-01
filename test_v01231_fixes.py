#!/usr/bin/env python3
"""v0.1.232 Lumen and Ripple artwork use the Wave continuous UV method."""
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
uploaded = Path("/cursor/stores/self/uploads/uv_artwork_bridge.rb")
uploaded_main = Path("/cursor/stores/self/uploads/main.rb")

check("EXTENSION_VERSION = '0.1.282'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0282" in dialog, "dialog key keeps v0201")
check('version = "0.1.282"' in pack, "the zip is version 0.1.232")

check(uploaded.is_file() and "def uv_pin" in uploaded.read_text() and "def uv_span" in uploaded.read_text(),
      "the uploaded kit is the continuous UV basis")
check(uploaded_main.is_file() and uploaded_main.read_text().strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the uploaded kit main.rb stays the 57-byte loader")
check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check("def apply_to_wall!" in wave_bridge and "uv_span(mods,uv_material(model,image_path),image_path" in wave_bridge,
      "Wave artwork still uses the kit span")
check("18.5 / 25.4" in bridge and "22.5 / 25.4" in bridge, "Wave print origin stays")

check("Artwork.apply_lumen_artwork!" in lumen, "Lumen Place artwork uses the continuous UV method")
check("SheetArtwork.prompt!(:lumen" not in lumen, "Lumen does not keep the separate sheet paint path")
check("def apply_lumen_span!" in wave_bridge and "mat = uv_material(ordered.first.model, path)" in wave_bridge,
      "Lumen uses one full-colour UV material")
check("uv_colour_material" not in wave_bridge, "Lumen and Ripple do not colourise the textured material")
check("crop_rep_for_bay" not in wave_bridge, "the continuous UV path does not crop the picture")
check("set_texture_size!" not in wave_bridge, "the continuous UV path does not resize the texture")
check("reapply_lumen_run!" in bridges and "def reapply_lumen_run!" in wave_bridge,
      "a Lumen width change puts the stored picture back")
check("shift_right_run!" in bridges, "the right-run width push stays")

check("Artwork.apply_ripple_artwork!" in ripple, "Ripple Place artwork uses the continuous UV method")
check("crop_rep_for_bay" not in ripple.split("def apply_continuous!")[1].split("def ripple_slice_material!")[0],
      "live Ripple artwork does not crop the picture")
check("def apply_ripple_span!" in wave_bridge and "ripple_chain_order" in wave_bridge,
      "Ripple spans one picture across the modules and flex sheets")
check("def reapply_ripple_run!" in wave_bridge, "a flexed Ripple sheet gets the continuous picture back")
check("restore_link_art!(link)" in ripple and "Artwork.ripple_kit_draw!" in ripple,
      "flexing a Ripple sheet restores the continuous picture")

check("Artwork.prompt_and_add!" in wave, "Wave artwork entry stays")
check(md5(BASE / "models/Keyboard_Extension_Module_Grey.skp") == "a13ba80cf90a4af8ee4e48c3fd46806b",
      "the keyboard drawing stays Richard's v2 file")
check("PLACE_CLOSER_MM = 19.5" in tables and "PLACE_LEFT_MM = 19.6" in tables,
      "keyboard position offsets stay locked")
check("['Internal 90°', 'Straight 180°']" in bridges,
      "Lumen join choices stay Internal 90 and Straight")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
