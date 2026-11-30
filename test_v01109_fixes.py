#!/usr/bin/env python3
"""v0.1.109: button→SKP mapping scoped; Platinum table SKPs; Wave-only counters."""
from __future__ import annotations

import hashlib
import os
import shutil
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.109.zip"
MODELS = os.path.join(ROOT, "isoframe_stand_designer", "models")

EXPECT = {
    "Keyboard_Extension_Module.skp": "99cf3441f306b9564146e67ce68dc09e",
    "Semi-circular_Table_Attachment.skp": "31256704c5828d8f0bb81c3e5f8cc7fb",
    "Square_Table_Attachment.skp": "0c26d69a7b6e7a8a6ab61cd10274a0e3",
}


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
    html = read("isoframe_stand_designer/ui/dialog.html")
    dialog = read("isoframe_stand_designer/ui/dialog.rb")
    menu = read("isoframe_stand_designer/ui/menu.rb")

    assert_("EXTENSION_VERSION = '0.1.109'" in reg, "version")

    for name, expect in EXPECT.items():
        path = os.path.join(MODELS, name)
        assert_(os.path.isfile(path), f"missing {name}")
        got = md5_file(path)
        assert_(got == expect, f"{name} md5 {got} != {expect}")

    # Button→SKP registry wiring (labels unchanged; files match meaning)
    assert_("skp_file: 'Keyboard_Extension_Module.skp'" in tables, "Keyboard→Keyboard_Extension_Module")
    assert_("skp_file: 'Semi-circular_Table_Attachment.skp'" in tables, "Semi→Semi skp")
    assert_("skp_file: 'Square_Table_Attachment.skp'" in tables, "Square→Square skp")
    assert_("skp_file: 'Oval_Counter.skp'" in counters, "Oval→Oval")
    assert_("skp_file: 'Kidney_Counter_w_o_shelf.skp'" in counters, "Kidney→Kidney")
    assert_("skp_file: 'Large_Circular_Table_w_o_shelf.skp'" in counters, "Lg Circ")
    assert_("skp_file: 'Large_Rectangular_Table_w_o_shelf.skp'" in counters, "Lg Rect")
    assert_("skp_file: 'Small_Rectangular_Table_w_o_shelf.skp'" in counters, "Sm Rect")

    # Kind-scoped bake (no cross-steal)
    assert_("def kind_wrap_re" in tables and "definitions_reachable_from" in tables, "table scope")
    assert_("kind: entry[:kind]" in tables, "pass kind to resolve")
    assert_("def kind_name_re" in counters and "definitions_reachable_from" in counters, "counter scope")
    assert_("pick_counter_source(model, root, kind:" in counters, "counter pick kind")
    assert_("SKP v109" in tables and "v109" in counters, "defn v109")

    # Labels unchanged
    for label in ("Keyboard", "Semi", "Square", "Oval", "Kidney", "Lg Circ", "Lg Rect", "Sm Rect"):
        assert_(f">{label}<" in html, f"label {label}")

    # Wave-only firewall: Fabric panel/menu have no counter actions
    fabric_html = html.split('id="panel-fabric"')[1].split('id="panel-')[0]
    assert_("run_counter" not in fabric_html, "fabric html no counters")
    fabric_menu = menu.split("def install_fabric_submenu!")[1].split("def install_")[0]
    assert_("run_counter" not in fabric_menu and "Counter" not in fabric_menu, "fabric menu no counters")
    assert_("run_counter_kidney" in dialog and "Products::Wave.run_counter_kidney!" in dialog, "wave binds")

    reinstall = os.path.join(STORE, "docs", "v01109-reinstall.md")
    assert_(not os.path.isfile(reinstall), "no reinstall.md")

    zip_path = os.path.join(STORE, "docs", ZIP_NAME)
    assert_(os.path.isfile(zip_path), f"zip missing {zip_path}")
    md5 = md5_file(zip_path)

    verify_dir = os.path.join(STORE, "docs", "_verify_v01109")
    if os.path.isdir(verify_dir):
        shutil.rmtree(verify_dir)
    os.makedirs(verify_dir)
    with zipfile.ZipFile(zip_path) as zf:
        zf.extractall(verify_dir)
        loader = open(
            os.path.join(verify_dir, "isoframe_stand_designer.rb"), encoding="utf-8"
        ).read()
        assert_("0.1.109" in loader, "unzipped version")
        for name, expect in EXPECT.items():
            got = md5_file(os.path.join(verify_dir, "isoframe_stand_designer", "models", name))
            assert_(got == expect, f"zip {name} md5")

    print("OK — v0.1.109 checks passed (unzip-verified)")
    print(f"Proof: scoped SKP mapping + Platinum md5s; zip md5={md5}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
