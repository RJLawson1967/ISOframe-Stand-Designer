#!/usr/bin/env python3
"""v0.1.104: Straight 180 one post; erase strays on both tips (~900mm bug)."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.104.zip"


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

    assert_("EXTENSION_VERSION = '0.1.104'" in reg, "version")
    assert_("v104" in f_const, "defn v104")

    assert_("def erase_straight_join_strays!" in f_geom, "straight stray erase")
    assert_("def pose_straight_180_dynamic!" in f_geom, "straight pose")
    stray = f_geom.split("def erase_straight_join_strays!")[1].split("\n          def ")[0]
    assert_("viewer_left_tip_world" in stray and "viewer_right_tip_world" in stray,
            "erase both tips")

    join_commit = f_geom.split("def join_walls_at_type!")[1].split("\n          def ")[0]
    assert_("erase_straight_join_strays!" in join_commit, "straight uses stray erase")
    assert_(join_commit.count("erase_straight_join_strays!") >= 2, "pre+post erase")
    assert_("JOIN_TYPE_STRAIGHT_180" in join_commit, "straight gated")
    assert_("replace_fabric_joins_at_junction!" in join_commit, "90 replace kept")
    assert_("frame[:tip].x - frame[:ya].x * half_mm" in f_geom, "quadrant locked")

    assert_("run_rear_graphic" not in read("isoframe_stand_designer/products/fabric.rb"),
            "rear deferred")
    assert_("Rear Graphic" not in read("isoframe_stand_designer/ui/dialog.html"),
            "no rear button yet")

    reinstall = os.path.join(STORE, "docs", "v01104-reinstall.md")
    assert_(not os.path.isfile(reinstall), "must not create reinstall.md")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v01104")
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
        assert_("0.1.104" in loader, "unzipped version")
        assert_("erase_straight_join_strays!" in geom, "unzipped straight erase")
        assert_("place_rear_graphic!" not in geom, "no rear in this zip")

    print("OK — v0.1.104 Straight one-post checks passed (unzip-verified)")
    print(f"Proof: erase both tips; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
