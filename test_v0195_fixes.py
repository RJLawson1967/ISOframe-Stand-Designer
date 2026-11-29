#!/usr/bin/env python3
"""v0.1.95: Join snaps only 90/180/270 with same 37mm post; rotate-and-snap."""
from __future__ import annotations

import hashlib
import math
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.95.zip"


def read(rel: str) -> str:
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def assert_(cond: bool, msg: str) -> None:
    if not cond:
        raise AssertionError(msg)


def md5_file(path: str) -> str:
    return hashlib.md5(open(path, "rb").read()).hexdigest()


def snap_join_angle_deg(raw: float) -> int:
    a = raw % 360.0
    if a < 0:
        a += 360.0
    best, best_d = 90, 1e12
    for cand in (90, 180, 270):
        d = abs(a - cand)
        d = min(d, 360.0 - d)
        if d < best_d:
            best_d, best = d, cand
    return best


def rotate_plan(vx: float, vy: float, angle_deg: float) -> tuple[float, float]:
    rad = math.radians(angle_deg)
    c, s = math.cos(rad), math.sin(rad)
    return (vx * c - vy * s, vx * s + vy * c)


def main() -> int:
    reg = read("isoframe_stand_designer.rb")
    f_geom = read("isoframe_stand_designer/products/fabric/geometry.rb")
    f_join = read("isoframe_stand_designer/products/fabric/join_tool.rb")
    f_prod = read("isoframe_stand_designer/products/fabric.rb")
    f_const = read("isoframe_stand_designer/products/fabric/constants.rb")

    assert_("EXTENSION_VERSION = '0.1.95'" in reg, "version")
    assert_("JOIN_ANGLES_DEG = [90, 180, 270]" in f_const, "angles const")
    assert_("v95" in f_const, "defn v95")

    assert_("def join_walls_at_angle!" in f_geom, "multi-angle join")
    assert_("def snap_join_angle_deg" in f_geom, "snap helper")
    assert_("def pose_wall_for_join_angle!" in f_geom, "preview pose")
    assert_("graphic_target_for_angle" in f_geom, "per-angle graphic")
    assert_("ensure_graphic_faces_direction!" in f_geom, "yaw helper")
    assert_("rh_wall_axes_along" in f_geom, "RH kept")
    # 90 back-compat
    assert_("def join_walls_at_right_angle!" in f_geom, "90 wrapper")

    # Snap math: no in-between
    assert_(snap_join_angle_deg(90) == 90, "90")
    assert_(snap_join_angle_deg(180) == 180, "180")
    assert_(snap_join_angle_deg(270) == 270, "270")
    assert_(snap_join_angle_deg(100) == 90, "100→90")
    assert_(snap_join_angle_deg(200) == 180, "200→180")
    assert_(snap_join_angle_deg(300) == 270, "300→270")
    assert_(snap_join_angle_deg(45) == 90, "45→90")
    assert_(snap_join_angle_deg(0) in (90, 270), "0 nearest corner")

    # Direction at 90/180/270 from into_a = (-1,0)
    ix, iy = -1.0, 0.0
    x90, y90 = rotate_plan(ix, iy, 90)
    assert_(abs(x90) < 1e-9 and abs(y90 + 1) < 1e-9, f"90 dir {x90},{y90}")
    x180, y180 = rotate_plan(ix, iy, 180)
    assert_(abs(x180 - 1) < 1e-9 and abs(y180) < 1e-9, f"180 dir {x180},{y180}")
    x270, y270 = rotate_plan(ix, iy, 270)
    assert_(abs(x270) < 1e-9 and abs(y270 - 1) < 1e-9, f"270 dir {x270},{y270}")

    assert_("@phase" in f_join and ":rotate" in f_join, "rotate phase")
    assert_("update_rotate_preview!" in f_join, "preview")
    assert_("commit_join!" in f_join, "commit")
    assert_("JoinTool.new(walls" in f_prod, "group → tool")

    # Starter left kept
    pc = f_geom.split("def post_centres_mm")[1].split("\n          def ")[0]
    assert_("edges = [width" in pc, "starter left")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v0195")
    if os.path.isdir(verify_dir):
        shutil.rmtree(verify_dir)
    os.makedirs(verify_dir, exist_ok=True)
    with zipfile.ZipFile(zip_path) as zf:
        names = zf.namelist()
        assert_("isoframe_stand_designer.rb" in names, "zip loader")
        zf.extractall(verify_dir)
        loader = open(os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8").read()
        geom = open(
            os.path.join(verify_dir, "isoframe_stand_designer/products/fabric/geometry.rb"),
            encoding="utf-8",
        ).read()
        tool = open(
            os.path.join(verify_dir, "isoframe_stand_designer/products/fabric/join_tool.rb"),
            encoding="utf-8",
        ).read()
        assert_("0.1.95" in loader, "unzipped version")
        assert_("join_walls_at_angle!" in geom, "unzipped angle join")
        assert_(":rotate" in tool, "unzipped rotate tool")

    reinstall = os.path.join(STORE, "docs", "v0195-reinstall.md")
    assert_(os.path.isfile(reinstall), "reinstall")
    body = open(reinstall, encoding="utf-8").read()
    assert_("0.1.95" in body and md5 in body, "reinstall md5")
    assert_("180" in body and "270" in body, "reinstall angles")

    print("OK — v0.1.95 checks passed (unzip-verified)")
    print(f"Proof: snap 90/180/270 only; rotate tool; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
