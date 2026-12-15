#!/usr/bin/env python3
"""v0.1.150: Lumen place dialog, Wave Mini/Midi/Maxi, Fabric UV mirror."""
from __future__ import annotations

import hashlib
import os
import subprocess
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
ZIP_PATH = os.path.join(STORE, "docs", "isoframe-sketchup-plugins-v0.1.150.zip")
BASE = "cursor/place-dialog-artwork-v01149-78c3"
OVAL_MD5 = "9752573dd6938729c806516041cdff0c"

LOCKED = [
    "isoframe_stand_designer/artwork.rb",
    "isoframe_stand_designer/geometry.rb",
    "isoframe_stand_designer/tools/flex_tool.rb",
    "isoframe_stand_designer/tools/place_extension.rb",
    "isoframe_stand_designer/tools/height_swap.rb",
    "isoframe_stand_designer/wall_graph.rb",
    "isoframe_stand_designer/constants.rb",
    "isoframe_stand_designer/products/lumen/chains.rb",
    "isoframe_stand_designer/products/lumen/feet.rb",
    "isoframe_stand_designer/products/lumen/docking.rb",
    "isoframe_stand_designer/products/lumen/geometry.rb",
    "isoframe_stand_designer/products/lumen/follow.rb",
    "isoframe_stand_designer/products/lumen/follow_live.rb",
    "isoframe_stand_designer/products/lumen/bridges.rb",
    "isoframe_stand_designer/products/fabric/counter.rb",
    "isoframe_stand_designer/products/fabric/place_tool.rb",
    "isoframe_stand_designer/products/fabric/frame_size.rb",
    "isoframe_stand_designer/products/fabric/geometry.rb",
    "isoframe_stand_designer/products/fabric/join_tool.rb",
    "isoframe_stand_designer/products/wave/oval_shelving.rb",
]

UNCHANGED_SHEET = (
    "effective_side",
    "rear_sheet_on?",
    "paint_outward!",
    "ensure_sheet!",
)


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


def method_body(src, name):
    lines = src.splitlines(keepends=True)
    prefix = f"def {name}"
    start = None
    indent = None
    for i, line in enumerate(lines):
        stripped = line.lstrip(" ")
        if not stripped.startswith(prefix):
            continue
        nxt = stripped[len(prefix):][:1]
        if nxt not in ("", "(", " ", "\n"):
            continue
        start = i
        indent = len(line) - len(stripped)
        break
    if start is None:
        return None
    body = [lines[start]]
    for line in lines[start + 1:]:
        if line.strip() == "":
            body.append(line)
            continue
        ind = len(line) - len(line.lstrip(" "))
        if ind <= indent and (line.strip().startswith("def ") or line.strip() == "end"):
            if ind == indent and line.strip() == "end":
                body.append(line)
            break
        body.append(line)
    return "".join(body)


