# frozen_string_literal: true
# v0.1.140 Parts List — checks the read-only scanner, parts table, report,
# CSV/TSV output and the pricing seam against a tiny SketchUp API stub
# (NOT a SketchUp run). Run: ruby test_v01140_parts_stub.rb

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

def approx(a, b, tol = 0.002)
  (a.to_f - b.to_f).abs <= tol
end

class Numeric
  def mm
    self / 25.4
  end
end

# ---- Geom stub -------------------------------------------------------------
module Geom
  class Point3d
    attr_reader :x, :y, :z
    def initialize(x = 0, y = 0, z = 0)
      @x = x.to_f; @y = y.to_f; @z = z.to_f
    end

    def transform(tr)
      tr.apply(self)
    end
  end

  class Vector3d
    attr_reader :x, :y, :z
    def initialize(x = 0, y = 0, z = 0)
      @x = x.to_f; @y = y.to_f; @z = z.to_f
    end
  end

  class Transformation
    attr_reader :xaxis, :yaxis, :zaxis, :origin
    def initialize(x = nil, y = nil, z = nil, o = nil)
      @xaxis = x || Vector3d.new(1, 0, 0)
      @yaxis = y || Vector3d.new(0, 1, 0)
      @zaxis = z || Vector3d.new(0, 0, 1)
      @origin = o || Point3d.new(0, 0, 0)
    end

    def apply(p)
      Point3d.new(
        origin.x + xaxis.x * p.x + yaxis.x * p.y + zaxis.x * p.z,
        origin.y + xaxis.y * p.x + yaxis.y * p.y + zaxis.y * p.z,
        origin.z + xaxis.z * p.x + yaxis.z * p.y + zaxis.z * p.z
      )
    end

    def apply_vec(v)
      Vector3d.new(
        xaxis.x * v.x + yaxis.x * v.y + zaxis.x * v.z,
        xaxis.y * v.x + yaxis.y * v.y + zaxis.y * v.z,
        xaxis.z * v.x + yaxis.z * v.y + zaxis.z * v.z
      )
    end

    def *(other)
      Transformation.new(
        apply_vec(other.xaxis), apply_vec(other.yaxis), apply_vec(other.zaxis), apply(other.origin)
      )
    end
  end
end

# ---- Sketchup stub (read API only; any write call raises) -------------------
module Sketchup
  class Bounds
    def initialize(w_mm, d_mm, h_mm)
      @w = w_mm.mm; @d = d_mm.mm; @h = h_mm.mm
    end
    attr_reader :w, :d, :h

    def width; @w; end
    def depth; @d; end
    def height; @h; end
  end

  class Definition
    attr_reader :entities, :bounds
    def initialize(entities = [], bounds = nil)
      @entities = entities
      @bounds = bounds || Bounds.new(0, 0, 0)
    end
  end

  class Entity
    attr_accessor :name
    def initialize(name: '', attrs: nil)
      @name = name
      @attrs = attrs
      @valid = true
    end

    def valid?; @valid; end

    def attribute_dictionary(dict)
      @attrs && !@attrs.empty? && dict == 'ISOframe_StandDesigner' ? @attrs : nil
    end

    def get_attribute(dict, key, default = nil)
      return default unless dict == 'ISOframe_StandDesigner' && @attrs
      @attrs.fetch(key, default)
    end

    def set_attribute(*) = raise('Parts List must not write attributes')
    def erase! = raise('Parts List must not erase')
    def transform!(*) = raise('Parts List must not transform')
  end

  class Group < Entity
    attr_reader :transformation, :bounds, :definition
    def initialize(name: '', attrs: nil, bounds: nil, entities: [], transformation: nil)
      super(name: name, attrs: attrs)
      @transformation = transformation || Geom::Transformation.new
      @bounds = bounds
      @definition = Definition.new(entities, bounds)
    end
  end

  class ComponentInstance < Group; end
end

require File.join(PARTS, 'keys.rb')
require File.join(PARTS, 'csv_lite.rb')
require File.join(PARTS, 'pricing.rb')
require File.join(PARTS, 'table.rb')
require File.join(PARTS, 'scanner.rb')
require File.join(PARTS, 'report.rb')

P = ISOframe::StandDesigner::Parts
D = 'ISOframe_StandDesigner'

