#!/usr/bin/env python3
"""v0.1.285 keeps a joined picture as one image, and asks Ripple height before the click."""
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
rotate = (BASE / "artwork_rotate.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
lumen = (BASE / "products/lumen.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.285'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0285" in dialog, "dialog key keeps v0201")
check('version = "0.1.285"' in pack, "the zip is version 0.1.285")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")

ripple_html = html.split('id="panel-ripple"')[1]
art = ripple_html.split("<h2>Artwork</h2>")[1].split('<p class="hint">')[0]
check(art.index("Apply front artwork") < art.index("Apply rear artwork")
      < art.index("Rotate front artwork") < art.index("Rotate rear artwork")
      < art.index("Reflect front artwork") < art.index("Reflect rear artwork")
      < art.index("Clear artwork"),
      "Ripple Artwork order is apply, rotate, reflect, then Clear artwork")
check(">Apply front artwork</button>" in art and ">Apply rear artwork</button>" in art
      and art.index("Apply front artwork") < art.index("</div>")
      and "Clear artwork" not in art.split("Reflect rear artwork")[0],
      "Apply front artwork and Apply rear artwork share the first line")
check('onclick="isoRun(\'run_ripple_art_clear\')">Clear artwork</button>' in art
      and "art-row" not in art.split("Reflect rear artwork")[1],
      "Clear artwork is one full-width button under the six artwork buttons")
check("ripple.add_item('Apply front artwork')" in menu, "the Ripple menu says Apply front artwork")

place = ripple.split("def run_place!")[1].split("def run_double!")[0]
double = ripple.split("def run_double!")[1].split("def install_erase_observer!")[0]
check("prompt_place_height!" in place and "select_tool(PlaceTool.new)" in place
      and place.index("prompt_place_height!") < place.index("select_tool(PlaceTool.new)"),
      "single-sided Place asks the height before the click")
check("prompt_place_height!" in double and "select_tool(DoublePlaceTool.new)" in double
      and double.index("prompt_place_height!") < double.index("select_tool(DoublePlaceTool.new)"),
      "double-sided Place asks the height before the click")
check("HEIGHT_LIST = '2.0 m|2.2 m'" in ripple, "the Ripple height choices stay 2.0 m or 2.2 m")
check("schedule_height_ask" not in ripple.split("def place_at")[1].split("def schedule_height_ask")[0],
      "the first click places at the height already chosen")
check("def run_place_midi!" in lumen and "FrameSize.prompt_place_size!" in lumen,
      "Lumen placement still asks for size before the tool")

paint = wave_bridge.split("def ripple_paint_side!")[1].split("def bent_print_segment")[0]
check("axis.reverse" in paint and "link_instance?" in paint,
      "Ripple front artwork paints the viewer side and rear artwork paints the rear")
check("def graphic_strip" in wave_bridge and "front_biased: true" in ripple,
      "Ripple graphics stay the exported Wave graphic")

joined = rotate.split("def joined_picture!")[1].split("def picture_already_changed?")[0]
check("joined_picture!" in rotate.split("def rotate_run!")[1].split("def side_turns_key")[0],
      "Rotate keeps the joined picture as one image")
check("joined_picture!" in rotate.split("def reflect_run!")[1].split("def reflect_painted!")[0],
      "Reflect keeps the joined picture as one image")
check("assign_lumen_slices!" in rotate.split("def assign_continuous_samples!")[1].split("def wave_host?")[0]
      and "assign_ripple_slices!" in rotate.split("def assign_continuous_samples!")[1].split("def wave_host?")[0],
      "a repeated read is rebuilt as one Lumen or Ripple picture")
check("keep_wrap_picture!" in joined, "a table or counter wrap stays the picture already placed")
check("expand_lumen_run" in rotate.split("def expand_joined")[1].split("def rotate_run!")[0],
      "Rotate still expands a joined Lumen run")
check("lumen_host?" in rotate.split("def assign_reflect_picture!")[1].split("def fabric_placement")[0],
      "Lumen Reflect still knows the joined run")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
