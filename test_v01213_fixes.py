#!/usr/bin/env python3
"""v0.1.213 fabric corners, graphic size, floodlight, icons, and Artwork. Source checks."""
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
geo = (BASE / "products/fabric/geometry.rb").read_text()
const = (BASE / "products/fabric/constants.rb").read_text()
fabric = (BASE / "products/fabric.rb").read_text()
flood = (BASE / "products/fabric/floodlight.rb").read_text()
lights = (BASE / "lights.rb").read_text()
ret = (BASE / "products/fabric/left_return.rb").read_text()
art = (BASE / "products/sheet_artwork.rb").read_text()
wave = (BASE / "geometry.rb").read_text()
side = (BASE / "products/fabric/side_feet.rb").read_text()

check("EXTENSION_VERSION = '0.1.214'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0214" in dialog, "dialog key keeps v0201")

check("STEM_MM = 50.0" in flood and "remove_bottom_stem!" in flood,
      "fabric floodlight removes the 50 mm bottom post")
check("DROP_MM = 65.9" in flood and "top_z_mm.to_f - DROP_MM" in flood,
      "fabric floodlight sits 65.9 mm lower")
check("DEFN_FABRIC" in flood and "Lights.flood_definition!" in flood,
      "fabric floodlight copies the Wave light")
check("PLAN_CCW_UNDO_DEG = 20.1" in lights and "SHIFT_LEFT_MM = 70.7" in lights and "SHIFT_DOWN_MM = 10.0" in lights,
      "Wave flood yaw and position stay locked")
check("INSERT_MM = 50.0" in lights, "Wave flood still seats the 50 mm stub")

check("z_top = tip.mm" in geo and "z_top = (g_h + sole).mm" not in geo,
      "fabric graphic top matches the metal frame")
check("z_top = tip.mm" in ret, "return graphic top matches the metal frame")
check("GRAPHIC_THICKNESS_MM = 2.0" in const, "fabric graphic thickness stays 2 mm")
check("GRAPHIC_FRONT_CLEARANCE_MM = 1.0" in const, "fabric graphic stays 1 mm off the frame")

check("['fabric_external', 'Fabric External']" in fabric, "Fabric External is a live join choice")
check("coming soon" not in fabric.lower(), "Fabric External is no longer coming soon")
check("pose_fabric_external_dynamic!" in geo, "Fabric External poses an outside corner")
check("Fabric External is for standard fabric walls only." in geo,
      "Fabric External refuses fixed frames")
check("Fabric External needs graphics on one side only." in geo,
      "Fabric External refuses graphics on both sides")
check("reapply_fabric_external_graphics!" in geo, "Fabric External graphics meet at the corner")
check("JOIN_TYPE_FABRIC_EXTERNAL" in geo and "return false if type == C::JOIN_TYPE_FABRIC_EXTERNAL" not in geo,
      "Fabric External is no longer refused")

check("SoftQuadrantFloor" in geo and "pts = [Geom::Point3d.new(0, 0, 0)" in geo,
      "quadrant profile starts on the floor")
check("face.pushpull(tip.mm + sole)" in geo, "quadrant profile is 10 mm longer")

check("width: 32px" in html and "height: 22px" in html and "midi-icon" in html,
      "fabric Midi icon is wider and the same height")
check("fixed-frame-icon" in html and "fabric-fixed-icon" in html,
      "fixed frame module has a narrower portrait icon")
check("fabric-lh-icon" in html and "fabric-rh-icon" in html and "fabric-both-icon" in html,
      "left, right, and both return icons are on the panel")

check("run_fabric_artwork" in html and "id=\"fabric-artwork-icon\"" in html,
      "Artwork is one icon button")
check("Artwork Front" not in html.split('id="panel-fabric"')[1].split('id="panel-lumen"')[0],
      "the Fabric tab no longer has a separate Artwork Front button")
check("Rear graphic artwork" in html and "Clear artwork" in html and "art-row" in html,
      "Artwork, rear graphic artwork, and clear artwork sit on one line")
check("start_fabric_front!" in art and "click a fabric panel" in art,
      "Artwork asks for a click on the fabric panel")
check("class FabricClickTool" in art, "Artwork uses a click tool")
check("GRAPHIC_THICKNESS_MM = 3.0" in wave, "Wave graphic thickness stays 3 mm")
check("STRAIGHT_BUTT_MM = 2.0" in side, "fabric side feet rules stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