def b(w, d, h)
  Sketchup::Bounds.new(w, d, h)
end

def grp(name, w = 0, d = 0, h = 0)
  Sketchup::Group.new(name: name, bounds: b(w, d, h))
end

def inst(attrs, entities = [], bounds = nil, name = 'inst', tr = nil)
  Sketchup::ComponentInstance.new(name: name, attrs: attrs, bounds: bounds, entities: entities, transformation: tr)
end

class FakeModel
  attr_reader :entities
  def initialize(entities)
    @entities = entities
  end

  def path; ''; end
end

# ---- Build a model ---------------------------------------------------------
wave_parts = lambda do |flexi: true, post_h: 2265|
  parts = [grp('PostA', 37, 37, post_h), grp('BaseSupport_PostA'), grp('PostB', 37, 37, post_h),
           grp('BaseSupport_PostB'), grp('GraphicHint', 800, 3, 2270)]
  parts << grp('FlexiBeam') if flexi
  parts
end

starter = inst({ 'range' => 'wave', 'type' => 'starter', 'height' => 'midi', 'light_left' => '1', 'light_right' => '0' },
               wave_parts.call)
ext_maxi = inst({ 'range' => 'wave', 'type' => 'extension', 'height' => 'maxi' },
                [grp('PostNew', 37, 37, 2465), grp('BaseSupport_PostNew'), grp('GraphicHint', 800, 3, 2470)])
keyboard = inst({ 'table_kind' => 'keyboard', 'table_host_module_id' => 'x' })
oval = inst({ 'type' => 'counter', 'counter_kind' => 'oval' })
screen = inst({ 'screen_kind' => 'small' })
floor = Sketchup::Group.new(name: 'ISOframe Floorspace', attrs: { 'type' => 'floorspace' })

fabric_def = [
  grp('FabricPost_0', 37, 37, 2265), grp('FabricPost_1', 37, 37, 2265), grp('FabricPost_2', 37, 37, 2265),
  grp('FabricRailTop', 1900, 37, 37), grp('FabricRailBot', 1900, 37, 37),
  grp('FabricBrace_0_0', 881.5, 12.5, 12.5), grp('FabricBrace_0_1', 881.5, 12.5, 12.5),
  grp('FabricBrace_1_0', 981.5, 12.5, 12.5), grp('FabricBrace_1_1', 981.5, 12.5, 12.5),
  grp('FabricGraphic', 1900, 3, 2270), grp('FabricGraphicRear', 1900, 3, 2270)
]
fabric = inst({ 'range' => 'fabric', 'type' => 'fabric_wall', 'height' => 'midi', 'fabric_width_mm' => 1900.0 }, fabric_def)
fab_join = inst({ 'range' => 'fabric', 'type' => 'fabric_join', 'fabric_join_kind' => 'square_post', 'height' => 'midi' },
                [], b(37, 37, 2270))
fab_quad = inst({ 'range' => 'fabric', 'type' => 'fabric_join', 'fabric_join_kind' => 'quadrant_profile' },
                [], b(60, 60, 2270))
fab_counter = inst({ 'type' => 'fabric_counter', 'fabric_counter_size' => 'medium', 'fabric_counter_variant' => 'enclosed' })

lumen_def = lambda do |w, h|
  [grp('LumenFrame_Bottom', w, 74, 15), grp('LumenFrame_Top', w, 74, 15),
   grp('LumenFrame_Left', 15, 74, h), grp('LumenFrame_Right', 15, 74, h),
   grp('LumenGraphicFront', w, 3, h), grp('LumenGraphicRear', w, 3, h),
   inst({}, [], nil, 'LumenBaseSupport_0'), inst({}, [], nil, 'LumenBaseSupport_1'),
   inst({}, [], nil, 'LumenBaseSupport_2'), inst({}, [], nil, 'LumenBaseSupport_3')]
end
rx = Geom::Vector3d
ident = Geom::Transformation.new
# Module A: origin 0, runs +X 800. Module B starts at x=800 on the same line (Straight).
lum_a = inst({ 'range' => 'lumen', 'type' => 'lumen_module', 'height' => 'midi', 'lumen_width_mm' => 800.0 },
             lumen_def.call(800, 2270), nil, 'A', ident)
