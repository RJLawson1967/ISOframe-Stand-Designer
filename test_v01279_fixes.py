#!/usr/bin/env python3
"""v0.1.279 moves the Lumen right-hand side at a 90, and relabels Ripple and Fabric."""
from hashlib import md5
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
menu = (BASE / "ui/menu.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
main = (BASE / "main.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
constants = (BASE / "products/fabric/constants.rb").read_text()
lumen = (BASE / "products/lumen/geometry.rb").read_text()
chains = (BASE / "products/lumen/chains.rb").read_text()
feet = (BASE / "products/lumen/feet.rb").read_text()
lumen_c = (BASE / "products/lumen/constants.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.285'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0285" in dialog, "dialog key keeps v0201")
check('version = "0.1.285"' in pack, "the zip is version 0.1.280")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check("v278" in ripple, "Ripple graphic definitions stay")
check("GRAPHIC_THICKNESS_MM = 2.0" in constants, "fabric graphics stay 2 mm")

check("left_static_pair" in chains and "JOIN_TYPE_INTERNAL_90" in chains,
      "an Internal 90 keeps the left-hand Lumen side still")
check("def pose_internal_90!" in lumen and "def pose_straight!" in lumen,
      "the locked Lumen corner pose stays")
check("internal_90" in (BASE / "products/lumen.rb").read_text()
      and "Straight (click together, no post)" in (BASE / "products/lumen.rb").read_text(),
      "Lumen join choices stay Internal 90 with the post, or Straight with no post")
check("reapply_join_artwork!" in lumen, "artwork on the Lumen run is drawn again after the join")

double = ripple.split("class DoublePlaceTool")[1].split("class CounterTool")[0]
check("prompt_place_height!" in ripple.split("def run_double!")[1].split("def install_erase_observer!")[0]
      and "apply_double_height!" in ripple,
      "the double-sided Ripple height dialog stays")
check("HEIGHT_LIST = '2.0 m|2.2 m'" in ripple, "the Ripple height choices stay 2.0 m or 2.2 m")

ripple_html = html.split('id="panel-ripple"')[1]
fabric = html.split('id="panel-fabric"')[1].split('id="panel-lumen"')[0]
check("<h2>Place</h2>" in ripple_html and ">Single sided module</button>" in ripple_html
      and ">Double sided module</button>" in ripple_html,
      "Ripple Place holds Single sided module and Double sided module")
check("<h2>Flexi link</h2>" in ripple_html and "Insert FlexiLink" in ripple_html
      and "Flex Link" in ripple_html,
      "Ripple Flexi link holds Insert FlexiLink and Flex Link")
check("run_ripple_rear" not in ripple_html and ">Rear Graphic</button>" not in ripple_html,
      "the Ripple tab has no rear graphic button")
check("Apply rear artwork" in ripple_html and "Reflect front artwork" in ripple_html
      and "Rotate front artwork" in ripple_html and "Clear artwork" in ripple_html,
      "Ripple artwork, Reflect, Rotate, and Clear stay")

check("<h2>Place</h2>" in fabric and ">Fabric wall</button>" in fabric,
      "Fabric Place starts with Fabric wall")
check(">LH return module</button>" in fabric and ">RH return module</button>" in fabric
      and ">L and RH return module</button>" in fabric,
      "Fabric return buttons use the new names")
check("Fabric wall" in menu and "LH return module" in menu and "Single sided module" in menu,
      "the menus use the new Fabric and Ripple names")
check("ripple.add_item('Rear Graphic')" not in menu, "the Ripple menu has no rear graphic item")

check("add_continuous_slab_along!" in lumen and "front_biased: true" in lumen,
      "the Lumen graphic face stays")
check("LumenGraphicFront" in lumen_c and "LumenGraphicRear" in lumen_c,
      "Lumen artwork still finds the front and rear sheets")
check("reapply_join_artwork!" in feet, "changing Lumen base supports still puts the artwork back")
check(">Base supports</button>" in html, "the Lumen Base supports button stays")

check("hosts.all? { |host| wave_host?(host) }" in rotate.split("def reflect_run!")[1].split("def reflect_painted!")[0],
      "Wave Reflect stays on the locked path")
arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")
check("copy_exported_drawing!" in ripple and "RIPPLE-DOUBLE-SIDED-MODULE.skp" in ripple,
      "Ripple graphics stay the exported Wave graphic")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
