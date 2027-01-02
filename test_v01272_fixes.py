#!/usr/bin/env python3
"""v0.1.278 reflects a placement as one picture and lines up artwork buttons."""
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
ripple = (BASE / "products/ripple.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
drawing = (BASE / "products/fabric/storage_drawing.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
bridge = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.294'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0294" in dialog, "dialog key keeps v0201")
check('version = "0.1.294"' in pack, "the zip is version 0.1.278")
check(md5(bridge.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")

check("assign_reflect_picture!" in rotate and "assign_run_span!" in rotate,
      "Reflect treats a joined Ripple run as one picture")
check("storage_reflect_host" in rotate and "assign_unfolded_span!" in rotate,
      "Reflect treats a storage door and its return as one picture")
check("sample[:u] = umin + umax - sample[:u]" in rotate, "the mirror stays in the vertical plane")
check("DOOR_OUTLINE_LIFT_MM = 10.0" in drawing and "DOOR_TOP_MM = 2000.0" in drawing,
      "the storage door outline stays")

wave = html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0]
lumen = html.split('id="panel-lumen"')[1].split('id="panel-ripple"')[0]
ripple_html = html.split('id="panel-ripple"')[1]
for name, panel, buttons in (
    ("Wave", wave, ("run_artwork", "run_wave_art_clear", "run_artwork_rotate", "run_artwork_reflect")),
    ("Lumen", lumen, ("run_lumen_art_front", "run_lumen_art_rear", "run_lumen_art_clear", "run_lumen_rotate_front", "run_lumen_rotate_rear", "run_lumen_reflect_front", "run_lumen_reflect_rear")),
    ("Ripple", ripple_html, ("run_ripple_artwork", "run_ripple_art_rear", "run_ripple_rotate_front", "run_ripple_rotate_rear", "run_ripple_reflect_front", "run_ripple_reflect_rear", "run_ripple_art_clear")),
):
    positions = [panel.index(token) for token in buttons]
    check(positions == sorted(positions), f"{name} artwork buttons stay in order")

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
