#!/usr/bin/env python3
"""v0.1.294: window rename, floor snap, currency, join follow, copied join count."""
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
parts = (BASE / "parts/parts.rb").read_text()
scanner = (BASE / "parts/scanner.rb").read_text()
place = (BASE / "products/fabric/place_tool.rb").read_text()
geometry = (BASE / "products/fabric/geometry.rb").read_text()
follow = (BASE / "products/fabric/follow.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.294'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0294" in dialog, "dialog key keeps v0201")
check('version = "0.1.294"' in pack, "the zip is version 0.1.294")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")

check("FABRIC-UNIVERSAL-DOOR-WINDOW" in scanner, "the scanner uses FABRIC-UNIVERSAL-DOOR-WINDOW")
check("FABRIC-UNIVERSAL-DOOR-WINDOW-MIDI" not in scanner, "the scanner no longer uses the Midi window code")
check("count_every_matching_component!" in scanner, "the scanner counts every matching component")
check("ISOframe Fabric Join Post" in scanner, "a copied join is recognised by its definition name")
check("FABRIC-JOIN-SQUARE-" in scanner, "square joins stay on the square join line")

check("snap_back_to_floor_edge!" in place, "Fabric place snaps the back of the wall to the floor")
check("def snap_back_to_floor_edge!" in geometry, "the floor snap lives with Fabric geometry")
check("carry_join_posts!" in follow, "moving the stand carries the joining corner posts")
check("join_was_at_corner?" in follow, "a copied join away from the corner is left where it is")

check('id="rate-cur"' not in html, "the separate graphics-rate currency box is gone")
check('id="cur"' in html and "euro" in html, "the top-left currency control stays")
check("parts_set_graphics_rate_currency" not in (BASE / "parts/dialog.rb").read_text(),
      "the old rate-currency callback is gone")
check("convert_saved_graphics_rates!" in parts, "switching currency converts the typed graphics prices")
check("convert_amount" in parts, "typed graphics prices convert between GBP, euro, and SEK")

plugin_rows = list(csv.DictReader((BASE / "parts/parts_table.csv").open(encoding="utf-8")))
docs_rows = list(csv.DictReader(DOCS_CSV.open(encoding="utf-8")))
plugin_by = {r["part_code"]: r for r in plugin_rows}
docs_by = {r["part_code"]: r for r in docs_rows}
check(plugin_by["FABRIC-UNIVERSAL-DOOR-WINDOW"]["price_gbp"] == "268", "plugin window price stays 268")
check(plugin_by["FABRIC-UNIVERSAL-DOOR-WINDOW"]["weight_kg_per_unit"] == "1.3", "plugin window weight stays 1.3")
check(docs_by["FABRIC-UNIVERSAL-DOOR-WINDOW"]["price_gbp"] == "268", "docs window price stays 268")
check(plugin_by["FABRIC-JOIN-SQUARE-MIDI"]["price_gbp"] == "168", "square Midi join price stays 168")
check(plugin_by["WAVE-STARTER-MIDI"]["price_gbp"] == "454", "Wave Midi starter price stays 454")
check(plugin_by["FABRIC-STORAGE-ROOM-MODULE-LEFT-MIDI"]["price_gbp"] == "1793.75",
      "storage room Midi price stays 1793.75")
check([r["part_code"] for r in plugin_rows] == [r["part_code"] for r in docs_rows],
      "docs CSV lists the same part rows as the plugin table")

wb = load_workbook(DOCS_XLSX, data_only=False)
ws = wb[wb.sheetnames[0]]
check(ws["E4"].value == 454 and ws["G4"].value == 257 and ws["I4"].value == 0.4,
      "Wave Midi starter keeps the typed price, graphic price, and case fill")
windows = [row[0] for row in ws.iter_rows(min_row=3, values_only=True) if row[0] and "DOOR-WINDOW" in str(row[0])]
check(windows == ["FABRIC-UNIVERSAL-DOOR-WINDOW"], "the workbook keeps one door-window line")

if ZIP.exists():
    with zipfile.ZipFile(ZIP) as zf:
        shipped = zf.read("isoframe_stand_designer/parts/parts_table.csv").decode("utf-8")
        scan_zip = zf.read("isoframe_stand_designer/parts/scanner.rb").decode("utf-8")
        follow_zip = zf.read("isoframe_stand_designer/products/fabric/follow.rb").decode("utf-8")
    zip_by = {r["part_code"]: r for r in csv.DictReader(shipped.splitlines())}
    check("FABRIC-UNIVERSAL-DOOR-WINDOW" in zip_by, "zip keeps the renamed window line")
    check(zip_by["FABRIC-UNIVERSAL-DOOR-WINDOW"]["price_gbp"] == "268", "zip keeps the window price 268")
    check("count_every_matching_component!" in scan_zip, "zip counts every matching component")
    check("carry_join_posts!" in follow_zip, "zip carries joining corner posts")
else:
    check(False, "the v0.1.294 zip is present")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
