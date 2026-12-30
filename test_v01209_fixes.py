#!/usr/bin/env python3
"""v0.1.212 fabric 2 mm sheets, return snap, RH and both returns, no rear graphic."""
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
fabric = (BASE / "products/fabric.rb").read_text()
ret = (BASE / "products/fabric/left_return.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()
ceil = (BASE / "products/fabric/ceiling.rb").read_text()
lumen_ceil = (BASE / "products/fabric/lumen_ceiling.rb").read_text()
wave = (BASE / "geometry.rb").read_text()

check("EXTENSION_VERSION = '0.1.266'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0266" in dialog, "dialog key keeps v0201")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness is 2 mm")
check("GRAPHIC_THICKNESS_MM = 3.0" in wave, "Wave graphic thickness stays 3 mm")
check(">Left-hand return</button>" in html and ">Right-hand return</button>" in html and ">Left and right hand return</button>" in html,
      "the three return buttons are on the panel")
check(html.index(">Left-hand return</button>") < html.index(">Right-hand return</button>") < html.index(">Left and right hand return</button>"),
      "Left-hand return, Right-hand return, and Left and right hand return sit in that order")
check("run_fabric_right_return" in dialog and "run_fabric_both_return" in dialog,
      "RH and both-return controls are wired")
check("Right-hand return" in menu and "Left and right hand return" in menu, "the Fabric menu has the three returns")
check("snap_width_mm" in ret and "snap_return_width_mm" in ret, "return widths use nearest-standard snap")
check("Keep" in ret and "special" in ret, "a special size can be kept")
check("Front width (mm)" in ret, "width entry matches fabric Midi typed millimetres")
check("KIND_RIGHT" in ret and "KIND_BOTH" in ret, "right-hand and both-side returns are drawn")
check("cannot take a fabric graphic on the rear" in fabric, "Rear Graphic refuses a return module")
check("LeftReturn.return_module?(wall)" in geo, "rear graphic placement refuses return modules")
check("LeftReturn::DEFN_PREFIX" in geo, "rear graphic restore refuses a return definition")
check("width: 168px" not in html, "button rows stay the same width as the tabs")
check("Point3d.new(-half, -half, 0)" in geo, "v0.1.207 corner posts still reach the floor")
check("stand_top_mm(height_key) - C::POST_MM" in ceil, "fabric ceiling panel stays on the underside")
check("TOO_TALL_PLACE" in lumen_ceil, "Lumen ceiling Maxi limit stays")
check("def join_walls_at_type!" in geo, "fabric join geometry stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
