#!/usr/bin/env python3
"""v0.1.108: Wave SKP replace + freestanding counters + panel rows."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.108.zip"
MODELS = os.path.join(ROOT, "isoframe_stand_designer", "models")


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
    counters = read("isoframe_stand_designer/counters.rb")
    wave = read("isoframe_stand_designer/products/wave.rb")
    html = read("isoframe_stand_designer/ui/dialog.html")
    dialog = read("isoframe_stand_designer/ui/dialog.rb")

    assert_("EXTENSION_VERSION = '0.1.108'" in reg, "version")

    # SKPs present
    for name in (
        "Keyboard_Extension_Module.skp",
        "Oval_Counter.skp",
        "Semi-circular_Table_Attachment.skp",
        "Square_Table_Attachment.skp",
        "Kidney_Counter_w_o_shelf.skp",
        "Large_Circular_Table_w_o_shelf.skp",
        "Large_Rectangular_Table_w_o_shelf.skp",
        "Small_Rectangular_Table_w_o_shelf.skp",
    ):
        assert_(os.path.isfile(os.path.join(MODELS, name)), f"missing {name}")

    # Keyboard uses Extension_Module; Platinum code paint disabled
    assert_("Keyboard_Extension_Module.skp" in tables, "keyboard skp")
    assert_("SKP v108" in tables, "table defn v108")
    assert_("paint_tabletop_platinum!" not in tables, "no code platinum paint")
    assert_("Platinum tops are baked into the SKP" in tables, "baked platinum note")

    # Counters registry
    for kind in ("oval", "kidney", "large_circular", "large_rectangular", "small_rectangular"):
        assert_(f"'{kind}' =>" in counters, f"counter {kind}")
    assert_("v108" in counters, "counter defn v108")
    assert_("soften_definition_edges!" in counters, "soft edges")

    # Wave runners
    assert_("run_counter_kidney!" in wave, "kidney runner")
    assert_("run_counter_large_circular!" in wave, "lg circ runner")
    assert_("run_counter_large_rectangular!" in wave, "lg rect runner")
    assert_("run_counter_small_rectangular!" in wave, "sm rect runner")

    # Panel short labels
    assert_(">Keyboard<" in html and ">Semi<" in html and ">Square<" in html, "table row")
    assert_(">Oval<" in html and ">Kidney<" in html, "counter oval/kidney")
    assert_(">Lg Circ<" in html and ">Lg Rect<" in html and ">Sm Rect<" in html, "counter sizes")
    assert_("run_counter_kidney" in dialog, "dialog bind kidney")
    assert_("panel-fabric" in html and "run_counter_kidney" not in html.split("panel-fabric")[1].split("panel-")[0], "fabric no new counters")

    reinstall = os.path.join(STORE, "docs", "v01108-reinstall.md")
    assert_(not os.path.isfile(reinstall), "no reinstall.md")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v01108")
    if os.path.isdir(verify_dir):
        shutil.rmtree(verify_dir)
    os.makedirs(verify_dir)
    with zipfile.ZipFile(zip_path) as zf:
        names = zf.namelist()
        assert_("isoframe_stand_designer/models/Kidney_Counter_w_o_shelf.skp" in names, "zip kidney")
        assert_("isoframe_stand_designer/models/Keyboard_Extension_Module.skp" in names, "zip keyboard")
        zf.extractall(verify_dir)
        loader = open(
            os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8"
        ).read()
        assert_("0.1.108" in loader, "unzipped version")

    print("OK — v0.1.108 checks passed (unzip-verified)")
    print(
        "Proof: SKPs + counters + panel Keyboard|Semi|Square / "
        f"Oval|Kidney|Lg Circ|Lg Rect|Sm Rect; md5={md5}"
    )
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
