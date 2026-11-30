#!/usr/bin/env python3
"""v0.1.99: Internal-90 graphic orientation and connector siting fixes."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.99.zip"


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
    f_join = read("isoframe_stand_designer/products/fabric/join_tool.rb")
    f_prod = read("isoframe_stand_designer/products/fabric.rb")
    f_const = read("isoframe_stand_designer/products/fabric/constants.rb")
    f_dialog = read("isoframe_stand_designer/ui/dialog.rb")
    f_menu = read("isoframe_stand_designer/ui/menu.rb")
    f_html = read("isoframe_stand_designer/ui/dialog.html")

    assert_("EXTENSION_VERSION = '0.1.99'" in reg, "version")
    assert_("v99" in f_const, "defn v99")
    assert_("JOIN_VARIANT_QUADRANT" in f_const, "quadrant const")

    # Type flow and wording
    assert_("Internal 90°" in f_prod, "internal label")
    assert_("Straight 180°" in f_prod, "straight label")
    assert_("External 90°" in f_prod, "external label")
    assert_("Fabric External (coming soon)" in f_prod, "placeholder label")
    assert_("External 90 connector" in f_prod, "variant prompt wording")
    assert_("Quadrant profile (37mm legs)" in f_prod, "quadrant prompt option")

    # Orientation fix: choose graphic-facing axes before placement.
    assert_("def rh_wall_axes_for_graphic" in f_geom, "graphic axis helper")
    assert_("if dot < 0.0" in f_geom and "xb = Geom::Vector3d.new(-xb.x" in f_geom, "axis flip")
    pose = f_geom.split("def pose_wall_for_join_type!")[1].split("\n          end")[0]
    assert_("rh_wall_axes_for_graphic(along, graphic_target)" in pose, "pose uses graphic-oriented axes")
    assert_("ensure_graphic_faces_direction!(wall_b, graphic_target)" not in pose, "no post-placement spin")
    assert_("join_centre = Geom::Point3d.new(" in f_geom and "frame[:outward]" in f_geom, "post anchor")

    # Height/Width fix preserved
    assert_("run_fabric_height_width" in f_dialog, "height-width alias callback")
    assert_("run_fabric_height" in f_dialog, "height alias callback")
    assert_("Height / Width…" in f_html, "panel wording")
    assert_("Height / Width…" in f_menu, "menu wording")
    assert_("v0.1.99" in f_join, "join tool comment updated")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v0199")
    if os.path.isdir(verify_dir):
        shutil.rmtree(verify_dir)
    os.makedirs(verify_dir)
    with zipfile.ZipFile(zip_path) as zf:
        zf.extractall(verify_dir)
        loader = open(os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8").read()
        geom = open(
            os.path.join(verify_dir, "isoframe_stand_designer/products/fabric/geometry.rb"),
            encoding="utf-8",
        ).read()
        assert_("0.1.99" in loader, "unzipped version")
        assert_("rh_wall_axes_for_graphic" in geom, "unzipped orientation helper")

    reinstall = os.path.join(STORE, "docs", "v0199-reinstall.md")
    assert_(os.path.isfile(reinstall), "reinstall")
    body = open(reinstall, encoding="utf-8").read()
    assert_("0.1.99" in body and md5 in body, "reinstall md5")
    assert_("Internal 90°" in body and "Quadrant profile" in body, "reinstall contents")

    print("OK — v0.1.99 checks passed (unzip-verified)")
    print(f"Proof: SKP-anchor join orientation fix + size dialog retained; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
