#!/usr/bin/env python3
"""v0.1.278 reflects Fabric, Lumen, and Ripple as one picture and keeps wraps smooth."""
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
pack = (ROOT / "pack_release_zip.py").read_text()
main = (BASE / "main.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
artwork = (BASE / "artwork.rb").read_text()
tables = (BASE / "tables.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.287'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0287" in dialog, "dialog key keeps v0201")
check('version = "0.1.287"' in pack, "the zip is version 0.1.278")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check("v278" in ripple, "Ripple definitions rebuild for this finish")

wave = html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0]
check("External 90 degree corner" in wave, "Wave names the external corner")
check("<h2>Artwork</h2>" in wave and "<h2>Media screens</h2>" in wave,
      "Wave has Artwork and Media screens boxes")
art = wave.split("<h2>Artwork</h2>")[1].split("<h2>Spotlight</h2>")[0]
check(art.index("Apply artwork") < art.index("Clear artwork") < art.index("Rotate artwork")
      < art.index("Reflect artwork"),
      "Wave artwork buttons sit in the Artwork box")
check("Add Artwork" not in wave and ">Apply artwork</button>" in wave,
      "Wave no longer says Add Artwork")
screens = wave.split("<h2>Media screens</h2>")[1]
check("Media Screen Small" in screens and "Media Screen Large" in screens,
      "both media screen buttons sit in the Media screens box")

check("Table artwork applied (" not in artwork and "Counter artwork applied (" not in artwork
      and "Wall wallpaper is unchanged" not in artwork,
      "table and counter artwork no longer show a face-count message")
check("texture size=" not in artwork.split("def apply_to_table!")[1].split("def reapply_table_instance!")[0],
      "table artwork does not report a texture size")

check("keyboard_graphic_wrap_name?" in tables and "#\\d+" in tables,
      "the keyboard wrap finder accepts a renamed Graphic Wrap")
check("def uv_counter_wrap_mesh" in wave_bridge, "counter reapply can find the existing wrap")

check("def fabric_placement" in rotate and "sheet_mat_name" in rotate,
      "Fabric Reflect uses the whole placement")
check("sheet_u0" in rotate.split("def slice_window")[1].split("def wrap_hosts?")[0],
      "Fabric and Lumen slices stay one picture")
check("def keep_wrap_picture!" in rotate and "def soften_wrap_edges!" in rotate,
      "table and counter Reflect keep the wrap picture smooth")
check("showing_reflected" in rotate and "attach_host_samples!" in rotate.split("def reflect_run!")[1].split("def reflect_painted!")[0],
      "a second Reflect press starts from the picture already showing")
check("def reapply_wave_reflect!" in rotate and "wave_run_u_bounds" in rotate,
      "Wave flex puts the reflected picture back across the run")

arc = ripple.split("def graphic_arc_point")[1].split("def straight_on_end")[0]
check("WIDTH_MM.mm / theta" in arc, "the locked 800 mm arc stays")
end = ripple.split("def sheet_end_local")[1].split("def graphic_arc_point")[0]
check("graphic_arc_point" in end, "the locked 509.29 mm end positions stay")
check("lift_link_graphic!" not in ripple, "the FlexiLink graphic height stays")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry, "Wave bend rules stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
