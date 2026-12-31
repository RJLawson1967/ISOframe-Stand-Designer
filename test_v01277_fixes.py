#!/usr/bin/env python3
"""v0.1.278 reflects Ripple front and rear apart, and places fittings on both sides."""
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
artwork = (BASE / "artwork.rb").read_text()
constants = (BASE / "products/fabric/constants.rb").read_text()
views = (BASE / "dimensioned_views.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.278'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0278" in dialog, "dialog key keeps v0201")
check('version = "0.1.278"' in pack, "the zip is version 0.1.278")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check("v278" in ripple, "Ripple definitions rebuild for this finish")
check("GRAPHIC_THICKNESS_MM = 2.0" in constants, "fabric graphics stay 2 mm")

ripple_html = html.split('id="panel-ripple"')[1]
wave = html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0]
fabric = html.split('id="panel-fabric"')[1].split('id="panel-lumen"')[0]
check("Reflect front artwork" in ripple_html and "Reflect rear artwork" in ripple_html,
      "Ripple Reflect is split by side")
check("Reflect artwork" not in ripple_html, "the Ripple tab has no shared Reflect button")
check("reflect_selected!(:front)" in dialog and "reflect_selected!(:rear)" in dialog,
      "each Ripple Reflect button flips only that side")
check("def artwork_side_faces" in rotate and "container_rear?" in rotate,
      "Reflect reads the rear group while walking down the module")
check("assign_ripple_slices!" in rotate and "hosts.all? { |host| ripple_host?(host) }" in rotate,
      "Ripple front and rear Reflect rebuild one picture across the run")
check("hosts.all? { |host| wave_host?(host) }" in rotate.split("def reflect_run!")[1].split("def reflect_painted!")[0],
      "Wave Reflect stays on the locked path")
check("Reflect artwork" in wave, "Wave keeps Reflect artwork")

check("Media screen front" in ripple_html and "Media screen rear" in ripple_html,
      "Ripple media screens have a front button and a rear button")
check("Apply spotlight front" in ripple_html and "Apply spotlight rear" in ripple_html,
      "Ripple spotlights have a front button and a rear button")
check("selected(DOUBLE)" in ripple and "A single-sided Ripple module has no rear." in ripple,
      "a rear fitting on a single-sided module shows an error")
check("def apply_spotlight_side!" in ripple and "turn_fitting!" in ripple and "Math::PI" in ripple,
      "the other spotlight button turns the same spotlight")
check("fitting_for(panel, ACC_SPOT)" in ripple.split("def apply_spotlight_side!")[1].split("def toggle_screen_side!")[0],
      "a double-sided module keeps one spotlight")

check(">Fabric frame</button>" in fabric and ">Fixed frame module</button>" in fabric,
      "Fabric frame buttons drop the word Place")
check("<h2>Place fabric walls</h2>" in fabric, "the Fabric section title stays")
check("Place fabric frame" not in fabric and "Place fixed frame module" not in fabric,
      "the old Fabric place labels are gone")

check("add_dimension_linear" in views and "Floor area" in views,
      "Dimensioned views add SketchUp dimensions and the floor area")
check("SCENE_PLAN" in views and "SCENE_FRONT" in views and "SCENE_SIDE" in views,
      "Plan, Front, and Side stay")

check("Table artwork applied (" not in artwork and "Counter artwork applied (" not in artwork,
      "the v0.1.275 table and counter messages stay gone")
check("keyboard_graphic_wrap_name?" in (BASE / "tables.rb").read_text(),
      "the keyboard wrap finder stays")
check("def uv_counter_wrap_mesh" in (BASE / "wave_uv_bridge.rb").read_text(),
      "the counter wrap fallback stays")

arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")
check("DOOR_OUTLINE_LIFT_MM = 10.0" in (BASE / "products/fabric/storage_drawing.rb").read_text(),
      "the storage door outline stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
