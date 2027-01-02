#!/usr/bin/env python3
"""v0.1.291: line graphics area, Case fill, live rates, Publish pages."""
from hashlib import md5
from pathlib import Path
import csv
import subprocess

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
dims = (BASE / "dimensioned_views.rb").read_text()
flex = (BASE / "tools/flex_tool.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.291'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0291" in dialog, "dialog key keeps v0201")
check('version = "0.1.291"' in pack, "the zip is version 0.1.291")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")

check("line_graphics_area" in report, "graphics area is the total for that line")
check("Line fill" not in html and "Line fill" not in report, "Line fill is renamed to Case fill")
check("tNum(t.graphics_area" in html, "the Parts List totals graphics area")
check("tNum(t.line_case_fill" in html, "the Parts List totals case fill")
check('oninput="isoSetRate' in html, "typing a graphics rate updates straight away")

check("'Fill %'" not in publish, "Publish parts list has no fill percentage column")
check("/Count #{page_count}" in publish, "Publish writes the page count")
check("build_pdf(views, parts_page(summary), summary)" in publish,
      "Publish starts with the drawings, then the parts table")
check("floor[:maxx]" in publish, "Publish dimensions the actual floor")
check("box[:maxx], box[:miny], z" not in publish,
      "Publish does not add a second floor dimension from the stand")

check("SCENE_ISO" in dims and "Isometric" in dims, "Dimensioned views also make an isometric view")
check("def typed_angle" in flex and "angle = typed_angle(val)" in flex,
      "a typed Wave angle is still used exactly")
check("@drag_angle = quantize_and_snap(raw)" in flex, "mouse Wave flex still snaps")

wb = load_workbook(DOCS_XLSX, data_only=False)
ws = wb[wb.sheetnames[0]]
check(ws["E4"].value == 454 and ws["G4"].value == 257 and ws["I4"].value == 0.4,
      "Wave Midi starter keeps the typed price, graphic price, and case fill")
storage_row = None
for row in ws.iter_rows(min_row=3, values_only=True):
    if row[0] == "FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI":
        storage_row = row
        break
check(storage_row is not None and storage_row[7] == 5.221,
      "the workbook keeps the storage room Midi graphics area 5.221")

plugin_rows = list(csv.DictReader((BASE / "parts/parts_table.csv").open(encoding="utf-8")))
by_code = {r["part_code"]: r for r in plugin_rows}
check(by_code["WAVE-STARTER-MIDI"]["graphic_price_gbp"] == "257", "plugin CSV keeps the typed Wave graphic price")
check(by_code["WAVE-EXTENSION-MIDI"]["graphics_area"] == "1.816", "plugin CSV keeps the Wave extension graphics area")
check(by_code["FABRIC-UNIVERSAL-DOOR-WINDOW-MIDI"]["price_gbp"] == "268",
      "plugin CSV keeps the Midi window price 268")
check(by_code["FABRIC-UNIVERSAL-DOOR-WINDOW-MIDI"]["weight_kg_per_unit"] == "1.3",
      "plugin CSV keeps the Midi window weight 1.3")
scanner = (BASE / "parts/scanner.rb").read_text()
check("add_window_line!" in scanner and "storage_has_window?" in scanner,
      "a door or storage room window is its own parts line")
check('c.use("FABRIC-UNIVERSAL-DOOR-#{ht}"' in scanner,
      "a door with a window still lists the door")
docs_rows = list(csv.DictReader(DOCS_CSV.open(encoding="utf-8")))
check([r["part_code"] for r in docs_rows] == [r["part_code"] for r in plugin_rows],
      "docs CSV lists the same part rows as the plugin table")

door = (BASE / "products/fabric/universal_door.rb").read_text()
storage = (BASE / "products/fabric/storage_drawing.rb").read_text()
door_old = subprocess.check_output(
    ["git", "show", "f720a89:isoframe_stand_designer/products/fabric/universal_door.rb"],
    cwd=ROOT,
)
storage_old = subprocess.check_output(
    ["git", "show", "f720a89:isoframe_stand_designer/products/fabric/storage_drawing.rb"],
    cwd=ROOT,
)
check(md5(door.encode()).hexdigest() == md5(door_old).hexdigest(),
      "universal door windows stay as they were in v0.1.290")
check(md5(storage.encode()).hexdigest() == md5(storage_old).hexdigest(),
      "storage door windows stay as they were in v0.1.290")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
