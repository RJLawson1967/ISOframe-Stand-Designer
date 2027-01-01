#!/usr/bin/env python3
"""v0.1.282 paints one picture across five oval shelving sections."""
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
oval = (BASE / "products/wave/oval_shelving.rb").read_text()
art = (BASE / "oval_artwork.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()

check("EXTENSION_VERSION = '0.1.282'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0282" in dialog, "dialog key keeps v0201")
check('version = "0.1.282"' in pack, "the zip is version 0.1.282")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")
check(md5((BASE / "uv_artwork_bridge.rb").read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check("oval_artwork.rb" in main, "oval artwork loads after the Wave bridges")
check(main.find("artwork_rotate.rb") < main.find("oval_artwork.rb"),
      "oval artwork loads after rotate")

lumen_html = html.split('id="panel-lumen"')[1].split('id="panel-ripple"')[0]
ripple_html = html.split('id="panel-ripple"')[1]
check("Rotate front artwork" in lumen_html and "Rotate rear artwork" in lumen_html,
      "Lumen Rotate stays split by side")
check("Rotate front artwork" in ripple_html and "Rotate rear artwork" in ripple_html,
      "Ripple Rotate stays split by side")
check("def rotate_selected!(forced_side = nil)" in rotate, "Rotate stays side by side")

for name in (
    "GraphicHint Oval Base",
    "GraphicHint Oval Shelf 1",
    "GraphicHint Oval Shelf 2",
    "GraphicHint Oval Shelf 3",
    "GraphicHint Oval Pelmet",
):
    check(name in oval, f"place names {name}")
check("ensure_graphics!" in oval and "ensure_graphics!" in oval.split("def definition_for!")[1].split("def soften_placed!")[0],
      "place adds the five graphic faces")
check("GRAPHIC_FORWARD_MM" in oval and "GRAPHIC_BEHIND_MM" in oval,
      "pelmet and base sit forward and the shelf sections sit behind")
check("shift_pelmet!" in oval and "paint_shelves!" in oval and "PLAN_SPIN_DEG = -4.7" in oval,
      "the shelf drawing, pelmet shift, and placement stay")
check("v282" in oval, "the oval definition is rebuilt with the graphic faces")

check("def apply_to_wall!" in art and "paint_module!" in art,
      "oval apply paints one module")
check("Expected one GraphicHint per bay." not in art,
      "oval apply does not use the one-hint bay check")
check("GRAPHIC_NAMES" in art and "artwork_v0" in art,
      "one picture covers the five sections")
check("return super" in art.split("def apply_to_wall!")[1],
      "a Wave-only wall still uses the Wave apply path")
check("Expected one GraphicHint per bay." in bridge and "Expected one GraphicHint per bay." in wave_bridge,
      "Wave wall artwork still requires one GraphicHint per bay")
check("copy_exported_drawing!" in ripple and "RIPPLE-DOUBLE-SIDED-MODULE.skp" in ripple,
      "Ripple graphics stay")
check("lumen.add_item('Rotate front artwork')" in menu and "ripple.add_item('Rotate rear artwork')" in menu,
      "the accepted Rotate menu items stay")
check((BASE / "models/Oval_Shelving_Extension_Module.skp").is_file(),
      "the oval shelving drawing stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
