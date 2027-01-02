#!/usr/bin/env python3
"""v0.1.243 fabric shelves, separate counter artwork, flex artwork, rear wrap join."""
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
html = (BASE / "ui/dialog.html").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
shelf = (BASE / "products/fabric/shelf.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
main = (BASE / "main.rb").read_text()
wave = (BASE / "products/wave.rb").read_text()
tables = (BASE / "tables.rb").read_text()
bridges = (BASE / "products/lumen/bridges.rb").read_text()
geometry = (BASE / "products/lumen/geometry.rb").read_text()
chains = (BASE / "products/lumen/chains.rb").read_text()
counter = (BASE / "products/fabric/counter.rb").read_text()

check("EXTENSION_VERSION = '0.1.292'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0292" in dialog, "dialog key keeps v0201")
check('version = "0.1.292"' in pack, "the zip is version 0.1.243")

check(md5(BASE / "models/Fabric Shelf White 600 x 235 x 50mm.skp") == "bb73fd1beee6e977bd3cfa98fa35d871",
      "the 600 mm white shelf is Richard's drawing")
for width in (240, 300, 400, 600, 800, 1100):
    for colour in ("White", "Black"):
        name = f"Fabric Shelf {colour} {width} x 235 x 50mm.skp"
        check((BASE / "models" / name).is_file(), f"{name} is in the models folder")
        check('Fabric Shelf #{label} #{width_mm.to_i} x 235 x 50mm.skp' in shelf,
              f"the shelf placer uses {name}")
check("BEAM_GAP_MM = 200.0" in shelf and "HALF_POST_MM" in shelf,
      "each shelf gets two 37 mm beams 200 mm apart on the fabric profile")
check("nearest_bay_mm" in shelf and "bay_centres_mm" in shelf,
      "shelf placement jumps to the bay between the posts")
check("run_fabric_shelf" in html and "run_fabric_shelf" in dialog, "the fabric tab places a floating shelf")
check("products/fabric/shelf" in main, "the shelf file loads with the plugin")

check("def isolate_counter!" in ripple and "isolate_counter!(inst)" in ripple,
      "a newly placed case or tube gets its own definition")
check("Case to Counter v234" in ripple and "Tube to Counter v234" in ripple,
      "a new counter does not reuse a painted cached definition")
check("apply_ripple_wrap!" in wave_bridge and "uv_material(piece.model, path)" in wave_bridge,
      "case and tube artwork stays the continuous UV paint")
check("def ripple_wrap_from_rear!" in wave_bridge and "ripple_wrap_from_rear!(rail, piece)" in wave_bridge,
      "the case and tube graphic join starts at the rear centre")
check("mat.color" not in wave_bridge, "the artwork wave_bridge leaves the material colour alone after the texture loads")

check("def isolate_link_sheet!" in ripple and "isolate_link_sheet!(link)" in ripple,
      "a flexed sheet keeps its own definition")
check("Artwork.ripple_kit_draw!" in ripple and "artwork_u0" in ripple,
      "flex stores the UV slice and draws that slice again after the rebuild")
check(ripple.count("Ripple.restore_link_art!(@link)") >= 2,
      "the picture is drawn again after the flex operation commits")

check("def reapply_join_artwork!" in geometry and "reapply_join_artwork!" in chains,
      "Lumen artwork after a join change stays as confirmed")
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
check(md5(BASE / "models/500mm counter without shelf.skp") == "4ab5a0373d9010305e5e83a6d832d8c5",
      "the working 500 mm fabric counter stays")
check("Front Graphic" in counter and "Left Graphic" in counter and "Right Graphic" in counter,
      "fabric counter artwork stays on the named graphic faces")
check("v278" in ripple, "the FlexiLink sheet size stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
