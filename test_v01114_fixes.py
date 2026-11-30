#!/usr/bin/env python3
"""v0.1.114: Place must not purge/delete ComponentDefinitions mid-operation."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
DOCS = os.path.join(STORE, "docs")
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.114.zip"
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

    assert_("EXTENSION_VERSION = '0.1.114'" in reg, "version")
    assert_("ISOframe Table Keyboard SKP v114" in tables, "keyboard v114")
    assert_("ISOframe Table Semi-circular SKP v114" in tables, "semi v114")
    assert_("ISOframe Table Square SKP v114" in tables, "square v114")
    assert_("def live_table_definition!" in tables, "live_table_definition!")
    assert_("def reload_skp_if_invalid!" in tables, "reload_skp_if_invalid!")
    assert_("definitions.purge_unused" not in tables, "no purge_unused call")
    assert_("def purge_stale_table_definitions!" not in tables, "no purge_stale helper")
    assert_("NEVER purge_unused" in tables, "documents no mid-Place purge")
    assert_("paint_tabletop_platinum!" in tables, "platinum paint kept")
    for name in GREY:
        assert_(name in tables, f"loads {name}")
        assert_(os.path.isfile(os.path.join(MODELS, name)), f"repo {name}")

    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    md5 = hashlib.md5(open(ZIP_PATH, "rb").read()).hexdigest()

    verify = os.path.join(DOCS, "_verify_v01114")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        names = set(zf.namelist())
        for name in GREY:
            assert_(f"isoframe_stand_designer/models/{name}" in names, f"zip {name}")
        zf.extractall(verify)
        loader = open(os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8").read()
        assert_("0.1.114" in loader, "unzipped version")
        t = open(
            os.path.join(verify, "isoframe_stand_designer/tables.rb"), encoding="utf-8"
        ).read()
        assert_("definitions.purge_unused" not in t, "unzipped no purge_unused call")

    print("OK — v0.1.114 checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
