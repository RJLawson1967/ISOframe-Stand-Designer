#!/usr/bin/env python3
"""v0.1.122: Richard redraw Grey SKPs; no auto top-paint on Place."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
DOCS = os.path.join(STORE, "docs")
UP = os.path.join(STORE, "uploads")
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.122.zip"
ZIP_PATH = os.path.join(DOCS, ZIP_NAME)
MODELS = os.path.join(ROOT, "isoframe_stand_designer/models")

GREYS = (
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


def md5(path: str) -> str:
    return hashlib.md5(open(path, "rb").read()).hexdigest()


def main() -> int:
    reg = read("isoframe_stand_designer.rb")
    tables = read("isoframe_stand_designer/tables.rb")
    pack = read("pack_release_zip.py")
    menu = read("isoframe_stand_designer/ui/menu.rb")

    assert_("EXTENSION_VERSION = '0.1.122'" in reg, "version")
    assert_('version = "0.1.122"' in pack, "pack version")
    assert_("ISOframe Table Keyboard SKP v122" in tables, "keyboard v122")
    assert_("auto top-paint off" in tables or "auto re-paint" in tables, "auto paint off note")
    assert_("ensure_table_tops_grey!(existing" not in tables, "no cache-hit auto paint")
    assert_("ensure_table_tops_grey!(defn, model, entry[:kind], reason: 'first-bake')" not in tables, "no bake auto paint")
    assert_("grey_table_top_selected!" in tables, "menu command kept")
    assert_("Grey Table Top" in menu, "menu item kept")
    assert_("preserve_skp_instance_materials!" in tables, "instance carry-over kept")

    for name in GREYS:
        up = os.path.join(UP, name)
        mod = os.path.join(MODELS, name)
        assert_(os.path.isfile(up), f"upload missing {name}")
        assert_(os.path.isfile(mod), f"models missing {name}")
        assert_(md5(up) == md5(mod), f"models != upload byte-for-byte {name}")
        # no non-Grey twin
        bad = name.replace("_Grey.skp", ".skp")
        assert_(not os.path.isfile(os.path.join(MODELS, bad)), f"banned {bad} present")

    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    zmd5 = md5(ZIP_PATH)
    size = os.path.getsize(ZIP_PATH)
    assert_(size < 32 * 1024 * 1024, f"lean zip too big {size}")

    verify = os.path.join(DOCS, "_verify_v01122")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        names = zf.namelist()
        for name in GREYS:
            path = f"isoframe_stand_designer/models/{name}"
            assert_(path in names, f"zip missing {path}")
            # zip entry matches models/
            data = zf.read(path)
            assert_(hashlib.md5(data).hexdigest() == md5(os.path.join(MODELS, name)), f"zip skp md5 {name}")
        for banned in (
            "Keyboard_Extension_Module.skp",
            "Semi-circular_Table_Attachment.skp",
            "Square_Table_Attachment.skp",
        ):
            assert_(not any(n.endswith(banned) for n in names), f"zip ships banned {banned}")
        zf.extractall(verify)
        assert_(
            "0.1.122" in open(os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8").read(),
            "zip loader version",
        )

    print("OK — v0.1.122 checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={zmd5}")
    print(f"size={size}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
