#!/usr/bin/env python3
"""v0.1.214 fabric external post overlay and return icon lines. Source checks."""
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
geo = (BASE / "products/fabric/geometry.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
lights = (BASE / "lights.rb").read_text()
ret = (BASE / "products/fabric/left_return.rb").read_text()
wave = (BASE / "geometry.rb").read_text()
side = (BASE / "products/fabric/side_feet.rb").read_text()
mid = (BASE / "products/fabric/mid_feet.rb").read_text()
screen = (BASE / "products/fabric/screen_holders.rb").read_text()
ret_src = ret

check("EXTENSION_VERSION = '0.1.220'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0220" in dialog, "dialog key keeps v0201")

check("18.5 mm left" in geo and "18.5 mm backwards" in geo,
      "Fabric External moves the secondary wall 18.5 mm left and back")
check("HALF_POST_MM" in geo and "left_dir.x * half - back_dir.x * half" in geo,
      "the corner shift uses the 18.5 mm half post")
check("Fabric External is for standard fabric walls only." in geo,
      "Fabric External still refuses fixed frames")
check("Fabric External needs graphics on one side only." in geo,
      "Fabric External still refuses graphics on both sides")
check("reapply_fabric_external_graphics!" in geo, "outside graphics still meet at the corner")

check("DROP_MM = 65.9" in flood and "STEM_MM = 50.0" in flood,
      "fabric floodlight placement stays the v0.1.213 drop and stem removal")
check("PLAN_CCW_UNDO_DEG = 20.1" in lights and "SHIFT_LEFT_MM = 70.7" in lights,
      "Wave flood yaw and position stay locked")
check("z_top = tip.mm" in geo and "GRAPHIC_THICKNESS_MM = 2.0" in const,
      "fabric graphic still matches the frame at 2 mm")
check("z_top = tip.mm" in ret, "return graphic height stays matched to the frame")
check("GRAPHIC_THICKNESS_MM = 3.0" in wave, "Wave graphic thickness stays 3 mm")
check("STRAIGHT_BUTT_MM = 2.0" in side, "fabric side feet rules stay")
check("FABRIC_EXTERNAL_MSG" in side and "fabric external corner" in side,
      "a side foot on a fabric external corner is refused and the user is told")
check("fabric_external_corner?(wall, spec[:end])" in side,
      "a side foot is refused only on the requested end, so the free end still takes a foot")
check("The other end of the same wall stays a free end." in side,
      "the free end of a fabric external wall is not treated as the corner")
check("FABRIC_EXTERNAL_MSG" in mid and "at_junction?" in mid,
      "a mid foot on a fabric external corner is refused only at that end post")
check("Feet along the rest of the rail stay allowed" in mid,
      "mid feet along the rest of a fabric external wall stay allowed")
check("foot_on_fabric_external?" in screen and "FABRIC_EXTERNAL_MSG" in screen,
      "a screen base support on a fabric external corner is refused")
check("MidFeet.at_junction?" in screen,
      "a screen foot is refused only when it sits on the corner post")
check("The free end of that wall, and feet along the rest of the wall, can still be placed." in html,
      "help says the free end and the rest of the wall still take a foot")
check("No base support can be placed where the two fabric graphics meet." in ret_src,
      "the return graphic junction still refuses a foot")
check("JUNCTION_MSG" in side and "JUNCTION_MSG" in mid,
      "return feet still use the graphic junction message")

check("transform: rotate(180deg)" in html, "return icons are rotated 180 degrees")
check("background: transparent" in html and ".return-icon .rt-front" in html,
      "return icons are thin wall lines with no infill")
check("Left-hand return module" in html and "Right-hand return module" in html,
      "left and right return hovers name the module")
check("Left and right return module" in html,
      "the left and right return hover names that module")
check("width: 32px" in html and "midi-icon" in html, "the landscape Midi icon stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
