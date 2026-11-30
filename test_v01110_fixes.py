#!/usr/bin/env python3
"""v0.1.110: Grey table SKPs + Oval upright for Kidney/Lg Circ/Lg Rect/Sm Rect."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.110.zip"
MODELS = os.path.join(ROOT, "isoframe_stand_designer", "models")

GREY = (
    "Keyboard_Extension_Module_Grey.skp",
    "Semi-circular_Table_Attachment_Grey.skp",
    "Square_Table_Attachment_Grey.skp",
)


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
    tables = read("isoframe_stand_designer/tables.rb")
    counters = read("isoframe_stand_designer/counters.rb")
    html = read("isoframe_stand_designer/ui/dialog.html")

    assert_("EXTENSION_VERSION = '0.1.110'" in reg, "version")

    for name in GREY:
        path = os.path.join(MODELS, name)
        assert_(os.path.isfile(path), f"missing {name}")

    assert_("Keyboard_Extension_Module_Grey.skp" in tables, "Keyboard→Grey")
    assert_("Semi-circular_Table_Attachment_Grey.skp" in tables, "Semi→Grey")
    assert_("Square_Table_Attachment_Grey.skp" in tables, "Square→Grey")
    assert_("SKP v110" in tables, "table defn v110")

    # Labels unchanged
    for label in ("Keyboard", "Semi", "Square", "Oval", "Kidney", "Lg Circ", "Lg Rect", "Sm Rect"):
        assert_(f">{label}<" in html, f"label {label}")

    # Four counters: same +90 upright as Oval; never bake scene root
    assert_("upright_rot_x_deg: 90.0" in counters, "explicit +90")
    assert_("definition_has_scene_clutter?" in counters, "skip floorspace")
    assert_("refusing scene root" in counters or "Never bake the outer SKP root" in counters, "no root bake")
    assert_("ISOframe Counter Kidney v110" in counters, "kidney v110")
    assert_("ISOframe Counter Lg Circular v110" in counters, "lg circ v110")
    assert_("ISOframe Counter Lg Rectangular v110" in counters, "lg rect v110")
    assert_("ISOframe Counter Sm Rectangular v110" in counters, "sm rect v110")
    # Oval unchanged defn from 109
    assert_("ISOframe Counter Oval v109" in counters, "oval unchanged")

    reinstall = os.path.join(STORE, "docs", "v01110-reinstall.md")
    assert_(not os.path.isfile(reinstall), "no reinstall.md")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v01110")
    if os.path.isdir(verify_dir):
        shutil.rmtree(verify_dir)
    os.makedirs(verify_dir)
    with zipfile.ZipFile(zip_path) as zf:
        names = zf.namelist()
        for g in GREY:
            assert_(f"isoframe_stand_designer/models/{g}" in names, f"zip {g}")
        zf.extractall(verify_dir)
        loader = open(
            os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8"
        ).read()
        assert_("0.1.110" in loader, "unzipped version")
        ct = open(
            os.path.join(verify_dir, "isoframe_stand_designer/counters.rb"),
            encoding="utf-8",
        ).read()
        assert_("upright_rot_x_deg: 90.0" in ct and "Kidney v110" in ct, "unzipped bake")

    print("OK — v0.1.110 checks passed (unzip-verified)")
    print(
        "Bake: Oval/Kidney/Lg Circ/Lg Rect/Sm Rect → +90° about +X, feet Z=0 "
        f"(no SKP root/floorspace); md5={md5}"
    )
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
