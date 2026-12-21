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
require File.join(PARTS, 'publish.rb')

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
oval_shelf = inst({ 'range' => 'wave', 'type' => 'extension', 'height' => 'midi', 'oval_shelving' => '1' }, wave_parts.call, nil, 'Oval shelving')
isobar = inst({ 'range' => 'isobar', 'type' => 'isobar_module' }, [grp('ISObar Graphic', 800, 20, 2000)], nil, 'ISObar')
isobar30 = inst({ 'range' => 'isobar', 'type' => 'isobar_module', 'isobar_angle' => '30', 'isobar_role' => 'starter' }, [], nil, 'ISObar 30 starter')
ripple_rear = inst({ 'range' => 'ripple', 'type' => 'ripple_panel', 'ripple_kind' => 'panel' }, [grp('Ripple Rear Graphic')], nil, 'Ripple rear')
ripple_screen = inst({ 'ripple_acc' => 'screen' }, [], nil, 'Ripple screen')
side_dl = inst({ 'fabric_side_foot' => '1', 'fabric_side_foot_place' => 'double_left' })
side_dr = inst({ 'fabric_side_foot' => '1', 'fabric_side_foot_place' => 'double_right' })
side_wl = inst({ 'fabric_side_foot' => '1', 'fabric_side_foot_place' => 'wall_left' })
side_wr = inst({ 'fabric_side_foot' => '1', 'fabric_side_foot_place' => 'wall_right' })
mid_d = inst({ 'fabric_mid_foot' => '1', 'fabric_mid_foot_kind' => 'double' })
mid_s = inst({ 'fabric_mid_foot' => '1', 'fabric_mid_foot_kind' => 'single' })
hold_d = inst({ 'fabric_screen_holder' => '1', 'fabric_screen_holder_kind' => 'double' })
hold_s = inst({ 'fabric_screen_holder' => '1', 'fabric_screen_holder_kind' => 'single' })
hold_p = inst({ 'fabric_screen_holder' => '1', 'fabric_screen_holder_kind' => 'postmount' })

# A user group containing one more Wave extension (nested ISOframe item is found).
nested_ext = inst({ 'range' => 'wave', 'type' => 'extension', 'height' => 'midi' }, wave_parts.call(flexi: true))
user_group = Sketchup::Group.new(name: 'my stuff', entities: [nested_ext])