tr_b = Geom::Transformation.new(nil, nil, nil, Geom::Point3d.new(800.mm, 0, 0))
lum_b = inst({ 'range' => 'lumen', 'type' => 'lumen_module', 'height' => 'midi', 'lumen_width_mm' => 800.0 },
             lumen_def.call(800, 2270), nil, 'B', tr_b)
# Module C: 900 Maxi, perpendicular, far away from A/B tips by > tolerance (Internal 90 with a post).
tr_c = Geom::Transformation.new(rx.new(0, 1, 0), rx.new(-1, 0, 0), nil, Geom::Point3d.new(2000.mm, 0, 0))
lum_c = inst({ 'range' => 'lumen', 'type' => 'lumen_module', 'height' => 'maxi', 'lumen_width_mm' => 900.0 },
             lumen_def.call(900, 2470), nil, 'C', tr_c)
lum_join = inst({ 'range' => 'lumen', 'type' => 'lumen_join', 'height' => 'midi' }, [], b(37, 37, 2280))
unknown = inst({ 'type' => 'mystery_thing' }, [], nil, 'mystery')

# A user group containing one more Wave extension (nested ISOframe item is found).
nested_ext = inst({ 'range' => 'wave', 'type' => 'extension', 'height' => 'midi' }, wave_parts.call(flexi: true))
user_group = Sketchup::Group.new(name: 'my stuff', entities: [nested_ext])

model = FakeModel.new([
  starter, ext_maxi, keyboard, oval, screen, floor, fabric, fab_join, fab_quad, fab_counter,
  lum_a, lum_b, lum_c, lum_join, unknown, user_group
])

scan = P::Scanner.scan(model)
by = Hash.new { |h, k| h[k] = [] }
scan.usages.each { |u| by[u.part_code] << u }
total = ->(code) { by[code].sum(&:qty) }

# ---- Counting --------------------------------------------------------------
check(scan.usages.none? { |u| u.part_code.nil? }, 'every usage has a part code')
check(total.call('WAVE-STARTER-MIDI') == 1, 'one Wave starter Midi counted')
check(total.call('WAVE-EXTENSION-MAXI') == 1, 'one Wave extension Maxi counted')
check(total.call('WAVE-EXTENSION-MIDI') == 1, 'extension nested in a user group is found')
check(by['WAVE-POST'].size == 5, 'Wave posts counted from definition groups (2 + 1 + 2)')
check(by['WAVE-POST'].all? { |u| (u.length_mm - (u.length_mm.round)).abs < 0.01 }, 'Wave post lengths are measured in mm')
check(approx(by['WAVE-POST'].first.qty, 2.265, 0.001), 'Wave post length 2265 mm -> 2.265 m')
check(total.call('WAVE-FOOT') == 5, 'Wave feet counted (BaseSupport groups)')
check(total.call('WAVE-FLEXILINK') == 2, 'flexilink only where the FlexiBeam exists (extension Maxi has none)')
check(approx(total.call('WAVE-GRAPHIC'), 0.8 * 2.27 + 0.8 * 2.47 + 0.8 * 2.27), 'Wave graphic area = 800 mm bay x panel height')
check(total.call('WAVE-LIGHT-FLOOD') == 1, 'flood light counted from the light_left flag only')
check(total.call('WAVE-TABLE-KEYBOARD') == 1, 'keyboard table sibling counted')
check(total.call('WAVE-COUNTER-OVAL') == 1, 'oval counter counted')
check(total.call('WAVE-SCREEN-SMALL') == 1, 'media screen counted')
check(!by.keys.any? { |k| k =~ /floor/i }, 'floorspace group is ignored')

check(by['FABRIC-POST'].size == 3 + 1, 'Fabric posts: 3 wall posts + 1 square join post')
check(approx(by['FABRIC-RAIL-TOP'].first.qty, 1.9), 'Fabric top rail = full outer width')
check(approx(total.call('FABRIC-RAIL-BOTTOM'), 1.9), 'Fabric bottom rail = full outer width')
check(by['FABRIC-BRACE'].size == 4 && approx(total.call('FABRIC-BRACE'), 0.8815 * 2 + 0.9815 * 2), 'Fabric braces measured per piece')
check(approx(total.call('FABRIC-GRAPHIC-FRONT'), 1.9 * 2.27), 'Fabric front graphic area')
check(approx(total.call('FABRIC-GRAPHIC-REAR'), 1.9 * 2.27), 'Fabric rear graphic area (only where rear exists)')
check(total.call('FABRIC-JOIN-SQUARE') == 1 && total.call('FABRIC-QUADRANT') > 0, 'Fabric square + quadrant joins counted')
check(total.call('FABRIC-COUNTER-MEDIUM-ENCLOSED') == 1, 'Fabric counter medium/enclosed counted')

