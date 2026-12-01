#!/usr/bin/env python3
"""v0.1.118: procedural table proxies; no Grey SKP mesh bake; SU2026 observer."""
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
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.118.zip"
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

    assert_("EXTENSION_VERSION = '0.1.118'" in reg, "version")
    assert_('version = "0.1.118"' in pack, "pack version")
    assert_("ISOframe Table Keyboard Proxy v118" in tables, "keyboard proxy v118")
    assert_("ISOframe Table Semi-circular Proxy v118" in tables, "semi proxy v118")
    assert_("ISOframe Table Square Proxy v118" in tables, "square proxy v118")

    assert_("PROXY_DIMS" in tables, "proxy dims")
    assert_("build_procedural_table_proxy!" in tables, "procedural builder")
    assert_("PROXY_POST_TIP_MM = 815.0" in tables, "post 815")
    assert_("PROXY_OVERALL_TOP_Z_MM = 830.0" in tables, "t-box 830")
    assert_("def onActiveToolChanged(*args)" in constraints, "ToolsObserver *args")
    assert_("follow_host_transform!" in tables, "pose-only flex follow")
    assert_("suppress_follow!" in tables, "suppress observer during flex")
    assert_("cached_attach_local" in tables, "cached attach local")
    geom = read("isoframe_stand_designer/geometry.rb")
    assert_("Tables.follow_host_transform!" in geom, "flex uses pose-only follow")
    assert_("Tables.sync!(inst)" not in geom, "flex must not full-sync tables")
    flex = read("isoframe_stand_designer/tools/flex_tool.rb")
    assert_("tables_attached=" in flex, "flex logs table count timing")
    assert_("suppress_follow!" in flex, "flex suppresses observer follow")
    assert_("snap_all_modules!(Sketchup.active_model)" not in flex, "no post-follow host snap")

    bake = re.search(
        r"def keyboard_definition!\(model, entry\)\n(.*?)(?=\n      def proxy_dims_for)",
        tables,
        re.S,
    )
    assert_(bake is not None, "keyboard_definition!")
    code_lines = [ln for ln in bake.group(1).splitlines() if not ln.strip().startswith("#")]
    code = "\n".join(code_lines)
    assert_("ensure_skp_imported!" not in code, "bake must not import Grey SKP mesh")
    assert_("paint_tabletop_platinum!" not in code, "no paint scan on bake")
    assert_("log_attachment_face_census!" not in code, "no face census on bake")
    assert_("simplify_rear_beams_to_37mm!" not in code, "no name-based beam simplify")
    assert_("solidify_table_tops_and_bases!" not in code, "no name-based solidify")
    assert_("build_procedural_table_proxy!" in code, "bake builds proxy")

    # Grey SKP files remain bundled (reference only).
    for name in (
        "Keyboard_Extension_Module_Grey.skp",
        "Semi-circular_Table_Attachment_Grey.skp",
        "Square_Table_Attachment_Grey.skp",
    ):
        assert_(
            os.path.isfile(os.path.join(ROOT, "isoframe_stand_designer/models", name)),
            f"missing {name}",
        )

    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    md5 = hashlib.md5(open(ZIP_PATH, "rb").read()).hexdigest()

    verify = os.path.join(DOCS, "_verify_v01118")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        zf.extractall(verify)
        loader = open(
            os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8"
        ).read()
        assert_("0.1.118" in loader, "unzipped version")
        t = open(
            os.path.join(verify, "isoframe_stand_designer/tables.rb"), encoding="utf-8"
        ).read()
        assert_("build_procedural_table_proxy!" in t, "unzipped proxy builder")
        c = open(
            os.path.join(verify, "isoframe_stand_designer/constraints.rb"),
            encoding="utf-8",
        ).read()
        assert_("def onActiveToolChanged(*args)" in c, "unzipped observer")

    print("OK — v0.1.118 checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
