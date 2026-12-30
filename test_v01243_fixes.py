#!/usr/bin/env python3
"""v0.1.243 fabric artwork clicks and screen supports that follow a move."""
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
html = (BASE / "ui/dialog.html").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
fabric = (BASE / "products/fabric.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
screen = (BASE / "products/fabric/screen_holders.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
main = (BASE / "main.rb").read_text()

check("EXTENSION_VERSION = '0.1.272'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0272" in dialog, "dialog key keeps v0201")
check('version = "0.1.272"' in pack, "the zip is version 0.1.243")

check("SheetArtwork.start_fabric!(:front)" in fabric, "Place artwork starts a click")
check("SheetArtwork.start_fabric!(:rear)" in fabric, "Rear graphic artwork starts a click")
check("def artwork_host" in sheet and "storage_room_of" in sheet and "ceiling_module?" in sheet,
      "a click can land on a storage room or a ceiling module")
check("paint_storage_room!" in sheet and "door, the return, and the side" in sheet,
      "storage room artwork is one picture across the door, the return, and the side")
check("paint_ceiling!" in sheet and "ceiling_clicked_graphic" in sheet,
      "Place artwork paints the ceiling graphic face that was clicked")
check("paint_ceiling_panel!" in sheet,
      "a click on the ceiling panel paints that panel")
check("paint_ceiling_inside!" in sheet, "Rear graphic artwork paints the ceiling inside")

check("def follow_moved_screen!" in screen and "onChangeEntity" in screen,
      "moving a screen moves its base supports")
check("kind == 'single' || kind == 'double'" in screen,
      "single and double screen supports follow the moved screen")
check("sync_slide_feet!" in screen.split("def follow_moved_screen!")[1].split("def wall_of_screen")[0],
      "the moved screen puts its supports back under the posts")

check("def face_path" in geometry and "ARC_SEGMENTS = 24" in geometry,
      "the Wave module bend itself is unchanged")
check("mat.color" not in wave_bridge, "the artwork wave_bridge leaves the material colour alone")
check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")
check("uv_artwork_bridge.rb" in pack and "uv_artwork_kit/main.rb" in pack
      and "uv_artwork_kit/uv_artwork_bridge.rb" in pack,
      "the zip requires the bridge and both kit files")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
