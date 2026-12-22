#!/usr/bin/env python3
"""v0.1.207 corner posts to the floor, fabric ceiling underside, Lumen Maxi limit."""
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
geo = (BASE / "products/fabric/geometry.rb").read_text()
ceil = (BASE / "products/fabric/ceiling.rb").read_text()
lumen_ceil = (BASE / "products/fabric/lumen_ceiling.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()

check("EXTENSION_VERSION = '0.1.209'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0209" in dialog, "dialog key keeps v0201")
check("Point3d.new(-half, -half, 0)" in geo, "corner joining posts reach the floor")
check("tip.mm + sole" in geo, "corner joining post top stays at the post tip")
check("stand_top_mm(height_key) - C::POST_MM" in ceil, "fabric ceiling panel sits on the underside")
check("turn_panel_180_about_y!" in ceil, "fabric ceiling panel still turns around green Y")
check("TOO_TALL_PLACE" in lumen_ceil and "TOO_TALL_HEIGHT" in lumen_ceil,
      "Lumen ceiling refuses walls taller than Maxi")
check("allow_wall_height?" in frame, "raising a wall with a Lumen ceiling is refused")
check("UPRIGHT_FORWARD_MM = 18.5" in ceil, "fabric upright stays 18.5 mm forward")
check("UPRIGHT_FORWARD_MM = 37.0" in lumen_ceil, "Lumen upright stays 37 mm forward")
check("SCREEN_WIDTH_MM = 950.0" in ceil, "ceiling screen stays 950 mm wide")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
