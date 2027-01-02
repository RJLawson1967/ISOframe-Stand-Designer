# frozen_string_literal: true
# Line graphics area, Case fill rename, and typed graphic prices for v0.1.292.

ROOT = File.expand_path(__dir__)
PARTS = File.join(ROOT, 'isoframe_stand_designer', 'parts')
$failures = []

def check(cond, msg)
  if cond
    puts "ok   #{msg}"
  else
    puts "FAIL #{msg}"
    $failures << msg
  end
end

require File.join(PARTS, 'csv_lite.rb')
require File.join(PARTS, 'table.rb')
require File.join(PARTS, 'pricing.rb')
require File.join(PARTS, 'rates.rb')
require File.join(PARTS, 'report.rb')

P = ISOframe::StandDesigner::Parts

table = P::PartsTable.from_text(<<~CSV, '(memory)', { 'wave_ripple' => 100, 'fabric_lumen' => 50 })
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,graphics_area,case_fill,supplier_part_no,notes
  WAVE-STARTER-MIDI,Wave,each,7.5,454,1.5,257,1.816,0.4,,
  WAVE-EXTENSION-MIDI,Wave,each,3.4,300,1.5,257,1.816,0.2,,
  FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI,Fabric,each,29.6,2380,1.72293,626.52,5.221,,,
  WAVE-CASE-STANDARD,Wave,each,6,213,n/a,n/a,n/a,0,,
  GRAPHICS-TUBE,Graphics,each,4.5,175,n/a,n/a,n/a,0,,
CSV

usage = Struct.new(:part_code, :product, :qty, :rule, :length_mm, :side, :parent, :assembly, :source, :graphic_qty, :graphic_unit, keyword_init: true)
scan = Struct.new(:usages, :items, :warnings).new(
  [
    usage.new(part_code: 'WAVE-STARTER-MIDI', product: 'Wave', qty: 1.0, rule: 'each', graphic_qty: 1.0, graphic_unit: 'drops'),
    usage.new(part_code: 'WAVE-EXTENSION-MIDI', product: 'Wave', qty: 6.0, rule: 'each', graphic_qty: 6.0, graphic_unit: 'drops'),
    usage.new(part_code: 'FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI', product: 'Fabric', qty: 1.0, rule: 'each', graphic_qty: 1.0, graphic_unit: 'm2')
  ],
  {},
  []
)

rep = P::Report.build(scan, table)
wave = rep[:lines].find { |l| l[:part_code] == 'WAVE-STARTER-MIDI' }
ext = rep[:lines].find { |l| l[:part_code] == 'WAVE-EXTENSION-MIDI' }
room = rep[:lines].find { |l| l[:part_code] == 'FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI' }
check(wave && (wave[:graphics_area] - 1.816).abs < 0.0001, "starter graphics area stays 1.816 (got #{wave && wave[:graphics_area]})")
check(ext && (ext[:graphics_area] - 10.896).abs < 0.0001, "six extensions show 6 times 1.816 (got #{ext && ext[:graphics_area]})")
check(room && room[:graphics_area] == 5.221, "storage room Midi stays 5.221 (got #{room && room[:graphics_area]})")
check(wave && wave[:graphic_price] == 257, 'typed Wave graphic price stays 257')

totals = rep[:column_totals]
check(totals[:graphics_area] && (totals[:graphics_area] - 17.933).abs < 0.001,
      "total graphics area is 1.816 + 10.896 + 5.221 (got #{totals[:graphics_area]})")
# starter 0.4 + six extensions 1.2 = 1.6
check(totals[:line_case_fill] && (totals[:line_case_fill] - 1.6).abs < 0.0001,
      "case fill is added up (got #{totals[:line_case_fill]})")

header = P::Report.header_row('GBP')
check(header.include?('Case fill'), 'CSV header has Case fill')
check(!header.include?('Line fill'), 'CSV header no longer has Line fill')
check(header.count('Case fill') == 1, 'CSV has one Case fill column')

csv = P::Report.to_csv(rep)
check(csv.include?('10.896'), 'CSV shows the extension line graphics area')
check(csv.include?('17.933'), 'CSV total shows the graphics area total')
total = csv.lines.find { |line| line.start_with?('Total,') }.to_s
cells = total.strip.split(',', -1)
check(!cells[11].to_s.empty?, 'CSV total adds up graphics area')
check(!cells[16].to_s.empty?, 'CSV total adds up case fill')

html = File.read(File.join(PARTS, 'dialog.html'))
check(html.include?('oninput="isoSetRate'), 'typing a graphics rate updates straight away')
check(!html.include?('Line fill'), 'the Parts List no longer shows Line fill')
check(html.include?('tNum(t.graphics_area'), 'the Parts List totals graphics area')
check(html.include?('tNum(t.line_case_fill'), 'the Parts List totals case fill')

# A later rate must change the second graphics total.
dearer = P::PartsTable.from_text(<<~CSV, '(memory)', { 'wave_ripple' => 200, 'fabric_lumen' => 50 })
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,graphics_area,case_fill,supplier_part_no,notes
  WAVE-STARTER-MIDI,Wave,each,7.5,454,1.5,257,1.816,0.4,,
  WAVE-EXTENSION-MIDI,Wave,each,3.4,300,1.5,257,1.816,0.2,,
  FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI,Fabric,each,29.6,2380,1.72293,626.52,5.221,,,
