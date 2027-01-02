# frozen_string_literal: true
# Case rounding and Parts List totals for v0.1.288. No SketchUp.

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

check(P::Report.carry_cases_from(2.6) == 3, '2.6 cases rounds up to 3')
check(P::Report.carry_cases_from(4.1) == 5, '4.1 cases rounds up to 5')
check(P::Report.carry_cases_from(1) == 1, '1.0 is one case')
check(P::Report.carry_cases_from(nil).nil?, 'blank case fill does not invent a case count')
check(P::Report.tubes_from(15) == 2, '15 Wave graphics need 2 tubes')
check(P::Report.tubes_from(8) == 1, '8 Wave graphics need 1 tube')
check(P::Report.tubes_from(9) == 2, '9 Wave graphics need 2 tubes')

table = P::PartsTable.from_text(<<~CSV)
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
    usage.new(part_code: 'WAVE-STARTER-MIDI', product: 'Wave', qty: 5.0, rule: 'each', graphic_qty: 5.0, graphic_unit: 'drops'),
    usage.new(part_code: 'WAVE-EXTENSION-MIDI', product: 'Wave', qty: 3.0, rule: 'each', graphic_qty: 3.0, graphic_unit: 'drops'),
    usage.new(part_code: 'FABRIC-STARTER-MIDI', product: 'Fabric', qty: 18.0, rule: 'each', graphic_qty: 36.0, graphic_unit: 'm2'),
    usage.new(part_code: 'LUMEN-MODULE-800-MIDI', product: 'Lumen', qty: 2.0, rule: 'each', graphic_qty: 3.6, graphic_unit: 'm2'),
    usage.new(part_code: 'RIPPLE-MODULE', product: 'Ripple', qty: 2.0, rule: 'each', graphic_qty: 2.0, graphic_unit: 'drops')
  ],
  {},
  []
)

rep = P::Report.build(scan, table)
codes = rep[:lines].map { |l| l[:part_code] }
wave_case = rep[:lines].find { |l| l[:part_code] == 'WAVE-CASE-STANDARD' }
fabric_case = rep[:lines].find { |l| l[:part_code] == 'FABRIC-CASE-EXTRA-LONG' }
tube = rep[:lines].find { |l| l[:part_code] == 'GRAPHICS-TUBE' }
# 5 * 0.4 + 3 * 0.2 = 2.6 → 3 Wave cases
check(wave_case && wave_case[:qty] == 3, "Wave case fill 2.6 rounds up to 3 cases (got #{wave_case && wave_case[:qty]})")
check(wave_case && wave_case[:unit_price] == 213 && wave_case[:line_price] == 639, 'Wave cases are priced from the case row')
# 18 * 0.23 = 4.14 → 5 Fabric cases
check(fabric_case && fabric_case[:qty] == 5, "Fabric case fill 4.14 rounds up to 5 cases (got #{fabric_case && fabric_case[:qty]})")
check(fabric_case && fabric_case[:unit_price] == 228 && fabric_case[:line_price] == 1140, 'Fabric cases are priced from the case row')
# 8 Wave graphics → 1 tube. Lumen and Ripple graphics do not add tubes.
check(tube && tube[:qty] == 1, "8 Wave graphics need 1 tube (got #{tube && tube[:qty]})")
check(tube && tube[:unit_price] == 175, 'graphics tubes are priced from the tube row')
check(codes.none? { |c| c.to_s.start_with?('LUMEN-CASE') }, 'Lumen does not add a case line')
check(rep[:carry_cases] == 9, "carry cases are 3 Wave + 5 Fabric + 1 tube (got #{rep[:carry_cases]})")

csv = P::Report.to_csv(rep)
total = csv.lines.find { |line| line.start_with?('Total,') }.to_s
cells = total.strip.split(',', -1)
check(cells[5].to_s.empty?, 'CSV total leaves Module kg blank')
check(!cells[6].to_s.empty?, 'CSV total keeps module total kg')
check(cells[7].to_s.empty?, 'CSV total leaves module price blank')
check(!cells[8].to_s.empty?, 'CSV total keeps module total price')
check(cells[12].to_s.empty?, 'CSV total leaves graphics kg blank')
check(!cells[13].to_s.empty?, 'CSV total keeps graphics total kg')
check(cells[14].to_s.empty?, 'CSV total leaves graphics price blank')
check(!cells[15].to_s.empty?, 'CSV total keeps total graphics price')
check(csv.include?('Module total price'), 'CSV header says module total price')

fifteen = Struct.new(:usages, :items, :warnings).new(
  [usage.new(part_code: 'WAVE-STARTER-MIDI', product: 'Wave', qty: 15.0, rule: 'each', graphic_qty: 15.0, graphic_unit: 'drops')],
  {},
  []
)
fifteen_rep = P::Report.build(fifteen, table)
fifteen_tube = fifteen_rep[:lines].find { |l| l[:part_code] == 'GRAPHICS-TUBE' }
check(fifteen_tube && fifteen_tube[:qty] == 2, "15 Wave graphics need 2 tubes (got #{fifteen_tube && fifteen_tube[:qty]})")

blank = P::PartsTable.from_text(<<~CSV)
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,graphics_area,case_fill,supplier_part_no,notes
  WAVE-STARTER-MIDI,Wave,each,7.5,454,1.5,257,1.816,,,
  WAVE-CASE-STANDARD,Wave,each,6,213,n/a,n/a,n/a,0,,
CSV
blank_scan = Struct.new(:usages, :items, :warnings).new(
  [usage.new(part_code: 'WAVE-STARTER-MIDI', product: 'Wave', qty: 1.0, rule: 'each', graphic_qty: 0.0, graphic_unit: 'drops')],
  {},
  []
)
blank_rep = P::Report.build(blank_scan, blank)
check(blank_rep[:lines].none? { |l| l[:part_code] == 'WAVE-CASE-STANDARD' },
      'blank case fill does not invent a Wave case line')

shipped = P::PartsTable.load_file(File.join(PARTS, 'parts_table.csv'))
check(shipped.by_code['WAVE-STARTER-MIDI'].case_fill == 0.4, 'shipped Wave Midi starter case fill is 0.4')
check(shipped.by_code['FABRIC-BASE-SIDE-SINGLE-LEFT'].case_fill == 0.025, 'shipped Fabric side foot case fill stays 0.025')
check(shipped.by_code['WAVE-CASE-STANDARD'].price_gbp == 213, 'shipped Wave case price is 213')

puts
if $failures.empty?
  puts 'ALL OK'
else
  puts "#{$failures.size} FAILURE(S)"
  exit 1
end
