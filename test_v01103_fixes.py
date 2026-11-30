#!/usr/bin/env python3
"""v0.1.103: live join height sync on Frame Size / Height Width."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.103.zip"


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
    f_frame = read("isoframe_stand_designer/products/fabric/frame_size.rb")
    f_dialog = read("isoframe_stand_designer/ui/dialog.rb")

    assert_("EXTENSION_VERSION = '0.1.103'" in reg, "version")
    assert_("v103" in f_const, "defn v103")
    assert_("KEY_JOIN_WALL_A_PID" in f_const, "wall A pid key")
    assert_("KEY_JOIN_KIND" in f_const, "join kind key")

    assert_("def sync_joins_for_wall_height!" in f_geom, "sync helper")
    assert_("def resize_fabric_join_height!" in f_geom, "resize helper")
    assert_("def fabric_joins_for_wall" in f_geom, "find joins")
    assert_("KEY_JOIN_WALL_A_PID" in f_geom and "KEY_JOIN_WALL_B_PID" in f_geom, "store pids")

    assert_("sync_joins_for_wall_height!" in f_frame, "frame size calls sync")

    # Locked geometry still present
    assert_("def pose_straight_180_dynamic!" in f_geom, "straight kept")
    assert_("replace_fabric_joins_at_junction!" in f_geom, "replace kept")
    assert_("frame[:tip].x - frame[:ya].x * half_mm" in f_geom, "quadrant locked")

    assert_("run_fabric_height_width" in f_dialog, "height-width alias")

    reinstall = os.path.join(STORE, "docs", "v01103-reinstall.md")
    assert_(not os.path.isfile(reinstall), "must not create reinstall.md")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v01103")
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
        frame = open(
            os.path.join(verify_dir, "isoframe_stand_designer/products/fabric/frame_size.rb"),
            encoding="utf-8",
        ).read()
        assert_("0.1.103" in loader, "unzipped version")
        assert_("sync_joins_for_wall_height!" in geom, "unzipped sync")
        assert_("sync_joins_for_wall_height!" in frame, "unzipped frame hook")

    print("OK — v0.1.103 checks passed (unzip-verified; no reinstall.md)")
    print(f"Proof: live join height sync; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
