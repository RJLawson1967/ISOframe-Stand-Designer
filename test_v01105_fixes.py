#!/usr/bin/env python3
"""v0.1.105: Rear Graphic + brace Z from floor; joins locked."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.105.zip"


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
    f_prod = read("isoframe_stand_designer/products/fabric.rb")
    f_frame = read("isoframe_stand_designer/products/fabric/frame_size.rb")
    f_html = read("isoframe_stand_designer/ui/dialog.html")
    f_dialog = read("isoframe_stand_designer/ui/dialog.rb")
    f_menu = read("isoframe_stand_designer/ui/menu.rb")

    assert_("EXTENSION_VERSION = '0.1.105'" in reg, "version")
    assert_("v105" in f_const, "wall defn v105")
    assert_("Join Post v104" in f_const, "join defs frozen")

    # Brace Z
    assert_("'midi' => [900.0, 1370.0]" in f_const, "midi braces")
    assert_("'maxi' => [900.0, 1570.0]" in f_const, "maxi braces")
    assert_("'super_maxi' => [900.0, 2100.0]" in f_const, "super braces")
    assert_("'ultra_maxi' => [900.0, 1900.0, 2570.0]" in f_const, "ultra braces")
    assert_("950.0" not in f_const.split("BRACE_Z_MM")[1].split("STARTER_WIDTH")[0], "old braces gone")

    # Rear graphic
    assert_("def place_rear_graphic!" in f_geom, "place rear")
    assert_("def add_rear_graphic_panel!" in f_geom, "rear panel")
    assert_("y_inner = -(C::HALF_POST_MM.mm" in f_geom, "rear -Y")
    assert_("def run_rear_graphic!" in f_prod, "product entry")
    assert_("run_fabric_rear_graphic" in f_dialog, "callback")
    assert_("Rear Graphic" in f_html and "run_fabric_rear_graphic" in f_html, "panel")
    assert_("Rear Graphic" in f_menu, "menu")
    assert_("rear_graphic_enabled?" in f_frame, "frame restores rear")

    # Joins still present but not newly edited for pose
    assert_("def erase_straight_join_strays!" in f_geom, "straight kept")
    assert_("def pose_straight_180_dynamic!" in f_geom, "straight pose kept")

    reinstall = os.path.join(STORE, "docs", "v01105-reinstall.md")
    assert_(not os.path.isfile(reinstall), "no reinstall.md")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v01105")
    if os.path.isdir(verify_dir):
        shutil.rmtree(verify_dir)
    os.makedirs(verify_dir)
    with zipfile.ZipFile(zip_path) as zf:
        zf.extractall(verify_dir)
        loader = open(os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8").read()
        const = open(
            os.path.join(verify_dir, "isoframe_stand_designer/products/fabric/constants.rb"),
            encoding="utf-8",
        ).read()
        html = open(
            os.path.join(verify_dir, "isoframe_stand_designer/ui/dialog.html"),
            encoding="utf-8",
        ).read()
        assert_("0.1.105" in loader, "unzipped version")
        assert_("[900.0, 1370.0]" in const, "unzipped braces")
        assert_("Rear Graphic" in html, "unzipped button")

    print("OK — v0.1.105 checks passed (unzip-verified; no reinstall.md)")
    print(f"Proof: rear graphic + brace Z; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