check(total.call('LUMEN-MODULE-800-MIDI') == 2 && total.call('LUMEN-MODULE-900-MAXI') == 1, 'Lumen modules by width x height')
check(total.call('LUMEN-FOOT') == 12, 'Lumen 4 feet per module')
check(by['LUMEN-FRAME'].size == 12, 'Lumen frame bars: 4 per module')
check(approx(total.call('LUMEN-FRAME'), 2 * (0.8 + 2.27) * 2 + 2 * (0.9 + 2.47)), 'Lumen frame perimeter in metres')
check(approx(total.call('LUMEN-GRAPHIC-FRONT'), 2 * 0.8 * 2.27 + 0.9 * 2.47), 'Lumen front graphic area')
check(approx(total.call('LUMEN-GRAPHIC-REAR'), 2 * 0.8 * 2.27 + 0.9 * 2.47), 'Lumen rear graphic area')
check(total.call('LUMEN-JOIN-STRAIGHT') == 1, 'one Straight join detected where modules A and B touch collinearly')
check(total.call('LUMEN-JOIN-INTERNAL-90') == 1 && approx(total.call('LUMEN-JOIN-POST'), 2.28), 'Internal 90 join + 37 mm post length')
check(scan.warnings.any? { |w| w =~ /mystery/ }, 'unrecognised ISOframe item surfaces as a warning')

# ---- Parts table -----------------------------------------------------------
real = P::PartsTable.load_file(File.join(PARTS, 'parts_table.csv'))
check(real.problems.empty?, "shipped parts_table.csv parses cleanly #{real.problems.inspect}")
check(real.rows.size >= 50, "shipped table has #{real.rows.size} rows")
check(real.rows.all? { |r| %w[each per_metre per_m2].include?(r.rule) }, 'every row has a valid count_rule')
check(real.rows.none?(&:weighed?), 'shipped table carries no invented weights (all 0)')
missing = by.keys.reject { |k| real.by_code.key?(k) }
check(missing.empty?, "every scanned part_code exists in the shipped table (missing: #{missing.inspect})")
check(real.rows.none? { |r| r.notes =~ /price|[$£€]/i || r.description =~ /price|[$£€]/i }, 'no prices in the shipped data')
heads = File.read(File.join(PARTS, 'parts_table.csv')).lines.first.strip
check(heads == 'part_code,description,product,count_rule,weight_kg_per_unit,notes,supplier_part_no,price_gbp,case_fill', 'table header columns')
all_codes = %w[mini midi maxi].flat_map { |h| ["WAVE-STARTER-#{h.upcase}", "WAVE-EXTENSION-#{h.upcase}"] } +
            %w[small medium large].product(%w[ENCLOSED SHELF DOOR]).map { |s, v| "FABRIC-COUNTER-#{s.upcase}-#{v}" } +
            [800, 900, 1000].product(%w[MIDI MAXI]).map { |w, h| "LUMEN-MODULE-#{w}-#{h}" } +
            %w[KEYBOARD SEMI-CIRCULAR SQUARE].map { |k| "WAVE-TABLE-#{k}" } +
            %w[OVAL KIDNEY LARGE-CIRCULAR LARGE-RECTANGULAR SMALL-RECTANGULAR].map { |k| "WAVE-COUNTER-#{k}" } +
            %w[SMALL LARGE].map { |k| "WAVE-SCREEN-#{k}" }
check(all_codes.all? { |c| real.by_code.key?(c) }, 'table lists every module / accessory the scanner can emit')

csv = P::CsvLite.parse("a,b\r\n\"x,1\",\"say \"\"hi\"\"\"\r\n")
check(csv == [%w[a b], ['x,1', 'say "hi"']], 'CSV reader handles quotes/commas')
check(P::CsvLite.generate([['a,b', 'c']], bom: false, eol: "\n") == "\"a,b\",c\n", 'CSV writer quotes commas')

