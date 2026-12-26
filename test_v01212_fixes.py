#!/usr/bin/env python3
"""v0.1.212 fabric floodlight and screen-support delete. Source checks."""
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
main = (BASE / "main.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
lights = (BASE / "lights.rb").read_text()
screen = (BASE / "products/fabric/screen_holders.rb").read_text()
wave = (BASE / "geometry.rb").read_text()

check("EXTENSION_VERSION = '0.1.223'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0223" in dialog, "dialog key keeps v0201")
check("products/fabric/floodlight" in main, "fabric floodlight is loaded")
check(">Floodlight<" in html and "run_fabric_floodlight" in html, "Fabric button is named Floodlight")
check("run_fabric_floodlight" in dialog, "Floodlight button is wired")
check("Lights.flood_definition!" in flood and "LED_Flood_Light.skp" in lights,
      "fabric floodlight uses the Wave LED_Flood_Light.skp")
check("PLAN_CCW_UNDO_DEG = 20.1" in lights and "SHIFT_LEFT_MM = 70.7" in lights and "SHIFT_DOWN_MM = 10.0" in lights,
      "Wave flood yaw and position stay locked")
check("SlideTool" in flood and "Slide the floodlight along the top" in flood,
      "floodlight slides along the top of the wall")
check("sweep_orphan_feet!" in screen and "erase_feet_for_pid!" in screen,
      "deleting a media screen deletes its base supports")
check("SCREEN_RGB = [77, 78, 77]" in screen, "screen colour stays RGB 77, 78, 77")
check("GRAPHIC_THICKNESS_MM = 3.0" in wave, "Wave graphic thickness stays 3 mm")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
