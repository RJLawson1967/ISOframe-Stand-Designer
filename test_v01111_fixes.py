#!/usr/bin/env python3
"""v0.1.111: robust models/ resolve + Grey tables Platinum paint; zip in store docs/."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
DOCS = os.path.join(STORE, "docs")
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.111.zip"
ZIP_PATH = os.path.join(DOCS, ZIP_NAME)
MODELS = os.path.join(ROOT, "isoframe_stand_designer", "models")

REQUIRED = [
    "Kidney_Counter_w_o_shelf.skp",
    "Large_Rectangular_Table_w_o_shelf.skp",
    "Large_Circular_Table_w_o_shelf.skp",
    "Small_Rectangular_Table_w_o_shelf.skp",
    "Oval_Counter.skp",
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


def md5_file(path: str) -> str:
    return hashlib.md5(open(path, "rb").read()).hexdigest()


def main() -> int:
    reg = read("isoframe_stand_designer.rb")
    mesh = read("isoframe_stand_designer/mesh_import.rb")
    tables = read("isoframe_stand_designer/tables.rb")
    counters = read("isoframe_stand_designer/counters.rb")

    assert_("EXTENSION_VERSION = '0.1.111'" in reg, "version")
    assert_("def model_path!" in mesh, "model_path!")
    assert_("def models_dir_candidates" in mesh, "candidates")
    assert_("def find_model_file" in mesh, "find_model_file")
    assert_("MeshImport.model_path!" in counters, "counters use model_path!")
    assert_("MeshImport.model_path!" in tables, "tables use model_path!")
    assert_("paint_tabletop_platinum!" in tables, "platinum paint")
    assert_("Keyboard_Extension_Module_Grey.skp" in tables, "Keyboard Grey")
    assert_("Semi-circular_Table_Attachment_Grey.skp" in tables, "Semi Grey")
    assert_("Square_Table_Attachment_Grey.skp" in tables, "Square Grey")

    for name in REQUIRED:
        assert_(os.path.isfile(os.path.join(MODELS, name)), f"repo missing {name}")

    # Hard requirement: zip at exact Project store docs path
    assert_(os.path.isfile(ZIP_PATH), f"zip missing at required docs path: {ZIP_PATH}")
    md5 = md5_file(ZIP_PATH)

    reinstall = os.path.join(DOCS, "v01111-reinstall.md")
    assert_(not os.path.isfile(reinstall), "no reinstall.md")

    verify_dir = os.path.join(DOCS, "_verify_v01111")
    if os.path.isdir(verify_dir):
        shutil.rmtree(verify_dir)
    os.makedirs(verify_dir)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        names = set(zf.namelist())
        for name in REQUIRED:
            assert_(
                f"isoframe_stand_designer/models/{name}" in names,
                f"zip missing models/{name}",
            )
        zf.extractall(verify_dir)
        loader = open(
            os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8"
        ).read()
        mesh_u = open(
            os.path.join(verify_dir, "isoframe_stand_designer/mesh_import.rb"),
            encoding="utf-8",
        ).read()
        assert_("0.1.111" in loader, "unzipped version")
        assert_("def model_path!" in mesh_u, "unzipped resolve")
        # Simulate resolve: every required file exists under extracted models/
        emodels = os.path.join(verify_dir, "isoframe_stand_designer", "models")
        for name in REQUIRED:
            assert_(os.path.isfile(os.path.join(emodels, name)), f"extract missing {name}")

    print("OK — v0.1.111 checks passed (docs zip verified)")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
