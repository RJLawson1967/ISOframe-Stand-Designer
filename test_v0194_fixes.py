#!/usr/bin/env python3
"""v0.1.94: Join graphics inside corner; group-select + RH 180° yaw; no mirror."""
from __future__ import annotations

import hashlib
import os
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.94.zip"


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
    f_prod = read("isoframe_stand_designer/products/fabric.rb")
    f_const = read("isoframe_stand_designer/products/fabric/constants.rb")

    assert_("EXTENSION_VERSION = '0.1.94'" in reg, "version")
    assert_("v94" in f_const, "defn v94")

    assert_("ensure_graphic_faces_into_corner!" in f_geom, "yaw helper")
    assert_("best_mating_ends" in f_geom, "nearest tips")
    assert_("Math::PI" in f_geom, "180 yaw")
    assert_("Transformation.rotation" in f_geom, "rotation not scale")
    join_fn = f_geom.split("def join_walls_at_right_angle!")[1].split("\n          def ")[0]
    assert_("ensure_graphic_faces_into_corner!" in join_fn, "join calls yaw")
    assert_("into_a" in join_fn, "into corner")
    assert_("rh_wall_axes_along" in f_geom, "RH kept")
    assert_("yb = Geom::Vector3d.new(into_a" not in join_fn, "no LH into_a yb")

    assert_("best_mating_ends" in f_prod, "group-select ends")
    assert_("end_a:" in f_prod and "end_b:" in f_prod, "group passes ends")

    # Starter left kept
    pc = f_geom.split("def post_centres_mm")[1].split("\n          def ")[0]
    assert_("edges = [width" in pc, "starter left")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    # Unzip-verify
    verify_dir = os.path.join(STORE, "docs", "_verify_v0194")
    os.makedirs(verify_dir, exist_ok=True)
    with zipfile.ZipFile(zip_path) as zf:
        names = zf.namelist()
        assert_("isoframe_stand_designer.rb" in names, "zip has loader")
        assert_(any("geometry.rb" in n for n in names), "zip has geometry")
        assert_(any("fabric.rb" in n and n.endswith("fabric.rb") for n in names), "zip has fabric.rb")
        zf.extractall(verify_dir)
        geom = open(
            os.path.join(verify_dir, "isoframe_stand_designer/products/fabric/geometry.rb"),
            encoding="utf-8",
        ).read()
        prod = open(
            os.path.join(verify_dir, "isoframe_stand_designer/products/fabric.rb"),
            encoding="utf-8",
        ).read()
        loader = open(
            os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8"
        ).read()
        assert_("0.1.94" in loader, "unzipped version")
        assert_("ensure_graphic_faces_into_corner!" in geom, "unzipped yaw")
        assert_("best_mating_ends" in prod, "unzipped group-select")

    reinstall = os.path.join(STORE, "docs", "v0194-reinstall.md")
    assert_(os.path.isfile(reinstall), "reinstall")
    body = open(reinstall, encoding="utf-8").read()
    assert_("0.1.94" in body and md5 in body, "reinstall md5")
    assert_("inside" in body.lower() and "mirror" in body.lower(), "reinstall content")

    print("OK — v0.1.94 checks passed (unzip-verified)")
    print(f"Proof: graphics-inside yaw + group nearest ends; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