# ---- Report: shipped table (all weights 0) --------------------------------
rep0 = P::Report.build(scan, real)
st = rep0[:lines].group_by { |l| l[:status] }
check(rep0[:total_weight_kg] == 0.0, 'no weights -> total weight 0')
check(rep0[:unweighted_count] > 0 && st['UNWEIGHTED'], 'UNWEIGHTED lines flagged')
check(rep0[:unweighted_count] == st['UNWEIGHTED'].size, 'unweighted count at the bottom matches flagged lines')
check(rep0[:lines].select { |l| l[:level] == 'module' }.all? { |l| l[:status] == 'BREAKDOWN' }, 'unweighted modules show as BREAKDOWN, components listed')
check(st['AREA ONLY'] && st['AREA ONLY'].all? { |l| l[:rule] == 'per_m2' }, 'graphic rows with no weight are AREA ONLY, not UNWEIGHTED')
areas = rep0[:areas].map { |a| [a[:product], a[:side]] }
check(areas.include?(%w[Wave front]) && areas.include?(%w[Fabric front]) && areas.include?(%w[Fabric rear]) &&
      areas.include?(%w[Lumen front]) && areas.include?(%w[Lumen rear]), 'graphic area split by product and front/rear')
check(!areas.include?(%w[Wave rear]), 'Wave has no rear graphic area')
check(approx(rep0[:areas].last[:m2], rep0[:areas][0...-1].sum { |a| a[:m2] }), 'graphic area total = sum of rows')

# ---- Report: weighted table (assembly vs component weighting) --------------
weighted_text = <<~CSV
  part_code,description,product,count_rule,weight_kg_per_unit,notes,supplier_part_no
  WAVE-STARTER-MIDI,Starter,Wave,each,12.5,,SKU-1
  WAVE-POST,Post,Wave,per_metre,1.5,,
  WAVE-FOOT,Foot,Wave,each,0.8,,
  WAVE-FLEXILINK,Flexi,Wave,each,2,,
  WAVE-EXTENSION-MAXI,Ext,Wave,each,0,,
  WAVE-EXTENSION-MIDI,Ext,Wave,each,0,,
  FABRIC-POST,Post,Fabric,per_metre,0.6,,
  FABRIC-GRAPHIC-FRONT,Gfx,Fabric,per_m2,0.25,,
  FABRIC-RAIL-TOP,Rail,Fabric,each,1,,
  LUMEN-FOOT,Foot,Lumen,each,0.4,,
CSV
wt = P::PartsTable.from_text(weighted_text)
rep = P::Report.build(scan, wt)
line = ->(code) { rep[:lines].find { |l| l[:part_code] == code } }
check(line.call('WAVE-STARTER-MIDI')[:status] == 'OK' && approx(line.call('WAVE-STARTER-MIDI')[:total_weight_kg], 12.5), 'weighted module = one weighed line')
posts = line.call('WAVE-POST')
# Starter (2 posts) is weighed as a module -> its posts are left out. Remaining: extension Maxi post 2.465 + nested 2 x 2.265.
check(approx(posts[:qty], 2.465 + 2.265 * 2), 'components of a weighed module are not double counted')
check(approx(posts[:total_weight_kg], (2.465 + 2.265 * 2) * 1.5), 'per-metre weight = metres x kg/m')
check(line.call('WAVE-FOOT')[:qty] == 3, 'Wave feet: starter feet excluded, ext + nested ext counted')
check(line.call('WAVE-FLEXILINK')[:qty] == 1, 'flexilink: starter excluded, nested ext counted')
check(line.call('FABRIC-RAIL-TOP')[:status] == 'RULE MISMATCH', 'table rule differing from the scanner is flagged, not weighed')
check(line.call('LUMEN-FOOT')[:qty] == 12 && approx(line.call('LUMEN-FOOT')[:total_weight_kg], 12 * 0.4), 'component weighing when module has no weight')
check(line.call('FABRIC-GRAPHIC-FRONT')[:status] == 'OK' && approx(line.call('FABRIC-GRAPHIC-FRONT')[:total_weight_kg], 1.9 * 2.27 * 0.25), 'per_m2 weight when given')
check(line.call('WAVE-STARTER-MIDI')[:part_no] == 'SKU-1', 'supplier part number carried through')
check(line.call('WAVE-TABLE-KEYBOARD')[:status] == 'NOT IN TABLE', 'part missing from table is flagged NOT IN TABLE')
sum_w = rep[:lines].sum { |l| l[:total_weight_kg] || 0 }
check(sum_w > 0 && approx(rep[:total_weight_kg], sum_w), 'total weight = sum of weighed lines (and is not zero)')
check(rep[:not_in_table_count] > 0 && rep[:unweighted_count] >= rep[:not_in_table_count], 'unweighted count includes not-in-table')
check(rep[:areas].any? { |a| a[:product] == 'Wave' }, 'areas still counted from components of weighed modules')

