#!/usr/bin/env python3
"""v0.1.276 drops ripple_uv_artwork.rb, reorders Fabric, and reflects a Wave run as one picture."""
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
pack = (ROOT / "pack_release_zip.py").read_text()
main = (BASE / "main.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.276'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0276" in dialog, "dialog key keeps v0201")
check('version = "0.1.276"' in pack, "the zip is version 0.1.276")
check(not (BASE / "ripple_uv_artwork.rb").exists(), "ripple_uv_artwork.rb is removed")
check("ripple_uv_artwork" not in main and "ripple_uv_artwork" not in pack,
      "nothing loads or packs ripple_uv_artwork.rb")
check("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')" in main,
      "the uploaded UV bridge stays loaded")
check("require File.join(EXTENSION_DIR, 'wave_uv_bridge.rb')" in main,
      "the Wave bridge stays loaded")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check("find_keyboard_graphic_wrap_with_transform" in wave_bridge and "Keyboard Graphic Wrap missing." in wave_bridge,
      "keyboard artwork still paints the nested Graphic Wrap")
check("def apply_ripple_artwork!" in wave_bridge and "def ripple_kit_draw!" in wave_bridge,
      "Ripple artwork falls back to the methods already on Artwork")
reflect_assign = rotate.split("def assign_reflect_picture!")[1].split("def assign_unfolded_span!")[0]
check("wave_host?" in reflect_assign and "assign_wave_samples!" in reflect_assign,
      "Wave Reflect rebuilds one picture across the joined run")
check(reflect_assign.index("assign_wave_samples!") < reflect_assign.index("assign_run_span!"),
      "a Wave run is not given a separate full picture on each panel")
check("sample[:u] = umin + umax - sample[:u]" in rotate,
      "the Wave mirror stays in the vertical plane")

arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")

fabric = html.split('id="panel-fabric"')[1].split('id="panel-lumen"')[0]
order = [
    "Place fabric frame",
    "Left-hand return",
    "Right-hand return",
    "Left and right hand return",
    "Place fixed frame module",
    "Join…",
    "Height / Width…",
    "Universal Door",
    "Left-hand storage room",
    "Right-hand storage room",
    "Floating shelf",
    "Floodlight",
    "Base supports",
    "Double Left",
    "Mid Single",
    "Media screens",
    "Post mount",
    "Artwork",
    "Apply artwork",
    "Rear Graphic",
    "Counters",
]
positions = [fabric.index(token) for token in order]
check(positions == sorted(positions), "Fabric buttons follow the requested order")
check("Base supports" in fabric and "Media screens" in fabric,
      "Fabric keeps boxed Base supports and Media screens")
check(fabric.index("Left-hand storage room") < fabric.index("Right-hand storage room")
      and "run_fabric_left_storage_room" in fabric.split("Left-hand storage room")[0][-180:],
      "the two storage room buttons share one line")
check("run_fabric_join" in fabric.split("Join…")[0][-160:]
      and fabric.index("Join…") < fabric.index("Height / Width…"),
      "Join and Height / Width share one line")
check("run_fabric_place" in fabric and "run_fabric_artwork" in fabric and "run_fabric_rear_graphic" in fabric,
      "Fabric button handlers stay")

wave = html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0]
lumen = html.split('id="panel-lumen"')[1].split('id="panel-ripple"')[0]
ripple_html = html.split('id="panel-ripple"')[1]
check("<h2>Artwork</h2>" in wave and "Apply artwork" in wave and "Reflect artwork" in wave,
      "Wave artwork buttons sit in the Artwork box")
check("Apply artwork front" in lumen, "Lumen artwork buttons stay")
check("Apply artwork" in ripple_html, "Ripple artwork buttons stay")
check("fabric-rule" not in wave and "fabric-rule" not in lumen and "fabric-rule" not in ripple_html,
      "Wave, Lumen, and Ripple layouts stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
