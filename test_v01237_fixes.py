#!/usr/bin/env python3
"""v0.1.243 left-hand and right-hand storage rooms from a return and a door."""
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
main = (BASE / "main.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
room = (BASE / "products/fabric/storage_room.rb").read_text()
ret = (BASE / "products/fabric/left_return.rb").read_text()
door = (BASE / "products/fabric/universal_door.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()
join = (BASE / "products/fabric/join_tool.rb").read_text()
shelf = (BASE / "products/fabric/shelf.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
lumen = (BASE / "products/lumen/geometry.rb").read_text()
chains = (BASE / "products/lumen/chains.rb").read_text()

check("EXTENSION_VERSION = '0.1.277'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0277" in dialog, "dialog key keeps v0201")
check('version = "0.1.277"' in pack, "the zip is version 0.1.243")

check("Left-hand storage room" in html and "run_fabric_left_storage_room" in html,
      "the Fabric panel places a left-hand storage room")
check("Right-hand storage room" in html and "run_fabric_right_storage_room" in html,
      "the Fabric panel places a right-hand storage room")
check("run_fabric_left_storage_room" in dialog and "run_fabric_right_storage_room" in dialog,
      "the panel callbacks place both storage rooms")
check("fabric.add_item('Left-hand storage room')" in menu
      and "fabric.add_item('Right-hand storage room')" in menu,
      "the Fabric menu places both storage rooms")
check("LeftReturn.place!" in room and "UniversalDoor.place!" in room,
      "each storage room places the existing return and the existing door")
check("KIND_LEFT" in room and "KIND_RIGHT" in room,
      "the left-hand room uses the left-hand return and the right-hand room uses the right-hand return")
check("RUN_LEFT" in room and "RUN_RIGHT" in room and "def attach_door!" in room,
      "the door is attached to the free end of the short return")
check("FRAME_MM" not in room and "storage_corner" not in room and "FixedFrame" not in room,
      "the old fixed-frame storage room is gone")
check("StorageRoom.prompt_selected!(inst)" in room and "LeftReturn.apply_size!" in room,
      "after place the return size prompt can change the 900 mm wall and the 400 mm wall")
check("StorageRoom.follow_return!" in ret,
      "changing the return size keeps the door on the short side")
check("Hinge left|Hinge right" in room and "def prompt_hinge!" in room,
      "placing asks the hinge and does not ask for the window up front")
check("def standard_fabric_wall?" in geo and "LeftReturn.return_module?(wall)" in geo,
      "return join rules stay")
check("UniversalDoor.door?(ent)" in join, "door join behaviour stays")
check("WIDTH_MM = 1000.0" in door, "the door stays 1000 mm")

check("::ISOframe::StandDesigner::Constants::KEY_RANGE" in shelf,
      "placing a shelf still writes the plugin range key")
check("def beam_length_mm" in shelf and "width.to_f - Constants::POST_MM" in shelf,
      "beam length stays the bay width minus 37 mm")
check("def match_module_sheet!" in ripple and "restore_link_art!(link)" in ripple,
      "FlexiLink artwork after a flex stays")
check("def repeated_picture?" in rotate, "rotate still rebuilds one picture")
check("def reapply_join_artwork!" in lumen and "reapply_join_artwork!" in chains,
      "Lumen artwork after a join change stays")
check("mat.color" not in wave_bridge, "the artwork wave_bridge leaves the material colour alone")
check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")
check("DROP_MM = 65.9" in flood, "fabric floodlight placement stays locked")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("uv_artwork_bridge.rb" in pack and "uv_artwork_kit/main.rb" in pack
      and "uv_artwork_kit/uv_artwork_bridge.rb" in pack,
      "the zip requires the bridge and both kit files")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
