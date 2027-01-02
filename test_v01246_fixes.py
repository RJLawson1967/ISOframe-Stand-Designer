#!/usr/bin/env python3
"""v0.1.248 Wave counter artwork join at the rear centre."""
from pathlib import Path
import hashlib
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


def md5(path):
    return hashlib.md5(path.read_bytes()).hexdigest()


reg = (ROOT / "isoframe_stand_designer.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
main = (BASE / "main.rb").read_text()
join = (BASE / "counter_artwork_join.rb").read_text()
bridge = (BASE / "uv_artwork_bridge.rb").read_text()
wave_bridge = (BASE / "wave_uv_bridge.rb").read_text()
kit_bridge = (BASE / "uv_artwork_kit/uv_artwork_bridge.rb").read_text()
kit_main = (BASE / "uv_artwork_kit/main.rb").read_text()

check("EXTENSION_VERSION = '0.1.292'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0292" in dialog, "dialog key keeps v0201")
check('version = "0.1.292"' in pack, "the zip is version 0.1.248")

check("counter_artwork_join.rb" in main, "the rear join helper loads with the plugin")
startup = main.split("unless file_loaded?(__FILE__)")[1]
check(startup.index("uv_artwork_bridge.rb") < startup.index("counter_artwork_join.rb"),
      "the rear join helper loads after the UV kit")
check("require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')" in main,
      "main.rb still loads the UV artwork bridge")
check("def prepare_rail" in join and "start_open_at_rear_centre" in join,
      "an open shelf wrap starts at the centre of the rear opening")
check("rear_centre_point" in join and "start_at_rear_centre" in join,
      "a closed wrap still starts at the centre of the rear")
check("def ripple_wrap_from_rear!" in wave_bridge, "the Ripple case and tube join stays at the rear centre")
check(bridge == kit_bridge, "the plugin bridge matches the drop-in kit bridge")
check(kit_main.strip() == "require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')",
      "the kit main.rb stays the 57-byte loader")
check("18.5 / 25.4" in bridge and "22.5 / 25.4" in bridge, "Wave print origin stays")
check("def uv_span" in wave_bridge and "def graphic_strip" in wave_bridge, "Wave curved artwork stays")

try:
    from openskp import SkpFile
except ImportError:
    SkpFile = None


def mat4(vals):
    return [
        [vals[0], vals[4], vals[8], vals[12]],
        [vals[1], vals[5], vals[9], vals[13]],
        [vals[2], vals[6], vals[10], vals[14]],
        [vals[3], vals[7], vals[11], vals[15]],
    ]


def mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(4)) for j in range(4)] for i in range(4)]


def apply(m, p):
    x, y, z = p
    return (
        m[0][0] * x + m[0][1] * y + m[0][2] * z + m[0][3],
        m[1][0] * x + m[1][1] * y + m[1][2] * z + m[1][3],
        m[2][0] * x + m[2][1] * y + m[2][2] * z + m[2][3],
    )


def ident():
    return [[1.0, 0.0, 0.0, 0.0], [0.0, 1.0, 0.0, 0.0], [0.0, 0.0, 1.0, 0.0], [0.0, 0.0, 0.0, 1.0]]


def face_pts(defin, face):
    pts = []
    for eid, ori in face.loops[0]:
        edge = defin.edges[eid]
        vid = edge.v1_id if ori > 0 else edge.v2_id
        v = defin.vertices[vid]
        pts.append((float(v.x), float(v.y), float(v.z)))
    return pts


def walk(model, defin, tr, faces, depth=0):
    if defin is None or depth > 12:
        return
    for face in defin.faces.values():
        faces.append([apply(tr, p) for p in face_pts(defin, face)])
    for inst in defin.instances:
        child = model.definitions.get(inst.ref_idx)
        label = f"{inst.name} {child.name if child else ''}".lower()
        if any(s in label for s in ("sree", "floorspace", "group1", "group2")):
            continue
        walk(model, child, mul(tr, mat4(inst.matrix4x4)), faces, depth + 1)


