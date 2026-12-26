#!/usr/bin/env python3
"""v0.1.217 panel resizes to the open tab. Source checks."""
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
door = (BASE / "products/fabric/universal_door.rb").read_text()
geo = (BASE / "products/fabric/geometry.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()

check("EXTENSION_VERSION = '0.1.217'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0217" in dialog, "dialog key keeps v0201")
check("resize_panel" in dialog and "fit_panel!" in dialog and "set_size" in dialog,
      "the panel can resize itself")
check("isoFitPanel" in html and "isoShowTab" in html,
      "clicking a tab resizes the panel")
check("Fabric is taller than Wave" in html,
      "Fabric enlarges the panel and Wave shrinks it")
check("body.offsetHeight" in html and "document.documentElement.scrollHeight" not in html,
      "panel height follows the open tab, so Wave can shrink after Fabric")
check("Place universal door module" in html, "the universal door button stays")
check("WIDTH_MM = 1000.0" in door and "DOOR_HEIGHT_MM = 2000.0" in door,
      "the universal door stays 1000 mm wide with a 2 m lower frame")
check("DROP_MM = 65.9" in flood, "fabric floodlight placement stays locked")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("18.5 mm left" in geo, "the external-corner overlay stays")
check("width: 248" in dialog, "dialog width stays the compact panel")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
