#!/usr/bin/env python3
"""v0.1.243 return icons, one-piece storage rooms, FlexiLink tone and slices."""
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
room = (BASE / "products/fabric/storage_room.rb").read_text()
join = (BASE / "products/fabric/join_tool.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
shelf = (BASE / "products/fabric/shelf.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
main = (BASE / "main.rb").read_text()

check("EXTENSION_VERSION = '0.1.243'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0243" in dialog, "dialog key keeps v0201")
check('version = "0.1.243"' in pack, "the zip is version 0.1.243")

check(".return-icon.lh .rt-leg { right: 1px; }" in html, "the left-hand return icon matches the left-hand return")
check(".return-icon.rh .rt-leg { left: 1px; }" in html, "the right-hand return icon matches the right-hand return")
check("transform: rotate(180deg)" in html, "return icons stay rotated 180 degrees")

check("def group!" in room and "KEY_HOST" in room, "the storage room is one component")
check("No window|Window" in room and "def prompt_window!" in room,
      "the storage room door can take the existing window")
check("StorageRoom.rooms_in_selection" in frame, "Height / Width opens the storage room")
check("straight connection or an internal 90 only" in geo, "a storage room join is straight or internal 90")
check("StorageRoom.pose_for_join!" in geo, "joining moves the whole storage room")
check("StorageRoom.parent_of(ent)" in join, "a click on the storage room door selects the whole room")
check("join_end_for_later_wall" in join, "a later wall joins the free right-hand side of the storage room")

check("BEAM_LIFT_MM = 110.0" in shelf and "upper_top = BEAM_LIFT_MM.mm" in shelf,
      "the shelf beams stay 110 mm higher")
check("width.to_f - Constants::POST_MM" in shelf, "beam length stays the bay width minus 37 mm")
check("front - back" in shelf, "the shelf stays on the graphic face")

check("isolate_link_sheet!(link)" in ripple.split("def apply_link_flex!")[1].split("def pin_sheet_end!")[0],
      "a flex rebuilds the FlexiLink on its own definition")
check("Do not copy another panel's slice" in ripple, "a FlexiLink keeps its own artwork slice")
check("reapply_ripple_run!(link)" not in ripple.split("def restore_link_art!")[1].split("def art_strip")[0],
      "flex restore does not repaint the whole run")
check("group.material = nil" in ripple, "the FlexiLink group does not carry a separate material")
check("def finish_joined_run!" in ripple and "finish_joined_run!(members)" in ripple,
      "a joined Ripple run gets one shared graphic finish")
check("def finish_run_graphic!" in ripple and "orient_sheet_faces!" in ripple.split("def finish_link_graphic!")[1].split("def clear_link_group_material!")[0],
      "a plain FlexiLink is turned so its front faces the viewer")
check("finish_wave_graphics!(defn)" in ripple.split("def finish_link_graphic!")[1].split("def clear_link_group_material!")[0],
      "the shared finish uses the Wave slab edge treatment")
check("finish_run_graphic!(link)" in ripple.split("def restore_link_art!")[1].split("def art_strip")[0],
      "a flex puts the shared finish back on the rebuilt FlexiLink")
check("restore_link_art!(link)" in ripple, "FlexiLink artwork is still restored after a flex")
check("whiten_graphic!(defn)" in ripple, "rigid module graphics stay on their own paint")

check("mat.color" not in bridge, "the artwork bridge leaves the material colour alone")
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
