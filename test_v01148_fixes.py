#!/usr/bin/env python3
"""v0.1.148: Clear Artwork restores the plain sheet on Lumen and Fabric."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.148.zip")
BASE = "cursor/fabric-art-follow-v01147-78c3"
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
    "isoframe_stand_designer/products/lumen/bridges.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/counter.rb",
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
    sheet = read("isoframe_stand_designer/products/sheet_artwork.rb")
    dialog = read("isoframe_stand_designer/ui/dialog.html")
    art = read("isoframe_stand_designer/artwork.rb")

    assert_("EXTENSION_VERSION = '0.1.148'" in reg, "version")
    assert_('version = "0.1.148"' in pack, "pack version")
    assert_("def clear!" in sheet and "def clear_selected!" in sheet, "one clear action")
    assert_("KEY_PLAIN" in sheet and "remember_plain!" in sheet, "the plain colour is kept")
    assert_("MATERIAL_PREFIX = 'ISOframe Sheet'" in sheet, "only plugin sheet artwork is cleared")
    assert_("def prompt_and_add!" in art, "Wave artwork path stays")
    assert_("run_artwork" in dialog and "run_fabric_art_clear" in dialog and "run_lumen_art_clear" in dialog,
            "Clear Artwork is on Fabric and Lumen; Wave Apply Artwork stays")
    assert_(md5(os.path.join(ROOT, "isoframe_stand_designer/products/wave/oval_shelving.rb")) == OVAL_MD5,
            "oval shelving bytes")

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
        body = zf.read("isoframe_stand_designer/products/sheet_artwork.rb").decode()
        assert_("0.1.148" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        assert_("def clear_selected!" in body, "zip clear")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/artwork.rb")).hexdigest() == md5(
            os.path.join(ROOT, "isoframe_stand_designer/artwork.rb")), "zip wave artwork")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/products/wave/oval_shelving.rb")).hexdigest() == OVAL_MD5,
                "zip oval")
    print("OK — v0.1.148 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
