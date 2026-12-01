#!/usr/bin/env python3
"""v0.1.124: canonical grouped Grey SKPs + tolerant models/ resolve."""
from __future__ import annotations

import hashlib
import os
import re
import shutil
import sys
import zipfile
from xml.etree import ElementTree as ET

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955"
DOCS = os.path.join(STORE, "docs")
UP = os.path.join(STORE, "uploads")
ZIP_NAME = "isoframe-sketchup-plugins-v0.1.124.zip"
ZIP_PATH = os.path.join(DOCS, ZIP_NAME)
MODELS = os.path.join(ROOT, "isoframe_stand_designer/models")

UPLOADS = {
    "Keyboard_Extension_Module_Grey.skp": "Keyboard_Extension_Module_Grey~.skp",
    "Semi-circular_Table_Attachment_Grey.skp": "Semi-circular_Table_Attachment_Grey (2).skp",
    "Square_Table_Attachment_Grey.skp": "Square_Table_Attachment_Grey (2).skp",
}


def read(rel: str) -> str:
    with open(os.path.join(ROOT, rel), encoding="utf-8") as f:
        return f.read()


def assert_(cond: bool, msg: str) -> None:
    if not cond:
        raise AssertionError(msg)


def md5(path: str) -> str:
    return hashlib.md5(open(path, "rb").read()).hexdigest()


def strings(md: bytes) -> set[str]:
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


def normalize_model_basename(filename: str) -> str:
    """Mirror MeshImport.normalize_model_basename for unit checks."""
    base = os.path.basename(filename)
    while True:
        nxt = re.sub(r"~+\.(skp|obj)\Z", r".\1", base, flags=re.I)
        nxt = re.sub(r"\s*\(\d+\)\.(skp|obj)\Z", r".\1", nxt, flags=re.I)
        nxt = re.sub(r"\s+\.(skp|obj)\Z", r".\1", nxt, flags=re.I)
        if nxt == base:
            break
        base = nxt
    return re.sub(r"\s+", " ", base).strip()


