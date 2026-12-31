#!/usr/bin/env python3
"""v0.1.233 flex and join artwork stay, counter wraps take one picture, fabric counters use the new drawings."""
from pathlib import Path
import hashlib

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "isoframe_stand_designer"
fails = []


def check(cond, msg):
    if cond:
        print(f"ok   {msg}")
    else:
        print(f"FAIL {msg}")
        fails.append(msg)


def md5(path):
    return hashlib.md5(path.read_bytes()).hexdigest()


reg = (ROOT / "isoframe_stand_designer.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
geometry = (BASE / "products/lumen/geometry.rb").read_text()
chains = (BASE / "products/lumen/chains.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
counter = (BASE / "products/fabric/counter.rb").read_text()
main = (BASE / "main.rb").read_text()
wave = (BASE / "products/wave.rb").read_text()
tables = (BASE / "tables.rb").read_text()
bridges = (BASE / "products/lumen/bridges.rb").read_text()

check("EXTENSION_VERSION = '0.1.276'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0276" in dialog, "dialog key keeps v0201")
check('version = "0.1.276"' in pack, "the zip is version 0.1.233")

check("mat.color" not in wave_bridge, "the artwork wave_bridge leaves the material colour alone after the texture loads")
check("def remember_link_art!" in ripple and "restore_link_art!(link)" in ripple,
      "a flexed FlexiLink keeps the stored picture and draws it again")
check(ripple.count("Ripple.restore_link_art!(@link)") >= 2,
      "the picture is drawn again after the flex rebuild finishes")
check("def reapply_join_artwork!" in geometry and "reapply_join_artwork!" in chains,
      "Lumen artwork is drawn again after a join change")
check("def apply_ripple_wrap!" in wave_bridge and "Artwork.apply_ripple_wrap!" in ripple,
      "case and tube counters use the continuous UV kit")
check("map_wrap_faces_like_wall!" not in ripple.split("def apply_wrap!", 1)[1].split("def wrap_faces", 1)[0],
      "case and tube artwork is no longer painted one facet at a time")
check("uv_material(piece.model, path)" in wave_bridge, "counter artwork loads the picture the same way Wave does")

check(md5(BASE / "models/500mm counter without shelf.skp") == "4ab5a0373d9010305e5e83a6d832d8c5",
      "the working 500 mm counter without a shelf stays")
expected = {
    "500mm counter with self.skp": "41458313e90749679d7b95170c196000",
    "500mm counter with door and shelf.skp": "5db7192327512bcd47dd5b6203e4274d",
    "800mm counter without shelf.skp": "a90cf5a1d9386a8e4d816c4cab193e56",
    "800mm counter with shelf.skp": "a0bdfdea3826cded7953388ff3e377c5",
    "800mm counter with shelf and door.skp": "6741f4668a1d2608795a25d584ead38a",
    "1000mm counter without shelf.skp": "61b8e308e31bcf81d257a23fa42b5fd9",
    "1000mm counter with shelf.skp": "42afdddb17978634392d10101d7ade56",
    "1000mm counter with shelf and door.skp": "235629d0282cb7c84fd2868f3c7c0b54",
}
for name, digest in expected.items():
    check(md5(BASE / "models" / name) == digest, f"{name} is the new drawing")
    check(name in counter, f"the fabric counter places {name}")
check("DEFN_VERSION = 'v233'" in counter, "a placed counter picks up the new drawing")
check("Front Graphic" in counter and "Left Graphic" in counter and "Right Graphic" in counter,
      "artwork still goes on the named graphic components")

check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")
check("Artwork.prompt_and_add!" in wave, "Wave artwork entry stays")
check("shift_right_run!" in bridges, "the right-run width push stays")
check("['Internal 90°', 'Straight 180°']" in bridges,
      "Lumen join choices stay Internal 90 and Straight")
check(md5(BASE / "models/Keyboard_Extension_Module_Grey.skp") == "a13ba80cf90a4af8ee4e48c3fd46806b",
      "the keyboard drawing stays Richard's v2 file")
check("PLACE_CLOSER_MM = 19.5" in tables and "PLACE_LEFT_MM = 19.6" in tables,
      "keyboard position offsets stay locked")
check("v276" in ripple and "WIDTH_MM" in ripple, "the FlexiLink sheet size stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
