#!/usr/bin/env python3
"""v0.1.219 double-sided Ripple modules. Source checks."""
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
ripple = (BASE / "products/ripple.rb").read_text()
scanner = (BASE / "parts/scanner.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
skp = BASE / "models/RIPPLE-DOUBLE-SIDED-MODULE.skp"
store = Path("/cursor/stores/self/uploads/RIPPLE-DOUBLE-SIDED-MODULE with wave style graphic.skp")

check("EXTENSION_VERSION = '0.1.276'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0276" in dialog, "dialog key keeps v0201")
check(">Place single sided module</button>" in html and ">Place double-sided module</button>" in html,
      "Place stays labelled Place, and Place double-sided module is beside it")
check('class="row compact"' in html and html.find(">Place single sided module</button>") < html.find("Place double-sided module"),
      "the halved Place button shares a row with Place double-sided module")
check("run_ripple_double" in html and "run_ripple_double" in dialog, "the panel places a double-sided module")
check("ripple.add_item('Place double-sided module')" in menu, "the Ripple menu places a double-sided module")
check(">Apply rear artwork</button>" in html and "run_ripple_art_rear" in dialog and "ripple.add_item('Apply rear artwork')" in menu,
      "Apply rear artwork places the back graphic")
check("DOUBLE_SKP = 'RIPPLE-DOUBLE-SIDED-MODULE.skp'" in ripple, "the double-sided module uses Richard's file")
check("DOUBLE_DEF_NAME = 'ISOframe Ripple Double v276'" in ripple,
      "the double-sided copy uses its own definition name")
check("def build_double_definition" in ripple and "copy_exported_drawing!" in ripple,
      "the exported module is copied, not rebuilt")
check("hold_definition_name!" in ripple and "PANEL_DEF_NAME" in ripple,
      "loading the file cannot reuse the single-sided definition")
check("class DoublePlaceTool" in ripple and "follow_on_double" in ripple and "straight_on_end" in ripple,
      "later double-sided modules click onto the free right end in a straight line")
check("FLEX_DOUBLE_MSG" in ripple and "cannot be used with the flex ceiling graphic" in ripple,
      "double-sided modules cannot use the flex ceiling graphic")
check("def run_artwork_rear!" in ripple and "paint_module_rear_wallpaper!" in ripple,
      "Apply rear artwork paints the back of the connected wall")
check("apply_double_continuous!" in ripple and "double_wallpaper_members" in ripple,
      "one picture spans the connected double-sided wall")
check("PANEL_DEF_NAME = 'ISOframe Ripple Module 2200 v276'" in ripple and "SKP_NAME = 'RIPPLE-SINGLE-SIDED-MODULE.skp'" in ripple,
      "single-sided Ripple uses Richard's drawing")
check("class PlaceTool" in ripple and "Ripple.panel_definition(model, height)" in ripple,
      "single-sided Place still uses the existing panel definition")
check("when 'ripple_double'" in scanner and "Double-sided module" in scanner,
      "the parts list counts double-sided modules")
check(skp.is_file() and store.is_file() and skp.read_bytes() == store.read_bytes(),
      "the shipped SKP is Richard's file, unchanged")
check("RIPPLE-DOUBLE-SIDED-MODULE.skp" in pack and 'version = "0.1.276"' in pack,
      "the lean zip includes the double-sided SKP")
check("Universal Door" in html and "Rear graphic artwork" in html, "door buttons and fabric rear artwork stay")
check("DROP_MM = 65.9" in (BASE / "products/fabric/floodlight.rb").read_text(),
      "fabric floodlight placement stays locked")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
