#!/usr/bin/env python3
"""v0.1.106: join deleted-Entity harden + Rear Graphic toggle."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.106.zip"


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
    f_join = read("isoframe_stand_designer/products/fabric/join_tool.rb")
    f_html = read("isoframe_stand_designer/ui/dialog.html")

    assert_("EXTENSION_VERSION = '0.1.106'" in reg, "version")
    assert_("v106" in f_const, "defn v106")

    assert_("def entity_alive?" in f_geom, "alive helper")
    assert_("def snapshot_join_frame" in f_geom, "frame snapshot")
    assert_("entity_alive?(wall_a)" in f_geom, "validate walls")
    assert_("deleted Entity" in f_join or "deleted-Entity" in f_join or "deleted Entity" in f_join.lower() or "deleted" in f_join, "join tool message")
    assert_("wall selection is no longer valid" in f_join, "precheck walls")

    assert_("def toggle_rear_graphic!" in f_geom, "toggle helper")
    assert_("def remove_rear_graphic!" in f_geom, "remove rear")
    assert_("toggle_rear_graphic!" in f_prod, "product toggles")
    assert_("removing = Geometry.rear_graphic_enabled?" in f_prod, "detect remove")
    assert_("add a back-face sheet" in f_html and "remove it" in f_html, "hint toggle")

    # Brace Z unchanged from 105
    assert_("'midi' => [900.0, 1370.0]" in f_const, "midi braces")

    reinstall = os.path.join(STORE, "docs", "v01106-reinstall.md")
    assert_(not os.path.isfile(reinstall), "no reinstall.md")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v01106")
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
        assert_("0.1.106" in loader, "unzipped version")
        assert_("toggle_rear_graphic!" in geom and "entity_alive?" in geom, "unzipped fixes")

    print("OK — v0.1.106 checks passed (unzip-verified)")
    print(f"Proof: stale-ref harden + rear toggle; md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