# ---- Output ---------------------------------------------------------------
if ENV['PARTS_DUMP_JSON']
  require 'json'
  dump = ENV['PARTS_DUMP_SHIPPED'] ? rep0 : rep
  File.write(ENV['PARTS_DUMP_JSON'], JSON.generate(dump.merge(tsv: P::Report.to_tsv(dump))))
end
csv_out = P::Report.to_csv(rep)
check(csv_out.start_with?("\uFEFF"), 'CSV has a BOM so Excel reads it as UTF-8')
check(csv_out.include?('TOTAL WEIGHT (kg)') && csv_out.include?('UNWEIGHTED lines'), 'CSV carries total weight and unweighted count')
check(csv_out.include?('Graphic area Fabric rear (m2)'), 'CSV carries graphic areas')
reparsed = P::CsvLite.parse(csv_out)
check(reparsed[1] == P::Report::HEADER, 'CSV header row round-trips')
tsv = P::Report.to_tsv(rep)
check(tsv.lines.first.strip.start_with?('ISOframe Parts List') && tsv.include?("\t"), 'clipboard text is tab separated')

# ---- Pricing seam ---------------------------------------------------------
check(P::Pricing.lookup('WAVE-POST', 'lic') .nil?, 'Pricing.lookup returns nil for now')
check(rep[:lines].all? { |l| l[:unit_price].nil? && l[:line_price].nil? }, 'no prices appear in the report')
P::Pricing.provider = ->(code, lic) { code == 'WAVE-FOOT' && lic == 'KEY' ? 4.0 : nil }
rep_p = P::Report.build(scan, wt, licence: 'KEY')
foot = rep_p[:lines].find { |l| l[:part_code] == 'WAVE-FOOT' }
check(foot[:unit_price] == 4.0 && approx(foot[:line_price], 12.0), 'a plugged-in provider prices lines without any other change')
P::Pricing.provider = ->(*) { raise 'server down' }
check(P::Pricing.lookup('X').nil?, 'provider errors fall back to nil')
P::Pricing.provider = nil

require File.join(PARTS, 'rates.rb')
gbp_text = <<~CSV
  part_code,description,product,count_rule,weight_kg_per_unit,notes,supplier_part_no,price_gbp
  WAVE-FOOT,Foot,Wave,each,0.4,,,8.50
CSV
gbp_table = P::PartsTable.from_text(gbp_text)
book = P::Rates.load_for(nil)
rep_eur = P::Report.build(scan, gbp_table, currency: 'EUR', rates: book)
foot_eur = rep_eur[:lines].find { |l| l[:part_code] == 'WAVE-FOOT' }
check(foot_eur && (foot_eur[:unit_price] - 9.95).abs < 0.001, 'a GBP price is shown in EUR at the yearly rate')
check(rep_eur[:currency] == 'EUR', 'the report names the dealer currency')

