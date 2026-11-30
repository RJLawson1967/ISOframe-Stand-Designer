#!/usr/bin/env python3
"""v0.1.96: Join type dialog + plan-matched 90/180/270 geometry."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.96.zip"
MEDIA = os.path.join(STORE, "media/fabric")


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

    assert_("EXTENSION_VERSION = '0.1.96'" in reg, "version")
    assert_("v96" in f_const, "defn v96")
    assert_("JOIN_TYPE_INTERNAL_90" in f_const, "type consts")
    assert_("JOIN_TYPE_FABRIC_EXTERNAL" in f_const, "placeholder type")

    assert_("def join_walls_at_type!" in f_geom, "type join")
    assert_("def join_type_dirs" in f_geom, "plan dirs")
    assert_("def pose_wall_for_join_type!" in f_geom, "pose by type")
    assert_("JOIN_TYPE_STRAIGHT_180" in f_geom, "180")
    assert_("JOIN_TYPE_EXTERNAL_270" in f_geom, "270")
    # External: B along -ya, graphic outward
    dirs = f_geom.split("def join_type_dirs")[1].split("\n          def ")[0]
    assert_("JOIN_TYPE_EXTERNAL_270" in dirs and "-ya" in dirs, "270 -ya")
    assert_("outward" in dirs, "270 graphic outward")
    # Straight: along outward, graphic ya
    assert_("JOIN_TYPE_STRAIGHT_180" in dirs, "180 branch")
    assert_("rh_wall_axes_along" in f_geom, "RH kept")

    assert_("prompt_join_type!" in f_prod, "dialog")
    assert_("coming soon" in f_prod.lower(), "placeholder msg")
    assert_("Internal 90" in f_prod and "Straight 180" in f_prod, "labels")
    assert_("Fabric External" in f_prod, "4th option")
    assert_("JOIN_TYPE_FABRIC_EXTERNAL" in f_prod, "placeholder gate")

    assert_("join_type:" in f_join, "tool takes type")
    assert_(":rotate" not in f_join, "no rotate-snap primary UX")
    assert_("finish_join!" in f_join, "commit on second pick")

    for name in (
        "join-180-plan.png",
        "join-270-external-plan.png",
        "join-90-internal-plan.png",
    ):
        assert_(os.path.isfile(os.path.join(MEDIA, name)), f"plan {name}")

    # Starter left kept
    pc = f_geom.split("def post_centres_mm")[1].split("\n          def ")[0]
    assert_("edges = [width" in pc, "starter left")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v0196")
    if os.path.isdir(verify_dir):
        shutil.rmtree(verify_dir)
    os.makedirs(verify_dir)
    with zipfile.ZipFile(zip_path) as zf:
        zf.extractall(verify_dir)
        loader = open(os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8").read()
        prod = open(
            os.path.join(verify_dir, "isoframe_stand_designer/products/fabric.rb"),
            encoding="utf-8",
        ).read()
        geom = open(
            os.path.join(verify_dir, "isoframe_stand_designer/products/fabric/geometry.rb"),
            encoding="utf-8",
        ).read()
        assert_("0.1.96" in loader, "unzipped version")
        assert_("prompt_join_type!" in prod, "unzipped dialog")
        assert_("join_walls_at_type!" in geom, "unzipped type join")

    reinstall = os.path.join(STORE, "docs", "v0196-reinstall.md")
    assert_(os.path.isfile(reinstall), "reinstall")
    body = open(reinstall, encoding="utf-8").read()
    assert_("0.1.96" in body and md5 in body, "reinstall md5")
    assert_("Internal 90" in body and "coming soon" in body.lower(), "reinstall content")

    print("OK — v0.1.96 checks passed (unzip-verified)")
    print(f"Proof: dialog + plan dirs 90/180/270; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
