# frozen_string_literal: true
# Case rounding and Parts List totals for v0.1.286. No SketchUp.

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

check(P::Report.carry_cases_from(360) == 4, '3.6 cases rounds up to 4')
check(P::Report.carry_cases_from(100) == 1, '100 percent is one case')
check(P::Report.carry_cases_from(nil).nil?, 'blank case fill does not invent a case count')

table = P::PartsTable.from_text(<<~CSV)
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,graphics_area,case_fill,supplier_part_no,notes
  WAVE-STARTER-MIDI,Wave,each,7.5,454,1.5,257,1.816,180,,
  FABRIC-STARTER-MIDI,Fabric,each,7.9,452,0.67,245,2.0,180,,
  WAVE-CASE-STANDARD,Wave,each,,,,,,,,,
  FABRIC-CASE-EXTRA-LONG,Fabric,each,,,,,,,,,
  GRAPHICS-TUBE,Graphics,each,,,,,,,,,
CSV

usage = Struct.new(:part_code, :product, :qty, :rule, :length_mm, :side, :parent, :assembly, :source, :graphic_qty, :graphic_unit, keyword_init: true)
scan = Struct.new(:usages, :items, :warnings).new(
  [
    usage.new(part_code: 'WAVE-STARTER-MIDI', product: 'Wave', qty: 2.0, rule: 'each', graphic_qty: 2.0, graphic_unit: 'drops'),
    usage.new(part_code: 'FABRIC-STARTER-MIDI', product: 'Fabric', qty: 2.0, rule: 'each', graphic_qty: 4.0, graphic_unit: 'm2')
  ],
  {},
  []
)

rep = P::Report.build(scan, table)
codes = rep[:lines].map { |l| l[:part_code] }
wave_case = rep[:lines].find { |l| l[:part_code] == 'WAVE-CASE-STANDARD' }
fabric_case = rep[:lines].find { |l| l[:part_code] == 'FABRIC-CASE-EXTRA-LONG' }
check(wave_case && wave_case[:qty] == 4, "Wave case fill 180+180 rounds up to 4 cases (got #{wave_case && wave_case[:qty]})")
check(fabric_case && fabric_case[:qty] == 4, "Fabric case fill 180+180 rounds up to 4 cases (got #{fabric_case && fabric_case[:qty]})")
check(!codes.include?('GRAPHICS-TUBE'), 'blank graphics case fill does not invent a graphics tube count')

csv = P::Report.to_csv(rep)
total = csv.lines.find { |line| line.start_with?('Total,') }.to_s
cells = total.strip.split(',', -1)
check(cells[5].to_s.empty?, 'CSV total leaves Module kg blank')
check(!cells[6].to_s.empty?, 'CSV total keeps module total kg')
check(cells[7].to_s.empty?, 'CSV total leaves module price blank')
check(!cells[8].to_s.empty?, 'CSV total keeps module total price')
check(cells[11].to_s.empty?, 'CSV total leaves graphics kg blank')
check(!cells[12].to_s.empty?, 'CSV total keeps graphics total kg')
check(cells[13].to_s.empty?, 'CSV total leaves graphics price blank')
check(!cells[14].to_s.empty?, 'CSV total keeps total graphics price')
check(csv.include?('Module total price'), 'CSV header says module total price')

blank = P::PartsTable.from_text(<<~CSV)
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,graphics_area,case_fill,supplier_part_no,notes
  WAVE-STARTER-MIDI,Wave,each,7.5,454,1.5,257,1.816,,,
  WAVE-CASE-STANDARD,Wave,each,,,,,,,,,
CSV
blank_scan = Struct.new(:usages, :items, :warnings).new(
  [usage.new(part_code: 'WAVE-STARTER-MIDI', product: 'Wave', qty: 1.0, rule: 'each', graphic_qty: 1.0, graphic_unit: 'drops')],
  {},
  []
)
blank_rep = P::Report.build(blank_scan, blank)
check(blank_rep[:lines].none? { |l| l[:part_code] == 'WAVE-CASE-STANDARD' },
      'blank case fill does not invent a Wave case line')

puts
if $failures.empty?
  puts 'ALL OK'
else
  puts "#{$failures.size} FAILURE(S)"
  exit 1
end
