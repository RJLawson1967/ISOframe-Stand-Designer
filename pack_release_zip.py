#!/usr/bin/env python3
"""Build a Mac Archive Utility–safe plugin zip into Project store docs/.

Default is lean (~30MB). Banned non-Grey table SKPs are never shipped
(even with --full). Pass --full only to include other optional duplicates
such as Keyboard_with_Extension.skp.
"""
from __future__ import annotations

import hashlib
import os
import re
import sys
import zipfile

ROOT = "/agent/repos/ISOframe-Stand-Designer"
STORE_DOCS = "/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955/docs"
SKIP_DIR_NAMES = {".git", "__pycache__", ".DS_Store", "_stage"}
SKIP_FILE_SUFFIXES = (".pyc", ".pyo", ".DS_Store")

# Permanently banned — deleted from models/ in v0.1.112; never ship again.
NEVER_SHIP_MODELS = {
    "Keyboard_Extension_Module.skp",
    "Semi-circular_Table_Attachment.skp",
    "Square_Table_Attachment.skp",
    "Keyboard_table_graphic_wrap.skp",
}

# Exactly one Grey table attachment per kind under these canonical names.
CANONICAL_GREY_TABLES = (
    "Keyboard_Extension_Module_Grey.skp",
    "Semi-circular_Table_Attachment_Grey.skp",
    "Square_Table_Attachment_Grey.skp",
)

# Optional lean omit (still in repo but unused at runtime for Wave tables).
LEAN_OMIT_MODELS = {
    "Keyboard_with_Extension.skp",
}


def is_noisy_grey_variant(basename: str) -> bool:
    """True for Finder junk like Grey~.skp or Grey (2).skp."""
    if not basename.lower().endswith(".skp"):
        return False
    if re.search(r"~\.skp\Z", basename, re.I):
        return True
    if re.search(r"\s*\(\d+\)\.skp\Z", basename, re.I):
        return True
    return False


def should_skip(path: str, lean: bool) -> bool:
    base = os.path.basename(path)
    if base in SKIP_DIR_NAMES or base.startswith("._"):
        return True
    if base.endswith(SKIP_FILE_SUFFIXES):
        return True
    if base in NEVER_SHIP_MODELS:
        return True
    if is_noisy_grey_variant(base):
        return True
    if lean and base in LEAN_OMIT_MODELS:
        return True
    return False


def add_path(zf: zipfile.ZipFile, abs_path: str, arcname: str, lean: bool) -> None:
    if should_skip(abs_path, lean):
        return
    if os.path.isdir(abs_path):
        # Ensure directory entry exists (trailing slash) for Mac unzippers.
        if not arcname.endswith("/"):
            arcname = arcname + "/"
        info = zipfile.ZipInfo(arcname)
        info.external_attr = 0o755 << 16
        zf.writestr(info, b"")
        for name in sorted(os.listdir(abs_path)):
            child = os.path.join(abs_path, name)
            if should_skip(child, lean):
                continue
            add_path(
                zf,
                child,
                os.path.join(arcname.rstrip("/"), name).replace("\\", "/"),
                lean,
            )
    elif os.path.isfile(abs_path):
        # ZIP_DEFLATED — Mac Archive Utility friendly.
        zf.write(abs_path, arcname.replace("\\", "/"), compress_type=zipfile.ZIP_DEFLATED)