model = FakeModel.new([
  starter, ext_maxi, keyboard, oval, screen, floor, fabric, fab_join, fab_quad, fab_counter,
  lum_a, lum_b, lum_c, lum_join, unknown, user_group, oval_shelf, isobar, isobar30, ripple_rear,
  ripple_screen, side_dl, side_dr, side_wl, side_wr, mid_d, mid_s, hold_d, hold_s, hold_p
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
check(by['WAVE-STARTER-MIDI'].first.graphic_qty == 1 && by['WAVE-STARTER-MIDI'].first.graphic_unit == 'drops',
      'a Wave module counts graphic drops, not area')
check(by['WAVE-EXTENSION-MAXI'].first.graphic_qty == 1, 'a Wave extension with one panel is one drop')
%w[WAVE-POST WAVE-FOOT WAVE-FLEXILINK WAVE-GRAPHIC FABRIC-POST FABRIC-RAIL-TOP FABRIC-RAIL-BOTTOM
   FABRIC-BRACE FABRIC-GRAPHIC-FRONT FABRIC-GRAPHIC-REAR LUMEN-FOOT LUMEN-FRAME LUMEN-GRAPHIC-FRONT
   LUMEN-GRAPHIC-REAR LUMEN-JOIN-POST].each do |code|
  check(!by.key?(code), "#{code} is inside a module and is not listed")
end
check(total.call('WAVE-LIGHT-FLOOD') == 1, 'flood light counted from the light_left flag only')
check(total.call('WAVE-TABLE-KEYBOARD') == 1, 'keyboard table sibling counted')
check(by['WAVE-TABLE-KEYBOARD'].first.graphic_unit == 'drops' && by['WAVE-TABLE-KEYBOARD'].first.graphic_qty == 1,
      'a Wave table attachment counts one graphic wrap')
check(total.call('WAVE-COUNTER-OVAL') == 1, 'oval counter counted')
check(by['WAVE-COUNTER-OVAL'].first.graphic_unit == 'drops' && by['WAVE-COUNTER-OVAL'].first.graphic_qty == 1,
      'a free-standing counter counts one graphic wrap')
check(total.call('WAVE-SCREEN-SMALL') == 1, 'media screen counted')
check(by['WAVE-SCREEN-SMALL'].first.graphic_qty == 0 && by['WAVE-SCREEN-SMALL'].first.graphic_unit == 'drops',
      'a media screen holder has a graphic count of 0')
check(total.call('OVAL-SHELVING-MIDI') == 1, 'Oval shelving is its own line')
check(by['OVAL-SHELVING-MIDI'].first.graphic_unit == 'drops' && by['OVAL-SHELVING-MIDI'].first.graphic_qty == 0,
      'an Oval shelving extension has a graphic count of 0')
check(!by.key?('WAVE-EXTENSION-MIDI') || by['WAVE-EXTENSION-MIDI'].none? { |u| u.source == 'Oval shelving' },
      'Oval shelving is not counted again as a Wave extension')
check(!by.keys.any? { |k| k =~ /floor/i }, 'floorspace group is ignored')

check(total.call('FABRIC-STARTER-MIDI') == 1, 'a Fabric wall counts one starter module')
check(total.call('FABRIC-EXT-1000-MIDI') == 1, 'a 1900 mm Fabric wall counts one 1000 mm extension')
starter_gfx = by['FABRIC-STARTER-MIDI'].first
check(starter_gfx.graphic_unit == 'm2' && approx(starter_gfx.graphic_qty, 1.8 * 2.27, 0.02),
      'Fabric graphic quantity is area, split across the modules, front and rear')
check(by['FABRIC-EXT-1000-MIDI'].first.graphic_unit == 'm2', 'a Fabric extension uses square metres')
check(total.call('FABRIC-JOIN-SQUARE') == 1 && total.call('FABRIC-QUADRANT') == 1, 'Fabric joins are one each, not pieces')
check(total.call('FABRIC-BASE-SIDE-DOUBLE') == 2, 'double side base supports share one part')
check(total.call('FABRIC-BASE-SIDE-SINGLE-LEFT') == 1 && total.call('FABRIC-BASE-SIDE-SINGLE-RIGHT') == 1,
      'single side base supports are separate parts')
check(total.call('FABRIC-BASE-MID-DOUBLE') == 1 && total.call('FABRIC-BASE-MID-SINGLE') == 1,
      'mid base supports are counted')
check(total.call('FABRIC-MEDIA-SCREEN-HOLDER-DOUBLE') == 1 &&
      total.call('FABRIC-MEDIA-SCREEN-HOLDER-SINGLE') == 1 &&
      total.call('FABRIC-MEDIA-SCREEN-HOLDER-POSTMOUNT') == 1,
      'fabric media screen holders are counted')
%w[FABRIC-MEDIA-SCREEN-HOLDER-DOUBLE FABRIC-MEDIA-SCREEN-HOLDER-SINGLE
   FABRIC-MEDIA-SCREEN-HOLDER-POSTMOUNT].each do |code|
  check(by[code].all? { |u| u.graphic_qty == 0 && u.graphic_unit == 'drops' },
        "#{code} has a graphic count of 0")
end
%w[FABRIC-BASE-SIDE-DOUBLE FABRIC-BASE-SIDE-SINGLE-LEFT FABRIC-BASE-MID-SINGLE].each do |code|
  check(by[code].all? { |u| u.graphic_qty == 0 && u.graphic_unit == 'drops' },
        "#{code} has a graphic count of 0")
end
check(total.call('RIPPLE-SCREEN') == 1 && by['RIPPLE-SCREEN'].first.graphic_qty == 0,
      'a Ripple media screen has a graphic count of 0')
check(total.call('FABRIC-COUNTER-MEDIUM-ENCLOSED') == 1, 'Fabric counter medium/enclosed counted')
check(by['FABRIC-COUNTER-MEDIUM-ENCLOSED'].first.graphic_unit == 'drops' &&
      by['FABRIC-COUNTER-MEDIUM-ENCLOSED'].first.graphic_qty == 1,
      'a Fabric counter counts one graphic wrap')

check(total.call('LUMEN-MODULE-800-MIDI') == 2 && total.call('LUMEN-MODULE-900-MAXI') == 1, 'Lumen modules by width x height')
check(by['LUMEN-MODULE-800-MIDI'].all? { |u| u.graphic_unit == 'm2' } &&
      approx(by['LUMEN-MODULE-800-MIDI'].sum(&:graphic_qty), 2 * 1.6 * 2.27, 0.05),
      'Lumen graphic quantity is the front and rear area')
check(total.call('LUMEN-JOIN-STRAIGHT') == 1, 'one Straight join detected where modules A and B touch collinearly')
check(total.call('LUMEN-JOIN-INTERNAL-90') == 1, 'Internal 90 join is one accessory')
check(total.call('ISOBAR-MODULE') == 1 && by['ISOBAR-MODULE'].first.graphic_qty == 1 &&
      by['ISOBAR-MODULE'].first.graphic_unit == 'drops', 'ISObar counts graphic drops')
check(total.call('ISOBAR-30-STARTER') == 1 && by['ISOBAR-30-STARTER'].first.graphic_qty == 1 &&
      by['ISOBAR-30-STARTER'].first.graphic_unit == 'drops',
      'a 30 degree ISObar module counts one graphic')
check(total.call('RIPPLE-MODULE') == 1 && by['RIPPLE-MODULE'].first.graphic_qty == 2,
      'a Ripple module with a rear graphic is two drops')
check(scan.warnings.any? { |w| w =~ /mystery/ }, 'unrecognised ISOframe item surfaces as a warning')

# ---- Parts table -----------------------------------------------------------
real = P::PartsTable.load_file(File.join(PARTS, 'parts_table.csv'))
check(real.problems.empty?, "shipped parts_table.csv parses cleanly #{real.problems.inspect}")
check(real.rows.size >= 50, "shipped table has #{real.rows.size} rows")
check(real.rows.all? { |r| %w[each per_metre per_m2].include?(r.rule) }, 'every row has a valid count_rule')
check(real.rows.none?(&:weighed?), 'shipped table carries no invented weights (all 0)')
missing = by.keys.reject { |k| real.by_code.key?(k) }
check(missing.empty?, "every scanned part_code exists in the shipped table (missing: #{missing.inspect})")
check(real.rows.none? { |r| r.notes =~ /[$£€]/ }, 'no currency symbols in the shipped notes')
heads = File.read(File.join(PARTS, 'parts_table.csv')).lines.first.strip
check(heads == 'part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,case_fill,supplier_part_no,notes',
      'table header columns')
check(!heads.include?('description'), 'the parts table has no description column')
check(real.by_code['WAVE-STARTER-MIDI'].graphic_price.nil? && real.by_code['WAVE-STARTER-MIDI'].graphic_weight.nil?,
      'a Wave module leaves graphic GBP and graphic weight blank')
check(real.by_code['WAVE-LIGHT-FLOOD'].graphic_price == :na && real.by_code['WAVE-LIGHT-FLOOD'].graphic_weight == :na,
      'an item with no graphic is n/a')
check(real.by_code['WAVE-TABLE-KEYBOARD'].graphic_price.nil? && real.by_code['WAVE-TABLE-KEYBOARD'].graphic_weight.nil?,
      'a Wave table wrap leaves graphic GBP and graphic weight blank')
check(real.by_code['WAVE-COUNTER-OVAL'].graphic_price.nil?,
      'a free-standing counter wrap leaves graphic GBP blank')
check(real.by_code['OVAL-SHELVING-MIDI'].graphic_price.nil? && real.by_code['OVAL-SHELVING-MIDI'].graphic_weight.nil? &&
      real.by_code['OVAL-SHELVING-MIDI'].supplier_part_no.to_s.empty?,
      'an Oval shelving extension leaves graphic GBP, graphic weight, and the part number blank')
%w[FABRIC-BASE-SIDE-DOUBLE FABRIC-BASE-SIDE-SINGLE-LEFT FABRIC-BASE-SIDE-SINGLE-RIGHT
   FABRIC-BASE-MID-DOUBLE FABRIC-BASE-MID-SINGLE
   FABRIC-MEDIA-SCREEN-HOLDER-DOUBLE FABRIC-MEDIA-SCREEN-HOLDER-SINGLE
   FABRIC-MEDIA-SCREEN-HOLDER-POSTMOUNT].each do |code|
  row = real.by_code[code]
  check(row && row.weight.nil? && row.price_gbp.nil? && row.graphic_weight == :na &&
        row.graphic_price == :na && row.case_fill.nil?,
        "#{code} is listed with a blank price and weight and no graphic")
end
%w[ISOBAR-30-STARTER ISOBAR-30-EXTENSION ISOBAR-30-END].each do |code|
  row = real.by_code[code]
  check(row && row.graphic_price.nil? && row.graphic_weight.nil?,
        "#{code} leaves the graphic price and weight blank")
end
%w[WAVE-COUNTER-OVAL-SHELF WAVE-COUNTER-KIDNEY-SHELF WAVE-COUNTER-LARGE-CIRCULAR-SHELF
   WAVE-COUNTER-LARGE-RECTANGULAR-SHELF WAVE-COUNTER-SMALL-RECTANGULAR-SHELF
   FABRIC-STOARAGE-ROOM-MODULE-LEFT FABRIC-STOARAGE-ROOM-MODULE-RIGHT
   FABRIC-CEILING-MODULE FABRIC-CEILING-MODULE-LUMEN
   RIPPLE-MODULE-DOUBLE-SIDED-GRAPHIC].each do |code|
  row = real.by_code[code]
  check(row && row.weight.nil? && row.price_gbp.nil? && row.graphic_weight.nil? &&
        row.graphic_price.nil? && row.case_fill.nil? && row.graphic_weight != :na,
        "#{code} is a blank row for an item that is not drawn yet")
end
%w[FABRIC-COUNTER-SMALL-PLAIN FABRIC-COUNTER-MEDIUM-SHELF FABRIC-COUNTER-LARGE-SHELF-DOOR
   RIPPLE-CASE-COUNTER RIPPLE-TUBE-COUNTER].each do |code|
  row = real.by_code[code]
  check(row && row.graphic_price.nil? && row.graphic_weight.nil?,
        "#{code} leaves the graphic wrap price and weight blank")
end
check(real.rows.all? { |r| r.rule == 'each' }, 'every shipped row is one each')
all_codes = %w[mini midi maxi].flat_map { |h| ["WAVE-STARTER-#{h.upcase}", "WAVE-EXTENSION-#{h.upcase}"] } +
            %w[small medium large].product(%w[ENCLOSED SHELF DOOR]).map { |s, v| "FABRIC-COUNTER-#{s.upcase}-#{v}" } +
            [800, 900, 1000].product(%w[MIDI MAXI]).map { |w, h| "LUMEN-MODULE-#{w}-#{h}" } +
            %w[KEYBOARD SEMI-CIRCULAR SQUARE].map { |k| "WAVE-TABLE-#{k}" } +
            %w[OVAL KIDNEY LARGE-CIRCULAR LARGE-RECTANGULAR SMALL-RECTANGULAR].map { |k| "WAVE-COUNTER-#{k}" } +
            %w[SMALL LARGE].map { |k| "WAVE-SCREEN-#{k}" } +
            %w[MINI MIDI MAXI].map { |h| "OVAL-SHELVING-#{h}" } +
            %w[FABRIC-BASE-SIDE-DOUBLE FABRIC-BASE-SIDE-SINGLE-LEFT FABRIC-BASE-SIDE-SINGLE-RIGHT
               FABRIC-BASE-MID-DOUBLE FABRIC-BASE-MID-SINGLE
               FABRIC-MEDIA-SCREEN-HOLDER-DOUBLE FABRIC-MEDIA-SCREEN-HOLDER-SINGLE
               FABRIC-MEDIA-SCREEN-HOLDER-POSTMOUNT] +
            %w[MIDI MAXI SUPER-MAXI ULTRA-MAXI].flat_map { |h|
              ["FABRIC-STARTER-#{h}"] + [1000, 750, 500, 250].map { |w| "FABRIC-EXT-#{w}-#{h}" }
            } +
            %w[RIPPLE-MODULE RIPPLE-LINK ISOBAR-MODULE
               ISOBAR-30-STARTER ISOBAR-30-EXTENSION ISOBAR-30-END
               ISOBAR-STRAIGHT-STARTER ISOBAR-STRAIGHT-EXTENSION ISOBAR-STRAIGHT-END]
check(all_codes.all? { |c| real.by_code.key?(c) }, 'table lists every module / accessory the scanner can emit')
%w[WAVE-POST WAVE-FOOT WAVE-GRAPHIC FABRIC-POST LUMEN-FOOT LUMEN-FRAME LUMEN-GRAPHIC-FRONT].each do |code|
  check(!real.by_code.key?(code), "#{code} is not a catalogue row")
end

csv = P::CsvLite.parse("a,b\r\n\"x,1\",\"say \"\"hi\"\"\"\r\n")
check(csv == [%w[a b], ['x,1', 'say "hi"']], 'CSV reader handles quotes/commas')
check(P::CsvLite.generate([['a,b', 'c']], bom: false, eol: "\n") == "\"a,b\",c\n", 'CSV writer quotes commas')

# ---- Report: shipped table (all weights 0) --------------------------------
rep0 = P::Report.build(scan, real)
st = rep0[:lines].group_by { |l| l[:status] }
check(rep0[:total_weight_kg].nil?, 'blank weights add nothing, so the total weight stays blank')
check(rep0[:column_totals][:qty].to_f > 0, 'the quantity column still has a total')
check(rep0[:unweighted_count] > 0 && st['UNWEIGHTED'], 'UNWEIGHTED lines flagged')
check(rep0[:unweighted_count] == st['UNWEIGHTED'].size, 'unweighted count at the bottom matches flagged lines')
check(rep0[:lines].none? { |l| l[:part_code] =~ /POST|FOOT|FLEXILINK|GRAPHIC|FRAME|RAIL|BRACE/ &&
        l[:part_code] !~ /SCREEN-HOLDER/ },
      'a module with no weight is still one line, not its pieces')
wave = rep0[:lines].find { |l| l[:part_code] == 'WAVE-STARTER-MIDI' }
check(wave && wave[:graphic_unit] == 'drops' && wave[:graphic_qty] == 1, 'the report shows the Wave drop count on the row')
fab = rep0[:lines].find { |l| l[:part_code] == 'FABRIC-STARTER-MIDI' }
check(fab && fab[:graphic_unit] == 'm2' && fab[:graphic_qty].to_f > 0, 'the report shows Fabric graphics as an area')
check(rep0[:lines].none? { |l| l.key?(:description) }, 'the report has no description column')
check(!P::Report::HEADER.include?('Description'), 'the report header has no description column')

# ---- Report: weighted table (assembly vs component weighting) --------------
weighted_text = <<~CSV
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,case_fill,supplier_part_no,notes
  WAVE-STARTER-MIDI,Wave,each,12.5,100,0.4,10,,SKU-1,
  WAVE-EXTENSION-MAXI,Wave,each,,,,,25,,
  WAVE-EXTENSION-MIDI,Wave,per_metre,,,,,,
  WAVE-LIGHT-FLOOD,Wave,each,1,4,n/a,n/a,,,
  FABRIC-STARTER-MIDI,Fabric,each,,,0.2,8,,,
  LUMEN-MODULE-800-MIDI,Lumen,each,9,,,,,,
CSV
wt = P::PartsTable.from_text(weighted_text)
rep = P::Report.build(scan, wt)
line = ->(code) { rep[:lines].find { |l| l[:part_code] == code } }
check(line.call('WAVE-STARTER-MIDI')[:status] == 'OK' && approx(line.call('WAVE-STARTER-MIDI')[:total_weight_kg], 12.5),
      'weighted module = one weighed line')
check(line.call('WAVE-POST').nil?, 'posts are not listed beside a module')
check(line.call('WAVE-STARTER-MIDI')[:graphic_qty] == 1 && approx(line.call('WAVE-STARTER-MIDI')[:graphic_line_price], 10),
      'Wave graphic price is the drop count times the graphic GBP')
check(approx(line.call('WAVE-STARTER-MIDI')[:graphic_total_weight_kg], 0.4), 'Wave graphic weight uses the drop count')
check(line.call('WAVE-STARTER-MIDI')[:unit_price] == 100.0, 'module price stays separate from the graphic price')
check(line.call('WAVE-EXTENSION-MIDI')[:status] == 'RULE MISMATCH', 'table rule differing from the scanner is flagged, not weighed')
check(line.call('WAVE-LIGHT-FLOOD')[:graphic_price] == 'n/a' && line.call('WAVE-LIGHT-FLOOD')[:graphic_line_price].nil?,
      'n/a graphics add nothing')
wrap_text = <<~CSV
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp
  WAVE-TABLE-KEYBOARD,Wave,each,,,n/a,30
  WAVE-COUNTER-OVAL,Wave,each,,,,12
CSV
wrap_rep = P::Report.build(scan, P::PartsTable.from_text(wrap_text))
wrap_line = ->(code) { wrap_rep[:lines].find { |l| l[:part_code] == code } }
check(wrap_line.call('WAVE-TABLE-KEYBOARD')[:graphic_qty] == 1 &&
      wrap_line.call('WAVE-TABLE-KEYBOARD')[:graphic_weight] == 'n/a' &&
      approx(wrap_line.call('WAVE-TABLE-KEYBOARD')[:graphic_line_price], 30),
      'a wrap price shows even when the graphic weight cell is still n/a')
check(approx(wrap_line.call('WAVE-COUNTER-OVAL')[:graphic_line_price], 12),
      'a free-standing counter wrap price shows on that row')
check(approx(wrap_rep[:total_graphic_price], 42), 'table and counter wrap prices are in the graphics total')
fab_line = line.call('FABRIC-STARTER-MIDI')
check(fab_line[:graphic_unit] == 'm2' && approx(fab_line[:graphic_line_price], fab_line[:graphic_qty] * 8),
      'Fabric graphic price uses the area')
check(line.call('LUMEN-MODULE-800-MIDI')[:qty] == 2 && approx(line.call('LUMEN-MODULE-800-MIDI')[:total_weight_kg], 18),
      'two Lumen modules stay one row and are not opened into frames or feet')
check(line.call('WAVE-STARTER-MIDI')[:part_no] == 'SKU-1', 'supplier part number carried through')
check(P::Report.header_row.include?('Part number'), 'the report labels supplier_part_no as the part number')
oval_text = <<~CSV
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,case_fill,supplier_part_no,notes
  OVAL-SHELVING-MIDI,Wave,each,,,n/a,22,,OV-42,
  WAVE-LIGHT-FLOOD,Wave,each,,,,,,
CSV
oval_rep = P::Report.build(scan, P::PartsTable.from_text(oval_text))
oval_line = oval_rep[:lines].find { |l| l[:part_code] == 'OVAL-SHELVING-MIDI' }
light_blank = oval_rep[:lines].find { |l| l[:part_code] == 'WAVE-LIGHT-FLOOD' }
check(oval_line[:graphic_qty] == 0 && oval_line[:graphic_weight] == 'n/a' &&
      oval_line[:graphic_line_price].to_f == 0 && oval_line[:part_no] == 'OV-42',
      'an Oval shelving row keeps a graphic count of 0, and the typed part number is kept')
check(light_blank[:part_no] == '', 'a blank part number stays blank')
check(oval_rep[:total_graphic_price].to_f == 0, 'a graphic count of 0 adds nothing to the graphics total')
check(P::Report.to_csv(oval_rep).include?('Part number') && P::Report.to_csv(oval_rep).include?('OV-42'),
      'the exported CSV shows the part number')
pdf_cols = P::Publish.parts_columns('GBP')
pdf_cells = P::Publish.parts_cells(oval_line, 'GBP')
pdf_totals = P::Publish.parts_total_cells(oval_rep[:column_totals], oval_rep)
check(pdf_cols[1][1] == 'Part number' && pdf_cells[1] == 'OV-42' && pdf_totals[1] == '' &&
      pdf_cols.size == pdf_cells.size && pdf_cols.size == pdf_totals.size,
      'the Publish PDF shows the part number and leaves the total cell blank')
check(line.call('WAVE-TABLE-KEYBOARD')[:status] == 'NOT IN TABLE', 'part missing from table is flagged NOT IN TABLE')
sum_w = rep[:lines].sum { |l| l[:total_weight_kg] || 0 }
check(sum_w > 0 && approx(rep[:total_weight_kg], sum_w), 'total weight = sum of weighed lines (and is not zero)')
check(rep[:not_in_table_count] > 0 && rep[:unweighted_count] >= rep[:not_in_table_count], 'unweighted count includes not-in-table')
check(approx(rep[:total_graphic_price], 10 + fab_line[:graphic_line_price]), 'total graphics price adds the rows that have one')
totals = rep[:column_totals]
check(totals[:line_price] == 104.0, 'total price adds the module line prices and skips blanks')
check(approx(totals[:total_weight_kg], 12.5 + 1 + 18), 'total weight adds the module total weights')
check(approx(totals[:graphic_weight], 0.6), 'graphic weights add, and n/a adds nothing')
check(totals[:graphic_price] == 18.0, 'graphic unit prices add, and n/a adds nothing')
check(totals[:graphic_drops] && totals[:graphic_m2], 'drop counts and square metres are totalled apart')
check(totals[:case_fill] == 25.0 && totals[:line_case_fill] == 25.0 && rep[:carry_cases] == 1,
      'case fill shows the summed percent and still rounds up to cases')
check(P::Report.to_csv(rep).include?('Total,'), 'the CSV puts a total under the columns')

# ---- Output ---------------------------------------------------------------
if ENV['PARTS_DUMP_JSON']
  require 'json'
  dump = ENV['PARTS_DUMP_SHIPPED'] ? rep0 : rep
  File.write(ENV['PARTS_DUMP_JSON'], JSON.generate(dump.merge(tsv: P::Report.to_tsv(dump))))
end
csv_out = P::Report.to_csv(rep)
check(csv_out.start_with?("\uFEFF"), 'CSV has a BOM so Excel reads it as UTF-8')
check(csv_out.include?('TOTAL MODULE WEIGHT (kg)') && csv_out.include?('TOTAL GRAPHICS PRICE'),
      'CSV carries module weight and total graphics price')
check(!csv_out.include?('Description'), 'CSV has no description column')
reparsed = P::CsvLite.parse(csv_out)
check(reparsed[1] == P::Report::HEADER, 'CSV header row round-trips')
tsv = P::Report.to_tsv(rep)
check(tsv.lines.first.strip.start_with?('ISOframe Parts List') && tsv.include?("\t"), 'clipboard text is tab separated')

# ---- Pricing seam ---------------------------------------------------------
check(P::Pricing.lookup('WAVE-LIGHT-FLOOD', 'lic').nil?, 'Pricing.lookup returns nil for now')
check(rep[:lines].all? { |l| l[:part_code] == 'WAVE-STARTER-MIDI' || l[:part_code] == 'WAVE-LIGHT-FLOOD' || l[:unit_price].nil? },
      'only rows with a module GBP show a module price')
P::Pricing.provider = ->(code, lic) { code == 'WAVE-LIGHT-FLOOD' && lic == 'KEY' ? 4.0 : nil }
rep_p = P::Report.build(scan, wt, licence: 'KEY')
light = rep_p[:lines].find { |l| l[:part_code] == 'WAVE-LIGHT-FLOOD' }
check(light[:unit_price] == 4.0 && approx(light[:line_price], 4.0), 'a plugged-in provider prices lines without any other change')
P::Pricing.provider = ->(*) { raise 'server down' }
check(P::Pricing.lookup('X').nil?, 'provider errors fall back to nil')
P::Pricing.provider = nil

require File.join(PARTS, 'rates.rb')
gbp_text = <<~CSV
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp
  WAVE-LIGHT-FLOOD,Wave,each,0.4,8.50,n/a,n/a
  WAVE-STARTER-MIDI,Wave,each,,,,10
CSV
gbp_table = P::PartsTable.from_text(gbp_text)
book = P::Rates.load_for(nil)
rep_eur = P::Report.build(scan, gbp_table, currency: 'EUR', rates: book)
light_eur = rep_eur[:lines].find { |l| l[:part_code] == 'WAVE-LIGHT-FLOOD' }
starter_eur = rep_eur[:lines].find { |l| l[:part_code] == 'WAVE-STARTER-MIDI' }
check(light_eur && (light_eur[:unit_price] - 9.95).abs < 0.001, 'a GBP price is shown in EUR at the yearly rate')
check(starter_eur && (starter_eur[:graphic_price] - 11.70).abs < 0.001, 'graphic GBP is converted with the same yearly rate')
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
%w[FABRIC-COUNTER-SMALL-PLAIN FABRIC-COUNTER-LARGE-SHELF-DOOR RIPPLE-CASE-COUNTER RIPPLE-TUBE-COUNTER].each do |code|
  use = by_new[code].first
  check(use && use.graphic_unit == 'drops' && use.graphic_qty == 1, "#{code} counts one graphic wrap")
end
check(by_new['RIPPLE-SPOTLIGHT'].first.graphic_unit.nil?,
      'a Ripple spotlight still has no graphic wrap')
check(by_new['RIPPLE-SCREEN'].first.graphic_qty == 0 && by_new['RIPPLE-SCREEN'].first.graphic_unit == 'drops',
      'a Ripple media screen has a graphic count of 0')
more_wrap = <<~CSV
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp
  FABRIC-COUNTER-SMALL-PLAIN,Fabric,each,,,n/a,20
  FABRIC-COUNTER-LARGE-SHELF-DOOR,Fabric,each,,,0.5,15
  RIPPLE-CASE-COUNTER,Ripple,each,,,,8
  RIPPLE-TUBE-COUNTER,Ripple,each,,,n/a,9
  RIPPLE-SPOTLIGHT,Ripple,each,,,n/a,n/a
CSV
more_rep = P::Report.build(scan_new, P::PartsTable.from_text(more_wrap))
more_line = ->(code) { more_rep[:lines].find { |l| l[:part_code] == code } }
check(more_line.call('FABRIC-COUNTER-SMALL-PLAIN')[:graphic_qty] == 1 &&
      more_line.call('FABRIC-COUNTER-SMALL-PLAIN')[:graphic_weight] == 'n/a' &&
      approx(more_line.call('FABRIC-COUNTER-SMALL-PLAIN')[:graphic_line_price], 20),
      'a Fabric counter wrap price shows when the graphic weight cell is still n/a')
check(approx(more_line.call('FABRIC-COUNTER-LARGE-SHELF-DOOR')[:graphic_total_weight_kg], 0.5) &&
      approx(more_line.call('FABRIC-COUNTER-LARGE-SHELF-DOOR')[:graphic_line_price], 15),
      'a Fabric counter with a shelf and a door prices and weighs its wrap')
check(approx(more_line.call('RIPPLE-CASE-COUNTER')[:graphic_line_price], 8) &&
      approx(more_line.call('RIPPLE-TUBE-COUNTER')[:graphic_line_price], 9),
      'Case to Counter and Tube to Counter wrap prices show on those rows')
check(more_line.call('RIPPLE-SPOTLIGHT')[:graphic_line_price].nil?, 'a spotlight still adds no graphic price')
check(approx(more_rep[:total_graphic_price], 52), 'Fabric and Ripple counter wrap prices are in the graphics total')
check(approx(more_rep[:total_graphic_weight_kg], 0.5), 'only a numeric graphic weight is in the graphics weight total')
check(scan_new.warnings.none? { |w| w =~ /Spotlight|Media Screen|Case to Counter|Tube to Counter/ },
      'those placed items are counted, not skipped')
%w[RIPPLE-SPOTLIGHT RIPPLE-SCREEN].each do |code|
  row = real.by_code[code]
  check(row && row.weight.nil? && row.price_gbp.nil? && row.case_fill.nil? && row.graphic_price == :na,
        "#{code} has a blank weight, GBP, and case fill, and no graphic")
end
%w[RIPPLE-CASE-COUNTER RIPPLE-TUBE-COUNTER
   FABRIC-COUNTER-SMALL-PLAIN FABRIC-COUNTER-MEDIUM-PLAIN FABRIC-COUNTER-LARGE-PLAIN
   FABRIC-COUNTER-SMALL-SHELF-DOOR FABRIC-COUNTER-MEDIUM-SHELF-DOOR FABRIC-COUNTER-LARGE-SHELF-DOOR].each do |code|
  row = real.by_code[code]
  check(row && row.weight.nil? && row.price_gbp.nil? && row.case_fill.nil? && row.graphic_price.nil?,
        "#{code} has a blank weight, GBP, case fill, and graphic wrap price")
end
check(P::Report.carry_cases_from(25) == 1, '25 percent of a case still needs one case')
check(P::Report.carry_cases_from(100) == 1, '100 percent is one case')
check(P::Report.carry_cases_from(125) == 2, '125 percent rounds up to two cases')
check(P::Report.carry_cases_from(nil).nil?, 'no case fill entered means the case count is not invented')
fill_text = <<~CSV
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,case_fill
  RIPPLE-MODULE,Ripple,each,,,,,25
  RIPPLE-SPOTLIGHT,Ripple,each,, ,n/a,n/a,25
CSV
fill_rep = P::Report.build(scan_new, P::PartsTable.from_text(fill_text))
check(approx(fill_rep[:total_case_fill], 125), 'case fill adds 25 percent for each placed module and spotlight')
check(fill_rep[:carry_cases] == 2, 'the parts report rounds that total up to two carry cases')

# ---- Empty model ----------------------------------------------------------
rep_e = P::Report.build(P::Scanner.scan(FakeModel.new([])), real)
check(rep_e[:empty] && rep_e[:lines].empty? && rep_e[:total_weight_kg].nil?, 'empty model produces an empty report')

puts
if $failures.empty?
  puts 'ALL OK'
else
  puts "#{$failures.size} FAILURE(S)"
  exit 1
end
