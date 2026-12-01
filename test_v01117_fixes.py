#!/usr/bin/env python3
"""v0.1.117: no full-mesh face walks; ToolsObserver *args; grey top containers."""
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
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.117.zip"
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

    assert_("EXTENSION_VERSION = '0.1.117'" in reg, "version")
    assert_("ISOframe Table Keyboard SKP v117" in tables, "keyboard v117")

    # Cache hit must not re-paint / walk faces.
    m = re.search(
        r"if existing && existing\.valid\?.*?\n          return existing\n        end",
        tables,
        re.S,
    )
    assert_(m is not None, "cache hit early return")
    assert_("paint_tabletop_platinum!" not in m.group(0), "cache hit must not paint")

    # No full-mesh sample gather in paint path.
    paint = re.search(
        r"def paint_tabletop_platinum!\(defn\)\n(.*?)(?=\n      def )", tables, re.S
    )
    assert_(paint is not None, "paint method")
    body = paint.group(1)
    assert_("gather_tabletop_face_samples!" not in body, "paint must not full-mesh sample")
    assert_("paint_faces_in_container!" in body, "container paint")
    assert_("find_tabletop_slab_containers" in tables, "slab containers")

    # make_unique of whole nested mesh removed from bake.
    bake = re.search(
        r"def keyboard_definition!\(model, entry\)\n(.*?)(?=\n      def table_platinum)",
        tables,
        re.S,
    )
    assert_(bake is not None, "keyboard_definition!")
    bake_body = bake.group(1)
    # Ignore comments mentioning the forbidden calls.
    code_lines = [
        ln for ln in bake_body.splitlines() if not ln.strip().startswith("#")
    ]
    code = "\n".join(code_lines)
    assert_("uniquify_nested_table_instances!" not in code, "no make_unique whole mesh")
    assert_("dump_baked_entity_names" not in code, "no full dump on bake")

    # Normal transform uses Vector3d#transform!
    assert_("v.transform!(tr)" in tables, "vector transform normals")

    # ToolsObserver arity
    assert_("def onActiveToolChanged(*args)" in constraints, "ToolsObserver *args")

    assert_("definitions.purge_unused" not in tables, "keep deleted-def fix")
    assert_("rebuild_definition!" not in re.search(
        r"def attach!\(inst, type_key\)\n(.*?)(?=\n      def )", tables, re.S
    ).group(1), "attach still no rebuild")
    assert_("def log_attachment_face_census!" in tables, "face census")
    assert_("def simplify_rear_beams_to_37mm!" in tables, "rear beam → 37mm")
    assert_("REAR_BEAM_NAME_RE" in tables, "beam name matcher")
    assert_("POST_SECTION_MM" in tables, "uses Wave 37mm section")
    assert_("replace_definition_with_37mm_box!" in tables, "box replace helper")
    assert_("beam_37mm_box_corners_mm" in tables, "pure box corners helper")
    # Must run at bake, before census.
    assert_("simplify_rear_beams_to_37mm!(defn, entry[:kind])" in tables, "bake calls beam simplify")
    assert_("Geometry.add_axis_aligned_box!" in tables, "box via Geometry helper")
    # Do not replace FlexiBeam / feet / table posts.
    assert_("flexibeam" in tables.lower() and "rear_beam_name?" in tables, "exclude flexibeam via rear_beam_name?")
    assert_("Beam Straight" in tables or "beam\\s*straight" in tables, "targets Beam Straight")
    # Top/base hole removal → solid slabs.
    assert_("def solidify_table_tops_and_bases!" in tables, "solidify tops/bases")
    assert_("solidify_table_tops_and_bases!(defn, entry[:kind])" in tables, "bake calls solidify")
    assert_("def base_name?" in tables, "base_name? helper")
    assert_("replace_definition_with_solid_slab!" in tables, "solid slab replace")
    assert_("find_largest_horizontal_outer_loop" in tables, "outer outline finder")
    assert_("all holes in the top and base" in tables or "Solidify" in tables, "holes note")

    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    md5 = hashlib.md5(open(ZIP_PATH, "rb").read()).hexdigest()

    verify = os.path.join(DOCS, "_verify_v01117")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        zf.extractall(verify)
        loader = open(os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8").read()
        assert_("0.1.117" in loader, "unzipped version")
        c = open(
            os.path.join(verify, "isoframe_stand_designer/constraints.rb"), encoding="utf-8"
        ).read()
        assert_("def onActiveToolChanged(*args)" in c, "unzipped observer")

    print("OK — v0.1.117 checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
