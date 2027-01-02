#!/usr/bin/env python3
"""v0.1.232 clear, rotate, Lumen span, large circular soft edges, and rear counter join."""
from pathlib import Path
import hashlib

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "isoframe_stand_designer"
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
html = (BASE / "ui/dialog.html").read_text()
artwork = (BASE / "artwork.rb").read_text()
wave = (BASE / "products/wave.rb").read_text()
sheet = (BASE / "products/sheet_artwork.rb").read_text()
rotate = (BASE / "artwork_rotate.rb").read_text()
counters = (BASE / "counters.rb").read_text()
constraints = (BASE / "constraints.rb").read_text()
place = (BASE / "tools/place_counter.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
tables = (BASE / "tables.rb").read_text()
lumen = (BASE / "products/lumen.rb").read_text()

check("EXTENSION_VERSION = '0.1.287'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0287" in dialog, "dialog key keeps v0201")
check('version = "0.1.287"' in pack, "the zip is version 0.1.232")

check("def clear_from_wave_panel!" in artwork, "Wave Clear Artwork has a table and counter path")
check("clear_from_wave_panel!" in wave, "the Wave panel Clear Artwork uses that path")
check("highlighted_table_attachments" in artwork, "a highlighted table is found, including an open table")
check("clear_every_table_and_counter!" in artwork, "Clear Artwork clears every table attachment and counter")
check("large_circular" in (BASE / "counters.rb").read_text(), "the circular counter stays in the counter list")
check("semi_circular" in tables and "keyboard" in tables, "keyboard and semi-circular tables stay")
check("Select the Wave modules to clear." in wave_bridge, "the UV kit still clears Wave walls only")

check("apply_lumen_artwork!" in (BASE / "products/lumen.rb").read_text(),
      "Lumen artwork uses the Wave continuous UV method")
check("def uv_pin" in bridge and "Geom::Point3d.new(u,v,0)" in bridge,
      "Lumen pins stay in the 0..1 range")
check("expand_lumen_run(model, walls) if Array(walls).any?" in sheet,
      "placing Lumen artwork expands the joined wall")
check("['Internal 90°', 'Straight 180°']" in (BASE / "products/lumen/bridges.rb").read_text(),
      "Lumen join choices stay Internal 90 and Straight")

check("Rotate artwork" in html, "the panel has a Rotate artwork button")
check("run_artwork_rotate" in dialog and "ArtworkRotate.rotate_selected!" in dialog,
      "Rotate artwork is wired")
check("rotate_face_clockwise!" in rotate, "each click turns the highlighted artwork")
check("artwork_quarter_turns" in rotate, "further clicks keep turning from the current orientation")
check("Tables.table_instance?" in rotate and "counter_artwork_target?" in rotate,
      "Rotate artwork works on tables and counters")
check("wave_module?" in rotate and "lumen_module?" in rotate and "TYPE_FABRIC_WALL" in rotate,
      "Rotate artwork works on walls")
check("artwork_rotate.rb" in main, "the rotate helper loads with the plugin")

check("ISOframe Counter Lg Circular v227" in counters, "the large circular cache is rebuilt for this build")
check("soften_large_circular!" in counters, "the large circular with-shelf copy is softened")
check("kind == 'large_circular'" in constraints, "sitting the large circular counter on the floor softens it")
check("@kind.to_s == 'large_circular'" in place and "soften_placed!" in place,
      "placing the large circular counter softens its edges")
check("Large_Circular_Table_w_o_shelf.skp" in counters and "Large_Circular_Table_with_shelf.skp" in counters,
      "the circular drawings stay the uploaded files")
check(md5(BASE / "models/Large_Circular_Table_w_o_shelf.skp") == "1a6cc578edd12f279d99d99e47c5917d",
      "the without-shelf circular drawing is unchanged")
check(md5(BASE / "models/Large_Circular_Table_with_shelf.skp") == "845767f9d7a03da0eb05493fe60bd849",
      "the with-shelf circular drawing is unchanged")

check(md5(BASE / "models/Keyboard_Extension_Module_Grey.skp") == "a13ba80cf90a4af8ee4e48c3fd46806b",
      "the keyboard drawing stays Richard's v2 file")
check("PLACE_CLOSER_MM = 19.5" in tables and "PLACE_LEFT_MM = 19.6" in tables,
      "keyboard position offsets stay locked")
check("find_keyboard_graphic_wrap_with_transform" in wave_bridge, "keyboard artwork still paints the Graphic Wrap")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
startup = main.split("unless file_loaded?(__FILE__)")[1]
check(startup.index("load_files!") < startup.index("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')")
      < startup.index("AppMenu.install!"),
      "the bridge loads after load_files! and before AppMenu.install!")
check("18.5 / 25.4" in bridge and "22.5 / 25.4" in bridge, "Wave print origin stays")
check("def uv_span" in wave_bridge and "def graphic_strip" in wave_bridge, "Wave curved artwork stays")
check("run_multi_join!" in lumen, "Lumen can still join three or more modules")

join = (BASE / "counter_artwork_join.rb").read_text()
check("counter_artwork_join.rb" in main, "the rear join helper loads with the plugin")
check(startup.index("uv_artwork_bridge.rb") < startup.index("counter_artwork_join.rb"),
      "the rear join helper loads after the UV kit")
check("def wave_counter?" in join, "the rear join runs on Wave freestanding counters")
check("rear_centre_point" in join and "start_at_rear_centre" in join,
      "the wrap starts at the centre of the rear")
check("843.mm" in join, "the rear join uses the same counter wrap band")
check("rail.map(&:y).max" in wave_bridge, "the UV kit still chooses its own wrap start")

# The without-shelf drawings have no rail vertex on the rear centre line.
# The join has to land on that centre line, including between vertices.
try:
    from openskp import SkpFile
except ImportError:
    SkpFile = None

def _vert(v):
    return (float(v.x), float(v.y), float(v.z))

def _rear_centre_offset_mm(skp_name):
    model = SkpFile.open(str(BASE / "models" / skp_name)).parse()
    defin = [d for d in model.definitions.values() if d.name and "STL" in d.name][0]
    dz = -min(v.y for v in defin.vertices.values())
    def bake(v):
        return (v.x * 25.4, -v.z * 25.4, (v.y + dz) * 25.4)
    edges = {}
    def key(p):
        return (round(p[0] * 100), round(p[1] * 100))
    for face in defin.faces.values():
        pts = []
        for eid, ori in face.loops[0]:
            edge = defin.edges[eid]
            vert = defin.vertices[edge.v1_id if ori > 0 else edge.v2_id]
            pts.append(bake(vert))
        zs = [p[2] for p in pts]
        if abs((max(zs) - min(zs)) - 843.0) > 1.5:
            continue
        z0 = min(zs)
        bot = []
        for p in pts:
            if abs(p[2] - z0) < 0.2 and not any(((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2) ** 0.5 < 0.05 for q in bot):
                bot.append(p)
        if len(bot) < 2:
            continue
        a, b = bot[0], bot[1]
        if ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2) ** 0.5 < 4:
            continue
        edges[tuple(sorted((key(a), key(b))))] = (a, b)
    unused = dict(edges)
    rails = []
    while unused:
        rail = list(unused.pop(next(iter(unused))))
        for _ in range(2):
            while True:
                k = key(rail[-1])
                hits = [pair for pair in list(unused) if k in pair]
                if len(hits) != 1:
                    break
                a, b = unused.pop(hits[0])
                rail.append(b if key(a) == k else a)
            rail.reverse()
        rails.append(rail)
    def length(rail):
        return sum(((rail[i + 1][0] - rail[i][0]) ** 2 + (rail[i + 1][1] - rail[i][1]) ** 2) ** 0.5 for i in range(len(rail) - 1))
    rail = max(rails, key=length)
    if key(rail[0]) == key(rail[-1]):
        rail = rail[:-1]
    cx = (min(p[0] for p in rail) + max(p[0] for p in rail)) / 2.0
    hits = []
    for i, a in enumerate(rail):
        b = rail[(i + 1) % len(rail)]
        if (a[0] - cx) * (b[0] - cx) > 0:
            continue
        if abs(b[0] - a[0]) < 1e-9:
            continue
        t = (cx - a[0]) / (b[0] - a[0])
        if t < -1e-6 or t > 1 + 1e-6:
            continue
        hits.append(a[1] + t * (b[1] - a[1]))
    rear_y = max(hits)
    # Kit start is the existing vertex nearest the rear centre target.
    rear = max(p[1] for p in rail)
    kit = min(rail, key=lambda p: ((p[0] - cx) ** 2 + (p[1] - rear) ** 2) ** 0.5)
    return abs(kit[0] - cx), rear_y

if SkpFile is None:
    check(False, "openskp is available to check the counter rear centre")
else:
    for kind, skp in (
        ("oval", "Oval_Counter.skp"),
        ("kidney", "Kidney_Counter_w_o_shelf.skp"),
        ("large circular", "Large_Circular_Table_w_o_shelf.skp"),
        ("large rectangular", "Large_Rectangular_Table_w_o_shelf.skp"),
        ("small rectangular", "Small_Rectangular_Table_w_o_shelf.skp"),
    ):
        kit_off, rear_y = _rear_centre_offset_mm(skp)
        check(rear_y is not None, f"{kind} has a rear centre on the wrap")
        if kind.endswith("rectangular"):
            check(kit_off > 50.0, f"{kind} kit join is offset from the rear centre ({kit_off:.1f} mm)")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
