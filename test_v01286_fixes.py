#!/usr/bin/env python3
"""v0.1.287: Parts List totals, Wave screen beams, Fabric move follow, and case rows."""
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
follow = (BASE / "products/fabric/follow.rb").read_text()
shelf = (BASE / "products/fabric/shelf.rb").read_text()
scanner = (BASE / "parts/scanner.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.291'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0291" in dialog, "dialog key keeps v0201")
check('version = "0.1.291"' in pack, "the zip is version 0.1.287")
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
check("Module total price" in report, "the CSV header names the module total price")
check("fmt(t[:unit_weight_kg])" not in report and "money(t[:unit_price])" not in report,
      "the CSV total row leaves Module kg and module price blank")
check("fmt_plain(totals[:unit_weight_kg])" not in publish and "money_cell(totals[:unit_price])" not in publish,
      "the Publish PDF leaves Module kg and module price totals blank")

check("BEAM_LENGTH_MM = Constants::GRAPHIC_BAY_MM - Constants::POST_MM" in screens,
      "Wave screen beams are 800 mm minus 37 mm")
check("BEAM_GAP_MM = 200.0" in screens, "the large screen beams sit about 200 mm apart")
check("place_screen_beams!" in screens and "erase_screen_beams_for_host!" in screens,
      "placing or removing a Wave screen adds or removes the rear beams")
check("beam_local_transform" in screens and "Geom::Point3d.new(cx, 0, z_mm.to_f.mm)" in screens,
      "the beams sit in the Wave post plane at the back of the module")
check("wave_screen_beam" in scanner, "screen beams are not counted as extra parts")

check("products/fabric/follow" in main, "Fabric accessory follow is loaded")
check("Follow.install!" in (BASE / "constraints.rb").read_text(),
      "moving a Fabric wall schedules the accessory follow")
check("defer_undoable!" in follow, "accessory follow stays on the same undo step as the move")
check("SideFeet.sync_wall!" in follow and "MidFeet.sync_wall!" in follow,
      "feet and base supports follow a moved Fabric wall")
check("ScreenHolders.sync_wall!" in follow and "Shelf.sync_wall!" in follow,
      "screens and shelves follow a moved Fabric wall")
check("def sync_wall!" in shelf, "shelves can follow their host wall")

check("WAVE-CASE-STANDARD" in report and "FABRIC-CASE-EXTRA-LONG" in report and "GRAPHICS-TUBE" in report,
      "the Parts List can add the three case parts")
check("carry_cases_from" in report, "case fill still rounds up to whole cases")

wb = load_workbook(DOCS_XLSX, data_only=False)
ws = wb[wb.sheetnames[0]]
upload = load_workbook(UPLOAD, data_only=False)
upload_ws = upload[upload.sheetnames[0]]
check(ws["E4"].value == 454 and ws["D4"].value == 7.5 and ws["G4"].value == 257,
      "Wave Midi starter keeps the typed price, weight, and graphic price")
check(upload_ws["E4"].value == ws["E4"].value and upload_ws["D4"].value == ws["D4"].value,
      "the updated sheet still starts from Richard's typed Wave values")
check(ws["I4"].value == 0.4, "Wave Midi starter keeps the typed case fill")
codes = {ws.cell(r, 1).value: r for r in range(1, ws.max_row + 1) if ws.cell(r, 1).value}
for code, weight, price in (
    ("WAVE-CASE-STANDARD", 6, 213),
    ("GRAPHICS-TUBE", 4.5, 175),
    ("FABRIC-CASE-EXTRA-LONG", 6.5, 228),
):
    r = codes.get(code)
    check(r is not None, f"{code} is on the parts sheet")
    if r:
        check(ws.cell(r, 4).value == weight and ws.cell(r, 5).value == price,
              f"{code} keeps the typed weight and price")

plugin_rows = list(csv.DictReader((BASE / "parts/parts_table.csv").open(encoding="utf-8")))
by_code = {r["part_code"]: r for r in plugin_rows}
check(by_code["WAVE-STARTER-MIDI"]["price_gbp"] == "454", "plugin table keeps the typed Wave Midi price")
check(by_code["FABRIC-STARTER-MIDI"]["graphic_price_gbp"] == "245.16", "plugin table keeps the typed Fabric graphic price")
check(by_code["WAVE-STARTER-MIDI"]["case_fill"] == "0.4", "plugin table keeps the typed Wave Midi case fill")
check(by_code["WAVE-CASE-STANDARD"]["price_gbp"] == "213", "plugin table keeps the typed Wave case price")
check(by_code["GRAPHICS-TUBE"]["price_gbp"] == "175", "plugin table keeps the typed graphics tube price")
check(by_code["FABRIC-CASE-EXTRA-LONG"]["price_gbp"] == "228", "plugin table keeps the typed Fabric case price")

docs_rows = list(csv.DictReader(DOCS_CSV.open(encoding="utf-8")))
check(any(r["part_code"] == "WAVE-CASE-STANDARD" for r in docs_rows), "docs CSV includes the Wave case")
check(docs_rows[1]["price_gbp"] == "454", "docs CSV keeps the typed Wave Midi price")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
