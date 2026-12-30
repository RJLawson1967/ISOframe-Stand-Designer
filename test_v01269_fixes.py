#!/usr/bin/env python3
"""v0.1.272 ships Richard's uploaded UV bridge and paints one Ripple picture."""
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
bridge_path = BASE / "uv_artwork_bridge.rb"
bridge = bridge_path.read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
ripple_art = (BASE / "ripple_uv_artwork.rb").read_text()
models = BASE / "models"
uploaded = Path("/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955/internal/uv_artwork_bridge.rb")

check("EXTENSION_VERSION = '0.1.272'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0272" in dialog, "dialog key keeps v0201")
check('version = "0.1.272"' in pack, "the zip is version 0.1.272")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the UV bridge loads once")
startup = main.split("unless file_loaded?")[1]
check(startup.index("load_files!") < startup.index("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')")
      < startup.index("require File.join(EXTENSION_DIR, 'wave_uv_bridge.rb')")
      < startup.index("require File.join(EXTENSION_DIR, 'ripple_uv_artwork.rb')")
      < startup.index("AppMenu.install!"),
      "the uploaded bridge loads after load_files! and before AppMenu.install!")
check("artwork" in main.split("def self.load_files!")[1].split("unless file_loaded?")[0],
      "artwork.rb stays in the loader")

check(uploaded.is_file() and md5(uploaded.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is the supplied file")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the plugin ships Richard's uploaded UV bridge")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check("def uv_pin" in bridge and "def graphic_strip" in bridge and "def apply_to_wall!" in bridge,
      "the uploaded bridge keeps the Wave UV pins")
check("keyboard\\s*lip" in wave_bridge and "def apply_to_wall!" in wave_bridge,
      "Wave artwork behaviour stays on the working Wave bridge")
check("def apply_ripple_artwork!" in ripple_art and "uv_pin(seg.face" in ripple_art,
      "Ripple artwork uses the uploaded bridge pins")
check("graphic_strip(hint" in ripple_art and "order_link_strip" in ripple_art,
      "a flexed Ripple panel keeps one picture, not one image per face")
check("paint_flex_art_faces!" not in ripple, "Ripple does not stamp one image on each face")

check(md5((models / "ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp").read_bytes()).hexdigest()
      == "0cbd6cd489042112a6167220045b96b6",
      "the FlexiLink drawing stays")
arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("fill_flex_graphic_ends!" in ripple and "close_flex_graphic_ends!" in ripple,
      "a flexed graphic closes the see-through end strips")
check("reveal_flex_graphic_ends!" not in ripple and "solid_flex_graphic_ends!" not in ripple,
      "a flexed finish does not reveal end faces")
check("hide_flex_end_caps!" in ripple and "plan_len <= 4.mm" in ripple,
      "a flexed finish hides only the thin end caps")
straight = ripple.split("def rebuild_link!")[1].split("def flex_link_graphic!")[0]
check("copy_flexilink_drawing!" in straight and "fill_flex_graphic_ends!" not in straight,
      "the straight graphic stays as it is")
check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")
check("GRAPHIC_THICKNESS_MM = 2.0" in constants, "fabric graphics stay 2 mm")
check(">Place Extension</button>" in html and "Place Extension" in menu, "Place Extension stays")
check("v272" in ripple, "FlexiLink definitions rebuild for this finish")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
