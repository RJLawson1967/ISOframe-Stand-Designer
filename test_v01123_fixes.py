#!/usr/bin/env python3
"""v0.1.123: nest full attachment + loose root faces for exploded tops."""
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
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.123.zip"
ZIP_PATH = os.path.join(DOCS, ZIP_NAME)
MODELS = os.path.join(ROOT, "isoframe_stand_designer/models")

GREYS = (
    "Keyboard_Extension_Module_Grey.skp",
    "Semi-circular_Table_Attachment_Grey.skp",
    "Square_Table_Attachment_Grey.skp",
)


def read(rel: str) -> str:
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def assert_(cond: bool, msg: str) -> None:
    if not cond:
        raise AssertionError(msg)


def md5(path: str) -> str:
    return hashlib.md5(open(path, "rb").read()).hexdigest()


def skp_strings(path: str) -> set[str]:
    with zipfile.ZipFile(path) as zf:
        md = zf.read("model.dat")
    out = {s.decode() for s in re.findall(rb"[\x20-\x7e]{5,}", md)}
    data = md
    i = 0
    while i < len(data) - 1:
        if 0x20 <= data[i] < 0x7F and data[i + 1] == 0:
            j = i
            chars: list[str] = []
            while j < len(data) - 1 and 0x20 <= data[j] < 0x7F and data[j + 1] == 0:
                chars.append(chr(data[j]))
                j += 2
            if len(chars) >= 5:
                out.add("".join(chars))
            i = j
        else:
            i += 1
    return out


def main() -> int:
    reg = read("isoframe_stand_designer.rb")
    tables = read("isoframe_stand_designer/tables.rb")
    pack = read("pack_release_zip.py")

    assert_("EXTENSION_VERSION = '0.1.123'" in reg, "version")
    assert_('version = "0.1.123"' in pack, "pack version")
    assert_("ISOframe Table Keyboard SKP v123" in tables, "keyboard v123")
    assert_("kind_assembly_definition?" in tables, "assembly prefer")
    assert_("include_loose_root_geometry!" in tables, "loose root helper")
    assert_("ISOframe Exploded Table Top" in tables, "loose group name")
    # Prefer assembly before wrap in resolve_keyboard_source
    assert_(
        tables.find('return [assembly, nil, "assembly:')
        < tables.find('return [wrap, nil, "wrap:'),
        "assembly before wrap",
    )
    assert_("assembly =" in tables and 'return [assembly, nil, "assembly:' in tables, "assembly return")
    assert_('return [wrap, nil, "wrap:' in tables, "wrap fallback")
    # No Place auto paint
    assert_("ensure_table_tops_grey!(existing" not in tables, "no cache-hit paint")
    assert_("reason: 'first-bake')" not in tables, "no bake paint")
    assert_("grey_table_top_selected!" in tables, "menu kept")

    # Per-file structure evidence for RCA
    kb = skp_strings(os.path.join(MODELS, GREYS[0]))
    semi = skp_strings(os.path.join(MODELS, GREYS[1]))
    sq = skp_strings(os.path.join(MODELS, GREYS[2]))
    assert_(not any("keyboard top" in s.lower() for s in kb), "Keyboard named Top gone")
    assert_(any("keyboard attachment" in s.lower() and "wrap" not in s.lower() for s in kb), "Keyboard assembly")
    assert_(any("semicircle top" in s.lower() or "semi circle top" in s.lower() for s in semi), "Semi Top name remains")
    assert_(any("semicircle table attachment" in s.lower() for s in semi), "Semi assembly")
    assert_(not any("square top" in s.lower() for s in sq), "Square named Top gone")
    assert_(any("square attach" in s.lower() and "wrap" not in s.lower() for s in sq), "Square assembly")

    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    zmd5 = md5(ZIP_PATH)
    size = os.path.getsize(ZIP_PATH)
    assert_(size < 32 * 1024 * 1024, f"lean zip too big {size}")

    verify = os.path.join(DOCS, "_verify_v01123")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        names = zf.namelist()
        for name in GREYS:
            path = f"isoframe_stand_designer/models/{name}"
            assert_(path in names, f"zip missing {path}")
        assert_(not any(n.endswith(b) for b in (
            "Keyboard_Extension_Module.skp",
            "Semi-circular_Table_Attachment.skp",
            "Square_Table_Attachment.skp",
        ) for n in names), "banned skp in zip")
        zf.extractall(verify)
        assert_(
            "0.1.123" in open(os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8").read(),
            "zip loader version",
        )
        assert_(
            "include_loose_root_geometry!" in open(
                os.path.join(verify, "isoframe_stand_designer/tables.rb"), encoding="utf-8"
            ).read(),
            "zip has loose-root fix",
        )

    print("OK — v0.1.123 checks passed")
    print(f"Zip path: {ZIP_PATH}")
    print(f"md5={zmd5}")
    print(f"size={size}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except AssertionError as e:
        print(f"FAIL: {e}", file=sys.stderr)
        sys.exit(1)
