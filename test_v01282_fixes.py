#!/usr/bin/env python3
"""v0.1.282 oval graphic slabs are not kept. The shelf returns to the v0.1.281 design."""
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
pack = (ROOT / "pack_release_zip.py").read_text()
main = (BASE / "main.rb").read_text()
oval = (BASE / "products/wave/oval_shelving.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.286'" in reg, "version")
check('version = "0.1.286"' in pack, "the zip is version 0.1.283")
check(not (BASE / "oval_artwork.rb").exists() and "oval_artwork" not in main,
      "the v0.1.282 oval artwork path is removed")
check("ensure_graphics!" not in oval and "GraphicHint Oval" not in oval,
      "place does not add graphic slabs")
check("v167" in oval and "shift_pelmet!" in oval and "paint_shelves!" in oval,
      "oval shelving placement, pelmet shift, and shelf paint stay the v0.1.281 design")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check(not (BASE / "ripple_uv_artwork.rb").exists(), "ripple_uv_artwork.rb stays removed")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
