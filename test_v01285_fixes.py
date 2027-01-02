#!/usr/bin/env python3
"""v0.1.285 ships Richard's parts workbook so a placed stand can show prices and weights."""
from hashlib import md5
from pathlib import Path
import csv
import io

from openpyxl import load_workbook

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "isoframe_stand_designer"
STORE = Path("/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955")
UPLOAD = Path("/cursor/stores/self/uploads/isoframe-parts-template (3).xlsx")
DOCS_XLSX = STORE / "docs/isoframe-parts-template.xlsx"
DOCS_CSV = STORE / "docs/isoframe-parts-template.csv"
fails = []


def check(cond, msg):
    if cond:
        print(f"ok   {msg}")
    else:
        print(f"FAIL {msg}")
        fails.append(msg)


def cell_text(v):
    if v is None:
        return ""
    if isinstance(v, float):
        if v.is_integer():
            return str(int(v))
        return format(v, ".15g")
    return str(v)


reg = (ROOT / "isoframe_stand_designer.rb").read_text()
dialog = (BASE / "ui/dialog.rb").read_text()
pack = (ROOT / "pack_release_zip.py").read_text()
main = (BASE / "main.rb").read_text()
table = (BASE / "parts/table.rb").read_text()
report = (BASE / "parts/report.rb").read_text()
scanner = (BASE / "parts/scanner.rb").read_text()
html = (BASE / "parts/dialog.html").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.285'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0285" in dialog, "dialog key keeps v0201")
check('version = "0.1.285"' in pack, "the zip is version 0.1.285")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")

check(UPLOAD.is_file() and DOCS_XLSX.is_file(), "the uploaded workbook and the docs copy exist")
check(md5(UPLOAD.read_bytes()).hexdigest() == md5(DOCS_XLSX.read_bytes()).hexdigest(),
      "docs workbook is the uploaded file, not a rebuilt copy")

wb = load_workbook(UPLOAD, data_only=False)
ws = wb["Parts"]
check(ws["A1"].value == "part_code" and ws["N2"].value == 130 and ws["N3"].value == 120,
      "Wave/Ripple rate is 130 and Fabric/Lumen rate is 120")
check(ws["E3"].value == 454 and ws["D3"].value == 7.5 and ws["G3"].value == 257,
      "Wave Midi starter keeps the typed price, weight, and graphic price")
check(ws["E84"].value is None and ws["D84"].value is None, "ISObar prices stay blank")

docs_rows = list(csv.DictReader(DOCS_CSV.open(encoding="utf-8")))
check(docs_rows[1]["part_code"] == "WAVE-STARTER-MIDI" and docs_rows[1]["price_gbp"] == "454",
      "docs CSV keeps the typed Wave Midi price")
check(docs_rows[1]["graphic_price_gbp"] == "257", "docs CSV keeps the typed Wave graphic price")

plugin_rows = list(csv.DictReader((BASE / "parts/parts_table.csv").open(encoding="utf-8")))
by_code = {r["part_code"]: r for r in plugin_rows}
check(len(plugin_rows) == 168, "plugin table has every workbook row")
mismatch = []
for r in range(2, ws.max_row + 1):
    code = ws.cell(r, 1).value
    if not code:
        continue
    got = by_code.get(code)
    if not got:
        mismatch.append(code)
        continue
    pairs = [
        ("weight_kg_per_unit", 4),
        ("price_gbp", 5),
        ("graphic_weight", 6),
        ("graphic_price_gbp", 7),
        ("graphics_area", 8),
        ("notes", 12),
    ]
    for col, idx in pairs:
        if got[col] != cell_text(ws.cell(r, idx).value):
            mismatch.append(f"{code}.{col}")
check(not mismatch, "plugin table keeps every typed workbook value: " + ", ".join(mismatch[:8]))
check(by_code["ISOBAR-MODULE"]["price_gbp"] == "" and by_code["ISOBAR-MODULE"]["weight_kg_per_unit"] == "",
      "blank ISObar prices stay blank")
check(by_code["WAVE-STARTER-MIDI"]["graphic_price_gbp"] == "257",
      "typed Wave graphic price is kept, not replaced by area times 130")
check(by_code["FABRIC-STARTER-MIDI"]["graphic_price_gbp"] == "245.16",
      "typed Fabric graphic price is kept")
check(by_code["LUMEN-MODULE-800-MIDI"]["graphic_price_gbp"] == "200",
      "typed Lumen graphic price is kept")

rates = (BASE / "parts/graphics_rates.csv").read_text()
check("wave_ripple,130" in rates and "fabric_lumen,120" in rates, "plugin ships the two graphics rates")
check("if g_price.nil? && from_area" in table, "area price is only a fallback")
check("Typed graphic_price_gbp wins" in table, "typed graphic price wins")
check("fabric_or_lumen_graphic?" in report, "Fabric and Lumen use the typed graphic figures")
check("RIPPLE-MODULE-DOUBLE-SIDED-GRAPHIC" in scanner, "double-sided Ripple uses the workbook code")
check("FABRIC-JOIN-SQUARE-#{ht}" in scanner and "FABRIC-CEILING-MODULE-#{ht}-#{depth}" in scanner,
      "Fabric joins and ceilings use the height rows")
check("run_parts_list" in (BASE / "ui/dialog.html").read_text(), "Parts List stays on the panel")
check("part, count, weight, price" not in html, "the existing Parts List stays the price and weight view")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
