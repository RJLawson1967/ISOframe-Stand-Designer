#!/usr/bin/env python3
"""v0.1.202 ceiling modules — source checks. Not a SketchUp run. Version gate follows the current build."""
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
check("EXTENSION_VERSION = '0.1.204'" in reg, "version")

ceil = (BASE / "products/fabric/ceiling.rb").read_text()
html = (BASE / "ui/dialog.html").read_text()
menu = (BASE / "ui/menu.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
main = (BASE / "main.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
consts = (BASE / "products/fabric/constants.rb").read_text()

check("Place ceiling module" in html, "panel button")
check("run_fabric_ceiling" in html and "run_fabric_ceiling" in dialog, "panel callback")
check("Place ceiling module" in menu, "menu item")
check("products/fabric/ceiling" in main, "ceiling file loads")
check("WIDTH_MM = 1000.0" in ceil, "ceiling is 1000 mm wide")
check("DEPTHS_MM = [2470.0, 3000.0]" in ceil, "depths 2470 and 3000")
check("2.47 m" in ceil and "3 m" in ceil, "panel asks only the depth")
check("double_left" in ceil and "double_right" in ceil, "double left and double right feet")
check("definition_for_fixed!" in ceil, "upright uses the fixed-frame geometry")
check("GROUP_PANEL" in ceil and "panel_top_mm" in ceil, "ceiling panel stays")
check("stand_top_mm" in ceil and "max_allowed_z_mm" in ceil, "flush stand-top rule")
check("Nothing on the module rises above" in ceil, "nothing protrudes above stand height")
check("Ceiling.sync_wall!" in frame, "ceiling height follows the back wall")
check("'midi' => 2270.0" in consts and "'ultra_maxi' => 3470.0" in consts,
      "fabric heights stay Midi, Maxi, Super-Maxi, Ultra-Maxi")
check("data-tab=\"isobar\"" not in html, "v0.1.201 ISObar tab stays hidden")
check("Place fixed frame module" in html, "v0.1.201 fixed frame button stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
