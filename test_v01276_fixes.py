#!/usr/bin/env python3
"""v0.1.278 reflects a Ripple double run as one picture, one side at a time."""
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
rotate = (BASE / "artwork_rotate.rb").read_text()
artwork = (BASE / "artwork.rb").read_text()
constants = (BASE / "products/fabric/constants.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.285'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0285" in dialog, "dialog key keeps v0201")
check('version = "0.1.285"' in pack, "the zip is version 0.1.278")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check("v278" in ripple, "Ripple definitions rebuild for this finish")
check("GRAPHIC_THICKNESS_MM = 2.0" in constants, "fabric graphics stay 2 mm")

check("double_wallpaper_members" in rotate.split("def expand_joined")[1].split("def rotate_run!")[0],
      "Ripple double Reflect uses the joined double run")
check("def face_graphic_side" in rotate and "artwork_reflected_front" in rotate
      and "artwork_reflected_rear" in rotate,
      "Reflect keeps front and rear apart")
check("hosts.all? { |host| wave_host?(host) }" in rotate.split("def reflect_run!")[1].split("def reflect_painted!")[0],
      "Wave Reflect stays on the locked path")
check("def reapply_wave_reflect!" in rotate and "wave_run_u_bounds" in rotate,
      "Wave flex puts the reflected picture back across the run")

wave = html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0]
fabric = html.split('id="panel-fabric"')[1].split('id="panel-lumen"')[0]
lumen = html.split('id="panel-lumen"')[1].split('id="panel-ripple"')[0]
ripple_html = html.split('id="panel-ripple"')[1]
check(">Apply artwork</button>" in wave and "Place artwork" not in wave, "Wave says Apply artwork")
check(">Apply artwork</button>" in fabric and ">Apply rear artwork</button>" in fabric
      and "Place artwork" not in fabric,
      "Fabric says Apply artwork and Apply rear artwork")
check(">Apply artwork front</button>" in lumen and ">Apply artwork rear</button>" in lumen,
      "Lumen says Apply artwork front and Apply artwork rear")
check(">Apply front artwork</button>" in ripple_html and ">Apply rear artwork</button>" in ripple_html,
      "Ripple says Apply front artwork and Apply rear artwork")
check("wave.add_item('Apply artwork')" in menu and "fabric.add_item('Apply artwork')" in menu
      and "lumen.add_item('Apply artwork front')" in menu and "ripple.add_item('Apply front artwork')" in menu,
      "the matching menu items use Apply artwork")
check("Clear artwork" in wave and "Rotate artwork" in wave and "Reflect artwork" in wave,
      "Clear, Rotate, and Reflect artwork names stay")

check("Table artwork applied (" not in artwork and "Counter artwork applied (" not in artwork,
      "the v0.1.275 table and counter messages stay gone")
check("keyboard_graphic_wrap_name?" in (BASE / "tables.rb").read_text(),
      "the keyboard wrap finder stays")
check("def uv_counter_wrap_mesh" in (BASE / "wave_uv_bridge.rb").read_text(),
      "the counter wrap fallback stays")

arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