# ---- Items the report used to skip, and case fill -------------------------
spot = inst({ 'range' => 'ripple', 'ripple_acc' => 'spot' }, [], nil, 'ISOframe Ripple Spotlight')
screen = inst({ 'range' => 'ripple', 'ripple_acc' => 'screen' }, [], nil, 'ISOframe Ripple Media Screen')
kase = inst({ 'range' => 'ripple', 'ripple_kind' => 'case' }, [], nil, 'Case to Counter')
tube = inst({ 'range' => 'ripple', 'ripple_kind' => 'tube' }, [], nil, 'Tube to Counter')
link = inst({ 'range' => 'ripple', 'type' => 'ripple_link', 'ripple_kind' => 'link' }, [], nil, 'ISOframe Ripple Link')
mods = Array.new(4) { inst({ 'range' => 'ripple', 'type' => 'ripple_panel', 'ripple_kind' => 'panel' }, [], nil, 'ISOframe Ripple') }
plain = inst({ 'type' => 'fabric_counter', 'fabric_counter_size' => 'small', 'fabric_counter_variant' => 'plain' })
with_door = inst({ 'type' => 'fabric_counter', 'fabric_counter_size' => 'large', 'fabric_counter_variant' => 'shelf_door' })
scan_new = P::Scanner.scan(FakeModel.new(mods + [spot, screen, kase, tube, link, plain, with_door]))
by_new = Hash.new { |h, k| h[k] = [] }
scan_new.usages.each { |u| by_new[u.part_code] << u }
qty_new = ->(code) { by_new[code].sum(&:qty) }
check(qty_new.call('RIPPLE-MODULE') == 4, 'Ripple modules are on the parts list')
check(qty_new.call('RIPPLE-LINK') == 1, 'a Ripple FlexiLink graphic is on the parts list')
check(qty_new.call('RIPPLE-SPOTLIGHT') == 1, 'ISOframe Ripple Spotlight is on the parts list')
check(qty_new.call('RIPPLE-SCREEN') == 1, 'ISOframe Ripple Media Screen is on the parts list')
check(qty_new.call('RIPPLE-CASE-COUNTER') == 1, 'Case to Counter is on the parts list')
check(qty_new.call('RIPPLE-TUBE-COUNTER') == 1, 'Tube to Counter is on the parts list')
check(qty_new.call('FABRIC-COUNTER-SMALL-PLAIN') == 1, 'a Fabric counter with no shelf is on the parts list')
check(qty_new.call('FABRIC-COUNTER-LARGE-SHELF-DOOR') == 1, 'a Fabric counter with a shelf and a door is on the parts list')
check(scan_new.warnings.none? { |w| w =~ /Spotlight|Media Screen|Case to Counter|Tube to Counter/ },
      'those placed items are counted, not skipped')
%w[RIPPLE-SPOTLIGHT RIPPLE-SCREEN RIPPLE-CASE-COUNTER RIPPLE-TUBE-COUNTER
   FABRIC-COUNTER-SMALL-PLAIN FABRIC-COUNTER-MEDIUM-PLAIN FABRIC-COUNTER-LARGE-PLAIN
   FABRIC-COUNTER-SMALL-SHELF-DOOR FABRIC-COUNTER-MEDIUM-SHELF-DOOR FABRIC-COUNTER-LARGE-SHELF-DOOR].each do |code|
  row = real.by_code[code]
  check(row && !row.description.to_s.empty? && row.weight.nil? && row.price_gbp.nil? && row.case_fill.nil?,
        "#{code} has a description and a blank weight, GBP, and case fill")
end
check(P::Report.carry_cases_from(25) == 1, '25 percent of a case still needs one case')
check(P::Report.carry_cases_from(100) == 1, '100 percent is one case')
check(P::Report.carry_cases_from(125) == 2, '125 percent rounds up to two cases')
check(P::Report.carry_cases_from(nil).nil?, 'no case fill entered means the case count is not invented')
fill_text = <<~CSV
  part_code,description,product,count_rule,weight_kg_per_unit,notes,supplier_part_no,price_gbp,case_fill
  RIPPLE-MODULE,Mod,Ripple,each,0,,,,25
  RIPPLE-SPOTLIGHT,Spot,Ripple,each,0,,,,25
CSV
fill_rep = P::Report.build(scan_new, P::PartsTable.from_text(fill_text))
check(approx(fill_rep[:total_case_fill], 125), 'case fill adds 25 percent for each placed module and spotlight')
check(fill_rep[:carry_cases] == 2, 'the parts report rounds that total up to two carry cases')

# ---- Empty model ----------------------------------------------------------
rep_e = P::Report.build(P::Scanner.scan(FakeModel.new([])), real)
check(rep_e[:empty] && rep_e[:lines].empty? && rep_e[:total_weight_kg] == 0.0, 'empty model produces an empty report')

puts
if $failures.empty?
  puts 'ALL OK'
else
  puts "#{$failures.size} FAILURE(S)"
  exit 1
end
