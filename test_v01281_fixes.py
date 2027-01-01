#!/usr/bin/env python3
"""v0.1.281 splits Lumen and Ripple Rotate by side. Oval shelving has no GraphicHint."""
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
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
oval = (BASE / "products/wave/oval_shelving.rb").read_text()

check("EXTENSION_VERSION = '0.1.281'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0281" in dialog, "dialog key keeps v0201")
check('version = "0.1.281"' in pack, "the zip is version 0.1.281")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check("GRAPHIC_THICKNESS_MM = 2.0" in constants, "fabric graphics stay 2 mm")

lumen_html = html.split('id="panel-lumen"')[1].split('id="panel-ripple"')[0]
ripple_html = html.split('id="panel-ripple"')[1]
wave = html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0]
check("Rotate front artwork" in lumen_html and "Rotate rear artwork" in lumen_html,
      "Lumen Rotate is split by side")
check("Rotate artwork" not in lumen_html, "the Lumen tab has no shared Rotate button")
check("Rotate front artwork" in ripple_html and "Rotate rear artwork" in ripple_html,
      "Ripple Rotate is split by side")
check("Rotate artwork" not in ripple_html, "the Ripple tab has no shared Rotate button")
check("run_lumen_rotate_front" in dialog and "run_lumen_rotate_rear" in dialog
      and "run_ripple_rotate_front" in dialog and "run_ripple_rotate_rear" in dialog
      and "rotate_selected!(:front)" in dialog and "rotate_selected!(:rear)" in dialog,
      "each Rotate button turns only that side")
check("lumen.add_item('Rotate front artwork')" in menu
      and "lumen.add_item('Rotate rear artwork')" in menu
      and "lumen.add_item('Rotate artwork')" not in menu,
      "the Lumen menu uses Rotate front artwork and Rotate rear artwork")
check("ripple.add_item('Rotate front artwork')" in menu
      and "ripple.add_item('Rotate rear artwork')" in menu
      and "ripple.add_item('Rotate artwork')" not in menu,
      "the Ripple menu uses Rotate front artwork and Rotate rear artwork")
check("Reflect front artwork" in lumen_html and "Reflect rear artwork" in lumen_html,
      "Lumen Reflect stays split by side")
check("Reflect front artwork" in ripple_html and "Reflect rear artwork" in ripple_html,
      "Ripple Reflect stays split by side")
check("Rotate artwork" in wave, "Wave keeps Rotate artwork")
check("def rotate_selected!(forced_side = nil)" in rotate
      and "row_graphic_side(row) == side" in rotate.split("def rotate_run!")[1].split("def side_turns_key")[0],
      "side Rotate turns only that side of the joined run")
check("expand_lumen_run" in rotate.split("def expand_joined")[1].split("def rotate_run!")[0],
      "Rotate still expands a joined Lumen run")
check("double_wallpaper_members" in rotate.split("def expand_joined")[1].split("def rotate_run!")[0],
      "Rotate still expands a joined double-sided Ripple run")
check("inputbox" not in rotate.split("def rotate_selected!")[1].split("def rotate_title")[0],
      "Rotate does not ask which side")

check("Expected one GraphicHint per bay." in bridge,
      "Wave apply still requires one GraphicHint per bay")
check("Expected one GraphicHint per bay." in wave_bridge,
      "the Wave UV bridge still requires one GraphicHint per bay")
check("GROUP_GRAPHIC" in oval or "GraphicHint" not in oval,
      "oval shelving placement does not add a GraphicHint")
check((BASE / "models/Oval_Shelving_Extension_Module.skp").is_file(),
      "the oval shelving drawing stays")

reflect_assign = rotate.split("def assign_reflect_picture!")[1].split("def fabric_placement")[0]
check("lumen_host?" in reflect_assign and "assign_lumen_slices!" in reflect_assign,
      "Lumen Reflect still rebuilds one picture across the joined run")
check("assign_ripple_slices!" in rotate and "hosts.all? { |host| ripple_host?(host) }" in rotate,
      "Ripple Reflect stays on the joined-run picture")
check("hosts.all? { |host| wave_host?(host) }" in rotate.split("def reflect_run!")[1].split("def reflect_painted!")[0],
      "Wave Reflect stays on the locked path")

check("left_static_pair" in chains and "JOIN_TYPE_INTERNAL_90" in chains,
      "an Internal 90 keeps the left-hand Lumen side still")
check("add_continuous_slab_along!" in lumen and "front_biased: true" in lumen,
      "the Lumen graphic face stays")
check("LumenGraphicFront" in lumen_c and "LumenGraphicRear" in lumen_c,
      "Lumen artwork still finds the front and rear sheets")
check("reapply_join_artwork!" in feet, "changing Lumen base supports still puts the artwork back")
check(">Base supports</button>" in html, "the Lumen Base supports button stays")
check(">Single sided module</button>" in ripple_html and ">Fabric wall</button>" in html,
      "the v0.1.279 panel labels stay")

arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")
check("copy_exported_drawing!" in ripple and "RIPPLE-DOUBLE-SIDED-MODULE.skp" in ripple,
      "Ripple graphics stay the exported Wave graphic")
check("v278" in ripple, "Ripple graphic definitions stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
