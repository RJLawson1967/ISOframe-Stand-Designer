#!/usr/bin/env python3
"""v0.1.204 fabric-wall icon stays. Version gate follows the current build."""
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
html = (BASE / "ui/dialog.html").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
ceil = (BASE / "products/fabric/ceiling.rb").read_text()
lumen_ceil = (BASE / "products/fabric/lumen_ceiling.rb").read_text()

check("EXTENSION_VERSION = '0.1.211'" in reg, "version")
check(".tabs {" in html and "width: 100%" in html, "tab row stays the full panel width")
check("width: 168px" not in html, "button rows now match the tab-row width")
check("width: 86%" not in html, "buttons are no longer almost full width")
check("fabric-wall-icon" in html and "fw-frame" in html and "fw-sheet" in html, "fabric-wall icon is drawn")
check("<svg" not in html, "the trial icon does not rely on SVG")
check("Place fabric Midi, 900 by 2270" in html, "icon hover text stays")
check("Place Fabric Midi (900×2270)" in html, "existing fabric place button stays")
check("Instructions" in html and "isoOpenInstructions" in html, "Instructions stays")
check(html.index("run_parts_list") > html.index('id="panel-ripple"'), "Parts List stays at the bottom")
check("Place ceiling module" in html and "Lumen ceiling module" in html, "ceiling buttons stay")
check("class SlideTool" in ceil and "Lumen ceiling" in lumen_ceil, "ceiling slide and Lumen ceiling stay")
check("width: 248" in dialog, "dialog width follows the compact panel")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
