# frozen_string_literal: true
# Graphics area rates, typed graphic prices, and case counts for v0.1.289.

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
  FABRIC-STARTER-MIDI,Fabric,each,7.9,452,0.67,245,2.0,0.23,,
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
    usage.new(part_code: 'LUMEN-MODULE-800-MIDI', product: 'Lumen', qty: 1.0, rule: 'each', graphic_qty: 1.8, graphic_unit: 'm2'),
    usage.new(part_code: 'RIPPLE-MODULE', product: 'Ripple', qty: 1.0, rule: 'each', graphic_qty: 1.0, graphic_unit: 'drops')
  ],
  {},
  []
)

rep = P::Report.build(scan, table)
wave = rep[:lines].find { |l| l[:part_code] == 'WAVE-STARTER-MIDI' }
fabric = rep[:lines].find { |l| l[:part_code] == 'FABRIC-STARTER-MIDI' }
check(wave && wave[:graphic_price] == 257, 'typed Wave graphic price stays 257')
check(fabric && fabric[:graphic_price] == 245, 'typed Fabric graphic price stays 245')
check(wave && wave[:graphic_line_price] == 257, 'typed Wave graphics still make the first graphics total')
# Wave 1.816 + Ripple 1.76 = 3.576 m2 * 100 = 357.60
# Fabric 2.0 + Lumen 1.8 = 3.8 m2 * 50 = 190.00
# second total 547.60
check(rep[:rollable_graphic_m2] && (rep[:rollable_graphic_m2] - 3.576).abs < 0.001,
      "rollable area is Wave plus Ripple (got #{rep[:rollable_graphic_m2]})")
check(rep[:fabric_graphic_m2] && (rep[:fabric_graphic_m2] - 3.8).abs < 0.001,
      "fabric area is Fabric plus Lumen (got #{rep[:fabric_graphic_m2]})")
check(rep[:total_graphic_price_from_area] == 547.6,
      "second graphics total is area times the two rates (got #{rep[:total_graphic_price_from_area]})")
check(rep[:total_graphic_price] == (257 + 245 + 200 + 217),
      "typed graphics total stays the sum of typed prices (got #{rep[:total_graphic_price]})")

csv = P::Report.to_csv(rep)
check(!csv.include?('CASE FILL TOTAL'), 'CSV does not show a case fill total')
check(csv.include?('GRAPHICS PRICE FROM AREA'), 'CSV shows the second graphics price')
total = csv.lines.find { |line| line.start_with?('Total,') }.to_s
cells = total.strip.split(',', -1)
check(cells[15].to_s.empty? && cells[16].to_s.empty?, 'CSV total leaves case fill blank')

wave_case = rep[:lines].find { |l| l[:part_code] == 'WAVE-CASE-STANDARD' }
check(wave_case && wave_case[:qty] == 1, 'Wave case count stays on the list')
tube = rep[:lines].find { |l| l[:part_code] == 'GRAPHICS-TUBE' }
check(tube && tube[:qty] == 1, 'graphics tube count stays on the list')

blank = P::PartsTable.from_text(<<~CSV, '(memory)', {})
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,graphics_area,case_fill,supplier_part_no,notes
  WAVE-STARTER-MIDI,Wave,each,,454,1.5,257,1.816,,,
CSV
blank_scan = Struct.new(:usages, :items, :warnings).new(
  [usage.new(part_code: 'WAVE-STARTER-MIDI', product: 'Wave', qty: 1.0, rule: 'each', graphic_qty: 1.0, graphic_unit: 'drops')],
  {},
  []
)
blank_rep = P::Report.build(blank_scan, blank)
check(blank_rep[:unweighted_count] >= 1, 'a blank module weight is an unweighted line')
check(blank_rep[:lines].first[:status] == 'UNWEIGHTED', 'blank weight is marked UNWEIGHTED')
check(blank_rep[:total_graphic_price_from_area].nil?, 'a blank rate does not invent a second graphics total')

shipped = P::PartsTable.load_file(File.join(PARTS, 'parts_table.csv'))
check(shipped.by_code['WAVE-STARTER-MIDI'].graphic_price == 257, 'shipped Wave graphic price stays 257')
check(shipped.by_code['WAVE-STARTER-MIDI'].case_fill == 0.4, 'shipped Wave Midi starter case fill is 0.4')

puts
if $failures.empty?
  puts 'ALL OK'
else
  puts "#{$failures.size} FAILURE(S)"
  exit 1
end
