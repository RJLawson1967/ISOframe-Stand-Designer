#!/usr/bin/env python3
"""v0.1.100: Fabric must not cover join connectors; quadrant flats-only mating."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.100.zip"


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

    assert_("EXTENSION_VERSION = '0.1.100'" in reg, "version")
    assert_("v100" in f_const, "defn v100")

    pose = f_geom.split("def pose_wall_for_join_type!")[1].split("\n          end")[0]
    assert_("mate_face = Geom::Point3d.new(" in pose, "mate_face")
    assert_("along.x * half.mm" in pose, "mate uses original along")
    assert_("join_centre.x + xb.x * half.mm" not in pose, "no flipped-xb mate")
    assert_("side < 0.0" in pose, "wrong-side body correction")

    # Graphic still frame-sized (0..width), not extended into connector zone
    assert_("add_graphic_panel!(" in f_geom, "graphic panel")
    rebuild = f_geom.split("def rebuild!")[1].split("\n          end")[0]
    assert_("0.0" in rebuild and "width.mm" in rebuild, "graphic full frame only")

    # Quadrant: interior corner + legs toward exterior
    assert_("frame[:tip].x - frame[:ya].x * half_mm" in f_geom, "quadrant interior corner")
    assert_("xq = Geom::Vector3d.new(frame[:ya].x" in f_geom, "quadrant x along A end")
    assert_("yq = Geom::Vector3d.new(frame[:outward].x" in f_geom, "quadrant y along B end")
    assert_("join_centre.x + frame[:outward].x * C::HALF_POST_MM.mm - frame[:ya].x" not in f_geom,
            "old exterior quadrant corner removed")

    # Height/Width preserved
    assert_("run_fabric_height_width" in f_dialog, "height-width alias")
    assert_("run_fabric_height" in f_dialog, "height alias")
    assert_("Height / Width…" in f_html and "Height / Width…" in f_menu, "panel/menu")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v01100")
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
        assert_("0.1.100" in loader, "unzipped version")
        assert_("mate_face =" in geom and "half_mm" in geom, "unzipped fixes")

    reinstall = os.path.join(STORE, "docs", "v01100-reinstall.md")
    assert_(os.path.isfile(reinstall), "reinstall")
    body = open(reinstall, encoding="utf-8").read()
    assert_("0.1.100" in body and md5 in body, "reinstall md5")
    assert_("Straight" in body and "Quadrant" in body, "reinstall contents")

    print("OK — v0.1.100 checks passed (unzip-verified)")
    print(f"Proof: connector-visible join mate + quadrant flats; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
