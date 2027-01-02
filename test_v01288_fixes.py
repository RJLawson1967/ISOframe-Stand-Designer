#!/usr/bin/env python3
"""v0.1.288: parts table from Richard's upload, and bill of materials case rules."""
from hashlib import md5
from pathlib import Path
import csv

from openpyxl import load_workbook

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "isoframe_stand_designer"
STORE = Path("/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955")
UPLOAD = Path("/cursor/stores/self/uploads/parts_table.xlsx")
DOCS_XLSX = STORE / "docs/isoframe-parts-template.xlsx"
DOCS_CSV = STORE / "docs/isoframe-parts-template.csv"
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
report = (BASE / "parts/report.rb").read_text()
publish = (BASE / "parts/publish.rb").read_text()
screens = (BASE / "screens.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.288'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0288" in dialog, "dialog key keeps v0201")
check('version = "0.1.288"' in pack, "the zip is version 0.1.288")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")

check("Module total price" in html, "the Parts List names the module total price")
check("tNum(t.unit_weight_kg" not in html and "tMoney(t.unit_price)" not in html,
      "the Parts List drops the Module kg and module price totals")
check("tNum(t.graphic_weight" not in html and "tMoney(t.graphic_price)" not in html,
      "the Parts List drops the graphics kg and graphics price totals")
check("tNum(t.total_weight_kg, 3)" in html and "tMoney(t.line_price)" in html,
      "the Parts List keeps module total kg and module total price")
check("tNum(t.graphic_total_weight_kg, 3)" in html and "tMoney(t.graphic_line_price)" in html,
      "the Parts List keeps graphics total kg and total graphics price")

check("BEAM_LENGTH_MM = Constants::GRAPHIC_BAY_MM - Constants::POST_MM" in screens,
      "Wave screen beams are 800 mm minus 37 mm")
check("BEAM_GAP_MM = 200.0" in screens, "the large screen beams sit about 200 mm apart")
check("place_screen_beams!" in screens, "Wave screen beams stay in place")

check("VIEW_W = 3000" in publish and "VIEW_H = 2000" in publish,
      "Publish pictures stay 3000 by 2000 pixels")
check("view.write_image(" in publish and "SketchUp views of the stand" in publish,
      "Publish still saves SketchUp pictures of the stand")

check("GRAPHICS_PER_TUBE = 8" in report, "each graphics tube holds 8 Wave graphics")
check("tubes_from" in report and "wave_graphic_count" in report,
      "Wave graphics round up to whole tubes")
check("WAVE-CASE-STANDARD" in report and "FABRIC-CASE-EXTRA-LONG" in report,
      "Wave and Fabric still add their own case parts")
check("Lumen and Ripple come in their own cases" in report,
      "Lumen and Ripple do not add case lines")

check(md5(UPLOAD.read_bytes()).hexdigest() == md5(DOCS_XLSX.read_bytes()).hexdigest(),
      "docs workbook is a copy of Richard's uploaded parts table")

wb = load_workbook(DOCS_XLSX, data_only=False)
ws = wb[wb.sheetnames[0]]
check(ws["A2"].value == "part_code" and ws["I2"].value == "case_fill",
      "the uploaded header row is kept")
check(ws["I3"].value == 0.4 and ws["I6"].value == 0.2,
      "Wave starter and extension keep the typed case fill")
check(ws["D10"].value == 8.9 and ws["E10"].value == 486,
      "Keyboard table keeps the typed weight and price")
check(ws["I52"].value == 0.025, "Fabric side foot keeps the typed case fill 0.025")

plugin_rows = list(csv.DictReader((BASE / "parts/parts_table.csv").open(encoding="utf-8")))
by_code = {r["part_code"]: r for r in plugin_rows}
check(by_code["WAVE-STARTER-MIDI"]["case_fill"] == "0.4", "plugin CSV keeps Wave Midi case fill")
check(by_code["WAVE-TABLE-KEYBOARD"]["price_gbp"] == "486", "plugin CSV keeps the typed Keyboard price")
check(by_code["WAVE-CASE-STANDARD"]["price_gbp"] == "213", "plugin CSV keeps the Wave case price")
check(by_code["GRAPHICS-TUBE"]["weight_kg_per_unit"] == "4.5", "plugin CSV keeps the graphics tube weight")
check(by_code["FABRIC-CASE-EXTRA-LONG"]["price_gbp"] == "228", "plugin CSV keeps the Fabric case price")
check(by_code["LUMEN-MODULE-800-MIDI"]["case_fill"] == "0", "plugin CSV keeps the typed Lumen case fill")

docs_rows = list(csv.DictReader(DOCS_CSV.open(encoding="utf-8")))
check([r["part_code"] for r in docs_rows] == [r["part_code"] for r in plugin_rows],
      "docs CSV lists the same part rows as the plugin table")
check(docs_rows[0]["case_fill"] == "0.4", "docs CSV keeps the typed Wave Mini case fill")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
