#!/usr/bin/env python3
"""v0.1.287: Publish Front, Side, and Isometric are SketchUp PNG pictures."""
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
publish = (BASE / "parts/publish.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.287'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0287" in dialog, "dialog key keeps v0201")
check('version = "0.1.287"' in pack, "the zip is version 0.1.287")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")

check("VIEW_W = 3000" in publish and "VIEW_H = 2000" in publish,
      "Publish pictures are 3000 by 2000 pixels")
check("view.write_image(" in publish and "antialias: true" in publish,
      "Publish saves SketchUp views with anti-alias on")
check("BackgroundColor" in publish and "DisplayShadows" in publish,
      "Publish sets a white background and turns shadows off")
check("transparent: false" in publish, "Publish pictures are not transparent")
check("plan_commands" in publish, "the plan drawing stays")
check("not a SketchUp screenshot" not in publish, "the PDF no longer says the views are drawings")
check("SketchUp views of the stand" in publish, "the PDF names the SketchUp views")
check("-front.png" in publish and "-side.png" in publish and "-isometric.png" in publish,
      "Publish also saves the three PNG pictures")
check("These are not a SketchUp screenshot" not in publish, "box-drawing caption is gone")
check("render(boxes" not in publish, "Publish no longer paints box drawings")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
