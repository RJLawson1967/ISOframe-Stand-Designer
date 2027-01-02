#!/usr/bin/env python3
"""v0.1.294: Richard's storage room prices and one door-window line."""
from hashlib import md5
from pathlib import Path
import csv
import zipfile

from openpyxl import load_workbook

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "isoframe_stand_designer"
STORE = Path("/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955")
UPLOAD = Path("/cursor/stores/self/uploads/parts_table (2).csv")
DOCS_XLSX = STORE / "docs/isoframe-parts-template.xlsx"
DOCS_CSV = STORE / "docs/isoframe-parts-template.csv"
ZIP = STORE / "docs/isoframe-sketchup-plugins-v0.1.294.zip"
fails = []

STORAGE = {
    "FABRIC-STORAGE-ROOM-MODULE-LEFT-MIDI": "1793.75",
    "FABRIC-STORAGE-ROOM-MODULE-LEFT-MAXI": "1838.75",
    "FABRIC-STORAGE-ROOM-MODULE-LEFT-SUPER-MAXI": "1943.75",
    "FABRIC-STORAGE-ROOM-MODULE-LEFT-ULTRA-MAXI": "2156.25",
    "FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI": "1793.75",
    "FABRIC-STORAGE-ROOM-MODULE-RIGHT-MAXI": "1838.75",
    "FABRIC-STORAGE-ROOM-MODULE-RIGHT-SUPER-MAXI": "1943.75",
    "FABRIC-STORAGE-ROOM-MODULE-RIGHT-ULTRA-MAXI": "2156.25",
}
DROP = {
    "FABRIC-UNIVERSAL-DOOR-WINDOW-MAXI",
    "FABRIC-UNIVERSAL-DOOR-WINDOW-SUPER-MAXI",
    "FABRIC-UNIVERSAL-DOOR-WINDOW-ULTRA-MAXI",
}


def check(cond, msg):
    if cond:
        print(f"ok   {msg}")
    else:
        print(f"FAIL {msg}")
        fails.append(msg)


def load_rows(path):
    with Path(path).open(encoding="utf-8-sig", newline="") as fh:
        reader = csv.DictReader(fh)
        return reader.fieldnames, list(reader)


reg = (ROOT / "isoframe_stand_designer.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
scanner = (BASE / "parts/scanner.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.294'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0294" in dialog, "dialog key keeps v0201")
check('version = "0.1.294"' in pack, "the zip is version 0.1.294")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check("FABRIC-UNIVERSAL-DOOR-WINDOW" in scanner, "the scanner uses the one door-window line")
check("FABRIC-UNIVERSAL-DOOR-WINDOW-#{ht}" not in scanner,
      "the scanner does not pick a window line by height")
check("line_graphics_area" in (BASE / "parts/report.rb").read_text(),
      "v0.1.291 line graphics area stays")
check("add_window_line!" in scanner, "a door or storage room window stays its own parts line")

upload_headers, upload_rows = load_rows(UPLOAD)
plugin_headers, plugin_rows = load_rows(BASE / "parts/parts_table.csv")
docs_headers, docs_rows = load_rows(DOCS_CSV)
check(upload_headers == plugin_headers == docs_headers, "the parts table headers stay the same")

upload_by = {r["part_code"]: r for r in upload_rows}
plugin_by = {r["part_code"]: r for r in plugin_rows}
docs_by = {r["part_code"]: r for r in docs_rows}

for code, price in STORAGE.items():
    check(upload_by[code]["price_gbp"] == price, f"upload keeps {code} price {price}")
    check(plugin_by[code]["price_gbp"] == price, f"plugin CSV keeps {code} price {price}")
    check(docs_by[code]["price_gbp"] == price, f"docs CSV keeps {code} price {price}")
    check(plugin_by[code]["weight_kg_per_unit"] == upload_by[code]["weight_kg_per_unit"],
          f"plugin CSV keeps {code} weight")

check("FABRIC-UNIVERSAL-DOOR-WINDOW" in plugin_by, "plugin CSV keeps one door-window line")
check(plugin_by["FABRIC-UNIVERSAL-DOOR-WINDOW"]["price_gbp"] == "268",
      "the one door-window line keeps price 268")
check(plugin_by["FABRIC-UNIVERSAL-DOOR-WINDOW"]["weight_kg_per_unit"] == "1.3",
      "the one door-window line keeps weight 1.3")
for code in DROP:
    check(code not in plugin_by, f"plugin CSV deletes {code}")
    check(code not in docs_by, f"docs CSV deletes {code}")

def shipped_code(code):
    return "FABRIC-UNIVERSAL-DOOR-WINDOW" if code == "FABRIC-UNIVERSAL-DOOR-WINDOW-MIDI" else code

expected_codes = [shipped_code(r["part_code"]) for r in upload_rows if r["part_code"] not in DROP]
check([r["part_code"] for r in plugin_rows] == expected_codes,
      "plugin CSV keeps every uploaded row except the three extra window lines")
check([r["part_code"] for r in docs_rows] == expected_codes,
      "docs CSV keeps every uploaded row except the three extra window lines")

for row in plugin_rows:
    src_code = "FABRIC-UNIVERSAL-DOOR-WINDOW-MIDI" if row["part_code"] == "FABRIC-UNIVERSAL-DOOR-WINDOW" else row["part_code"]
    src = upload_by[src_code]
    for key in plugin_headers:
        if key == "part_code":
            continue
        if row["part_code"] == "FABRIC-UNIVERSAL-DOOR-WINDOW" and key == "notes":
            continue
        if (row.get(key) or "") != (src.get(key) or ""):
            check(False, f"plugin CSV changed {row['part_code']} {key}")
            break
    else:
        continue
    break
else:
    check(True, "plugin CSV keeps every remaining uploaded value")

wb = load_workbook(DOCS_XLSX, data_only=False)
ws = wb[wb.sheetnames[0]]
check(ws["E4"].value == 454 and ws["G4"].value == 257 and ws["I4"].value == 0.4,
      "Wave Midi starter keeps the typed price, graphic price, and case fill")
wb_storage = {}
wb_windows = []
for row in ws.iter_rows(min_row=3, values_only=True):
    code = row[0]
    if code in STORAGE:
        wb_storage[code] = row[4]
    if code and "DOOR-WINDOW" in str(code):
        wb_windows.append(code)
    if code == "FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI":
        check(row[7] == 5.221, "the workbook keeps the storage room Midi graphics area 5.221")
check(wb_storage == {k: float(v) for k, v in STORAGE.items()},
      "the workbook keeps Richard's eight storage room prices")
check(wb_windows == ["FABRIC-UNIVERSAL-DOOR-WINDOW"],
      "the workbook keeps one door-window line")

if ZIP.exists():
    with zipfile.ZipFile(ZIP) as zf:
        shipped = zf.read("isoframe_stand_designer/parts/parts_table.csv").decode("utf-8")
    zip_rows = list(csv.DictReader(shipped.splitlines()))
    zip_by = {r["part_code"]: r for r in zip_rows}
    for code, price in STORAGE.items():
        check(zip_by[code]["price_gbp"] == price, f"zip keeps {code} price {price}")
    check("FABRIC-UNIVERSAL-DOOR-WINDOW" in zip_by, "zip keeps one door-window line")
    for code in DROP:
        check(code not in zip_by, f"zip deletes {code}")
    check(zip_by["FABRIC-UNIVERSAL-DOOR-WINDOW"]["price_gbp"] == "268",
          "zip keeps the door-window price 268")
else:
    check(False, "the v0.1.294 zip is present")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
