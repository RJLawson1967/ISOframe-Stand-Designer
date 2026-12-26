#!/usr/bin/env python3
"""v0.1.212 media screen supports and post-mount screen colour. Source checks."""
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
screen = (BASE / "products/fabric/screen_holders.rb").read_text()
ceil = (BASE / "products/fabric/ceiling.rb").read_text()
wave = (BASE / "geometry.rb").read_text()

check("EXTENSION_VERSION = '0.1.220'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0220" in dialog, "dialog key keeps v0201")
check("SCREEN_RGB = [77, 78, 77]" in screen, "screen colour is RGB 77, 78, 77")
check("FRAME_RGB = [20, 19, 19]" in screen, "screen frame stays the drawn black")
check("paint_post_screen!" in screen and "paint_post_screen!" in ceil,
      "post mount and ceiling screens are painted")
check("add_outward_screen!" in screen, "the aisle side of the post-mount screen is painted")
check("strip_drawn_feet!" in screen and "sync_slide_feet!" in screen,
      "single and double replace the drawn feet")
check("MidFeet.load_foot" in screen and "add_post_foot!" in screen,
      "screen supports use the mid single foot")
check("graphic_front_mm - ymin" in screen, "post-mount placement stays on the graphic front")
check("DRAWING_HEIGHT_MM" in screen and "height_scale" in screen,
      "screen height stays at the drawing")
check("SCREEN_WIDTH_MM = 950.0" in ceil, "ceiling screen stays 950 mm wide")
check("GRAPHIC_THICKNESS_MM = 3.0" in wave, "Wave graphic thickness stays 3 mm")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
