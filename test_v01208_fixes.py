#!/usr/bin/env python3
"""v0.1.212 left-hand return panel — source checks. Not a SketchUp run."""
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
main = (BASE / "main.rb").read_text()
fabric = (BASE / "products/fabric.rb").read_text()
ret = (BASE / "products/fabric/left_return.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()
ceil = (BASE / "products/fabric/ceiling.rb").read_text()
lumen_ceil = (BASE / "products/fabric/lumen_ceiling.rb").read_text()

check("EXTENSION_VERSION = '0.1.266'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0266" in dialog, "dialog key keeps v0201")
check("Left-hand return" in html, "Fabric tab has Left-hand return")
check("run_fabric_left_return" in html and "run_fabric_left_return" in dialog,
      "the Left-hand return control is wired")
check("Left-hand return" in menu, "Fabric menu has Left-hand return")
check("products/fabric/left_return" in main, "left return file is loaded")
check("run_place_left_return!" in fabric, "Fabric starts the left-hand return")
check("FRONT_START_MM = 900.0" in ret and "RETURN_START_MM = 400.0" in ret,
      "starting size is 900 mm front and 400 mm return")
check("snap_return_width_mm" in ret and "Front width (mm)" in ret,
      "return widths are typed in millimetres and snap to the nearest standard")
check("Keep" in ret and "special" in ret, "a special size can be kept")
check("width_allowed?" in ret and "MIN_WIDTH_MM" in ret, "any typed width is accepted above the minimum")
check("HEIGHT_CHOICES" in ret, "height uses the standard fabric heights")
check("FabricGraphicReturn" in ret, "the return has its own outside fabric sheet")
check("front + sheet" in ret and "g_out" in ret, "the two outside sheets run to the corner")
check("Right-hand return" in html and "Left and right hand return" in html,
      "Right-hand return and Left and right hand return sit with Left-hand return")
check("LeftReturn.prompt_selected!" in frame, "Height / Width can resize a left-hand return")
check("width: 168px" not in html, "button rows stay the same width as the tabs")
check(".tabs {" in html and "width: 100%" in html, "tab row sets the panel width")
check("Point3d.new(-half, -half, 0)" in geo, "v0.1.207 corner posts still reach the floor")
check("stand_top_mm(height_key) - C::POST_MM" in ceil, "fabric ceiling panel stays on the underside")
check("TOO_TALL_PLACE" in lumen_ceil, "Lumen ceiling Maxi limit stays")
check("def join_walls_at_type!" in geo, "fabric join geometry stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
