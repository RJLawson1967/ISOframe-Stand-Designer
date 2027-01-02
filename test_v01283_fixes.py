#!/usr/bin/env python3
"""v0.1.283 restores the v0.1.281 oval shelf and regroups the Wave tab."""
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
rotate = (BASE / "artwork_rotate.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()

check("EXTENSION_VERSION = '0.1.288'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0288" in dialog, "dialog key keeps v0201")
check('version = "0.1.288"' in pack, "the zip is version 0.1.283")
check(md5((BASE / "uv_artwork_bridge.rb").read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")
check(not (BASE / "oval_artwork.rb").exists() and "oval_artwork" not in main,
      "the oval artwork path that added slabs is gone")
check("ensure_graphics!" not in oval and "GraphicHint Oval" not in oval and "v167" in oval,
      "the placed oval shelf is the v0.1.281 definition")
check("PLAN_SPIN_DEG = -4.7" in oval and "shift_pelmet!" in oval and "paint_shelves!" in oval,
      "placement, pelmet shift, and shelf paint stay")
check((BASE / "models/Oval_Shelving_Extension_Module.skp").is_file(),
      "the oval shelving drawing stays")

wave = html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0]
place = wave.split("<h2>Place</h2>")[1].split("run_flex")[0]
join = wave.split("<h2>Join</h2>")[1].split("run_height")[0]
check(">Starter</button>" in place and ">Extension</button>" in place,
      "Place holds Starter and Extension")
check("Place Starter" not in place and "Place Extension" not in place,
      "the Place buttons use those words only")
check(place.find(">Starter</button>") < place.find(">Extension</button>"),
      "Starter and Extension sit on one line")
check('class="row"' in place, "Starter and Extension share one line")
check("run_oval_shelving" not in wave and ">Oval Shelving</button>" not in wave,
      "the Wave tab has no Oval Shelving button")
check("Oval Shelving" not in menu and "run_oval_shelving" not in menu,
      "the Wave menu has no Oval Shelving item")
check(wave.find("<h2>Place</h2>") < wave.find("run_flex") < wave.find("<h2>Join</h2>") < wave.find("run_height"),
      "Flex sits directly under Place, then Join, then Height")
check("External 90 degree corner" in join and "Join to Lumen and Fabric" in join,
      "Join holds External 90 degree corner and Join to Lumen and Fabric")
check("run_wave_external" in join and "run_wave_product_join" in join,
      "Join uses the existing join actions")
check("run_artwork" in wave and "run_artwork_rotate" in wave and "run_artwork_reflect" in wave,
      "Wave artwork controls stay")
check(">Keyboard</button>" in wave and "Media Screen Small" in wave,
      "the other Wave controls stay")

lumen_html = html.split('id="panel-lumen"')[1].split('id="panel-ripple"')[0]
ripple_html = html.split('id="panel-ripple"')[1]
check("Rotate front artwork" in lumen_html and "Rotate rear artwork" in lumen_html,
      "Lumen Rotate stays split by side")
check("Rotate front artwork" in ripple_html and "Rotate rear artwork" in ripple_html,
      "Ripple Rotate stays split by side")
check("def rotate_selected!(forced_side = nil)" in rotate, "Rotate stays side by side")
check("Expected one GraphicHint per bay." in wave_bridge, "Wave wall artwork stays")
check("copy_exported_drawing!" in ripple and "RIPPLE-DOUBLE-SIDED-MODULE.skp" in ripple,
      "Ripple graphics stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
