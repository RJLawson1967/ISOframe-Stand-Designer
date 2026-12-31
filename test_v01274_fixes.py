#!/usr/bin/env python3
"""v0.1.277 regroups the panel boxes and lets Reflect flip back."""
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
door = (BASE / "products/fabric/universal_door.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.277'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0277" in dialog, "dialog key keeps v0201")
check('version = "0.1.277"' in pack, "the zip is version 0.1.277")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check("uv_counter_wrap_mesh" in (BASE / "wave_uv_bridge.rb").read_text(),
      "counter artwork can find the wrap again after Clear")

check(".counter h2 { font-size: 12px; margin: 0 0 6px; text-align: center; }" in html,
      "box titles are centred")
fabric = html.split('id="panel-fabric"')[1].split('id="panel-lumen"')[0]
check("fabric-rule titled" not in fabric, "the Artwork divider is gone")
check(">Universal Door with Window</button>" not in fabric, "the window door button is gone")
check("['Door window']" in door and "No window|Window" in door, "placing a universal door asks for the window")
for title in ("Place fabric walls", "Additional modules", "Accessories", "Base supports", "Media screens", "Artwork", "Counters"):
    check(f"<h2>{title}</h2>" in fabric, f"Fabric has a {title} box")
check(fabric.index("Place fabric walls") < fabric.index("Join…") < fabric.index("Additional modules")
      < fabric.index("Accessories") < fabric.index("Base supports") < fabric.index("Media screens")
      < fabric.index("<h2>Artwork</h2>") < fabric.index("<h2>Counters</h2>"),
      "Fabric boxes follow the requested order")
art = fabric.split("<h2>Artwork</h2>")[1].split("<h2>Counters</h2>")[0]
check(art.index("Apply artwork") < art.index("Clear artwork") < art.index("Rotate artwork")
      < art.index("Reflect artwork") < art.index("Apply rear artwork") < art.index("Rear Graphic"),
      "Fabric artwork buttons sit on the two requested lines")

wave = html.split('id="panel-wave"')[1].split('id="panel-fabric"')[0]
check("<h2>Spotlight</h2>" in wave and "Add Light Left" in wave and "<h2>Counters</h2>" in wave,
      "Wave groups the spotlight and the counters")
lumen = html.split('id="panel-lumen"')[1].split('id="panel-ripple"')[0]
check("<h2>Artwork</h2>" in lumen and lumen.index("Apply artwork front") < lumen.index("Rotate artwork"),
      "Lumen artwork sits in a box on two lines")
ripple_html = html.split('id="panel-ripple"')[1]
check("<h2>Counters</h2>" in ripple_html and "Case to Counter" in ripple_html and "Tube to Counter" in ripple_html,
      "Ripple counters sit in a Counters box")
check("<h2>Artwork</h2>" in ripple_html and ripple_html.index("Apply artwork") < ripple_html.index("Rotate artwork"),
      "Ripple artwork sits in a box on two lines")

check("showing_reflected" in rotate and "attach_host_samples!" in rotate.split("def reflect_run!")[1].split("def reflect_painted!")[0],
      "a second Reflect press starts from the picture already showing")
check("def reapply_wave_reflect!" in rotate and "wave_run_u_bounds" in rotate,
      "Wave flex puts the reflected picture back across the run")
check("sample[:u] = umin + umax - sample[:u]" in rotate, "the mirror stays in the vertical plane")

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
