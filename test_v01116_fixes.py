#!/usr/bin/env python3
"""v0.1.116: screen-style table Place (no host rebuild) + grey top paint."""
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
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.116.zip"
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


def extract_attach(tables: str) -> str:
    m = re.search(r"def attach!\(inst, type_key\)\n(.*?)(?=\n      def )", tables, re.S)
    assert_(m is not None, "attach! method")
    return m.group(1)


def main() -> int:
    reg = read("isoframe_stand_designer.rb")
    tables = read("isoframe_stand_designer/tables.rb")
    screens = read("isoframe_stand_designer/screens.rb")
    counters = read("isoframe_stand_designer/counters.rb")

    assert_("EXTENSION_VERSION = '0.1.116'" in reg, "version")
    assert_("ISOframe Table Keyboard SKP v116" in tables, "keyboard v116")
    assert_("ISOframe Table Grey" in tables or "TABLE_GREY_RGB" in tables, "grey mat")
    assert_("[178, 179, 179]" in tables or "178, 179, 179" in tables, "Material4 rgb")

    body = extract_attach(tables)
    # Must NOT rebuild host / reapply wallpaper on Place (the 20s root cause).
    assert_("rebuild_definition!" not in body, "attach! must not rebuild host")
    assert_("reapply_after_rebuild!" not in body, "attach! must not reapply wallpaper")
    assert_("erase_flexi_beam!" in body, "still erase flexibeam")
    assert_("force_unique_definition!" in body, "unique host before beam erase")
    assert_("Table attach timings" in tables, "attach timing logs")
    assert_("Table bake timings" in tables, "bake timing logs")
    assert_("warn_if_no_tabletop_paint!" in tables, "zero-face dialog")
    assert_("select_white_upward_faces" in tables, "white top fallback")
    assert_("definitions.purge_unused" not in tables, "keep deleted-def fix")
    assert_("Table bake cache hit" in tables, "cache kept")

    # Screens already use the fast pattern we now match.
    assert_("Do NOT rebuild host definition" in screens or "place_screen_instance!" in screens, "screens ref")
    assert_("definition_for!" in counters, "counters cache ref")

    for name in GREY:
        assert_(name in tables, f"loads {name}")
        assert_(os.path.isfile(os.path.join(MODELS, name)), f"repo {name}")
        # Confirm SKP embeds grey Material4/Material1 (~178,179,179).
        with zipfile.ZipFile(os.path.join(MODELS, name)) as zf:
            xmls = [n for n in zf.namelist() if n.endswith("material.xml")]
            blob = b"".join(zf.read(n) for n in xmls)
            assert_(b'colorRed="178"' in blob, f"{name} has grey 178 material")

    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    md5 = hashlib.md5(open(ZIP_PATH, "rb").read()).hexdigest()

    verify = os.path.join(DOCS, "_verify_v01116")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        names = set(zf.namelist())
        for name in GREY:
            assert_(f"isoframe_stand_designer/models/{name}" in names, f"zip {name}")
        zf.extractall(verify)
        loader = open(os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8").read()
        assert_("0.1.116" in loader, "unzipped version")
        t = open(
            os.path.join(verify, "isoframe_stand_designer/tables.rb"), encoding="utf-8"
        ).read()
        ab = extract_attach(t)
        assert_("rebuild_definition!" not in ab, "unzipped no rebuild")

    print("OK — v0.1.116 checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
