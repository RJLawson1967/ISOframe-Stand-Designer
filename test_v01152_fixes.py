#!/usr/bin/env python3
"""v0.1.152: side-foot nudge, soft edges, no foot on a joined end."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.152.zip")
BASE = "cursor/fabric-side-feet-v01151-78c3"
ART_149 = "48a290d452ac054ad35f661ab44bf081ad738293"
OVAL_MD5 = "9752573dd6938729c806516041cdff0c"
SKPS = {
    "Side Base Support Double Sided.skp": "e725721c4c6019ec76398e52807194f9",
    "Side Base Support Single Sided Left.skp": "fcced47e95dcb4ecb1cc521261ae8c0a",
    "Side Base Support Single Sided Right.skp": "8d8a88172196c0a71d631fe8118a631f",
}

LOCKED = [
    "isoframe_stand_designer/artwork.rb",
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
    "isoframe_stand_designer/tools/place_starter.rb",
    "isoframe_stand_designer/tools/place_extension.rb",
    "isoframe_stand_designer/tools/height_swap.rb",
    "isoframe_stand_designer/products/wave.rb",
    "isoframe_stand_designer/products/sheet_artwork.rb",
    "isoframe_stand_designer/products/lumen/place_tool.rb",
    "isoframe_stand_designer/products/lumen/frame_size.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
    "isoframe_stand_designer/products/lumen/follow.rb",
    "isoframe_stand_designer/products/lumen/follow_live.rb",
    "isoframe_stand_designer/products/lumen/docking.rb",
    "isoframe_stand_designer/products/lumen/bridges.rb",
    "isoframe_stand_designer/products/fabric/place_tool.rb",
    "isoframe_stand_designer/products/fabric/frame_size.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
    "isoframe_stand_designer/products/fabric/counter.rb",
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
    feet = read("isoframe_stand_designer/products/fabric/side_feet.rb")

    assert_("EXTENSION_VERSION = '0.1.152'" in reg, "version")
    assert_('version = "0.1.152"' in pack, "pack version")
    art = sh("git", "show", f"{ART_149}:isoframe_stand_designer/products/sheet_artwork.rb").stdout
    assert_(sheet == art, "sheet artwork matches v0.1.149")
    assert_("def orient_u" not in sheet, "no new artwork flip")

    assert_("NUDGE_ALONG_MM = 15.5" in feet and "NUDGE_BACK_MM = 5.0" in feet, "nudge distances")
    assert_("when 'double_right' then [NUDGE_ALONG_MM, 0.0, false]" in feet, "double right stays facing")
    assert_("when 'double_left' then [-NUDGE_ALONG_MM, 0.0, true]" in feet, "double left turns")
    assert_("Math::PI" in feet, "the turn is 180 degrees")
    assert_("def soften_placed!" in feet and "soften_definition_edges!" in feet, "feet come in with soft edges")
    assert_("JOINED_MSG" in feet and "def end_joined?" in feet and "straight_butt?" in feet, "joined ends are refused")
    assert_("A joined end does not take a side foot." in dialog, "the panel says a joined end is refused")
    for name, digest in SKPS.items():
        path = os.path.join(ROOT, "isoframe_stand_designer", "models", name)
        assert_(md5(path) == digest, f"{name} bytes changed")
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
        assert_("0.1.152" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        body = zf.read("isoframe_stand_designer/products/sheet_artwork.rb").decode()
        assert_(body == art, "zip artwork matches v0.1.149")
        zfeet = zf.read("isoframe_stand_designer/products/fabric/side_feet.rb").decode()
        assert_("end_joined?" in zfeet and "soften_placed!" in zfeet, "zip has the foot rules")
        for name, digest in SKPS.items():
            arc = f"isoframe_stand_designer/models/{name}"
            assert_(hashlib.md5(zf.read(arc)).hexdigest() == digest, f"zip {name}")
    print("OK — v0.1.152 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
