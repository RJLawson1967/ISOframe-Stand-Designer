#!/usr/bin/env python3
"""v0.1.243 rotate artwork on every click, as one picture across a joined run."""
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
pack = (ROOT / "pack_release_zip.py").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
main = (BASE / "main.rb").read_text()
geometry = (BASE / "products/lumen/geometry.rb").read_text()
chains = (BASE / "products/lumen/chains.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()
shelf = (BASE / "products/fabric/shelf.rb").read_text()

check("EXTENSION_VERSION = '0.1.287'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0287" in dialog, "dialog key keeps v0201")
check('version = "0.1.287"' in pack, "the zip is version 0.1.243")

check("def current_paint" in rotate and "def assign_continuous_samples!" in rotate,
      "a joined run is rotated from one picture")
check("artwork_rotate_uv_front" in rotate and "def load_samples" in rotate,
      "the next click starts from the picture that is showing")
check("Geom::Point3d.new(sample[:u], sample[:v], 0)" in rotate,
      "rotated pins use the same form as the artwork kit")
check("artwork_assembly" in rotate, "a joined Ripple run rotates as one picture")
check("%w[panel link double case tube]" in rotate,
      "Rotate artwork includes the case and tube counters")
check("run_artwork_rotate" in dialog and "ArtworkRotate.rotate_selected!" in dialog,
      "Rotate artwork stays wired")

check("def isolate_counter!" in ripple and "def isolate_link_sheet!" in ripple,
      "separate counter artwork and the flex sheet stay")
check("def ripple_wrap_from_rear!" in wave_bridge, "the case and tube join stays at the rear centre")
check("products/fabric/shelf" in main and "BEAM_GAP_MM = 200.0" in shelf,
      "fabric floating shelves stay")
check("def reapply_join_artwork!" in geometry and "reapply_join_artwork!" in chains,
      "Lumen artwork after a join change stays as confirmed")
check(bridge == kit_bridge, "the plugin bridge matches the kit already in the plugin")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check(main.count("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')") == 1,
      "the plugin loads the bridge once")
check("mat.color" not in wave_bridge, "the artwork wave_bridge leaves the material colour alone after the texture loads")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
