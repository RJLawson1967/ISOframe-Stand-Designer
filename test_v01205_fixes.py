#!/usr/bin/env python3
"""v0.1.205 ceiling flip, 18.5 mm wall clearance, 950 mm screen, panel rows."""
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
dialog = (BASE / "ui/dialog.rb").read_text()
menu = (BASE / "ui/menu.rb").read_text()
ceil = (BASE / "products/fabric/ceiling.rb").read_text()
lumen_ceil = (BASE / "products/fabric/lumen_ceiling.rb").read_text()

check("EXTENSION_VERSION = '0.1.208'" in reg, "version")
check("turn_panel_180_about_y!" in ceil, "fabric ceiling panel is turned 180 degrees about green Y")
check("fabric faces down" in ceil, "fabric ceiling artwork faces down")
check("WALL_CLEAR_MM = 18.5" in ceil, "fabric ceiling sits 18.5 mm off the wall")
check("WALL_CLEAR_MM = 18.5" in lumen_ceil, "Lumen ceiling sits 18.5 mm off the wall")
check("WALL_CLEAR_MM = 37.0" not in lumen_ceil, "Lumen ceiling is not moved a full 37 mm")
check("FRAME_MM = 37.0" in lumen_ceil, "Lumen ceiling frame is 37 mm square")
check("FRAME_THICK_MM" not in lumen_ceil and "FRAME_DEPTH_MM" not in lumen_ceil,
      "Lumen ceiling no longer uses the thin 15 mm / 74 mm frame")
check("SCREEN_WIDTH_MM = 950.0" in ceil and "fit_screen_width!" in ceil,
      "ceiling media screen is scaled to 950 mm wide")
check("width: 168px" not in html, "no button row stays at the old 168 px width")
check(".tabs {" in html and "width: 100%" in html, "tab row sets the panel width")
check("width: 100%" in html, "button rows use the tab-row width")
check(html.index('id="instructions-btn"') > html.index('id="panel-foot"'),
      "Instructions is at the very bottom of the panel")
check("Post mount" in html and ">Ceiling</button>" in html, "Ceiling sits on the media-screen row")
check(">Ceiling media screen</button>" not in html, "the old Ceiling media screen button is gone")
check("run_fabric_ceiling_screen" in html and "run_fabric_screen_post" in html,
      "Ceiling still places the ceiling media screen")
check("fabric-wall-icon" in html and "Place fabric Midi, 900 by 2270" in html,
      "Place fabric icon and hover text stay")
check("Place Fabric Midi (900×2270)" in html, "existing fabric place button stays")
check("Instructions" in html and "isoOpenInstructions" in html, "Instructions stays")
check('id="panel-foot"' in html, "Parts List and Publish stay on every tab")
check("class SlideTool" in ceil and "class SlideTool" in lumen_ceil, "ceiling slide stays")
check("v0201" in dialog, "panel cache key still carries v0201")
check("Ceiling" in menu, "Ceiling menu item stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
