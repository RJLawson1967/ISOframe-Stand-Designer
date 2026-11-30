#!/usr/bin/env python3
"""v0.1.113: unique Grey bake defs + Platinum top paint; zip in store docs/."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
DOCS = os.path.join(STORE, "docs")
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.113.zip"
ZIP_PATH = os.path.join(DOCS, ZIP_NAME)
MODELS = os.path.join(ROOT, "isoframe_stand_designer", "models")

REQUIRED_GREY = [
    "Keyboard_Extension_Module_Grey.skp",
    "Semi-circular_Table_Attachment_Grey.skp",
    "Square_Table_Attachment_Grey.skp",
]

BANNED = [
    "Keyboard_Extension_Module.skp",
    "Semi-circular_Table_Attachment.skp",
    "Square_Table_Attachment.skp",
]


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

    assert_("EXTENSION_VERSION = '0.1.113'" in reg, "version")
    assert_("ISOframe Table Keyboard SKP v113" in tables, "keyboard def v113")
    assert_("ISOframe Table Semi-circular SKP v113" in tables, "semi def v113")
    assert_("ISOframe Table Square SKP v113" in tables, "square def v113")
    assert_("def purge_stale_table_definitions!" in tables, "purge stale")
    assert_("def uniquify_nested_table_instances!" in tables, "make_unique nested")
    assert_("def clear_skp_import_cache!" in tables, "clear skp cache")
    assert_("paint_tabletop_platinum!" in tables, "platinum paint")
    # Must not early-return a cached bake without rebuild (v0.1.112 pattern).
    assert_("paint_tabletop_platinum!(existing)\n          return existing" not in tables, "no early cached return")

    for name in REQUIRED_GREY:
        assert_(name in tables, f"loads {name}")
        assert_(os.path.isfile(os.path.join(MODELS, name)), f"repo has {name}")
    for name in BANNED:
        assert_(not os.path.isfile(os.path.join(MODELS, name)), f"banned {name}")
        assert_(f"skp_file: '{name}'" not in tables, f"must not load {name}")

    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    md5 = md5_file(ZIP_PATH)
    assert_(not os.path.isfile(os.path.join(DOCS, "v01113-reinstall.md")), "no reinstall.md")

    verify = os.path.join(DOCS, "_verify_v01113")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        names = set(zf.namelist())
        for name in REQUIRED_GREY:
            assert_(f"isoframe_stand_designer/models/{name}" in names, f"zip {name}")
        for name in BANNED:
            assert_(f"isoframe_stand_designer/models/{name}" not in names, f"zip bans {name}")
        zf.extractall(verify)
        loader = open(os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8").read()
        assert_("0.1.113" in loader, "unzipped version")

    print("OK — v0.1.113 checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
