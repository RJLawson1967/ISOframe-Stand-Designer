#!/usr/bin/env python3
"""v0.1.271 keeps Ripple artwork through flex and adds Reflect artwork."""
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
html = (BASE / "ui/dialog.html").read_text()
menu = (BASE / "ui/menu.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
main = (BASE / "main.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
drawing = (BASE / "products/fabric/storage_drawing.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"
ripple_art = (BASE / "ripple_uv_artwork.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
starter = (BASE / "tools/place_starter.rb").read_text()
fabric = (BASE / "products/fabric/place_tool.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()

check("EXTENSION_VERSION = '0.1.271'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0271" in dialog, "dialog key keeps v0201")
check('version = "0.1.271"' in pack, "the zip is version 0.1.271")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the plugin still ships Richard's uploaded UV bridge")
startup = main.split("unless file_loaded?")[1]
check(startup.index("load_files!") < startup.index("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')")
      < startup.index("AppMenu.install!"),
      "the uploaded bridge loads after load_files! and before AppMenu.install!")
check("def apply_to_wall!" in wave_bridge and "keyboard\\s*lip" in wave_bridge,
      "Wave artwork behaviour stays")

strip = ripple_art.split("def ripple_kit_strip")[1].split("def ripple_run_strip")[0]
check("KEY_FLEX" in strip and "link_graphic_strip" in strip,
      "a flexed panel is painted from the bent faces")
bent = ripple_art.split("def bent_print_segment")[1].split("def link_face_centre")[0]
check("segment(face" not in bent, "a bent face is not asked for a four-corner vertical face")
check("uv_pin(seg.face" in ripple_art and "pin_bent_face!" in ripple_art,
      "Ripple artwork pins with the uploaded bridge")
check("<= 4.05" in ripple_art, "end flats stay in the painted strip")
restore = ripple.split("def restore_link_art!")[1].split("def art_strip")[0]
check("ripple_kit_draw!" in restore and "finish_flex_hint!" in restore,
      "every flex rebuilds the picture and hides the seams")
check("apply_link_flex!" in ripple and "restore_link_art!(link)" in ripple.split("def apply_link_flex!")[1].split("def pin_sheet_end!")[0],
      "every flex rebuilds the artwork")

arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")
check("DOOR_OUTLINE_LIFT_MM = 10.0" in drawing and "DOOR_TOP_MM = 2000.0" in drawing,
      "the storage door outline stays as confirmed")

check("def reflect_selected!" in rotate and "sample[:u] = umin + umax - sample[:u]" in rotate,
      "Reflect artwork mirrors the picture in the vertical plane")
check(html.count("Reflect artwork") >= 5 and "run_artwork_reflect" in dialog and "Reflect artwork" in menu,
      "Reflect artwork sits beside Rotate artwork")
check("draw_points([@ip.position], 8, 2, 'red')" in sheet, "fabric artwork keeps the red placement dot")
check("draw_points([@ip.position], 8, 2, 'red')" in starter and "draw_points([@ip.position], 8, 2, 'red')" in fabric,
      "Wave and fabric placement use that same dot")
check("draw_points([@ip.position], 8, 2, 'red')" in ripple, "Ripple placement uses that same dot")
check("v271" in ripple, "FlexiLink definitions rebuild for this finish")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
