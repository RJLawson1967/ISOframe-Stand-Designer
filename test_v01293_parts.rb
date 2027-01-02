# frozen_string_literal: true
# v0.1.293: two Fabric join square Midi parts count as two. No SketchUp.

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

class Numeric
  def mm
    self / 25.4
  end
end

module Geom
  class Point3d
    attr_reader :x, :y, :z
    def initialize(x = 0, y = 0, z = 0)
      @x = x.to_f
      @y = y.to_f
      @z = z.to_f
    end
  end

  class Vector3d
    attr_reader :x, :y, :z
    def initialize(x = 0, y = 0, z = 0)
      @x = x.to_f
      @y = y.to_f
      @z = z.to_f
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

module Sketchup
  class Bounds
    def initialize(w_mm, d_mm, h_mm)
      @w = w_mm.mm
      @d = d_mm.mm
      @h = h_mm.mm
    end
    def width; @w; end
    def depth; @d; end
    def height; @h; end
  end

  class Definition
    attr_reader :entities, :bounds, :name, :instances
    def initialize(name, entities = [], bounds = nil)
      @name = name
      @entities = entities
      @bounds = bounds || Bounds.new(0, 0, 0)
      @instances = []
    end
  end

  class Entity
    attr_accessor :name
    attr_reader :persistent_id
    def initialize(name: '', attrs: nil, pid: nil)
      @name = name
      @attrs = attrs
      @valid = true
      @persistent_id = pid
    end
    def valid?; @valid; end
    def attribute_dictionary(dict)
      @attrs && !@attrs.empty? && dict == 'ISOframe_StandDesigner' ? @attrs : nil
    end
    def get_attribute(dict, key, default = nil)
      return default unless dict == 'ISOframe_StandDesigner' && @attrs
      @attrs.fetch(key, default)
    end
  end

  class Group < Entity
    attr_reader :transformation, :bounds, :definition
    def initialize(name: '', attrs: nil, bounds: nil, entities: [], transformation: nil, pid: nil, defn_name: nil)
      super(name: name, attrs: attrs, pid: pid)
      @transformation = transformation || Geom::Transformation.new
      @bounds = bounds
      @definition = Definition.new(defn_name || name, entities, bounds)
      @definition.instances << self
    end
  end

  class ComponentInstance < Group; end

  class Model; end
end

require File.join(PARTS, 'keys.rb')
require File.join(PARTS, 'csv_lite.rb')
require File.join(PARTS, 'pricing.rb')
require File.join(PARTS, 'table.rb')
require File.join(PARTS, 'scanner.rb')
require File.join(PARTS, 'report.rb')
require File.join(PARTS, 'rates.rb')

P = ISOframe::StandDesigner::Parts

def join_attrs
  { 'range' => 'fabric', 'type' => 'fabric_join', 'fabric_join_kind' => 'square_post', 'height' => 'midi' }
end

join_a = Sketchup::ComponentInstance.new(
  name: 'ISOframe Fabric Join', attrs: join_attrs, pid: 11,
  defn_name: 'ISOframe Fabric Join Post v104 h2265'
)
join_b = Sketchup::ComponentInstance.new(
  name: 'ISOframe Fabric Join', attrs: join_attrs, pid: 12,
  defn_name: 'ISOframe Fabric Join Post v104 h2265'
)
# A copy that lost its instance attributes still counts from the definition name.
join_copy = Sketchup::ComponentInstance.new(
  name: 'ISOframe Fabric Join', attrs: nil, pid: 13,
  defn_name: 'ISOframe Fabric Join Post v104 h2265'
)
nested_copy = Sketchup::ComponentInstance.new(
  name: 'ISOframe Fabric Join', attrs: nil, pid: 14,
  defn_name: 'ISOframe Fabric Join Post v104 h2265'
)
group = Sketchup::Group.new(name: 'copied joins', entities: [nested_copy], pid: 15)

class FakeModel
  attr_reader :entities, :definitions
  def initialize(entities, definitions)
    @entities = entities
    @definitions = definitions
  end
  def path; ''; end
end

defs = [join_a, join_b, join_copy, nested_copy, group].map(&:definition).uniq
model = FakeModel.new([join_a, join_b, join_copy, group], defs)
scan = P::Scanner.scan(model)
qty = scan.usages.select { |u| u.part_code == 'FABRIC-JOIN-SQUARE-MIDI' }.sum(&:qty)
check(qty == 4, "four Fabric join square Midi parts count as 4 (got #{qty})")

two = FakeModel.new([join_a, join_b], [join_a.definition, join_b.definition].uniq)
two_scan = P::Scanner.scan(two)
two_qty = two_scan.usages.select { |u| u.part_code == 'FABRIC-JOIN-SQUARE-MIDI' }.sum(&:qty)
check(two_qty == 2, "two Fabric join square Midi parts count as 2 (got #{two_qty})")

table = P::PartsTable.from_text(<<~CSV, '(memory)')
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,graphics_area,case_fill,supplier_part_no,notes
  FABRIC-JOIN-SQUARE-MIDI,Fabric,each,1.6,168,n/a,n/a,n/a,0.09,,
CSV
rep = P::Report.build(two_scan, table)
line = rep[:lines].find { |l| l[:part_code] == 'FABRIC-JOIN-SQUARE-MIDI' }
check(line && line[:qty] == 2, "the Parts List shows quantity 2 (got #{line && line[:qty]})")
check(line && (line[:line_price] - 336).abs < 0.01, "two joins price 336 (got #{line && line[:line_price]})")

# Currency conversion helpers, without SketchUp prefs.
module Sketchup
  def self.read_default(_section, key, default = nil)
    $prefs ||= {}
    $prefs.fetch(key, default)
  end
  def self.write_default(_section, key, value)
    $prefs ||= {}
    $prefs[key] = value
  end
  def self.active_model
    nil
  end
end

module ISOframe
  module StandDesigner
    module Constants
      PREFS_SECTION = 'ISOframe'
    end
  end
end

load File.join(PARTS, 'parts.rb')
$prefs = { 'parts_currency' => 'GBP' }
eur = P.convert_amount(100, 'GBP', 'EUR')
check((eur - 117.0).abs < 0.001, "100 GBP becomes 117 euro (got #{eur})")
back = P.convert_amount(117, 'EUR', 'GBP')
check((back - 100.0).abs < 0.001, "117 euro becomes 100 GBP (got #{back})")
same = P.convert_amount(50, 'EUR', 'EUR')
check((same - 50.0).abs < 0.001, 'a typed euro price stays 50 when the currency is already euro')

P.save_graphics_rate('wave_ripple', 100)
P.currency = 'EUR'
saved = P.saved_graphics_rate('wave_ripple')
check(saved && (saved - 117.0).abs < 0.01, "switching to euro converts the typed 100 to 117 (got #{saved})")
P.save_graphics_rate('wave_ripple', 80)
check((P.saved_graphics_rate('wave_ripple') - 80.0).abs < 0.001,
      'typing 80 while already in euro stores 80')
shown = P.typed_graphics_rate('wave_ripple')
check(shown && (shown - 80.0).abs < 0.001, "the box shows the typed euro price 80 (got #{shown})")

puts
if $failures.empty?
  puts 'ALL OK'
else
  puts "#{$failures.size} FAILURE(S)"
  exit 1
end
