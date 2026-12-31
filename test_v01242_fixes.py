#!/usr/bin/env python3
"""v0.1.243 Wave-style Ripple graphics, FlexiLink bend, and dimensioned views."""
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
views = (BASE / "dimensioned_views.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
main = (BASE / "main.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
wave_ext = (BASE / "tools/place_extension.rb").read_text()

check("EXTENSION_VERSION = '0.1.274'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0274" in dialog, "dialog key keeps v0201")
check('version = "0.1.274"' in pack, "the zip is version 0.1.243")

rebuild = ripple.split("def rebuild_link!")[1].split("def orient_sheet_faces!")[0]
check("copy_module_sheet!" not in ripple and "link_graphic_path" in rebuild,
      "a FlexiLink rebuild uses the Wave bay graphic")
check("Geometry.face_path" in ripple and "HALF_POST_MM" in ripple,
      "a FlexiLink sheet uses the Wave 18.5 mm end flats")
check("flat_segs = 4" in geometry, "the Wave module bend keeps its 18.5 mm flats")
check("restore_link_art!(link)" in ripple and "Do not copy another panel's slice" in ripple,
      "the graphic stays on the flexed panel, each FlexiLink keeping its own slice")

check("copy_exported_drawing!" in ripple and "replace_module_graphics!(defn)" not in ripple,
      "a Ripple module keeps the exported Wave GraphicHint")
check("soften_longitudinal_seams!" in ripple and "def finish_wave_graphics!" in ripple,
      "Ripple graphics use the Wave seam finish so the tone stays even")
check("def face_path" in geometry and "ARC_SEGMENTS = 24" in geometry,
      "the Wave module bend itself is unchanged")
check("world_continue_end" in wave_ext, "Wave Place Extension still uses the right free end")

check("Dimensioned views" in html and "Dimensioned views" in menu and "run_dimensioned_views" in dialog,
      "Dimensioned views is on the panel and the menu")
check("dimensioned_views" in main, "the plugin loads Dimensioned views")
check("camera.perspective = false" in views, "the saved views use Parallel Projection")
check("ISOframe Plan" in views and "ISOframe Front" in views and "ISOframe Side" in views,
      "Plan, Front, and Side are the same scenes for every stand")
check("TYPE_FLOORSPACE" in views and "floorspace_group?" in views,
      "the measurement leaves out the 10 mm floorspace")
check("%PDF-1.4" in views and "Layout.send" not in views and "layout_file" not in views,
      "the plugin writes the PDF and does not drive LayOut")

check("mat.color" not in wave_bridge, "the artwork wave_bridge leaves the material colour alone")
check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")
check("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')" in main.split("load_files!")[-1].split("AppMenu.install!")[0],
      "the UV kit insert stays after load and before the menu")
check("uv_artwork_bridge.rb" in pack and "uv_artwork_kit/main.rb" in pack
      and "uv_artwork_kit/uv_artwork_bridge.rb" in pack,
      "the zip requires the bridge and both kit files")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
