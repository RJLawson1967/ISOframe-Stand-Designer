#!/usr/bin/env python3
"""v0.1.270 rebuilds flexed Ripple artwork and lifts the storage door outline."""
from hashlib import md5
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
pack = (ROOT / "pack_release_zip.py").read_text()
main = (BASE / "main.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
drawing = (BASE / "products/fabric/storage_drawing.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"
ripple_art = (BASE / "ripple_uv_artwork.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()

check("EXTENSION_VERSION = '0.1.270'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0270" in dialog, "dialog key keeps v0201")
check('version = "0.1.270"' in pack, "the zip is version 0.1.270")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the plugin still ships Richard's uploaded UV bridge")
startup = main.split("unless file_loaded?")[1]
check(startup.index("load_files!") < startup.index("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')")
      < startup.index("AppMenu.install!"),
      "the uploaded bridge loads after load_files! and before AppMenu.install!")
check("artwork" in main.split("def self.load_files!")[1].split("unless file_loaded?")[0],
      "artwork.rb stays in the loader")
check("def apply_to_wall!" in wave_bridge and "keyboard\\s*lip" in wave_bridge,
      "Wave artwork behaviour stays")

strip = ripple_art.split("def ripple_kit_strip")[1].split("def ripple_run_strip")[0]
check("rescue StandardError" in strip and "link_graphic_strip" in strip,
      "a flexed panel falls back to the bent strip when the straight GraphicHint rules fail")
check("pin_ripple_face!" in ripple_art and "uv_pin(seg.face" in ripple_art,
      "Ripple artwork still pins with the uploaded bridge")
restore = ripple.split("def restore_link_art!")[1].split("def art_strip")[0]
check("ripple_kit_draw!" in restore, "artwork is rebuilt across the flexed panel")
check("apply_link_flex!" in ripple and "restore_link_art!(link)" in ripple.split("def apply_link_flex!")[1].split("def pin_sheet_end!")[0],
      "every flex rebuilds the artwork")

arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("unsmooth_flex_end_edges!" in ripple and "hide_flex_end_caps!" in ripple,
      "flexed ends stay closed and the end edges are not smoothed")
check("reveal_flex_graphic_ends!" not in ripple, "a flexed finish does not reveal end faces")
straight = ripple.split("def rebuild_link!")[1].split("def flex_link_graphic!")[0]
check("copy_flexilink_drawing!" in straight and "fill_flex_graphic_ends!" not in straight,
      "the straight graphic stays as it is")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")

span = drawing.split("def outline_span")[1].split("def add_outline_rect!")[0]
check("DOOR_OUTLINE_LIFT_MM = 10.0" in drawing, "the door outline lift is 10 mm")
check("z_bot = z_bot + DOOR_OUTLINE_LIFT_MM.mm" in span, "the door outline moves 10 mm up")
check("z_door = DOOR_TOP_MM.mm" in span and "DOOR_TOP_MM = 2000.0" in drawing,
      "the door outline top stays at 2000 mm")
check("draw_outline!(defn)" in drawing and "mirror_left_hand!" in drawing,
      "left and right storage rooms both draw that outline")
check("v270" in ripple, "FlexiLink definitions rebuild for this finish")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
