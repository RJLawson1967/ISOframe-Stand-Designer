#!/usr/bin/env python3
"""v0.1.112: Grey-only Keyboard/Semi/Square SKPs; banned non-Grey deleted."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
DOCS = os.path.join(STORE, "docs")
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.112.zip"
ZIP_PATH = os.path.join(DOCS, ZIP_NAME)
MODELS = os.path.join(ROOT, "isoframe_stand_designer", "models")

REQUIRED_GREY = [
    "Keyboard_Extension_Module_Grey.skp",
    "Semi-circular_Table_Attachment_Grey.skp",
    "Square_Table_Attachment_Grey.skp",
]

BANNED_NON_GREY = [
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
    pack = read("pack_release_zip.py")

    assert_("EXTENSION_VERSION = '0.1.112'" in reg, "version")
    for name in REQUIRED_GREY:
        assert_(name in tables, f"tables loads {name}")
        assert_(os.path.isfile(os.path.join(MODELS, name)), f"repo has {name}")
    for name in BANNED_NON_GREY:
        assert_(f"skp_file: '{name}'" not in tables, f"tables must not load {name}")
        assert_(not os.path.isfile(os.path.join(MODELS, name)), f"repo must not have {name}")
        assert_(name in pack, f"pack bans {name}")

    assert_("NEVER_SHIP_MODELS" in pack, "NEVER_SHIP_MODELS")
    assert_("0.1.112" in pack, "pack version")

    assert_(os.path.isfile(ZIP_PATH), f"zip missing at {ZIP_PATH}")
    md5 = md5_file(ZIP_PATH)
    assert_(not os.path.isfile(os.path.join(DOCS, "v01112-reinstall.md")), "no reinstall.md")

    verify_dir = os.path.join(DOCS, "_verify_v01112")
    if os.path.isdir(verify_dir):
        shutil.rmtree(verify_dir)
    os.makedirs(verify_dir)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        names = set(zf.namelist())
        for name in REQUIRED_GREY:
            assert_(
                f"isoframe_stand_designer/models/{name}" in names,
                f"zip missing {name}",
            )
        for name in BANNED_NON_GREY:
            assert_(
                f"isoframe_stand_designer/models/{name}" not in names,
                f"zip must not contain {name}",
            )
        zf.extractall(verify_dir)
        loader = open(
            os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8"
        ).read()
        assert_("0.1.112" in loader, "unzipped version")

    print("OK — v0.1.112 Grey-only checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
