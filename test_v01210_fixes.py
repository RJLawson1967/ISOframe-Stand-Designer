#!/usr/bin/env python3
"""v0.1.212 return accessories and 1 mm graphic gap. Source checks."""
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
ret = (BASE / "products/fabric/left_return.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()
side = (BASE / "products/fabric/side_feet.rb").read_text()
mid = (BASE / "products/fabric/mid_feet.rb").read_text()
screen = (BASE / "products/fabric/screen_holders.rb").read_text()
ceil = (BASE / "products/fabric/ceiling.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
fabric = (BASE / "products/fabric.rb").read_text()
wave = (BASE / "geometry.rb").read_text()

check("EXTENSION_VERSION = '0.1.223'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0223" in dialog, "dialog key keeps v0201")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("GRAPHIC_FRONT_CLEARANCE_MM = 1.0" in const, "fabric graphic clearance stays 1 mm")
check("GRAPHIC_THICKNESS_MM = 3.0" in wave, "Wave graphic thickness stays 3 mm")
check("front + C::GRAPHIC_FRONT_CLEARANCE_MM" in ret, "left return sheet sits 1 mm off the posts")
check("-C::GRAPHIC_FRONT_CLEARANCE_MM" in ret, "right return sheet sits 1 mm off the posts")
check("accessory_hosts_in_selection" in frame, "base supports and screens can select a return")
check("accessory_hosts_in_selection" in side and "accessory_hosts_in_selection" in mid,
      "side and mid base supports accept a return module")
check("accessory_hosts_in_selection" in screen, "media screens accept a return module")
check("LeftReturn.return_module?(ent)" in ceil, "ceiling modules accept a return module")
check("JUNCTION_MSG" in ret and "JUNCTION_MSG" in side and "JUNCTION_MSG" in mid,
      "no base support sits where the two graphics meet")
check("nearest_run" in ret, "a slide picks the nearest return run")
check("cannot take a fabric graphic on the rear" in fabric, "Rear Graphic still refuses a return module")
check("LeftReturn.return_module?(wall)" in geo, "rear graphic placement still refuses return modules")
check("width: 168px" not in html, "button rows stay the same width as the tabs")
check("def join_walls_at_type!" in geo, "fabric join geometry stays")
check("stand_top_mm(height_key) - C::POST_MM" in ceil, "fabric ceiling panel stays on the underside")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