def md5_file(path: str) -> str:
    h = hashlib.md5()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> int:
    lean = "--full" not in sys.argv
    version = "0.1.293"
    suffix = "" if lean else "-full"
    zip_name = f"isoframe-sketchup-plugins-v{version}{suffix}.zip"
    out_path = os.path.join(STORE_DOCS, zip_name)
    os.makedirs(STORE_DOCS, exist_ok=True)
    if os.path.isfile(out_path):
        os.remove(out_path)

    loader = os.path.join(ROOT, "isoframe_stand_designer.rb")
    plugin_dir = os.path.join(ROOT, "isoframe_stand_designer")
    if not os.path.isfile(loader) or not os.path.isdir(plugin_dir):
        print("FAIL: plugin sources missing", file=sys.stderr)
        return 1

    # Hard fail if banned non-Grey files reappear in models/
    models_dir = os.path.join(plugin_dir, "models")
    present_banned = sorted(
        n for n in NEVER_SHIP_MODELS if os.path.isfile(os.path.join(models_dir, n))
    )
    if present_banned:
        print(
            f"FAIL: banned non-Grey SKPs still in models/: {present_banned}",
            file=sys.stderr,
        )
        return 1

    # Canonical Grey tables only — no ~/ (2) variants, all three present.
    missing_grey = [
        n for n in CANONICAL_GREY_TABLES if not os.path.isfile(os.path.join(models_dir, n))
    ]
    if missing_grey:
        print(f"FAIL: missing canonical Grey SKPs: {missing_grey}", file=sys.stderr)
        return 1
    noisy = sorted(
        n for n in os.listdir(models_dir) if is_noisy_grey_variant(n)
    )
    if noisy:
        print(
            f"FAIL: noisy Grey variants in models/ (use canonical names): {noisy}",
            file=sys.stderr,
        )
        return 1

    with zipfile.ZipFile(out_path, "w", compression=zipfile.ZIP_DEFLATED, allowZip64=True) as zf:
        zf.write(loader, "isoframe_stand_designer.rb", compress_type=zipfile.ZIP_DEFLATED)
        add_path(zf, plugin_dir, "isoframe_stand_designer", lean)

    if not os.path.isfile(out_path):
        print(f"FAIL: zip not written to {out_path}", file=sys.stderr)
        return 1

    # Integrity: Python testzip
    with zipfile.ZipFile(out_path, "r") as zf:
        bad = zf.testzip()
        names = zf.namelist()
    if bad is not None:
        print(f"FAIL: zipfile.testzip bad entry: {bad}", file=sys.stderr)
        return 1

    required = [
        "isoframe_stand_designer.rb",
        "isoframe_stand_designer/mesh_import.rb",
        "isoframe_stand_designer/models/Kidney_Counter_w_o_shelf.skp",
        "isoframe_stand_designer/models/Large_Rectangular_Table_w_o_shelf.skp",
        "isoframe_stand_designer/models/Keyboard_Extension_Module_Grey.skp",
        "isoframe_stand_designer/models/Semi-circular_Table_Attachment_Grey.skp",
        "isoframe_stand_designer/models/Square_Table_Attachment_Grey.skp",
        "isoframe_stand_designer/models/Oval_Counter.skp",
        "isoframe_stand_designer/models/Fabric_Counter_Medium_Enclosed.skp",
        "isoframe_stand_designer/models/Fabric_Counter_Medium_Shelf.skp",
        "isoframe_stand_designer/products/fabric/counter.rb",
        "isoframe_stand_designer/products/lumen/constants.rb",
        "isoframe_stand_designer/products/lumen/geometry.rb",
        "isoframe_stand_designer/products/lumen/feet.rb",
        "isoframe_stand_designer/products/lumen/chains.rb",
        "isoframe_stand_designer/products/lumen/docking.rb",
        "isoframe_stand_designer/products/lumen/look.rb",
        "isoframe_stand_designer/products/lumen/follow.rb",
        "isoframe_stand_designer/products/lumen/follow_live.rb",
        "isoframe_stand_designer/products/lumen/join_guard.rb",
        "isoframe_stand_designer/products/lumen/place_tool.rb",
        "isoframe_stand_designer/products/lumen/frame_size.rb",
        "isoframe_stand_designer/products/lumen/join_tool.rb",
        "isoframe_stand_designer/products/lumen/bridges.rb",
        "isoframe_stand_designer/uv_artwork_bridge.rb",
        "isoframe_stand_designer/wave_uv_bridge.rb",
        "isoframe_stand_designer/uv_artwork_kit/main.rb",
        "isoframe_stand_designer/uv_artwork_kit/uv_artwork_bridge.rb",
        "isoframe_stand_designer/products/wave/join.rb",
        "isoframe_stand_designer/products/wave/oval_shelving.rb",
        "isoframe_stand_designer/models/Oval_Shelving_Extension_Module.skp",
        "isoframe_stand_designer/products/express.rb",
        "isoframe_stand_designer/models/lumen_foot.obj",
        "isoframe_stand_designer/models/Large_Circular_Table_w_o_shelf.skp",
        "isoframe_stand_designer/models/Small_Rectangular_Table_w_o_shelf.skp",
        "isoframe_stand_designer/models/Oval_Counter_with_shelf.skp",
        "isoframe_stand_designer/models/Kidney_Counter_with_shelf.skp",
        "isoframe_stand_designer/models/Large_Circular_Table_with_shelf.skp",
        "isoframe_stand_designer/models/Large_Rectangular_Table_with_shelf.skp",
        "isoframe_stand_designer/models/Small_Rectangular_Table_with_shelf.skp",
        "isoframe_stand_designer/models/FABRIC-MEDIA-SCREEN-HOLDER-DOUBLE.skp",
        "isoframe_stand_designer/models/FABRIC-MEDIA-SCREEN-HOLDER-SINGLE.skp",
        "isoframe_stand_designer/models/FABRIC-MEDIA-SCREEN-HOLDER-POSTMOUNT.skp",
        "isoframe_stand_designer/products/fabric/screen_holders.rb",
        "isoframe_stand_designer/products/fabric/ceiling.rb",
        "isoframe_stand_designer/products/fabric/lumen_ceiling.rb",
        "isoframe_stand_designer/products/fabric/fixed_frame.rb",
        "isoframe_stand_designer/products/fabric/universal_door.rb",
        "isoframe_stand_designer/products/fabric/storage_room.rb",
        "isoframe_stand_designer/models/universal_door_leaf.obj",
        "isoframe_stand_designer/models/universal_door_handle.obj",
        "isoframe_stand_designer/models/universal_door_hinge.obj",
        "isoframe_stand_designer/products/fabric/left_return.rb",
        "isoframe_stand_designer/models/RIPPLE-DOUBLE-SIDED-MODULE.skp",
        "isoframe_stand_designer/models/RIPPLE-SINGLE-SIDED-MODULE.skp",
        "isoframe_stand_designer/models/ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp",
        "isoframe_stand_designer/models/Ripple Module 2000.skp",
        "isoframe_stand_designer/models/500mm counter without shelf.skp",
        "isoframe_stand_designer/parts/parts_table.csv",
        "isoframe_stand_designer/parts/graphics_rates.csv",
    ]
    missing = [r for r in required if r not in names]
    if missing:
        print(f"FAIL: zip missing entries: {missing}", file=sys.stderr)
        return 1

    # Exactly one canonical Grey per attachment; no noisy variants in the zip.
    model_entries = [
        n.split("/")[-1]
        for n in names
        if n.startswith("isoframe_stand_designer/models/") and n.lower().endswith(".skp")
    ]
    for canon in CANONICAL_GREY_TABLES:
        if model_entries.count(canon) != 1:
            print(
                f"FAIL: expected exactly one {canon} in zip, got {model_entries.count(canon)}",
                file=sys.stderr,
            )
            return 1
    noisy_in_zip = sorted(n for n in model_entries if is_noisy_grey_variant(n))
    if noisy_in_zip:
        print(f"FAIL: zip contains noisy Grey variants: {noisy_in_zip}", file=sys.stderr)
        return 1

    banned_in_zip = [
        f"isoframe_stand_designer/models/{n}"
        for n in NEVER_SHIP_MODELS
        if f"isoframe_stand_designer/models/{n}" in names
    ]
    if banned_in_zip:
        print(f"FAIL: zip contains banned SKPs: {banned_in_zip}", file=sys.stderr)
        return 1

    if lean:
        leaked = [
            f"isoframe_stand_designer/models/{n}"
            for n in LEAN_OMIT_MODELS
            if f"isoframe_stand_designer/models/{n}" in names
        ]
        if leaked:
            print(f"FAIL: lean zip still contains omitted SKPs: {leaked}", file=sys.stderr)
            return 1

    digest = md5_file(out_path)
    size = os.path.getsize(out_path)
    print(f"OK wrote {out_path}")
    print(f"lean={lean}")
    print(f"size={size}")
    print(f"md5={digest}")
    print("zipfile.testzip=None (ok)")
    print(f"entries={len(names)}")
    if lean and size > 32 * 1024 * 1024:
        print("WARN: lean zip exceeds ~30MB target", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
