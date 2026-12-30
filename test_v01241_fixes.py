#!/usr/bin/env python3
"""v0.1.243 FlexiLink module sheet, button names, and storage room join."""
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
menu = (BASE / "ui/menu.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
room = (BASE / "products/fabric/storage_room.rb").read_text()
join = (BASE / "products/fabric/join_tool.rb").read_text()
place = (BASE / "products/fabric/place_tool.rb").read_text()
shelf = (BASE / "products/fabric/shelf.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
main = (BASE / "main.rb").read_text()
wave_ext = (BASE / "tools/place_extension.rb").read_text()

check("EXTENSION_VERSION = '0.1.270'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0270" in dialog, "dialog key keeps v0201")
check('version = "0.1.270"' in pack, "the zip is version 0.1.243")

check("copy_module_sheet!" not in ripple and "link_graphic_path" in ripple.split("def rebuild_link!")[1].split("def orient_sheet_faces!")[0],
      "a FlexiLink rebuild follows the Wave bend path")
check("restore_link_art!(link)" in ripple and "Do not copy another panel's slice" in ripple,
      "FlexiLink artwork still stays on its own slice after a flex")
check("def finish_joined_run!" in ripple, "the shared Ripple finish stays")

check("Place single sided module" in html and "Place single sided module" in menu,
      "the Ripple place button is Place single sided module")
check("Place fabric frame" in html and "Place fabric frame" in menu,
      "the Fabric place button is Place fabric frame")
check("Place Fabric Midi (900×2270)" not in html, "the old Fabric Midi label is gone")

check("StorageRoom.room?(ent)" in place, "a storage room takes the next place order")
check("join_end_for_later_wall" in join and "free_join_end" in room,
      "a later fabric wall joins the free right-hand side of the storage room")
check("static_frame[:tip].x + static_frame[:outward].x * half" in room,
      "the storage room join post sits on the corner, not 18.5 mm forward")
check("world_continue_end" in wave_ext, "Wave Place Extension still uses the right free end")

check("BEAM_LIFT_MM = 110.0" in shelf, "the shelf beams stay 110 mm higher")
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
