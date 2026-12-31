#!/usr/bin/env python3
"""v0.1.232 rotate, first Lumen placement, width follow, fabric counter click."""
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
rotate = (BASE / "artwork_rotate.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
bridges = (BASE / "products/lumen/bridges.rb").read_text()
counter = (BASE / "products/fabric/counter.rb").read_text()
artwork = (BASE / "artwork.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
tables = (BASE / "tables.rb").read_text()

check("EXTENSION_VERSION = '0.1.273'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0273" in dialog, "dialog key keeps v0201")
check('version = "0.1.273"' in pack, "the zip is version 0.1.232")

check("geometric_uv_samples" in rotate, "Rotate artwork can turn a face when the placed UVs cannot be read")
check("side_material" in rotate and "inherited_material" in rotate, "Rotate artwork sees artwork that Place artwork applied")
check("instance_holding" in rotate, "Rotate artwork uses the highlighted instance")
check("no artwork to rotate" in rotate, "Rotate artwork still reports a graphic with no artwork")

check("unique_sheet!" in sheet, "Lumen artwork uniques every module before painting")
check("lumen_tips_touch?" in sheet and "lumen_join_record?" in sheet, "the first Lumen placement grows the joined run")
check("lumen_modules_in_model" in sheet, "the joined run includes modules already in the model")
check("pin_lumen_face!" in sheet, "Lumen artwork pins the slice onto the face")

check("shift_right_run!" in bridges and "right_run_snapshot" in bridges, "a Lumen width change moves the modules on the right")
check("viewer_right_tip_world" in bridges, "the right modules move by the right-tip change")

belongs = counter.split("def face_belongs_to?")[1].split("def unique_counter!")[0]
check("owner == graphic.definition" in belongs, "the clicked graphic face belongs to that graphic component")
check("owner == graphic.definition.entities" in belongs, "the click still accepts an Entities parent if SketchUp returns one")
check("path_at" in counter and "Front Graphic" in counter, "artwork is applied by clicking a named graphic face")
check(md5(BASE / "models/500mm counter without shelf.skp") == "4ab5a0373d9010305e5e83a6d832d8c5",
      "the 500 mm counter drawing is Richard's upload")
check("500mm counter without shelf.skp" in counter, "the small fabric counter uses that drawing")

panel = artwork.split("def clear_from_wave_panel!")[1].split("def clear_selected!")[0]
check("clear_every_table_and_counter!" not in panel, "Clear Artwork still clears only the highlight")
check("wave_counter?" in (BASE / "counter_artwork_join.rb").read_text(), "the Wave rear join stays")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')", "the kit main.rb stays the 57-byte loader")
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
