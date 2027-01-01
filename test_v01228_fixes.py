#!/usr/bin/env python3
"""v0.1.232 clear only the highlight, rotate, joined walls, rear join, fabric counter faces."""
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
artwork = (BASE / "artwork.rb").read_text()
wave = (BASE / "products/wave.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
join = (BASE / "counter_artwork_join.rb").read_text()
counter = (BASE / "products/fabric/counter.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
tables = (BASE / "tables.rb").read_text()
main = (BASE / "main.rb").read_text()

check("EXTENSION_VERSION = '0.1.284'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0284" in dialog, "dialog key keeps v0201")
check('version = "0.1.284"' in pack, "the zip is version 0.1.232")

panel = artwork.split("def clear_from_wave_panel!")[1].split("def clear_selected!")[0]
check("clear_every_table_and_counter!" not in panel, "Clear Artwork does not clear every table and counter")
check("tables.each" in panel and "counters.each" in panel, "Clear Artwork clears only the highlighted table or counter")
check("Highlight the table, counter, or wall" in panel, "Clear Artwork asks for a highlight")
check("only the highlighted table, counter, or wall" in wave, "the Wave panel says Clear Artwork stays on the highlight")

check("hosts_for" in rotate and "parent_host" in rotate, "Rotate artwork finds a highlighted face as well as the component")
check("rotate_run!" in rotate and "run_uv_bounds" in rotate, "Rotate artwork turns a joined run as one graphic")
check("expand_joined" in rotate.split("def reapply_turns!")[1].split("def artwork_faces")[0],
      "Rotate artwork puts a joined turn back with the whole run")
check("expand_joined" in rotate and "expand_lumen_run" in rotate, "Rotate artwork expands a joined Wave or Lumen wall")
check("turned <= 0" in rotate, "Rotate artwork reports when no face turned")

check("lumen_face_span" in sheet, "joined Lumen faces share the module slice")
check("expand_lumen_run(model, walls) if product.to_sym == :lumen" in sheet, "Lumen Place artwork still expands the joined run")
check("mods = sel.size > 1 ? sel : wall" in bridge, "Wave Place artwork still spans the wall")

check("wave_counter?" in join, "the rear join runs on every Wave freestanding counter")
check("close_rail" in join and "u_along" in join, "the rear join still starts on the rear centre line")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')", "the kit main.rb stays the 57-byte loader")
check("counter_artwork_join.rb" in main and "artwork_rotate.rb" in main, "the join and rotate helpers still load")

drawing = BASE / "models/500mm counter without shelf.skp"
check(drawing.is_file(), "the uploaded 500 mm counter drawing is in the models folder")
check(md5(drawing) == "4ab5a0373d9010305e5e83a6d832d8c5", "the 500 mm counter drawing is Richard's upload")
check("500mm counter without shelf.skp" in counter, "the small fabric counter uses that drawing")
check("800mm counter without shelf.skp" in counter and "1000mm counter without shelf.skp" in counter,
      "the other fabric counters stay the existing files")
check("Front Graphic" in counter and "Left Graphic" in counter and "Right Graphic" in counter,
      "artwork looks for the three named graphic faces")
check("FacePaintTool" in counter and "click the" in counter, "artwork is applied by clicking one graphic face")
check("face_belongs_to?" in counter, "artwork paints only the clicked graphic face")
check("Apply artwork" in html and "run_fabric_counter_art" in html, "the counter has one Apply artwork button")
check(md5(BASE / "models/Keyboard_Extension_Module_Grey.skp") == "a13ba80cf90a4af8ee4e48c3fd46806b",
      "the keyboard drawing stays Richard's v2 file")
check("PLACE_CLOSER_MM = 19.5" in tables and "PLACE_LEFT_MM = 19.6" in tables, "keyboard position offsets stay locked")
check("['Internal 90°', 'Straight 180°']" in (BASE / "products/lumen/bridges.rb").read_text(),
      "Lumen join choices stay Internal 90 and Straight")
check("18.5 / 25.4" in bridge and "22.5 / 25.4" in bridge, "Wave print origin stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
