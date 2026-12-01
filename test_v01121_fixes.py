#!/usr/bin/env python3
"""v0.1.121: grey tops on bake+cache-hit; Grey Table Top command."""
from __future__ import annotations

import hashlib
import os
import re
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
DOCS = os.path.join(STORE, "docs")
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.121.zip"
ZIP_PATH = os.path.join(DOCS, ZIP_NAME)


def read(rel: str) -> str:
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def assert_(cond: bool, msg: str) -> None:
    if not cond:
        raise AssertionError(msg)


def main() -> int:
    reg = read("isoframe_stand_designer.rb")
    tables = read("isoframe_stand_designer/tables.rb")
    menu = read("isoframe_stand_designer/ui/menu.rb")
    dialog = read("isoframe_stand_designer/ui/dialog.rb")
    html = read("isoframe_stand_designer/ui/dialog.html")
    wave = read("isoframe_stand_designer/products/wave.rb")
    pack = read("pack_release_zip.py")

    assert_("EXTENSION_VERSION = '0.1.121'" in reg, "version")
    assert_('version = "0.1.121"' in pack, "pack version")
    assert_("ISOframe Table Keyboard SKP v121" in tables, "keyboard v121")
    assert_("ensure_table_tops_grey!" in tables, "ensure tops grey")
    assert_("grey_table_top_selected!" in tables, "manual command")
    assert_("KEY_TOPS_GREY_V121" in tables, "stamp")
    assert_("reason: 'cache-hit'" in tables or 'reason: "cache-hit"' in tables or "reason: 'cache-hit'" in tables, "cache hit paints")
    assert_("ensure_table_tops_grey!(existing" in tables, "cache hit calls ensure")
    assert_("ISOframe Table Grey" in tables, "dedicated grey material")
    assert_("Grey Table Top" in menu, "menu item")
    assert_("run_grey_table_top" in dialog, "dialog bind")
    assert_("run_grey_table_top" in html, "panel button")
    assert_("run_grey_table_top!" in wave, "wave runner")
    assert_("ensure_grey_top_overlay!" not in tables, "no overlay")

    assert_(os.path.isfile(ZIP_PATH), f"missing {ZIP_PATH}")
    md5 = hashlib.md5(open(ZIP_PATH, "rb").read()).hexdigest()
    verify = os.path.join(DOCS, "_verify_v01121")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        zf.extractall(verify)
        assert_("0.1.121" in open(os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8").read(), "unzip ver")
        t = open(os.path.join(verify, "isoframe_stand_designer/tables.rb"), encoding="utf-8").read()
        assert_("ensure_table_tops_grey!" in t, "unzip ensure")
        assert_("grey_table_top_selected!" in t, "unzip menu cmd")

    print("OK — v0.1.121 checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
