#!/usr/bin/env python3
"""v0.1.147: soft Fabric counters, side artwork, Fabric follows a Wave flex."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.147.zip")
BASE = "cursor/wave-lumen-free-end-v01146-78c3"
OVAL_MD5 = "9752573dd6938729c806516041cdff0c"

LOCKED = [
    "isoframe_stand_designer/artwork.rb",
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
    "isoframe_stand_designer/wall_graph.rb",
    "isoframe_stand_designer/products/lumen/chains.rb",
    "isoframe_stand_designer/products/lumen/feet.rb",
    "isoframe_stand_designer/products/lumen/docking.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
    "isoframe_stand_designer/products/lumen/follow.rb",
    "isoframe_stand_designer/products/lumen/follow_live.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
    "isoframe_stand_designer/products/wave/oval_shelving.rb",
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
    art = read("isoframe_stand_designer/artwork.rb")
    sheet = read("isoframe_stand_designer/products/sheet_artwork.rb")
    bridges = read("isoframe_stand_designer/products/lumen/bridges.rb")
    counter = read("isoframe_stand_designer/products/fabric/counter.rb")
    dialog = read("isoframe_stand_designer/ui/dialog.html")
    main_rb = read("isoframe_stand_designer/main.rb")
    wave = read("isoframe_stand_designer/products/wave.rb")

    assert_("EXTENSION_VERSION = '0.1.147'" in reg, "version")
    assert_('version = "0.1.147"' in pack, "pack version")
    assert_(md5(os.path.join(ROOT, "isoframe_stand_designer/products/wave/oval_shelving.rb")) == OVAL_MD5,
            "oval shelving bytes")
    assert_("def prompt_and_add!" in art and "def map_instance!" in art, "Wave artwork still has its own path")
    assert_("bay_index" in art, "Wave artwork still crops per bay")
    assert_("def u_windows" in sheet and "def paint!" in sheet, "side artwork is the new file")
    assert_("ensure_rear_graphic_on_definition!" in sheet, "Fabric rear uses the existing sheet")
    assert_("Artwork.apply" not in sheet and "prompt_and_add!" not in sheet, "side artwork does not call Wave artwork")
    assert_("def follow_fabric_with_lumen!" in bridges, "Fabric rides the Lumen")
    assert_("move_members!" in bridges and "def fabric_from_wave" in bridges, "Fabric on a Wave still uses the bridge")
    assert_("soften_definition_edges!" in counter and "soften_placed!(existing)" in counter, "counters soften")
    assert_("DEFN_VERSION = 'v125'" in counter, "counter definition name unchanged")
    assert_("run_artwork" in dialog and "run_fabric_art_front" in dialog and "run_lumen_art_rear" in dialog,
            "Wave artwork button stays; Fabric and Lumen get a side choice")
    assert_("products/sheet_artwork" in main_rb, "the new file is loaded")
    assert_("def run_artwork!" in wave, "Wave Apply Artwork entry is unchanged")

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
        assert_("0.1.147" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        assert_("def u_windows" in zf.read("isoframe_stand_designer/products/sheet_artwork.rb").decode(),
                "zip artwork")
        assert_("def follow_fabric_with_lumen!" in zf.read(
            "isoframe_stand_designer/products/lumen/bridges.rb").decode(), "zip follow")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/products/wave/oval_shelving.rb")).hexdigest() == OVAL_MD5,
                "zip oval")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/artwork.rb")).hexdigest() == md5(
            os.path.join(ROOT, "isoframe_stand_designer/artwork.rb")), "zip wave artwork")
    print("OK — v0.1.147 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
