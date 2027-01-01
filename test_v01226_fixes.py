#!/usr/bin/env python3
"""v0.1.226 keyboard artwork paints the nested Graphic Wrap. Source checks."""
from pathlib import Path
import hashlib
import zipfile

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "isoframe_stand_designer"
UPLOAD = Path("/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955/internal/uploads/Keyboard_Extension_Module_Grey_v2.skp")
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
main = (BASE / "main.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
tables = (BASE / "tables.rb").read_text()
artwork = (BASE / "artwork.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
geo = (BASE / "geometry.rb").read_text()
grey = BASE / "models/Keyboard_Extension_Module_Grey.skp"

check("EXTENSION_VERSION = '0.1.284'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0284" in dialog, "dialog key keeps v0201")
check('version = "0.1.284"' in pack, "the zip is version 0.1.226")

check(UPLOAD.is_file() and grey.is_file() and md5(UPLOAD) == md5(grey),
      "the bundled keyboard SKP is Richard's v2 drawing, unchanged")
raw = zipfile.ZipFile(grey).read("model.dat").decode("latin-1", "ignore")
check("Graphic Wrap" in raw, "the keyboard drawing contains the Graphic Wrap component")
check("keyboard attachment" in raw, "the keyboard drawing still contains the keyboard attachment")
check(not (BASE / "models/Keyboard_table_graphic_wrap.skp").exists(),
      "the separate wrap SKP stays out of the build")
check("Keyboard_table_graphic_wrap.skp" in pack, "the zip still bans the separate wrap SKP")

check("ISOframe Table Keyboard SKP v226" in tables, "keyboard bake cache uses the new drawing")
check("PLACE_CLOSER_MM = 19.5" in tables and "PLACE_LEFT_MM = 19.6" in tables,
      "keyboard position offsets stay locked")
check("apply_keyboard_orientation_correction" in tables, "keyboard orientation correction stays")
check("def follow_hosts!" in tables, "keyboard table host-follow stays")
check("find_keyboard_graphic_wrap_with_transform" in tables, "Graphic Wrap finder is nested in the table")

check("find_keyboard_graphic_wrap_with_transform" in wave_bridge, "artwork paints the nested Graphic Wrap")
check("ensure_graphic_wrap_target!" not in wave_bridge, "artwork does not place a separate wrap")
check("Keyboard Graphic Wrap missing." in wave_bridge, "artwork fails if the nested Graphic Wrap is missing")
check("active_path" in artwork, "artwork can use the keyboard table while it is open for editing")

check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")
startup = main.split("unless file_loaded?(__FILE__)")[1]
check(startup.index("load_files!") < startup.index("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')")
      < startup.index("AppMenu.install!"),
      "the bridge loads after load_files! and before AppMenu.install!")

for name in ("def apply_to_wall!", "def uv_span", "def uv_order", "def uv_draw",
             "def graphic_strip", "def reapply_after_rebuild!", "def clear_selected!"):
    check(name in bridge, f"Wave artwork keeps {name}")
check("18.5 / 25.4" in bridge and "22.5 / 25.4" in bridge, "Wave print origin stays")
check("GROUP_GRAPHIC = 'GraphicHint'" in geo, "Wave graphic group stays GraphicHint")
check("GRAPHIC_THICKNESS_MM = 3.0" in geo, "Wave graphic thickness stays 3 mm")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
