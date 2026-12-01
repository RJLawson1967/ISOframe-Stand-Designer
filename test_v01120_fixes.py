#!/usr/bin/env python3
"""v0.1.120: no grey overlay; preserve SKP instance materials."""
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
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.120.zip"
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
    constraints = read("isoframe_stand_designer/constraints.rb")
    pack = read("pack_release_zip.py")

    assert_("EXTENSION_VERSION = '0.1.120'" in reg, "version")
    assert_('version = "0.1.120"' in pack, "pack version")
    assert_("ISOframe Table Keyboard SKP v120" in tables, "keyboard v120")
    assert_("def onActiveToolChanged(*args)" in constraints, "observer")

    assert_("ensure_grey_top_overlay!" not in tables, "overlay removed")
    assert_("ISOframe Grey Top Overlay" not in tables, "no overlay name")
    assert_("preserve_skp_instance_materials!" in tables, "preserve materials")
    assert_("collect_instance_materials_from_skp!" in tables, "collect instance mats")
    assert_("ni.material = e.material" in tables, "copy path keeps material")

    bake = re.search(
        r"def keyboard_definition!\(model, entry\)\n(.*?)(?=\n      def preserve_skp_instance)",
        tables,
        re.S,
    )
    assert_(bake is not None, "keyboard_definition!")
    code = "\n".join(
        ln for ln in bake.group(1).splitlines() if not ln.strip().startswith("#")
    )
    assert_("ensure_skp_imported!" in code, "loads Grey SKP")
    assert_("preserve_skp_instance_materials!" in code, "bake preserves materials")
    assert_("ensure_grey_top_overlay!" not in code, "no overlay in bake")
    assert_("paint_tabletop_platinum!" not in code, "no face paint scan")

    assert_("follow_host_transform!" in tables, "cheap bend follow kept")
    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    md5 = hashlib.md5(open(ZIP_PATH, "rb").read()).hexdigest()

    verify = os.path.join(DOCS, "_verify_v01120")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        zf.extractall(verify)
        assert_(
            "0.1.120" in open(os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8").read(),
            "unzipped version",
        )
        t = open(os.path.join(verify, "isoframe_stand_designer/tables.rb"), encoding="utf-8").read()
        assert_("preserve_skp_instance_materials!" in t, "unzipped preserve")
        assert_("ensure_grey_top_overlay!" not in t, "unzipped no overlay")

    print("OK — v0.1.120 checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
