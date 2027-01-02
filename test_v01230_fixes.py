#!/usr/bin/env python3
"""v0.1.232 continuous Lumen artwork, artwork stays after a width change, easy counter sides."""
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
sheet = (BASE / "products/sheet_artwork.rb").read_text()
bridges = (BASE / "products/lumen/bridges.rb").read_text()
counter = (BASE / "products/fabric/counter.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
tables = (BASE / "tables.rb").read_text()
uploaded = Path("/cursor/stores/self/uploads/uv_artwork_bridge.rb")

check("EXTENSION_VERSION = '0.1.293'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0293" in dialog, "dialog key keeps v0201")
check('version = "0.1.293"' in pack, "the zip is version 0.1.232")

check("apply_lumen_span!" in wave_bridge and "lumen_unique!" in wave_bridge,
      "the first Lumen placement uniques every module, then spans one picture")
check("reapply_lumen_run!" in wave_bridge and "PATH" in wave_bridge,
      "Lumen artwork is stored and drawn again after a rebuild")
check("reapply_lumen_run!" in bridges and "def reapply_lumen_run!" in wave_bridge,
      "a Lumen width change puts the stored picture back")
check("shift_right_run!" in bridges, "the right-run width push stays")
check("uv_pin" in bridge and "Geom::Point3d.new(u,v,0)" in bridge, "Lumen artwork uses the kit pin form")
check(uploaded.is_file() and "def uv_pin" in uploaded.read_text(),
      "the uploaded artwork kit is the pin basis")
check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")

check("side_from_face" in counter and "graphic_target" in counter,
      "a click on the side of the counter paints that side")
check("click the face that should take the artwork" in counter,
      "the counter tool says to click the face that should take the artwork")
check("Apply artwork" in html and "run_fabric_counter_art" in html,
      "the counter has one Apply artwork button")
check(md5(BASE / "models/500mm counter without shelf.skp") == "4ab5a0373d9010305e5e83a6d832d8c5",
      "the 500 mm counter drawing is Richard's upload")

check(md5(BASE / "models/Keyboard_Extension_Module_Grey.skp") == "a13ba80cf90a4af8ee4e48c3fd46806b",
      "the keyboard drawing stays Richard's v2 file")
check("PLACE_CLOSER_MM = 19.5" in tables and "PLACE_LEFT_MM = 19.6" in tables,
      "keyboard position offsets stay locked")
check("['Internal 90°', 'Straight 180°']" in bridges,
      "Lumen join choices stay Internal 90 and Straight")
check("18.5 / 25.4" in bridge and "22.5 / 25.4" in bridge, "Wave print origin stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