CSV
rep2 = P::Report.build(scan, dearer)
check(rep[:total_graphic_price_from_area] && rep2[:total_graphic_price_from_area] &&
      (rep2[:total_graphic_price_from_area] - rep[:total_graphic_price_from_area]).abs > 1,
      'a new rollable rate changes graphics price from area')
check(rep2[:total_graphic_price] == rep[:total_graphic_price], 'typed graphic prices stay when the rate changes')

shipped = P::PartsTable.load_file(File.join(PARTS, 'parts_table.csv'))
check(shipped.by_code['WAVE-STARTER-MIDI'].graphic_price == 257, 'shipped Wave graphic price stays 257')
check(shipped.by_code['WAVE-EXTENSION-MIDI'].graphics_area == 1.816, 'shipped Wave extension graphics area stays 1.816')
check(shipped.by_code['FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI'].graphics_area == 5.221,
      'shipped storage room Midi graphics area is 5.221')
check(shipped.by_code['FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI'].price_gbp == 1793.75,
      'shipped storage room Midi keeps Richard\'s price 1793.75')
window_row = shipped.by_code['FABRIC-UNIVERSAL-DOOR-WINDOW-MIDI']
check(window_row && window_row.weight == 1.3 && window_row.price_gbp == 268,
      'shipped Midi window keeps the sheet weight 1.3 and price 268')
check(shipped.by_code['FABRIC-UNIVERSAL-DOOR-WINDOW-MAXI'].nil? &&
      shipped.by_code['FABRIC-UNIVERSAL-DOOR-WINDOW-SUPER-MAXI'].nil? &&
      shipped.by_code['FABRIC-UNIVERSAL-DOOR-WINDOW-ULTRA-MAXI'].nil?,
      'only one door-window line stays on the sheet')

window_table = P::PartsTable.from_text(<<~CSV, '(memory)', { 'wave_ripple' => 100, 'fabric_lumen' => 50 })
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,graphics_area,case_fill,supplier_part_no,notes
  FABRIC-UNIVERSAL-DOOR-MIDI,Fabric,each,17.7,1068.75,0.7491,272.4,2.27,0.75,,
  FABRIC-UNIVERSAL-DOOR-WINDOW-MIDI,Fabric,each,1.3,268,n/a,n/a,n/a,1,,
  FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI,Fabric,each,29.6,2380,1.72293,626.52,5.221,,,
CSV
window_scan = Struct.new(:usages, :items, :warnings).new(
  [
    usage.new(part_code: 'FABRIC-UNIVERSAL-DOOR-MIDI', product: 'Fabric', qty: 1.0, rule: 'each', graphic_qty: 1.0, graphic_unit: 'm2'),
    usage.new(part_code: 'FABRIC-UNIVERSAL-DOOR-WINDOW-MIDI', product: 'Fabric', qty: 1.0, rule: 'each', graphic_qty: nil, graphic_unit: nil),
    usage.new(part_code: 'FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI', product: 'Fabric', qty: 1.0, rule: 'each', graphic_qty: 1.0, graphic_unit: 'm2'),
    usage.new(part_code: 'FABRIC-UNIVERSAL-DOOR-WINDOW-MIDI', product: 'Fabric', qty: 1.0, rule: 'each', graphic_qty: nil, graphic_unit: nil)
  ],
  {},
  []
)
window_rep = P::Report.build(window_scan, window_table)
door_line = window_rep[:lines].find { |l| l[:part_code] == 'FABRIC-UNIVERSAL-DOOR-MIDI' }
window_line = window_rep[:lines].find { |l| l[:part_code] == 'FABRIC-UNIVERSAL-DOOR-WINDOW-MIDI' }
room_line = window_rep[:lines].find { |l| l[:part_code] == 'FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI' }
check(door_line && door_line[:qty] == 1 && door_line[:unit_price] == 1068.75,
      'a door with a window still lists the door')
check(window_line && window_line[:qty] == 2 && window_line[:unit_price] == 268 && window_line[:unit_weight_kg] == 1.3,
      "two windows use the sheet price 268 and weight 1.3 (got qty #{window_line && window_line[:qty]})")
check(room_line && room_line[:qty] == 1, 'a storage room with a window still lists the storage room')
check(window_rep[:total_price] && (window_rep[:total_price] - (1068.75 + 2380 + 536)).abs < 0.02,
      "window prices add to the module total (got #{window_rep[:total_price]})")

scanner = File.read(File.join(PARTS, 'scanner.rb'))
check(scanner.include?('add_window_line!') && scanner.include?("FABRIC-UNIVERSAL-DOOR-WINDOW-MIDI"),
      'the scanner adds a window line for a door or storage room')
check(!scanner.include?('FABRIC-UNIVERSAL-DOOR-WINDOW-#{ht}'),
      'every height uses the one door-window line')
check(scanner.include?('FABRIC-UNIVERSAL-DOOR-#{ht}'),
      'a door with a window still counts as the door')
check(!scanner.include?('code = window ? "FABRIC-UNIVERSAL-DOOR-WINDOW-#{ht}"'),
      'a window no longer replaces the door line')

puts
if $failures.empty?
  puts 'ALL OK'
else
  puts "#{$failures.size} FAILURE(S)"
  exit 1
end
