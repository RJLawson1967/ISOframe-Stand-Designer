# frozen_string_literal: true
# Graphics area, line fill total, and typed graphic prices for v0.1.290.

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
  FABRIC-STARTER-MIDI,Fabric,each,7.9,452,0.67,245,2.043,0.23,,
  FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI,Fabric,each,29.6,2380,1.72293,626.52,5.221,,,
  LUMEN-MODULE-800-MIDI,Lumen,each,9,795,0.6,200,1.816,0,,
  RIPPLE-MODULE,Ripple,each,3.4,202,1.8,217,1.76,0,,
  WAVE-CASE-STANDARD,Wave,each,6,213,n/a,n/a,n/a,0,,
  FABRIC-CASE-EXTRA-LONG,Fabric,each,6.5,228,n/a,n/a,n/a,0,,
  GRAPHICS-TUBE,Graphics,each,4.5,175,n/a,n/a,n/a,0,,
CSV

usage = Struct.new(:part_code, :product, :qty, :rule, :length_mm, :side, :parent, :assembly, :source, :graphic_qty, :graphic_unit, keyword_init: true)
scan = Struct.new(:usages, :items, :warnings).new(
  [
    usage.new(part_code: 'WAVE-STARTER-MIDI', product: 'Wave', qty: 1.0, rule: 'each', graphic_qty: 1.0, graphic_unit: 'drops'),
    usage.new(part_code: 'FABRIC-STARTER-MIDI', product: 'Fabric', qty: 1.0, rule: 'each', graphic_qty: 2.0, graphic_unit: 'm2'),
    usage.new(part_code: 'FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI', product: 'Fabric', qty: 1.0, rule: 'each', graphic_qty: 1.0, graphic_unit: 'm2'),
    usage.new(part_code: 'LUMEN-MODULE-800-MIDI', product: 'Lumen', qty: 1.0, rule: 'each', graphic_qty: 1.8, graphic_unit: 'm2'),
    usage.new(part_code: 'RIPPLE-MODULE', product: 'Ripple', qty: 1.0, rule: 'each', graphic_qty: 1.0, graphic_unit: 'drops')
  ],
  {},
  []
)

rep = P::Report.build(scan, table)
wave = rep[:lines].find { |l| l[:part_code] == 'WAVE-STARTER-MIDI' }
room = rep[:lines].find { |l| l[:part_code] == 'FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI' }
check(wave && wave[:graphic_price] == 257, 'typed Wave graphic price stays 257')
check(room && room[:graphics_area] == 5.221, "storage room Midi shows sheet graphics area 5.221 (got #{room && room[:graphics_area]})")
check(room && room[:graphic_area_m2] == 5.221, "storage room area used for the calculation is 5.221 (got #{room && room[:graphic_area_m2]})")
check(wave && (wave[:graphics_area] - 1.816).abs < 0.0001, 'Wave Midi shows the sheet graphics area')

# Wave 1.816 + Ripple 1.76 = 3.576
# Fabric starter 2.043 + storage 5.221 + Lumen 1.816 = 9.080
check(rep[:rollable_graphic_m2] && (rep[:rollable_graphic_m2] - 3.576).abs < 0.001,
      "rollable area uses the sheet values (got #{rep[:rollable_graphic_m2]})")
check(rep[:fabric_graphic_m2] && (rep[:fabric_graphic_m2] - 9.080).abs < 0.001,
      "fabric area uses the sheet values, not the dummy 1 m2 (got #{rep[:fabric_graphic_m2]})")
check(rep[:total_graphic_price] == (257 + 245 + 626.52 + 200 + 217),
      "typed graphics total stays the sum of typed prices (got #{rep[:total_graphic_price]})")

totals = rep[:column_totals]
check(totals[:case_fill].nil?, 'case fill is not added up')
check(totals[:line_case_fill] && (totals[:line_case_fill] - 0.63).abs < 0.0001,
      "line fill is added up (got #{totals[:line_case_fill]})")

csv = P::Report.to_csv(rep)
check(csv.include?('Graphics area'), 'CSV has a graphics area column')
check(csv.include?('5.221'), 'CSV shows the storage room graphics area')
total = csv.lines.find { |line| line.start_with?('Total,') }.to_s
cells = total.strip.split(',', -1)
check(cells[16].to_s.empty?, 'CSV total leaves case fill blank')
check(!cells[17].to_s.empty?, 'CSV total adds up line fill')

wave_case = rep[:lines].find { |l| l[:part_code] == 'WAVE-CASE-STANDARD' }
check(wave_case && wave_case[:qty] == 1, 'Wave case count stays on the list')
tube = rep[:lines].find { |l| l[:part_code] == 'GRAPHICS-TUBE' }
check(tube && tube[:qty] == 1, 'graphics tube count stays on the list')

shipped = P::PartsTable.load_file(File.join(PARTS, 'parts_table.csv'))
check(shipped.by_code['WAVE-STARTER-MIDI'].graphic_price == 257, 'shipped Wave graphic price stays 257')
check(shipped.by_code['FABRIC-STORAGE-ROOM-MODULE-RIGHT-MIDI'].graphics_area == 5.221,
      'shipped storage room Midi graphics area is 5.221')
check(shipped.by_code['WAVE-STARTER-MIDI'].case_fill == 0.4, 'shipped Wave Midi starter case fill is 0.4')

gbp = P::Rates.convert(10, 'GBP')
check((gbp - 10.0).abs < 1e-9, 'GBP stays the entered price')
eur_factor = P::Rates.factor('EUR')
check(eur_factor.positive?, 'euro has a yearly rate')
check(((120.0 / eur_factor) * eur_factor - 120.0).abs < 0.001, 'a euro graphics rate can convert back to GBP')

puts
if $failures.empty?
  puts 'ALL OK'
else
  puts "#{$failures.size} FAILURE(S)"
  exit 1
end
