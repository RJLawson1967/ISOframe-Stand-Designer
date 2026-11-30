#!/usr/bin/env python3
"""v0.1.101: Straight 180 Static/Dynamic opposite-face; one join post."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.101.zip"


def read(rel: str) -> str:
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def assert_(cond: bool, msg: str) -> None:
    if not cond:
        raise AssertionError(msg)


def md5_file(path: str) -> str:
    return hashlib.md5(open(path, "rb").read()).hexdigest()


def main() -> int:
    reg = read("isoframe_stand_designer.rb")
    f_geom = read("isoframe_stand_designer/products/fabric/geometry.rb")
    f_const = read("isoframe_stand_designer/products/fabric/constants.rb")
    f_join = read("isoframe_stand_designer/products/fabric/join_tool.rb")
    f_dialog = read("isoframe_stand_designer/ui/dialog.rb")
    f_html = read("isoframe_stand_designer/ui/dialog.html")
    f_menu = read("isoframe_stand_designer/ui/menu.rb")

    assert_("EXTENSION_VERSION = '0.1.101'" in reg, "version")
    assert_("v101" in f_const, "defn v101")

    assert_("def pose_straight_180_dynamic!" in f_geom, "straight pose helper")
    assert_("def erase_fabric_joins_near!" in f_geom, "single-post purge")
    assert_("def origin_for_straight_opposite_face" in f_geom, "opposite-face origin")
    assert_("opposite_face = Geom::Point3d.new(" in f_geom, "opposite face point")
    assert_("tip.x + outward.x * post.mm" in f_geom, "opposite = tip + post")

    pose = f_geom.split("def pose_wall_for_join_type!")[1]
    assert_("JOIN_TYPE_STRAIGHT_180" in pose and "pose_straight_180_dynamic!" in pose,
            "straight delegates to dedicated pose")
    # Internal/External mate path still uses original along (locked)
    assert_("along.x * half.mm" in pose, "locked 90 mate uses along")
    assert_("join_centre.x + xb.x * half.mm" not in pose, "no flipped-xb mate")

    join_commit = f_geom.split("def join_walls_at_type!")[1].split("\n          def ")[0]
    assert_("erase_fabric_joins_near!" in join_commit, "purge before place")
    assert_("JOIN_TYPE_STRAIGHT_180" in join_commit, "purge gated to straight")

    # Internal 90 / External quadrant anchors unchanged
    assert_("frame[:tip].x - frame[:ya].x * half_mm" in f_geom, "quadrant interior locked")
    assert_("xq = Geom::Vector3d.new(frame[:ya].x" in f_geom, "quadrant x locked")

    # Static / Dynamic naming in JoinTool
    assert_("Static" in f_join and "Dynamic" in f_join, "Static/Dynamic status")

    # Height/Width preserved
    assert_("run_fabric_height_width" in f_dialog, "height-width alias")
    assert_("run_fabric_height" in f_dialog, "height alias")
    assert_("Height / Width…" in f_html and "Height / Width…" in f_menu, "panel/menu")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v01101")
    if os.path.isdir(verify_dir):
        shutil.rmtree(verify_dir)
    os.makedirs(verify_dir)
    with zipfile.ZipFile(zip_path) as zf:
        zf.extractall(verify_dir)
        loader = open(
            os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8"
        ).read()
        geom = open(
            os.path.join(verify_dir, "isoframe_stand_designer/products/fabric/geometry.rb"),
            encoding="utf-8",
        ).read()
        assert_("0.1.101" in loader, "unzipped version")
        assert_("pose_straight_180_dynamic!" in geom, "unzipped straight pose")
        assert_("erase_fabric_joins_near!" in geom, "unzipped single-post")

    reinstall = os.path.join(STORE, "docs", "v01101-reinstall.md")
    assert_(os.path.isfile(reinstall), "reinstall")
    body = open(reinstall, encoding="utf-8").read()
    assert_("0.1.101" in body and md5 in body, "reinstall md5")
    assert_("Straight" in body and "Static" in body and "Dynamic" in body, "reinstall contents")

    print("OK — v0.1.101 checks passed (unzip-verified)")
    print(f"Proof: Straight opposite-face + one post; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
