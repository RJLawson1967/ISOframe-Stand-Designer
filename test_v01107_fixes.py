#!/usr/bin/env python3
"""v0.1.107: first-join fix + rear back-face + soft quadrant + Platinum tops."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.107.zip"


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
    f_tables = read("isoframe_stand_designer/tables.rb")

    assert_("EXTENSION_VERSION = '0.1.107'" in reg, "version")
    assert_("v107" in f_const, "defn v107")

    # First-join: pose before erase; deferred preload; retry
    assert_("Pose Dynamic first" in f_geom or "pose FIRST" in f_geom.lower() or "never erase before pose" in f_geom, "pose-before-erase")
    assert_("UI.start_timer" in f_join, "deferred preload")
    assert_("@join_retried" in f_join, "join retry")
    assert_("snapshot_join_frame" in f_geom, "frame snapshot")

    # Rear back-face from front
    assert_("add_rear_from_front_bounds!" in f_geom, "rear from front")
    assert_("-bb.max.y" in f_geom and "-bb.min.y" in f_geom, "Y-mirror rear")
    assert_("Re-fetch definition after make_unique" in f_geom or "wall.definition" in f_geom, "make_unique re-fetch")

    # Soft quadrant
    assert_("SoftQuadrant" in f_geom, "soft quadrant def name")
    assert_("soften_definition_edges!" in f_geom, "soften edges")

    # ISD-43 Platinum tops
    assert_("paint_tabletop_platinum!" in f_tables, "platinum paint")
    assert_("ensure_platinum_material!" in f_tables, "platinum material")
    assert_("PLATINUM_MATERIAL_NAME = 'Platinum'" in f_tables, "Platinum name")
    assert_("SKP v107" in f_tables, "table defn v107")
    assert_("Platinum.skm" in f_tables, "skm load")

    reinstall = os.path.join(STORE, "docs", "v01107-reinstall.md")
    assert_(not os.path.isfile(reinstall), "no reinstall.md")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v01107")
    if os.path.isdir(verify_dir):
        shutil.rmtree(verify_dir)
    os.makedirs(verify_dir)
    with zipfile.ZipFile(zip_path) as zf:
        zf.extractall(verify_dir)
        loader = open(
            os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8"
        ).read()
        geom = open(
            os.path.join(
                verify_dir, "isoframe_stand_designer/products/fabric/geometry.rb"
            ),
            encoding="utf-8",
        ).read()
        tables = open(
            os.path.join(verify_dir, "isoframe_stand_designer/tables.rb"),
            encoding="utf-8",
        ).read()
        assert_("0.1.107" in loader, "unzipped version")
        assert_("SoftQuadrant" in geom and "add_rear_from_front_bounds!" in geom, "unzipped fabric")
        assert_("paint_tabletop_platinum!" in tables, "unzipped platinum")

    print("OK — v0.1.107 checks passed (unzip-verified)")
    print(f"Proof: first-join + rear + soft quadrant + Platinum tops; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
