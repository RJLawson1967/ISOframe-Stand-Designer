#!/usr/bin/env python3
"""v0.1.142: Oval Shelving extension, backwards External 90, Lumen/Fabric dock button."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.142.zip")
BASE = "cursor/wave-join-v01141-78c3"

LOCKED = [
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
    "isoframe_stand_designer/wall_graph.rb",
    "isoframe_stand_designer/products/lumen/chains.rb",
    "isoframe_stand_designer/products/lumen/feet.rb",
    "isoframe_stand_designer/products/lumen/docking.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
    "isoframe_stand_designer/products/express.rb",
]


def read(rel):
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def sh(*a, check=True):
    return subprocess.run(a, cwd=ROOT, capture_output=True, text=True, check=check)


def assert_(c, m):
    if not c:
        raise AssertionError(m)


def md5(path):
    h = hashlib.md5()
    with open(path, "rb") as f:
        for ch in iter(lambda: f.read(1 << 20), b""):
            h.update(ch)
    return h.hexdigest()


def main():
    reg = read("isoframe_stand_designer.rb")
    pack = read("pack_release_zip.py")
    dialog = read("isoframe_stand_designer/ui/dialog.html")
    wave_panel = dialog.split('id="panel-wave"', 1)[1].split('id="panel-fabric"', 1)[0]
    join = read("isoframe_stand_designer/products/wave/join.rb")
    wave = read("isoframe_stand_designer/products/wave.rb")
    shelf = read("isoframe_stand_designer/products/wave/oval_shelving.rb")

    assert_("EXTENSION_VERSION = '0.1.142'" in reg, "version")
    assert_('version = "0.1.142"' in pack, "pack version")
    assert_("run_wave_external" in wave_panel and "External 90°" in wave_panel, "External 90 button")
    assert_("run_wave_product_join" in wave_panel and "Join to Lumen / Fabric" in wave_panel, "dock button")
    assert_("run_wave_join" not in wave_panel, "old Wave Join button is gone")
    assert_("run_oval_shelving" in wave_panel, "Oval Shelving button")
    assert_("def run_external!" in wave and "Join.run_external!" in wave, "facade external")
    assert_("def run_product_join!" in wave and "Join.run_product_join!" in wave, "facade dock")
    assert_("def run_join!" not in wave, "no straight Wave join entry")
    assert_("Products::Lumen.run_join!" in join and "Products::Fabric.run_join!" in join, "existing docks")
    assert_("def back_vector" in join and "join_straight" not in join, "backwards turn, no straight snap")
    assert_("apply_flex" not in join and "FlexTool" not in join, "flex math is not called")
    assert_("Oval_Shelving_Extension_Module.skp" in shelf and "pelmet_shift_mm" in shelf, "shelving")
    assert_("products/wave/oval_shelving.rb" in pack, "pack lists shelving")
    assert_(os.path.isfile(os.path.join(ROOT, "isoframe_stand_designer/models/Oval_Shelving_Extension_Module.skp")), "skp")

    parent = sh("git", "rev-parse", "--verify", "-q", BASE, check=False)
    base = BASE if parent.returncode == 0 else "origin/" + BASE
    diff = sh("git", "diff", "--name-only", base, "--", *LOCKED).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")

    if subprocess.run(["ruby", "-v"], capture_output=True).returncode == 0:
        r = sh("ruby", "test_v01127_lumen_stub.rb", check=False)
        assert_(r.returncode == 0, "stub math:\n" + r.stdout[-2000:])
        print("stub math OK")

    assert_(os.path.isfile(ZIP_PATH), "zip missing")
    with zipfile.ZipFile(ZIP_PATH) as zf:
        assert_(zf.testzip() is None, "testzip")
        names = zf.namelist()
        assert_("isoframe_stand_designer/products/wave/join.rb" in names, "zip has join")
        assert_("isoframe_stand_designer/products/wave/oval_shelving.rb" in names, "zip has shelving")
        assert_("isoframe_stand_designer/models/Oval_Shelving_Extension_Module.skp" in names, "zip has skp")
        html = zf.read("isoframe_stand_designer/ui/dialog.html").decode()
        panel = html.split('id="panel-wave"', 1)[1].split('id="panel-fabric"', 1)[0]
        assert_("run_wave_external" in panel and "run_wave_product_join" in panel, "zip panel")
        assert_("0.1.142" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
    print("OK — v0.1.142 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
