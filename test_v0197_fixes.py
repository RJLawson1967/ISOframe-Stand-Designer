#!/usr/bin/env python3
"""v0.1.97: External 270 quadrant option + Frame Size callback regression fix."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.97.zip"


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

    assert_("EXTENSION_VERSION = '0.1.97'" in reg, "version")
    assert_("v97" in f_const, "defn v97")
    assert_("JOIN_VARIANT_QUADRANT" in f_const, "quadrant const")

    assert_("def join_quadrant_definition!" in f_geom, "quadrant defn")
    assert_("def normalize_join_variant" in f_geom, "variant normalize")
    assert_("use_quadrant" in f_geom, "variant use")
    assert_("corner =" in f_geom and "xq =" in f_geom and "yq =" in f_geom, "quadrant placement")
    assert_("JOIN_TYPE_EXTERNAL_270" in f_geom, "external type")
    assert_("join_walls_at_type!" in f_geom, "type join")
    assert_("rh_wall_axes_along" in f_geom, "RH kept")

    assert_("join_variant" in f_join, "tool variant")
    assert_("quadrant profile" in f_join, "status variant text")

    assert_("prompt_join_config!" in f_prod, "join config prompt")
    assert_("External 270 connector" in f_prod, "variant prompt wording")
    assert_("Quadrant profile (37mm legs)" in f_prod, "variant label")
    assert_("run_fabric_height_width!" in f_prod or "run_height_width!" in f_prod, "size alias in product")

    # Regression root cause/fix: callback alias for older Height/Width button names.
    assert_("run_fabric_height_width" in f_dialog, "dialog callback alias")
    assert_("run_fabric_height" in f_dialog, "dialog height alias")
    assert_("Height / Width…" in read("isoframe_stand_designer/ui/dialog.html"), "button wording")
    assert_("Height / Width…" in f_menu, "menu wording")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v0197")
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
        dlog = open(
            os.path.join(verify_dir, "isoframe_stand_designer/ui/dialog.rb"),
            encoding="utf-8",
        ).read()
        assert_("0.1.97" in loader, "unzipped version")
        assert_("Quadrant profile (37mm legs)" in prod, "unzipped variant")
        assert_("join_quadrant_definition!" in geom, "unzipped quadrant impl")
        assert_("run_fabric_height_width" in dlog, "unzipped callback alias")

    reinstall = os.path.join(STORE, "docs", "v0197-reinstall.md")
    assert_(os.path.isfile(reinstall), "reinstall")
    body = open(reinstall, encoding="utf-8").read()
    assert_("0.1.97" in body and md5 in body, "reinstall md5")
    assert_("Quadrant profile" in body and "Height / Width" in body, "reinstall content")

    print("OK — v0.1.97 checks passed (unzip-verified)")
    print(f"Proof: external quadrant + size callback aliases; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
