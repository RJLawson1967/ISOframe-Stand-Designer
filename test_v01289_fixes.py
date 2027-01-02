#!/usr/bin/env python3
"""v0.1.290: graphics rates, no case-fill total, Publish top view and PDF fix."""
from hashlib import md5
from pathlib import Path
import csv

from openpyxl import load_workbook

ROOT = Path(__file__).resolve().parent
BASE = ROOT / "isoframe_stand_designer"
STORE = Path("/cursor/stores/bc-3ae81b15-724f-450e-96bc-6cb720e54955")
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
table = (BASE / "parts/table.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.290'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0290" in dialog, "dialog key keeps v0201")
check('version = "0.1.290"' in pack, "the zip is version 0.1.290")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")

check("UNWEIGHTED lines (no weight yet)" in html, "the Parts List still says no weight yet")
check("tNum(t.case_fill" not in html and "tNum(t.line_case_fill" in html,
      "the Parts List adds up line fill and does not total case fill")
check("CASE FILL TOTAL" not in report, "the CSV does not show a case fill total")
check("WAVE-CASE-STANDARD" in report and "GRAPHICS-TUBE" in report and "FABRIC-CASE-EXTRA-LONG" in report,
      "Wave cases, graphics tubes, and Fabric cases stay")
check("rate-rollable" in html and "rate-fabric" in html, "the Parts List has two graphics rate boxes")
check("Wave and Ripple" in html and "Fabric and Lumen" in html, "the two rates name the products they price")
check("Graphics price from area" in html, "the Parts List shows the second graphics price")
check("total_graphic_price_from_area" in report, "the report keeps a second graphics total")
check("Typed graphic_price_gbp stays" in table, "typed graphic prices stay")

check("VIEW_W = 3000" in publish and "VIEW_H = 2000" in publish, "Publish pictures stay 3000 by 2000")
check("['Plan', 'top', 'plan.png']" in publish, "Publish adds a plan view")
check("GREY_RGB = [214, 214, 214]" in publish, "Publish uses a slightly grey background")
check("floorspace?(ent)" in publish and "add_publish_dimensions!" in publish,
      "Publish keeps the floor and adds dimensions")
check("Floor #{num(summary[:floor_width_mm])}" in publish, "Publish dimensions the floor")
check('lines.join("\\n")' in publish, "PDF page operators are separated")
check("/MediaBox [0 0 842 595]" in publish and "/MediaBox [0 0 595 842]" not in publish,
      "every Publish page is A4 landscape")

wb = load_workbook(DOCS_XLSX, data_only=False)
ws = wb[wb.sheetnames[0]]
check(ws["E4"].value == 454 and ws["G4"].value == 257 and ws["I4"].value == 0.4,
      "Wave Midi starter keeps the typed price, graphic price, and case fill")
check("Graphics rates" in wb.sheetnames, "the workbook has a graphics rates sheet")
rates = wb["Graphics rates"]
check(rates["A2"].value == "wave_ripple" and rates["A3"].value == "fabric_lumen",
      "the workbook names the two graphics rates")

plugin_rows = list(csv.DictReader((BASE / "parts/parts_table.csv").open(encoding="utf-8")))
by_code = {r["part_code"]: r for r in plugin_rows}
check(by_code["WAVE-STARTER-MIDI"]["graphic_price_gbp"] == "257", "plugin CSV keeps the typed Wave graphic price")
check(by_code["FABRIC-STARTER-MIDI"]["graphic_price_gbp"] == "245.16", "plugin CSV keeps the typed Fabric graphic price")
check(by_code["WAVE-CASE-STANDARD"]["price_gbp"] == "213", "plugin CSV keeps the Wave case price")

docs_rows = list(csv.DictReader(DOCS_CSV.open(encoding="utf-8")))
check([r["part_code"] for r in docs_rows] == [r["part_code"] for r in plugin_rows],
      "docs CSV lists the same part rows as the plugin table")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
