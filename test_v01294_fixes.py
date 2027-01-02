#!/usr/bin/env python3
"""v0.1.294: fabric starter Graphics qty is the face area, not 0.002."""
from hashlib import md5
from pathlib import Path
import csv
import zipfile

from openpyxl import load_workbook

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "isoframe_stand_designer"
STORE = Path("/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955")
DOCS_XLSX = STORE / "docs/isoframe-parts-template.xlsx"
DOCS_CSV = STORE / "docs/isoframe-parts-template.csv"
ZIP = STORE / "docs/isoframe-sketchup-plugins-v0.1.294.zip"
fails = []


def check(cond, msg):
    if cond:
        print(f"ok   {msg}")
    else:
        print(f"FAIL {msg}")
        fails.append(msg)


reg = (ROOT / "isoframe_stand_designer.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
main = (BASE / "main.rb").read_text()
html = (BASE / "parts/dialog.html").read_text()
scanner = (BASE / "parts/scanner.rb").read_text()
report = (BASE / "parts/report.rb").read_text()
parts = (BASE / "parts/parts.rb").read_text()
place = (BASE / "products/fabric/place_tool.rb").read_text()
follow = (BASE / "products/fabric/follow.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.294'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0294" in dialog, "dialog key keeps v0201")
check('version = "0.1.294"' in pack, "the zip is version 0.1.294")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")

check("def face_area_m2" in scanner, "the scanner measures the graphic face area")
check("front += face_area_m2(p)" in scanner, "a fabric graphic uses the face area")
check("h = bound_mm(p, :height)" not in scanner, "Graphics qty no longer uses bounds.height as wall height")
check("sheet_graphics_area(row)" in report and "unit_name.to_s == 'm2'" in report,
      "Graphics qty uses the sheet graphics_area when the sheet has one")
check("0.002" not in scanner, "the scanner does not hard-code 0.002")

check("FABRIC-UNIVERSAL-DOOR-WINDOW" in scanner, "v0.1.293 window rename stays")
check("count_every_matching_component!" in scanner, "v0.1.293 copied-part count stays")
check("snap_back_to_floor_edge!" in place, "v0.1.293 floor snap stays")
check("carry_join_posts!" in follow, "v0.1.293 join follow stays")
check('id="rate-cur"' not in html, "v0.1.293 currency box stays removed")
check("convert_saved_graphics_rates!" in parts, "v0.1.293 currency conversion stays")

plugin_by = {r["part_code"]: r for r in csv.DictReader((BASE / "parts/parts_table.csv").open(encoding="utf-8"))}
docs_by = {r["part_code"]: r for r in csv.DictReader(DOCS_CSV.open(encoding="utf-8"))}
check(plugin_by["FABRIC-STARTER-MIDI"]["graphics_area"] == "2.043", "plugin sheet keeps fabric starter Midi area 2.043")
check(docs_by["FABRIC-STARTER-MIDI"]["graphics_area"] == "2.043", "docs sheet keeps fabric starter Midi area 2.043")
check(plugin_by["FABRIC-UNIVERSAL-DOOR-WINDOW"]["price_gbp"] == "268", "window price stays 268")
check(plugin_by["WAVE-STARTER-MIDI"]["price_gbp"] == "454", "Wave Midi starter price stays 454")
check(plugin_by["FABRIC-STORAGE-ROOM-MODULE-LEFT-MIDI"]["price_gbp"] == "1793.75",
      "storage room Midi price stays 1793.75")

wb = load_workbook(DOCS_XLSX, data_only=False)
ws = wb[wb.sheetnames[0]]
check(ws["E4"].value == 454 and ws["G4"].value == 257 and ws["I4"].value == 0.4,
      "Wave Midi starter keeps the typed price, graphic price, and case fill")

if ZIP.exists():
    with zipfile.ZipFile(ZIP) as zf:
        scan_zip = zf.read("isoframe_stand_designer/parts/scanner.rb").decode("utf-8")
        report_zip = zf.read("isoframe_stand_designer/parts/report.rb").decode("utf-8")
        shipped = zf.read("isoframe_stand_designer/parts/parts_table.csv").decode("utf-8")
    zip_by = {r["part_code"]: r for r in csv.DictReader(shipped.splitlines())}
    check("def face_area_m2" in scan_zip, "zip measures the graphic face area")
    check("sheet_graphics_area(row)" in report_zip, "zip uses the sheet graphics_area for Graphics qty")
    check(zip_by["FABRIC-STARTER-MIDI"]["graphics_area"] == "2.043", "zip keeps fabric starter Midi area 2.043")
    check("count_every_matching_component!" in scan_zip, "zip still counts every matching component")
else:
    check(False, "the v0.1.294 zip is present")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