def main():
    reg = read("isoframe_stand_designer.rb")
    pack = read("pack_release_zip.py")
    sheet = read("isoframe_stand_designer/products/sheet_artwork.rb")
    dialog = read("isoframe_stand_designer/ui/dialog.html")
    wave = read("isoframe_stand_designer/products/wave.rb")
    starter = read("isoframe_stand_designer/tools/place_starter.rb")
    ext = read("isoframe_stand_designer/tools/place_extension.rb")
    lumen_place = read("isoframe_stand_designer/products/lumen/place_tool.rb")
    lumen_size = read("isoframe_stand_designer/products/lumen/frame_size.rb")
    fabric_place = read("isoframe_stand_designer/products/fabric/place_tool.rb")
    height = read("isoframe_stand_designer/tools/height_swap.rb")

    assert_("EXTENSION_VERSION = '0.1.150'" in reg, "version")
    assert_('version = "0.1.150"' in pack, "pack version")
    assert_("def dialog_spec" in lumen_size and "lists: [labels.join('|'), '']" in lumen_size,
            "Lumen width is a text field")
    assert_("800|900|1000" not in lumen_size.split("def dialog_spec")[1].split("def prompt_wall!")[0],
            "the place dialog does not use a bare-number width dropdown")
    assert_("schedule_frame_size" in lumen_place and "open_frame_size" in lumen_place, "Lumen place opens the dialog")
    assert_("commit_operation" in lumen_place and lumen_place.split("commit_operation")[-1].count("schedule_frame_size") >= 1,
            "the dialog is after commit")
    assert_("next unless" not in lumen_place, "the timer does not skip with next")
    assert_("schedule_frame_size" in fabric_place and "prompt_wall!" in fabric_place, "Fabric place dialog stays")
    assert_("Mini|Midi|Maxi" in wave and "def accept_starter_height" in wave, "Wave asks Mini, Midi, or Maxi")
    assert_("inputbox" not in starter and "def initialize(height" in starter, "the click uses the chosen height")
    assert_("DEFAULT_HEIGHT" not in starter.split("def activate")[1].split("def ")[0], "activate does not reset the height")
    assert_("inputbox" not in ext and "KEY_HEIGHT" in ext, "extensions copy the height and do not ask")
    assert_("HEIGHTS_MM" in height and "super_maxi" not in height, "Height… still lists the three Wave heights")
    assert_("def orient_u" in sheet and "[ub, ua]" in sheet.split("def orient_u")[1].split("def ")[0],
            "Fabric UV is swapped left to right")
    assert_("unless fabric?(wall)" in sheet, "the swap is Fabric only")
    assert_("ensure_rear_graphic_on_definition!" not in sheet, "artwork does not create a rear sheet")
    assert_("Place Starter asks Mini, Midi, or Maxi" in dialog, "Wave hint names the three heights")
    assert_("reads left to right" in dialog, "Fabric hint says the picture reads left to right")
    assert_(md5(os.path.join(ROOT, "isoframe_stand_designer/products/wave/oval_shelving.rb")) == OVAL_MD5,
            "oval shelving bytes")

    parent = sh("git", "rev-parse", "--verify", "-q", BASE, check=False)
    base = BASE if parent.returncode == 0 else "origin/" + BASE
    diff = sh("git", "diff", "--name-only", base, "--", *LOCKED).stdout.split()
    assert_(not diff, f"locked files changed: {diff}")
    parent_sheet = sh("git", "show", f"{base}:isoframe_stand_designer/products/sheet_artwork.rb").stdout
    for name in UNCHANGED_SHEET:
        assert_(method_body(sheet, name) == method_body(parent_sheet, name),
                f"{name} changed which face is painted")
        assert_(method_body(sheet, name), f"missing {name}")

    if subprocess.run(["ruby", "-v"], capture_output=True).returncode == 0:
        r = sh("ruby", "test_v01127_lumen_stub.rb", check=False)
        assert_(r.returncode == 0, "stub math:\n" + r.stdout[-2000:])
        print("stub math OK")

    assert_(os.path.isfile(ZIP_PATH), "zip missing")
    with zipfile.ZipFile(ZIP_PATH) as zf:
        assert_(zf.testzip() is None, "testzip")
        assert_("0.1.150" in zf.read("isoframe_stand_designer.rb").decode(), "zip version")
        body = zf.read("isoframe_stand_designer/products/sheet_artwork.rb").decode()
        assert_("def orient_u" in body, "zip flips Fabric UV")
        assert_("def paint_outward!" in body, "zip still paints one side")
        assert_("ensure_rear_graphic_on_definition!" not in body, "zip does not create a rear sheet")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/artwork.rb")).hexdigest() == md5(
            os.path.join(ROOT, "isoframe_stand_designer/artwork.rb")), "zip wave artwork")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/products/wave/oval_shelving.rb")).hexdigest() == OVAL_MD5,
                "zip oval")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/products/fabric/place_tool.rb")).hexdigest() == md5(
            os.path.join(ROOT, "isoframe_stand_designer/products/fabric/place_tool.rb")), "zip fabric place")
        assert_(hashlib.md5(zf.read("isoframe_stand_designer/tools/place_extension.rb")).hexdigest() == md5(
            os.path.join(ROOT, "isoframe_stand_designer/tools/place_extension.rb")), "zip extension place")
    print("OK — v0.1.150 checks passed")
    print(f"md5={md5(ZIP_PATH)} size={os.path.getsize(ZIP_PATH)}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print("FAIL:", e)
        sys.exit(1)
