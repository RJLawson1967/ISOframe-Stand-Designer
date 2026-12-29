#!/usr/bin/env python3
"""v0.1.251 one storage picture continued across the bent room."""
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
sheet = (BASE / "products/sheet_artwork.rb").read_text()
storage = (BASE / "products/fabric/storage_room.rb").read_text()
ripple = (BASE / "products/ripple.rb").read_text()

check("EXTENSION_VERSION = '0.1.252'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0252" in dialog, "dialog key keeps v0201")
check('version = "0.1.252"' in pack, "the zip is version 0.1.251")

check("rh_wall_axes_for_graphic(outward, graphic)" in storage and "door continues straight" in storage,
      "storage rooms stay created the v0.1.245 way")

check("FabricGraphicReturn" in sheet and "UniversalDoorUpperFrame" in sheet,
      "the painter reads the real door, header, side, and return graphics")
check("door_u1 = door_len / total" in sheet and "side_u0 = door_u1" in sheet and "ret_u0 = side_u1" in sheet,
      "U continues from the door onto the 400 mm side and the 900 mm return")
check("paint_storage_print!(header, mat, door_axis, door_meet, false, door_u0, door_u1" in sheet,
      "the header is the top of the door on that same picture")
check("unless ok" in sheet and "face.material = nil" in sheet,
      "a rejected pin does not leave the whole picture on the panel")
check("sample[:u] * tw" in sheet and "Geom::Point3d.new(sample[:u], sample[:v], 0)" not in sheet.split("def pin_storage_print!")[1].split("def storage_print_front?")[0],
      "storage print faces use the fabric texture pins")
check("SKP_NAME = 'RIPPLE-SINGLE-SIDED-MODULE.skp'" in ripple, "the Ripple drawings stay")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