def main() -> int:
    reg = read("isoframe_stand_designer.rb")
    mesh = read("isoframe_stand_designer/mesh_import.rb")
    tables = read("isoframe_stand_designer/tables.rb")
    pack = read("pack_release_zip.py")

    assert_("EXTENSION_VERSION = '0.1.124'" in reg, "version")
    assert_('version = "0.1.124"' in pack, "pack version")
    assert_("normalize_model_basename" in mesh, "normalize helper")
    assert_("normalized" in mesh, "normalized log")
    assert_("ISOframe Table Keyboard SKP v124" in tables, "keyboard v124")
    assert_("kind_assembly_definition?" in tables, "assembly nest kept")
    assert_("include_loose_root_geometry!" in tables, "loose root kept")
    assert_("CANONICAL_GREY_TABLES" in pack, "pack canonical list")
    assert_("is_noisy_grey_variant" in pack, "pack noisy skip")

    menu = read("isoframe_stand_designer/ui/menu.rb")
    dialog = read("isoframe_stand_designer/ui/dialog.rb")
    html = read("isoframe_stand_designer/ui/dialog.html")
    wave = read("isoframe_stand_designer/products/wave.rb")
    assert_("Grey Table Top" not in menu, "menu item removed")
    assert_("run_grey_table_top" not in dialog, "dialog bind removed")
    assert_("run_grey_table_top" not in html and "Grey Top" not in html, "panel button removed")
    assert_("run_grey_table_top!" not in wave, "wave runner removed")
    assert_("grey_table_top_selected!" not in tables, "helper removed")
    assert_("ensure_table_tops_grey!" not in tables, "ensure tops grey removed")

    # Normalize unit checks
    assert_(
        normalize_model_basename("Keyboard_Extension_Module_Grey~.skp")
        == "Keyboard_Extension_Module_Grey.skp",
        "normalize tilde",
    )
    assert_(
        normalize_model_basename("Semi-circular_Table_Attachment_Grey (2).skp")
        == "Semi-circular_Table_Attachment_Grey.skp",
        "normalize (2)",
    )
    assert_(
        normalize_model_basename("Square_Table_Attachment_Grey (2).skp")
        == "Square_Table_Attachment_Grey.skp",
        "normalize square (2)",
    )

    # Byte-identical installs + no noisy variants in models/
    for canon, upload in UPLOADS.items():
        up = os.path.join(UP, upload)
        mod = os.path.join(MODELS, canon)
        assert_(os.path.isfile(up), f"upload missing {upload}")
        assert_(os.path.isfile(mod), f"models missing {canon}")
        assert_(md5(up) == md5(mod), f"models != upload {canon}")
        bad = os.path.join(MODELS, upload)
        assert_(not os.path.isfile(bad), f"noisy variant present {upload}")

    # Structure: Table top group + assembly + product grey
    checks = {
        "Keyboard_Extension_Module_Grey.skp": {
            "top": "Table top",
            "assembly": "keyboard attachment",
            "grey": ("Material4", "178", "179", "179"),
        },
        "Semi-circular_Table_Attachment_Grey.skp": {
            "top": "Table Top",
            "assembly": "Semicircle table attachment",
            "grey": ("Material4", "178", "179", "179"),
        },
        "Square_Table_Attachment_Grey.skp": {
            "top": "Table top",
            "assembly": "square attachement",
            "grey": ("Material1", "178", "179", "179"),
        },
    }
    for canon, exp in checks.items():
        path = os.path.join(MODELS, canon)
        with zipfile.ZipFile(path) as zf:
            md = zf.read("model.dat")
            mat_xml = zf.read(f"materials/{exp['grey'][0]}/material.xml")
        s = strings(md)
        assert_(any(exp["top"] == x or exp["top"].lower() == x.lower() for x in s), f"{canon} missing {exp['top']}")
        assert_(any(exp["assembly"].lower() in x.lower() and "wrap" not in x.lower() for x in s), f"{canon} assembly")
        root = ET.fromstring(mat_xml)
        mat = next(el for el in root.iter() if el.attrib.get("name") == exp["grey"][0])
        assert_(mat.attrib.get("colorRed") == exp["grey"][1], f"{canon} grey R")
        assert_(mat.attrib.get("colorGreen") == exp["grey"][2], f"{canon} grey G")
        assert_(mat.attrib.get("colorBlue") == exp["grey"][3], f"{canon} grey B")
        # Wrap still present for attach discovery fallback
        assert_(any("wrap" in x.lower() and "attachment" in x.lower() for x in s), f"{canon} wrap")

    assert_(os.path.isfile(ZIP_PATH), f"zip missing {ZIP_PATH}")
    zmd5 = md5(ZIP_PATH)
    size = os.path.getsize(ZIP_PATH)
    assert_(size < 32 * 1024 * 1024, f"lean zip too big {size}")

    verify = os.path.join(DOCS, "_verify_v01124")
    if os.path.isdir(verify):
        shutil.rmtree(verify)
    os.makedirs(verify)
    with zipfile.ZipFile(ZIP_PATH) as zf:
        names = zf.namelist()
        for canon in UPLOADS:
            path = f"isoframe_stand_designer/models/{canon}"
            assert_(path in names, f"zip missing {path}")
            assert_(names.count(path) == 1, f"zip dup {path}")
        assert_(not any(re.search(r"~|\(\d+\)", n) and n.endswith(".skp") for n in names), "noisy in zip")
        zf.extractall(verify)
        assert_(
            "0.1.124" in open(os.path.join(verify, "isoframe_stand_designer.rb"), encoding="utf-8").read(),
            "zip loader version",
        )
        assert_(
            "normalize_model_basename" in open(
                os.path.join(verify, "isoframe_stand_designer/mesh_import.rb"), encoding="utf-8"
            ).read(),
            "zip has normalize",
        )

    print("OK — v0.1.124 checks passed")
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
