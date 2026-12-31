#!/usr/bin/env python3
"""v0.1.226 keyboard artwork paints the gray module apron. Source checks."""
from pathlib import Path
import zipfile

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

check("EXTENSION_VERSION = '0.1.280'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0280" in dialog, "dialog key keeps v0201")
check('version = "0.1.280"' in pack, "the zip is version 0.1.226")

check(not (BASE / "models/Keyboard_table_graphic_wrap.skp").exists(),
      "Keyboard_table_graphic_wrap.skp is deleted from the build")
check((BASE / "models/Keyboard_Extension_Module_Grey.skp").is_file(),
      "Keyboard_Extension_Module_Grey.skp stays")
check("Keyboard_table_graphic_wrap.skp" in pack, "the zip bans the separate wrap SKP")

check("ensure_graphic_wrap_target!" not in wave_bridge, "keyboard artwork does not call the wrap placer")
check("uv_keyboard_apron" in wave_bridge and "uv_apron_mesh" in wave_bridge,
      "keyboard artwork paints the nested Graphic Wrap")
check("find_keyboard_graphic_wrap_with_transform" in wave_bridge,
      "the keyboard paint target is the nested Graphic Wrap")
check("add_instance(d,Geom::Transformation.new)" not in wave_bridge
      and "add_instance(d, Geom::Transformation.new)" not in wave_bridge,
      "artwork does not place a temporary table at the model origin")
check("node.transformation" in wave_bridge.split("def uv_detach_template")[1].split("def uv_wrap")[0],
      "the temporary copy stays on the clicked table")

ensure = tables.split("def ensure_graphic_wrap_target!")[1].split("\n      def ")[0]
check("definitions.load" not in ensure and "add_instance" not in ensure
      and "graphic_wrap_skp_path!" not in ensure,
      "ensure_graphic_wrap_target! does not load or place the wrap SKP")
check("find_keyboard_graphic_wrap_with_transform" in artwork.split("def map_table_instance!")[1].split("\n      def ")[0],
      "the artwork fallback paints the nested Graphic Wrap")
check("ensure_graphic_wrap_target!" not in artwork.split("def map_table_instance!")[1].split("kind ==")[0],
      "keyboard apply does not instance a separate wrap")

check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")
startup = main.split("unless file_loaded?(__FILE__)")[1]
check(startup.index("load_files!") < startup.index("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')")
      < startup.index("AppMenu.install!"),
      "the bridge loads after load_files! and before AppMenu.install!")
check("uv_artwork_bridge" not in main.split("def self.load_files!")[1].split("unless file_loaded?")[0],
      "the existing loader list stays intact")

# Confirmed Wave continuous UV stays on the kit wall path.
for name in ("def apply_to_wall!", "def uv_span", "def uv_order", "def uv_draw",
             "def graphic_strip", "def reapply_after_rebuild!", "def clear_selected!"):
    check(name in bridge, f"Wave artwork keeps {name}")
check("18.5 / 25.4" in bridge and "22.5 / 25.4" in bridge, "Wave print origin stays")
check("GROUP_GRAPHIC = 'GraphicHint'" in geo, "Wave graphic group stays GraphicHint")
check("GRAPHIC_THICKNESS_MM = 3.0" in geo, "Wave graphic thickness stays 3 mm")
check("def follow_hosts!" in tables, "keyboard table host-follow stays")
check("Keyboard_Extension_Module_Grey.skp" in tables, "keyboard place still uses the gray SKP")

grey = BASE / "models/Keyboard_Extension_Module_Grey.skp"
raw = zipfile.ZipFile(grey).read("model.dat").decode("latin-1", "ignore")
check("Graphic Wrap" in raw, "the gray keyboard SKP contains the Graphic Wrap component")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