def placed_faces(model, shelf):
    kept = []
    for inst in model.root.instances:
        child = model.definitions.get(inst.ref_idx)
        label = f"{inst.name} {child.name if child else ''}".lower()
        if child is None or child.is_group or any(s in label for s in ("sree", "floorspace", "group1", "group2")):
            continue
        kept.append((inst, child))
    if not shelf:
        src = kept[0][1]
        raw = []
        walk(model, src, ident(), raw)
        rot = [[1.0, 0.0, 0.0, 0.0], [0.0, 0.0, -1.0, 0.0], [0.0, 1.0, 0.0, 0.0], [0.0, 0.0, 0.0, 1.0]]
        baked = [[apply(rot, p) for p in face] for face in raw]
        dz = -min(p[2] for face in baked for p in face)
        sit = [[1.0, 0.0, 0.0, 0.0], [0.0, 1.0, 0.0, 0.0], [0.0, 0.0, 1.0, dz], [0.0, 0.0, 0.0, 1.0]]
        return [[apply(sit, p) for p in face] for face in baked]
    raw = []
    for inst, child in kept:
        walk(model, child, mat4(inst.matrix4x4), raw)
    pts = [p for face in raw for p in face]
    dx = -((min(p[0] for p in pts) + max(p[0] for p in pts)) * 0.5)
    dy = -((min(p[1] for p in pts) + max(p[1] for p in pts)) * 0.5)
    dz = -min(p[2] for p in pts)
    shift = [[1.0, 0.0, 0.0, dx], [0.0, 1.0, 0.0, dy], [0.0, 0.0, 1.0, dz], [0.0, 0.0, 0.0, 1.0]]
    return [[apply(shift, p) for p in face] for face in raw]


def key(p):
    return (round(p[0] * 10000), round(p[1] * 10000))


def wrap_rail(faces):
    wraps = []
    for pts in faces:
        zs = [p[2] for p in pts]
        if abs((max(zs) - min(zs)) * 25.4 - 843.0) > 0.8:
            continue
        z0, z1 = min(zs), max(zs)
        if all(min(z1 - p[2], p[2] - z0) < 0.01 / 25.4 for p in pts):
            wraps.append(pts)
    edges = {}
    for pts in wraps:
        z0 = min(p[2] for p in pts)
        bot = []
        for p in pts:
            if abs(p[2] - z0) < 0.01 / 25.4 and not any(math.hypot(p[0] - q[0], p[1] - q[1]) < 1e-8 for q in bot):
                bot.append(p)
        if len(bot) < 2:
            continue
        a, b = bot[0], bot[1]
        if math.hypot(a[0] - b[0], a[1] - b[1]) <= 4 / 25.4:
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
        return sum(math.hypot(rail[i + 1][0] - rail[i][0], rail[i + 1][1] - rail[i][1]) for i in range(len(rail) - 1))

    rail = max(rails, key=length)
    closed = key(rail[0]) == key(rail[-1]) or math.hypot(rail[0][0] - rail[-1][0], rail[0][1] - rail[-1][1]) <= 1 / 25.4
    if key(rail[0]) == key(rail[-1]):
        rail = rail[:-1]
    return rail, closed, length(rail)


def rear_centre_closed(rail):
    xs = [p[0] for p in rail]
    cx = (min(xs) + max(xs)) * 0.5
    hits = []
    for i, a in enumerate(rail):
        b = rail[(i + 1) % len(rail)]
        if (a[0] - cx) * (b[0] - cx) > 0:
            continue
        if abs(b[0] - a[0]) < 1e-12:
            continue
        t = (cx - a[0]) / (b[0] - a[0])
        if t < -1e-6 or t > 1 + 1e-6:
            continue
        hits.append((cx, a[1] + t * (b[1] - a[1])))
    return max(hits, key=lambda p: p[1])


