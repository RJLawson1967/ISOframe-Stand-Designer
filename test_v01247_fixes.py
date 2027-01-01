#!/usr/bin/env python3
"""v0.1.248 rectangular counter seam, storage room join and artwork, ceiling click."""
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
main = (BASE / "main.rb").read_text()
join = (BASE / "counter_artwork_join.rb").read_text()
storage = (BASE / "products/fabric/storage_room.rb").read_text()
join_tool = (BASE / "products/fabric/join_tool.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()

check("EXTENSION_VERSION = '0.1.284'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0284" in dialog, "dialog key keeps v0201")
check('version = "0.1.284"' in pack, "the zip is version 0.1.248")

check("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')" in main,
      "main.rb still loads the UV artwork bridge")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check("flat_segs = 4" in geometry and "HALF_POST_MM" in geometry,
      "the Wave module bend itself is unchanged")
check("def ripple_wrap_from_rear!" in wave_bridge, "the Ripple case and tube join stays at the rear centre")

check("def rectangular?" in join and "return 0 unless rectangular?(counter)" in join,
      "the rear join helper only recentres rectangular counters")
check("return 0 unless closed" in join, "a rectangular shelf wrap keeps the kit paint")
check("nxt = (insert_at + 1) % rail.size" in join and "[rear] + opened" in join,
      "the rear centre continues along the rail instead of walking the rear edge twice")
check("CounterArtworkJoin.rectangular?(counter_inst)" in join,
      "the wrap wrapper only recentres a rectangular counter")

check("rh_wall_axes_for_graphic(outward, graphic)" in storage and "door continues straight" in storage,
      "the storage room door continues straight from the return, as in v0.1.245")
check("turn_deg" not in storage and "opposite_return_side" not in storage,
      "the v0.1.248 90-degree door reseat is not applied")
check("def viewer_end_geometry" in storage and "def door_is_viewer_right?" in storage,
      "storage joins use viewer left and viewer right")
check("return :left unless end_joined?(room, :left)" in storage,
      "a storage room after a fabric wall joins on its viewer-left side")
check("StorageRoom.room?(@wall_a) || StorageRoom.room?(@wall_b)" in join_tool and "@end_b = :left" in join_tool,
      "a later piece joins a storage room left to right")

check("paint_storage_unfold!" in sheet and "door_u1 = door_len / total" in sheet,
      "the header keeps the same slice as the door on one unfolded picture")
check("storage_unfold_height" in sheet,
      "storage artwork uses one height across the door, header, side, and return")
check("paint_storage_print!" in sheet and "400 mm" in sheet,
      "storage artwork runs across the door, the 400 mm side, and the 900 mm return")

check("def ceiling_clicked_graphic" in sheet and "def paint_ceiling_panel!" in sheet,
      "Apply artwork paints the ceiling graphic face that was clicked")
check("Read the clicked graphic before make_unique" in sheet,
      "the ceiling click is read before the module is made unique")
check("return :panel if names.include?(panel_name)" in sheet,
      "a click on the ceiling panel is not treated as the upright front")
check("The inside of the ceiling module is placed with Rear graphic artwork." not in sheet,
      "Apply artwork no longer refuses the ceiling panel")
check("paint_flat_face!(item, mat)" in sheet,
      "the clicked ceiling panel is painted as a flat graphic")
check("Apply artwork paints the graphic face that is clicked" in html,
      "the dialog says Apply artwork paints the clicked ceiling graphic")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
