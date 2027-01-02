#!/usr/bin/env python3
"""v0.1.293: hidden edges, typed Wave angles, Publish pages, Parts List columns."""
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
flex = (BASE / "tools/flex_tool.rb").read_text()
counters = (BASE / "counters.rb").read_text()
constraints = (BASE / "constraints.rb").read_text()
place_counter = (BASE / "tools/place_counter.rb").read_text()
door = (BASE / "products/fabric/universal_door.rb").read_text()
storage = (BASE / "products/fabric/storage_drawing.rb").read_text()
bridge_path = BASE / "uv_artwork_bridge.rb"

check("EXTENSION_VERSION = '0.1.293'" in reg, "version")
check("ISOframeStandDesignerDialog_v0201_v0293" in dialog, "dialog key keeps v0201")
check('version = "0.1.293"' in pack, "the zip is version 0.1.293")
check(md5(bridge_path.read_bytes()).hexdigest() == "d5cd6c5f9f05ba9b9583f6f1689da8fa",
      "the uploaded UV bridge is unchanged")
check(not (BASE / "ripple_uv_artwork.rb").exists() and "ripple_uv_artwork" not in main,
      "ripple_uv_artwork.rb stays removed")

check("Geometry.soften_definition_edges!(defn)" in counters, "with-shelf Wave counters hide their edges")
check("soften_large_circular!" not in counters, "every with-shelf counter is softened, not only large circular")
check("Geometry.soften_placed!(entity) if defined?(Geometry)" in constraints,
      "floor slide hides edges on every placed component")
check("shelf != '1'" not in constraints, "with-shelf counters are no longer left hard-edged")
check("Geometry.soften_placed!(inst)" in place_counter, "placing a Wave counter hides its edges")

check("def typed_angle" in flex and "angle = typed_angle(val)" in flex,
      "a typed Wave angle is used exactly")
check("quantize_and_snap(val)" not in flex.split("def onUserText")[1].split("def draw")[0],
      "a typed Wave angle does not snap")
check("@drag_angle = quantize_and_snap(raw)" in flex, "mouse Wave flex still snaps")
check("def enableVCB?" in flex, "Wave flex accepts a typed angle")

check("['Plan', 'top', 'plan.png']" in publish, "Publish renames the top view to plan view")
check("['Top', 'top', 'top.png']" not in publish, "Publish no longer labels the view Top")
check("def page_one_view" in publish, "each Publish view has its own page")
check("Prices are exclusive of VAT and delivery. Weights are indicative only." in publish,
      "the PDF says prices exclude VAT and delivery, and weights are indicative")
check("GFX:" in publish and "drops" in publish, "the PDF shows GFX drops")
check("/MediaBox [0 0 842 595]" in publish, "every Publish page stays A4 landscape")

check("Graphics area" in html, "the Parts List has a graphics area column")
check("tNum(t.line_case_fill" in html, "the Parts List adds up case fill")
check("tNum(t.case_fill" not in html, "the Parts List does not show a separate unit case fill total")
check("Rollable graphics GBP" not in html and "Fabric graphics GBP" not in html,
      "the graphics rate boxes no longer say GBP")
check('id="rate-cur"' not in html and 'id="cur"' in html and "euro" in html,
      "graphics rates use the top-left currency button")
check("graphics_area" in report and "sheet_graphics_area" in report,
      "the graphics area column uses the sheet graphics_area")

door_now = md5(door.encode()).hexdigest()
storage_now = md5(storage.encode()).hexdigest()
door_old = subprocess.check_output(
    ["git", "show", "dbab549:isoframe_stand_designer/products/fabric/universal_door.rb"],
    cwd=ROOT,
)
storage_old = subprocess.check_output(
    ["git", "show", "dbab549:isoframe_stand_designer/products/fabric/storage_drawing.rb"],
    cwd=ROOT,
)
check(door_now == md5(door_old).hexdigest(), "universal door windows stay as they were in v0.1.289")
check(storage_now == md5(storage_old).hexdigest(), "storage door windows stay as they were in v0.1.289")
check("restore_window!" not in constraints and "show_window!" not in constraints,
      "floor slide does not add a new door-window path")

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
check(by_code["FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI"]["graphics_area"] == "5.221",
      "plugin CSV keeps the storage room Midi graphics area")
docs_rows = list(csv.DictReader(DOCS_CSV.open(encoding="utf-8")))
check([r["part_code"] for r in docs_rows] == [r["part_code"] for r in plugin_rows],
      "docs CSV lists the same part rows as the plugin table")

if fails:
    print(f"\nFAILURES: {len(fails)}")
    raise SystemExit(1)
print("\nALL OK")
