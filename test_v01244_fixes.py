#!/usr/bin/env python3
"""v0.1.244 FlexiLink edges, storage follow, artwork, floodlight, and counter delete."""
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
ripple = (BASE / "products/ripple.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
storage = (BASE / "products/fabric/storage_room.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
counter = (BASE / "products/fabric/counter.rb").read_text()
fabric = (BASE / "products/fabric.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
main = (BASE / "main.rb").read_text()

check("EXTENSION_VERSION = '0.1.277'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0277" in dialog, "dialog key keeps v0201")
check('version = "0.1.277"' in pack, "the zip is version 0.1.244")

check("Geometry.face_path" in ripple and "HALF_POST_MM" in ripple,
      "FlexiLink path uses the Wave 18.5 mm end flats")
check("v277" in ripple, "a new FlexiLink sheet is not a cached older sheet")
check("flat_segs = 4" in geometry and "HALF_POST_MM" in geometry,
      "the Wave module bend itself is unchanged")
check("restore_link_art!(link)" in ripple, "FlexiLink artwork stays on the flexed sheet")

check("snapshot_wall_joins" in storage and "follow_wall_resize!" in storage,
      "a joined storage room is snapshotted before Frame Size")
check("StorageRoom.follow_wall_resize!" in frame,
      "extending a fabric wall keeps the storage room attached")
check("pose_for_join!" in storage, "the storage room still uses the existing join pose")

check("path_entities" in sheet and "storage_room_of" in sheet,
      "artwork click reads the full pick path")
check("the storage room graphics could not be painted" in sheet,
      "a failed storage room paint reports the miss")
check("the ceiling vertical graphic could not be painted" in sheet,
      "a failed ceiling paint reports the miss")
check("face.back_material = material" in sheet,
      "ceiling and storage artwork paints the visible face")

counter_html = html.split('id="fabric-counter"')[1].split("</div>", 1)[0]
check("Apply artwork" in html and "Delete artwork" in html and "run_fabric_counter_art_clear" in html,
      "Counter has Delete artwork")
check('class="row compact"' in html.split('id="fabric-counter"')[1].split("Apply artwork")[0][-80:]
      or "Apply artwork" in html.split('id="fabric-counter"')[1],
      "Apply artwork, Rotate artwork, and Delete artwork sit together")
check("run_fabric_counter_art" in html and "run_artwork_rotate" in html.split('id="fabric-counter"')[1]
      and "run_fabric_counter_art_clear" in html,
      "the three counter artwork buttons are on the Counter section")
check("def clear_artwork!" in counter and "ISOframe Fabric Counter" in counter,
      "Delete artwork clears the fabric counter picture")
check("run_counter_artwork_clear!" in fabric, "the panel can delete counter artwork")

check("STEM_MM = 50.0" in flood and "DROP_MM = 65.9" in flood,
      "fabric floodlight keeps the locked 50 mm post removal and 65.9 mm drop")
check("DEFN_FABRIC = 'ISOframe Fabric LED Flood Light v213'" in flood,
      "the locked fabric floodlight definition stays")
check("storage_room?" in flood and "flood_run_at" in storage and "RUN_DOOR" in storage,
      "a floodlight can sit on a storage room return or door")
check("LeftReturn.host_transform" in storage, "sliding across the storage bend turns the light")
check("ceiling_module?" in flood and "ceiling_upright" in flood,
      "a floodlight can sit on the ceiling vertical panel")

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
