#!/usr/bin/env python3
"""v0.1.243 Wave starter flow, Lumen place-and-join, and Fabric text buttons."""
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
pack = (ROOT / "pack_release_zip.py").read_text()
starter = (BASE / "tools/place_starter.rb").read_text()
extension = (BASE / "tools/place_extension.rb").read_text()
lumen = (BASE / "products/lumen.rb").read_text()
place = (BASE / "products/lumen/place_tool.rb").read_text()
frame = (BASE / "products/lumen/frame_size.rb").read_text()
menu = (BASE / "ui/menu.rb").read_text()
counter = (BASE / "products/fabric/counter.rb").read_text()
shelf = (BASE / "products/fabric/shelf.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
main = (BASE / "main.rb").read_text()
fabric = html.split('id="panel-fabric"')[1].split('id="panel-lumen"')[0]

check("EXTENSION_VERSION = '0.1.276'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0276" in dialog, "dialog key keeps v0201")
check('version = "0.1.276"' in pack, "the zip is version 0.1.243")

check("select_tool(PlaceExtensionTool.new)" in starter, "after the starter the tool switches to Place Extension")
check("draw_points([@ip.position], 8, 2, 'red')" in starter, "Place starter uses the fabric artwork dot")
check("draw_points([open_pt], 8, 2, 'red')" in extension and "line_stipple" in extension,
      "Place Extension uses the fabric artwork dot and the dotted line")
check("world_continue_end" in extension, "extensions still attach on the right free end")

check("Place Lumen module" in html and "Place Lumen module" in menu, "the Lumen place button is renamed")
check("def prompt_place_size!" in frame and "Place Lumen module" in frame,
      "Place Lumen module asks height and width first")
check("JOIN_TYPE_STRAIGHT" in place and "join_walls_with_feet!" in place,
      "each later Lumen click joins Straight to the previous module")
check("JOIN_TYPE_INTERNAL_90" in (BASE / "products/lumen/constants.rb").read_text(),
      "Internal 90 stays a Lumen join choice")
check("schedule_frame_size" not in place, "place does not ask the size again after each click")

check("icon-trial" not in fabric and "fabric-place-icon" not in fabric,
      "the Fabric tab has no icon buttons")
check("Place fabric frame" in fabric and "Left-hand return" in fabric,
      "the Fabric text buttons stay")
check("The shelf jumps to the bay" not in fabric, "the floating shelf help text is gone")
check("1000 mm tall, 500 mm deep" not in fabric and "Only that side is painted" not in fabric,
      "the counter section has no help text")
check(">Apply artwork</button>" in fabric.split('id="fabric-counter"')[1] and "run_fabric_counter_art" in fabric,
      "the counter has one Apply artwork button")
check("def run_artwork_face!" in counter, "Apply artwork paints the face that is clicked")
check("height: 42px" in html and fabric.count('class="action" onclick="isoRun(\'run_fabric_artwork\')"') == 1,
      "the fabric artwork buttons share one height")
check(">Apply artwork</button>" in fabric and ">Apply rear artwork</button>" in fabric
      and ">Clear artwork</button>" in fabric and ">Rotate artwork</button>" in fabric,
      "Place, Rear, Clear, and Rotate artwork are text buttons")

check("BEAM_LIFT_MM = 110.0" in shelf, "the shelf beams stay 110 mm higher")
check("def finish_joined_run!" in ripple and "restore_link_art!(link)" in ripple,
      "the shared Ripple finish and FlexiLink artwork stay")
check("mat.color" not in wave_bridge, "the artwork wave_bridge leaves the material colour alone")
check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")
check("uv_artwork_bridge.rb" in pack and "uv_artwork_kit/main.rb" in pack
      and "uv_artwork_kit/uv_artwork_bridge.rb" in pack,
      "the zip requires the bridge and both kit files")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
