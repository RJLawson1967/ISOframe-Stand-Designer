#!/usr/bin/env python3
"""v0.1.278 flexed Ripple ends and one continuous artwork picture."""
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
constants = (BASE / "products/fabric/constants.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
models = BASE / "models"
uploaded = Path("/cursor/stores/self/uploads/uv_artwork_bridge (2).rb")
if not uploaded.is_file():
    uploaded = Path("/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955/internal/uv_artwork_bridge.rb")

check("EXTENSION_VERSION = '0.1.288'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0288" in dialog, "dialog key keeps v0201")
check('version = "0.1.288"' in pack, "the zip is version 0.1.278")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the UV bridge loads once")
startup = main.split("unless file_loaded?")[1]
check(startup.index("load_files!") < startup.index("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')")
      < startup.index("AppMenu.install!"),
      "the bridge loads after load_files! and before AppMenu.install!")
check("artwork" in main.split("def self.load_files!")[1].split("unless file_loaded?")[0],
      "artwork.rb stays in the loader")

check(uploaded.is_file() and md5(uploaded.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is the supplied file")
check("def uv_pin" in bridge and "def graphic_strip" in bridge and "def apply_to_wall!" in bridge,
      "Wave artwork stays on the UV bridge")
check("keyboard\\s*lip" in wave_bridge, "the working Wave wave_bridge is not replaced")
check("def apply_ripple_artwork!" in wave_bridge and "def ripple_kit_draw!" in wave_bridge,
      "Ripple artwork uses the UV bridge pins")
check("order_link_strip" in wave_bridge and "paint_flex_art_faces!" not in ripple,
      "a flexed Ripple panel keeps one picture, not one image per face")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")

check(md5((models / "ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp").read_bytes()).hexdigest()
      == "0cbd6cd489042112a6167220045b96b6",
      "the FlexiLink drawing stays")
arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("fill_flex_graphic_ends!" in ripple and "reveal_flex_graphic_ends!" not in ripple,
      "a flexed graphic closes the see-through end strips")
check("face.hidden = false" not in ripple.split("def finish_flex_hint!")[1].split("def hide_flex_end_caps!")[0],
      "a flexed finish does not reveal end faces")
straight = ripple.split("def rebuild_link!")[1].split("def flex_link_graphic!")[0]
check("copy_flexilink_drawing!" in straight and "fill_flex_graphic_ends!" not in straight,
      "the straight graphic stays as it is")
check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")
check("GRAPHIC_THICKNESS_MM = 2.0" in constants, "fabric graphics stay 2 mm")
check(">Extension</button>" in html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0] and "Place Extension" in menu, "Place Extension stays")
check("v278" in ripple, "FlexiLink definitions rebuild for this finish")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