def path_u(rail, closed, start, target):
    body = rail[:]
    if closed:
        # rotate/insert start
        # start may lie between vertices
        n = len(body)
        insert = None
        for i in range(n):
            a = body[i]
            b = body[(i + 1) % n]
            ab = math.hypot(b[0] - a[0], b[1] - a[1])
            d = math.hypot(a[0] - start[0], a[1] - start[1]) + math.hypot(start[0] - b[0], start[1] - b[1])
            if abs(d - ab) <= 0.3 / 25.4:
                insert = i
                break
        if insert is None:
            return None
        body = [start] + body[insert + 1:] + body[:insert + 1]
        loop = body + [body[0]]
    else:
        loop = [start] + body + [start]
    total = sum(math.hypot(loop[i + 1][0] - loop[i][0], loop[i + 1][1] - loop[i][1]) for i in range(len(loop) - 1))
    best = None
    acc = 0.0
    for i in range(len(loop) - 1):
        a, b = loop[i], loop[i + 1]
        ab = math.hypot(b[0] - a[0], b[1] - a[1])
        if ab > 1e-12:
            t = ((target[0] - a[0]) * (b[0] - a[0]) + (target[1] - a[1]) * (b[1] - a[1])) / (ab * ab)
            t = max(0.0, min(1.0, t))
            proj = (a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1]))
            d = math.hypot(target[0] - proj[0], target[1] - proj[1])
            if best is None or d < best[0]:
                best = (d, (acc + t * ab) / total)
        acc += ab
    return None if best is None else best[1]


if SkpFile is None:
    check(False, "openskp is available to check the counter rear centre")
else:
    drawings = [
        ("large rectangular", "Large_Rectangular_Table_w_o_shelf.skp", False, True),
        ("small rectangular", "Small_Rectangular_Table_w_o_shelf.skp", False, True),
        ("large rectangular shelf", "Large_Rectangular_Table_with_shelf.skp", True, True),
        ("small rectangular shelf", "Small_Rectangular_Table_with_shelf.skp", True, True),
        ("oval", "Oval_Counter.skp", False, False),
        ("oval shelf", "Oval_Counter_with_shelf.skp", True, False),
        ("kidney", "Kidney_Counter_w_o_shelf.skp", False, False),
        ("kidney shelf", "Kidney_Counter_with_shelf.skp", True, False),
        ("large circular", "Large_Circular_Table_w_o_shelf.skp", False, False),
        ("large circular shelf", "Large_Circular_Table_with_shelf.skp", True, False),
    ]
    for label, fname, shelf, rectangular in drawings:
        model = SkpFile.open(str(BASE / "models" / fname)).parse()
        rail, closed, _length = wrap_rail(placed_faces(model, shelf))
        if shelf:
            check(not closed, f"{label} wrap is open at the rear")
            mid = ((rail[0][0] + rail[-1][0]) * 0.5, (rail[0][1] + rail[-1][1]) * 0.5)
            gap = math.hypot(rail[0][0] - rail[-1][0], rail[0][1] - rail[-1][1]) * 25.4
            check(gap > 50.0, f"{label} rear opening is wider than 50 mm ({gap:.1f} mm)")
            if "circular" in label:
                check(abs(mid[0]) > 50 / 25.4 and abs(mid[1]) > 50 / 25.4,
                      "the large circular shelf opening is not on the +Y axis")
            else:
                check(abs(mid[0]) < 5 / 25.4, f"{label} rear opening is centred on X")
            # opposite the opening, through the plan centre
            target = (-mid[0], -mid[1])
            u = path_u(rail, False, mid, target)
            check(u is not None and abs(u - 0.5) < 0.03,
                  f"{label} picture centre sits opposite the rear opening (U={u})")
        else:
            check(closed, f"{label} wrap is closed")
            rear = rear_centre_closed(rail)
            xs = [p[0] for p in rail]
            cx = (min(xs) + max(xs)) * 0.5
            kit = min(rail, key=lambda p: math.hypot(p[0] - cx, p[1] - max(q[1] for q in rail)))
            if rectangular:
                check(abs(kit[0] - cx) * 25.4 > 50.0,
                      f"{label} kit join is offset from the rear centre")
            front = (rear[0], min(p[1] for p in rail))
            # front centre on the wrap
            hits_y = []
            for i, a in enumerate(rail):
                b = rail[(i + 1) % len(rail)]
                if (a[0] - cx) * (b[0] - cx) > 0:
                    continue
                if abs(b[0] - a[0]) < 1e-12:
                    continue
                t = (cx - a[0]) / (b[0] - a[0])
                if 0 <= t <= 1:
                    hits_y.append(a[1] + t * (b[1] - a[1]))
            front = (cx, min(hits_y))
            u = path_u(rail, True, rear, front)
            check(u is not None and abs(u - 0.5) < 0.02,
                  f"{label} front centre is halfway round from the rear centre (U={u})")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
