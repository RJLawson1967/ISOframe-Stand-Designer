#!/usr/bin/env python3
"""v0.1.226 Lumen joins, continuous artwork, and the UV artwork kit. Source checks."""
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
main = (BASE / "main.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
html = (BASE / "ui/dialog.html").read_text()
lumen = (BASE / "products/lumen.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
bridges = (BASE / "products/lumen/bridges.rb").read_text()
geo = (BASE / "geometry.rb").read_text()
tables = (BASE / "tables.rb").read_text()
room = (BASE / "products/fabric/storage_room.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
fgeo = (BASE / "products/fabric/geometry.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()

check("EXTENSION_VERSION = '0.1.283'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0283" in dialog, "dialog key keeps v0201")
check('version = "0.1.283"' in pack, "the zip is version 0.1.226")

check((BASE / "uv_artwork_bridge.rb").is_file(), "uv_artwork_bridge.rb sits beside artwork.rb")
check((BASE / "artwork.rb").is_file(), "artwork.rb stays")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(len(kit_main.encode()) == 57, "kit main.rb is 57 bytes")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")
startup = main.split("unless file_loaded?(__FILE__)")[1]
check(startup.index("load_files!") < startup.index("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')")
      < startup.index("AppMenu.install!"),
      "the bridge loads after load_files! and before AppMenu.install!")
check("uv_artwork_bridge" not in main.split("def self.load_files!")[1].split("unless file_loaded?")[0],
      "the existing loader list stays intact")
check("EXTENSION_DIR = File.dirname(__FILE__)" in main, "plugin main.rb stays the plugin entry")
check("GROUP_GRAPHIC = 'GraphicHint'" in geo, "Wave graphic group stays GraphicHint")
check("GRAPHIC_THICKNESS_MM = 3.0" in geo, "Wave graphic thickness stays 3 mm")
check("GRAPHIC_FRONT_CLEARANCE_MM = 1.0" in geo, "Wave graphic clearance stays 1 mm")
check("def ensure_graphic_wrap_target!" in tables and "def mark_table_graphic_targets!" in tables
      and "def purge_synthetic_table_graphic_panels!" in tables,
      "table wrap hooks stay")
check("GraphicHint" in bridge and "18.5 / 25.4" in bridge and "22.5 / 25.4" in bridge,
      "the kit still looks for the GraphicHint print origin")

labels = lumen.split("JOIN_TYPE_LABELS")[1].split(".freeze")[0]
check("straight" in labels and "internal_90" in labels, "Lumen join offers Straight and Internal 90")
check("external" not in labels and "fabric_external" not in labels,
      "Lumen join labels have no External 90 or Fabric External")
join_body = lumen.split("def run_join!")[1].split("def run_artwork_front!")[0]
check("prompt_join_type!" in join_body and "run_multi_join!" in join_body,
      "joining any number of modules asks Straight or Internal 90")
check("walls.size >= 3" in join_body, "three or more selected modules can be joined")
check("External 90" not in lumen and "fabric_external" not in lumen,
      "the Lumen join entry does not offer External 90 or Fabric External")
check("return nil if external" in bridges, "Lumen to Fabric still refuses External 90")
check("['Internal 90°', 'Straight 180°']" in bridges, "Lumen to Fabric offers only Internal 90 and Straight")

check("expand_lumen_run" in sheet and "order_lumen_chain" in sheet,
      "Lumen artwork expands a joined run and walks it as one wall")
check("expand_lumen_run(model, walls) if product.to_sym == :lumen" in sheet,
      "Apply artwork front and rear paint the whole joined Lumen wall")

check("External 90° and" in html and "Fabric External are not Lumen joins" in html,
      "the Lumen instructions say External 90 and Fabric External are not Lumen joins")
check("one JPEG once across the whole" in html and "joined Lumen wall" in html,
      "the Lumen instructions say artwork covers the joined wall once")
check("stays joined when the next module is joined" in html,
      "the Lumen instructions say an earlier join stays")

check("place_connecting_post!" not in room and "Storage Connecting Post" not in room,
      "the storage room still has no end connecting posts")
check("DROP_MM = 65.9" in flood, "fabric floodlight placement stays locked")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("18.5 mm left" in fgeo, "the external-corner overlay stays")
check("keep_artwork_colour!" in ripple, "Ripple artwork colour stays")
check("isoFitPanel" in html, "panel resize stays")
check("uv_artwork_bridge.rb" in pack and "uv_artwork_kit/main.rb" in pack
      and "uv_artwork_kit/uv_artwork_bridge.rb" in pack,
      "the zip requires the bridge and both kit files")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
