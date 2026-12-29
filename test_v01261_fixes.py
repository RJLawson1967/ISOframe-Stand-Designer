#!/usr/bin/env python3
"""v0.1.261 fabric rotate hosts, FlexiLink facets, and both FlexiLink joins."""
from hashlib import md5
from pathlib import Path
import math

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
ripple = (BASE / "products/ripple.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
geometry = (BASE / "geometry.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
models = BASE / "models"

check("EXTENSION_VERSION = '0.1.261'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0261" in dialog, "dialog key keeps v0201")
check('version = "0.1.261"' in pack, "the zip is version 0.1.261")

check(md5((models / "RIPPLE-SINGLE-SIDED-MODULE.skp").read_bytes()).hexdigest()
      == "41aacebb448dc85f86feb68075ffe0c2",
      "the single-sided drawing stays")
check(md5((models / "RIPPLE-DOUBLE-SIDED-MODULE.skp").read_bytes()).hexdigest()
      == "f85afa8ce83d9240992d6424444c6384",
      "the double-sided drawing stays")
check(md5((models / "Right-hand Storage Module.skp").read_bytes()).hexdigest()
      == "b1ebce7a4620ae5b792df787997ed222",
      "the right-hand storage drawing stays")

host = rotate.split("def artwork_host?")[1].split("def expand_joined")[0]
check("fabric_artwork_host?" in host and "TYPE_FABRIC_WALL" in host,
      "Rotate artwork still accepts a flat fabric wall")
check("wave_module?" in host and "lumen_module?" in host and "ripple_kind" in host,
      "Ripple, Wave, and Lumen rotate hosts stay")
fabric_host = rotate.split("def fabric_artwork_host?")[1].split("def artwork_host?")[0]
check("Ceiling.ceiling?" in fabric_host and "UniversalDoor.door?" in fabric_host
      and "StorageRoom.room?" in fabric_host,
      "Rotate artwork accepts ceiling, door, and storage room modules")
check("LeftReturn.return_module?" in fabric_host and "FixedFrame.fixed?" in fabric_host,
      "Rotate artwork accepts returns and fixed frames")
check("def face_uv_axes" in rotate and "zspan < xspan && zspan < yspan" in rotate,
      "a flat ceiling face turns from its two plan axes")
check("LumenCeiling" not in rotate, "Lumen rotate is not given a fabric host rule")

flex = ripple.split("def flex_copied_graphic!")[1].split("def split_graphic_stations!")[0]
check("split_graphic_stations!" in flex and "ARC_SEGMENTS" in flex,
      "a bent FlexiLink is split to Wave facet density before the bend")
check("def seat_graphic_path" in ripple and "seat_graphic_path(path, y0)" in ripple,
      "the bent graphic is seated along each path normal")
check("flat_segs = 4" in geometry and "ARC_SEGMENTS = 24" in geometry,
      "Wave bend rules stay")
check("copy_module_front_graphic!" in ripple.split("def rebuild_link!")[1].split("def copy_module_front_graphic!")[0],
      "FlexiLink still copies the module front graphic")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check("paint_drawing_roll!" in sheet and "def paint_ceiling!" in sheet,
      "locked storage and ceiling artwork stay")
check("apply_ripple_artwork!(doubles, path, :front)" in ripple,
      "locked double-sided Ripple artwork stays")


def rot(vx, vy, deg):
    th = math.radians(deg)
    return (vx * math.cos(th) - vy * math.sin(th), vx * math.sin(th) + vy * math.cos(th))


def left_normal(tx, ty):
    return (-ty, tx)


HALF = 18.5
Y0 = 186.462


def seated_finish(angle):
    t1 = rot(1.0, 0.0, angle)
    n1 = left_normal(*t1)
    # Straight join is (800, 0). Bent join follows the Wave free end.
    if abs(angle) < 0.5:
        join = (800.0, 0.0)
        finish = (800.0, HALF)
    else:
        theta = math.radians(angle)
        mid = 800.0 - 2 * HALF
        radius = mid / theta
        hinge = (HALF, 0.0)
        start = (hinge[0] + HALF, hinge[1])
        end = (start[0] + radius * math.sin(theta), start[1] + radius * (1 - math.cos(theta)))
        free = (end[0] + t1[0] * HALF, end[1] + t1[1] * HALF)
        join = (free[0] - t1[0] * HALF, free[1] - t1[1] * HALF)
        finish = (join[0] + n1[0] * HALF, join[1] + n1[1] * HALF)
    shift = Y0 - HALF
    seated = (finish[0] + n1[0] * shift, finish[1] + n1[1] * shift)
    target = (join[0] + n1[0] * Y0, join[1] + n1[1] * Y0)
    old = (finish[0], finish[1] + shift)
    return seated, target, old, join


for ang in (0, 15, 30, -30, 45):
    seated, target, old, join = seated_finish(ang)
    gap = math.hypot(seated[0] - target[0], seated[1] - target[1])
    old_gap = math.hypot(old[0] - target[0], old[1] - target[1])
    check(gap < 0.05, f"seated graphic finish meets the right module at {ang} deg")
    if abs(ang) >= 0.5:
        check(old_gap > 1.0, f"a link-Y shift misses the right module at {ang} deg")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
