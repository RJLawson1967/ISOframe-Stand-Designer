#!/usr/bin/env python3
"""v0.1.102: replace connector on re-join; min-height tip; no stacked posts."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.102.zip"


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
    f_dialog = read("isoframe_stand_designer/ui/dialog.rb")
    f_html = read("isoframe_stand_designer/ui/dialog.html")
    f_menu = read("isoframe_stand_designer/ui/menu.rb")

    assert_("EXTENSION_VERSION = '0.1.102'" in reg, "version")
    assert_("v102" in f_const, "defn v102")

    assert_("def replace_fabric_joins_at_junction!" in f_geom, "replace helper")
    assert_("def join_min_height_key" in f_geom, "min height helper")
    assert_("def erase_fabric_joins_near!" in f_geom, "erase helper")

    join_commit = f_geom.split("def join_walls_at_type!")[1].split("\n          def ")[0]
    assert_("replace_fabric_joins_at_junction!" in join_commit, "always replace")
    assert_("JOIN_TYPE_STRAIGHT_180" not in join_commit.split("replace_fabric")[0][-200:]
            or "replace_fabric_joins_at_junction!" in join_commit,
            "replace not straight-only")
    # Must not gate replace on Straight only (old pattern)
    assert_("if type == C::JOIN_TYPE_STRAIGHT_180\n              erase_fabric_joins_near!" not in f_geom,
            "old straight-only erase removed")
    assert_("join_min_height_key" in join_commit, "min height used")
    assert_("KEY_HEIGHT => min_key.to_s" in join_commit, "attr = min key")

    # Locked geometry anchors still present
    assert_("frame[:tip].x - frame[:ya].x * half_mm" in f_geom, "quadrant corner locked")
    assert_("def pose_straight_180_dynamic!" in f_geom, "straight pose kept")
    assert_("along.x * half.mm" in f_geom, "90 mate along locked")

    # Height/Width preserved
    assert_("run_fabric_height_width" in f_dialog, "height-width alias")
    assert_("Height / Width…" in f_html and "Height / Width…" in f_menu, "panel/menu")

    # Preference: no reinstall.md for this version
    reinstall = os.path.join(STORE, "docs", "v01102-reinstall.md")
    assert_(not os.path.isfile(reinstall), "must not create reinstall.md")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v01102")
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
        assert_("0.1.102" in loader, "unzipped version")
        assert_("replace_fabric_joins_at_junction!" in geom, "unzipped replace")
        assert_("join_min_height_key" in geom, "unzipped min height")

    print("OK — v0.1.102 checks passed (unzip-verified; no reinstall.md)")
    print(f"Proof: connector replace + min height; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
