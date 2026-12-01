#!/usr/bin/env python3
"""v0.1.119: real Grey SKP nest; grey overlay; counter-style cache; bend follow."""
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
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.119.zip"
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
    geom = read("isoframe_stand_designer/geometry.rb")
    flex = read("isoframe_stand_designer/tools/flex_tool.rb")
    pack = read("pack_release_zip.py")

    assert_("EXTENSION_VERSION = '0.1.119'" in reg, "version")
    assert_('version = "0.1.119"' in pack, "pack version")
    assert_("ISOframe Table Keyboard SKP v119" in tables, "keyboard v119")
    assert_("Keyboard_Extension_Module_Grey.skp" in tables, "grey skp")
    assert_("def onActiveToolChanged(*args)" in constraints, "ToolsObserver *args")

    # Procedural proxies gone from bake.
    bake = re.search(
        r"def keyboard_definition!\(model, entry\)\n(.*?)(?=\n      def ensure_grey_top_overlay!)",
        tables,
        re.S,
    )
    assert_(bake is not None, "keyboard_definition!")
    code = "\n".join(
        ln for ln in bake.group(1).splitlines() if not ln.strip().startswith("#")
    )
    assert_("build_procedural_table_proxy!" not in code, "no procedural bake")
    assert_("ensure_skp_imported!" in code, "loads Grey SKP")
    assert_("ensure_grey_top_overlay!" in code, "grey overlay at bake")
    assert_("paint_tabletop_platinum!" not in code, "no face-scan paint")
    assert_("log_attachment_face_census!" not in code, "no census")
    assert_("simplify_rear_beams_to_37mm!" not in code, "no name simplify")
    assert_("solidify_table_tops_and_bases!" not in code, "no solidify")
    assert_("uniquify_nested_table_instances!" not in code, "no make_unique whole mesh")

    assert_("def ensure_grey_top_overlay!" in tables, "overlay helper")
    assert_("KEY_GREY_TOP_OVERLAY" in tables, "overlay stamp")
    assert_("follow_host_transform!" in tables, "pose-only bend follow")
    assert_("Tables.follow_host_transform!" in geom, "flex pose-only")
    assert_("Tables.sync!(inst)" not in geom, "flex not full sync")
    assert_("suppress_follow!" in flex, "flex suppresses observer")
    assert_("rebuild_definition!" not in re.search(
        r"def attach!\(inst, type_key\)\n(.*?)(?=\n      def )", tables, re.S
    ).group(1), "attach still screen-style")

    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    md5 = hashlib.md5(open(ZIP_PATH, "rb").read()).hexdigest()

    verify = os.path.join(DOCS, "_verify_v01119")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        zf.extractall(verify)
        loader = open(
            os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8"
        ).read()
        assert_("0.1.119" in loader, "unzipped version")
        t = open(
            os.path.join(verify, "isoframe_stand_designer/tables.rb"), encoding="utf-8"
        ).read()
        assert_("ensure_grey_top_overlay!" in t, "unzipped overlay")
        assert_("ISOframe Table Keyboard SKP v119" in t, "unzipped defn v119")
        assert_("build_procedural_table_proxy!" not in t, "no proxy builder in ship")

    print("OK — v0.1.119 checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
