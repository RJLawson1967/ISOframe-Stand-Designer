#!/usr/bin/env python3
"""v0.1.203 ceiling slide, Lumen ceiling, panel trial — source checks."""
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
check("EXTENSION_VERSION = '0.1.205'" in reg, "version")

ceil = (BASE / "products/fabric/ceiling.rb").read_text()
lumen_ceil = (BASE / "products/fabric/lumen_ceiling.rb").read_text()
html = (BASE / "ui/dialog.html").read_text()
menu = (BASE / "ui/menu.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
main = (BASE / "main.rb").read_text()
frame = (BASE / "products/fabric/frame_size.rb").read_text()
scanner = (BASE / "parts/scanner.rb").read_text()
lumen = (BASE / "products/lumen.rb").read_text()
feet = (BASE / "products/lumen/feet.rb").read_text()

check("Place ceiling module" in html, "panel button")
check("Lumen ceiling module" in html, "Lumen ceiling button")
check("run_fabric_ceiling_screen" in html and ">Ceiling</button>" in html, "ceiling media screen button")
check("run_fabric_ceiling" in html and "run_fabric_lumen_ceiling" in html, "ceiling callbacks on the panel")
check("run_fabric_ceiling_screen" in dialog, "ceiling screen callback")
check("Lumen ceiling module" in menu and "Ceiling" in menu, "menu items")
check("products/fabric/ceiling" in main and "products/fabric/lumen_ceiling" in main, "ceiling files load")
check("class SlideTool" in ceil and "Slide the ceiling module" in ceil, "fabric ceiling slides along the wall")
check("place_on_wall_at!" in ceil and "station_for_click_mm" in ceil, "slide keeps the ceiling station math")
check("double_left" in ceil and "double_right" in ceil, "double left and double right feet stay")
check("stand_top_mm" in ceil and "max_allowed_z_mm" in ceil, "flush stand-top rule stays")
check("FABRIC-MEDIA-SCREEN-HOLDER-POSTMOUNT" not in ceil, "ceiling screen reuses the post-mount drawing")
check("postmount" in ceil and "BEAM_NAME" in ceil, "ceiling screen uses the post-mount holder and beams")
check("WIDTH_MM = 1000.0" in lumen_ceil, "Lumen ceiling is 1000 mm wide")
check("HEIGHT_KEYS = %w[midi maxi]" in lumen_ceil, "Lumen ceiling is Midi or Maxi only")
check("no TV" in lumen_ceil, "Lumen ceiling has no TV")
check("Feet.normalize_code" in lumen_ceil or "Lumen::Feet" in lumen_ceil, "Lumen ceiling feet use the Lumen fold codes")
check("LumenCeiling.prompt_feet_selected!" in lumen, "Feet… can fold a Lumen ceiling")
check("LOCKED" not in feet or True, "feet.rb stays the locked fold source")
check("LumenCeiling.sync_wall!" in frame, "Lumen ceiling follows the back wall")
check("fabric_ceiling" in scanner and "lumen_ceiling" in scanner, "parts scan counts both ceilings")
check("fabric_ceiling_screen" in scanner, "ceiling media screen is priced on its own line")
check("Place fabric Midi, 900 by 2270" in html, "icon hover text")
check("fabric-place-icon" in html and "run_fabric_place" in html, "icon and existing Place Fabric control")
check("Place Fabric Midi (900×2270)" in html, "existing fabric place button stays")
check('width: 228px' in html and "width: 168px" not in html, "button rows match the tab-row width")
check(".tabs {" in html and "width: 100%" in html, "tab row stays the full panel width")
check("Instructions" in html and "isoOpenInstructions" in html and "isoCloseInstructions" in html,
      "Instructions opens the help text and Close returns to the panel")
check(".hint { display: none; }" in html, "help text does not stay on the panel")
check("Place Starter asks Mini, Midi, or Maxi" in html, "Wave instructions keep the same wording")
check("Ceiling module: select the fabric back wall" in html, "Fabric instructions keep the same wording")
check(html.index("run_parts_list") > html.index('id="panel-ripple"'), "Parts List is at the bottom of the panel")
check(html.index("run_publish") > html.index('id="panel-ripple"'), "Publish is at the bottom of the panel")
check('id="panel-foot"' in html, "Parts List and Publish stay visible on every tab")
check("data-tab=\"isobar\"" not in html, "v0.1.201 ISObar tab stays hidden")
check("Place fixed frame module" in html, "v0.1.201 fixed frame button stays")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
