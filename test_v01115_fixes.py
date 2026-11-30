#!/usr/bin/env python3
"""v0.1.115: cache table bake defs + stronger Platinum top paint."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
DOCS = os.path.join(STORE, "docs")
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.115.zip"
ZIP_PATH = os.path.join(DOCS, ZIP_NAME)
MODELS = os.path.join(ROOT, "isoframe_stand_designer", "models")

GREY = [
    "Keyboard_Extension_Module_Grey.skp",
    "Semi-circular_Table_Attachment_Grey.skp",
    "Square_Table_Attachment_Grey.skp",
]


def read(rel: str) -> str:
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def assert_(cond: bool, msg: str) -> None:
    if not cond:
        raise AssertionError(msg)


def main() -> int:
    reg = read("isoframe_stand_designer.rb")
    tables = read("isoframe_stand_designer/tables.rb")

    assert_("EXTENSION_VERSION = '0.1.115'" in reg, "version")
    assert_("ISOframe Table Keyboard SKP v115" in tables, "keyboard v115")
    assert_("ISOframe Table Semi-circular SKP v115" in tables, "semi v115")
    assert_("ISOframe Table Square SKP v115" in tables, "square v115")
    assert_("Table bake cache hit" in tables, "cache hit log")
    assert_("def table_platinum_painted?" in tables, "platinum stamp")
    assert_("ISOframe Platinum" in tables, "dedicated platinum mat")
    assert_("def select_all_upward_faces" in tables, "upward fallback")
    assert_("definitions.purge_unused" not in tables, "keep deleted-def fix")
    assert_("paint_tabletop_platinum!" in tables, "paint kept")
    for name in GREY:
        assert_(name in tables, f"loads {name}")
        assert_(os.path.isfile(os.path.join(MODELS, name)), f"repo {name}")

    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    md5 = hashlib.md5(open(ZIP_PATH, "rb").read()).hexdigest()

    verify = os.path.join(DOCS, "_verify_v01115")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        names = set(zf.namelist())
        for name in GREY:
            assert_(f"isoframe_stand_designer/models/{name}" in names, f"zip {name}")
        zf.extractall(verify)
        loader = open(os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8").read()
        assert_("0.1.115" in loader, "unzipped version")
        t = open(
            os.path.join(verify, "isoframe_stand_designer/tables.rb"), encoding="utf-8"
        ).read()
        assert_("Table bake cache hit" in t, "unzipped cache")
        assert_("definitions.purge_unused" not in t, "unzipped no purge")

    print("OK — v0.1.115 checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
