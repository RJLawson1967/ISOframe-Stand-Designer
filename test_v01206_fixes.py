#!/usr/bin/env python3
"""v0.1.206 ceiling fronts, green-axis panel turn, and beam shift."""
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
html = (BASE / "ui/dialog.html").read_text()
ceil = (BASE / "products/fabric/ceiling.rb").read_text()
lumen_ceil = (BASE / "products/fabric/lumen_ceiling.rb").read_text()

check("EXTENSION_VERSION = '0.1.218'" in reg, "version")
check("turn_panel_180_about_y!" in ceil, "fabric ceiling panel turns 180 degrees")
check("Vector3d.new(0, 1, 0)" in ceil, "the turn is around the green Y axis")
check("Vector3d.new(1, 0, 0)" not in ceil, "the panel is not turned around red X")
check("face_panel_down!" in ceil, "the fabric ceiling graphic faces down")
check("UPRIGHT_FORWARD_MM = 18.5" in ceil, "fabric upright moves 18.5 mm forward")
check("ensure_rear_graphic_on_definition!" in ceil, "fabric upright has a rear graphic")
check("ceiling_upright_definition!" in ceil, "ceiling upright uses its own definition")
check("UPRIGHT_FORWARD_MM = 37.0" in lumen_ceil, "Lumen upright moves 37 mm forward")
check("BEAM_SHIFT_MM = 200.0" in ceil, "screen beams shift 200 mm")
check("SCREEN_WIDTH_MM = 950.0" in ceil, "ceiling screen stays 950 mm wide")
check("WALL_CLEAR_MM = 18.5" in ceil and "WALL_CLEAR_MM = 18.5" in lumen_ceil,
      "both ceiling modules stay 18.5 mm off the wall")
check("width: 168px" not in html, "panel layout stays the v0.1.205 full-width rows")
check('id="instructions-btn"' in html and ">Ceiling</button>" in html, "panel buttons stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
