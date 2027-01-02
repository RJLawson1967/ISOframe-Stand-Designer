# frozen_string_literal: true
# v0.1.294: a fabric starter Graphics qty is the face area, not 0.002. No SketchUp.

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
  # Real SketchUp: width = X, height = Y, depth = Z.
  class Bounds
    def initialize(x_mm, y_mm, z_mm)
      @x = x_mm.mm
      @y = y_mm.mm
      @z = z_mm.mm
    end
    def width; @x; end
    def height; @y; end
    def depth; @z; end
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
    def initialize(name: '', attrs: nil, bounds: nil, entities: [], transformation: nil, pid: nil)
      super(name: name, attrs: attrs, pid: pid)
      @transformation = transformation || Geom::Transformation.new
      @bounds = bounds
      @definition = Definition.new(name, entities, bounds)
      @definition.instances << self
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

def b(x, y, z)
  Sketchup::Bounds.new(x, y, z)
end

def grp(name, x, y, z)
  Sketchup::Group.new(name: name, bounds: b(x, y, z))
end

# SketchUp fabric starter: graphic is 900 mm wide, 2 mm thick on Y, 2270 mm tall on Z.
fabric_def = [
  grp('FabricPost_0', 37, 37, 2265), grp('FabricPost_1', 37, 37, 2265),
  grp('FabricRailTop', 900, 37, 37), grp('FabricRailBot', 900, 37, 37),
  grp('FabricGraphic', 900, 2, 2270)
]
fabric = Sketchup::ComponentInstance.new(
  name: 'ISOframe Fabric Wall',
  attrs: { 'range' => 'fabric', 'type' => 'fabric_wall', 'height' => 'midi', 'fabric_width_mm' => 900.0 },
  bounds: b(900, 37, 2270),
  entities: fabric_def,
  pid: 21
)

class FakeModel
  attr_reader :entities, :definitions
  def initialize(entities)
    @entities = entities
    @definitions = entities.map(&:definition)
  end
  def path; ''; end
end

scan = P::Scanner.scan(FakeModel.new([fabric]))
starter = scan.usages.find { |u| u.part_code == 'FABRIC-STARTER-MIDI' }
check(starter && starter.graphic_unit == 'm2', 'a fabric starter has a square-metre graphic quantity')
check(starter && (starter.graphic_qty - 2.043).abs < 0.001,
      "scanner face area is 0.900 x 2.270 = 2.043 (got #{starter && starter.graphic_qty})")
check(starter && (starter.graphic_qty - 0.002).abs > 0.5,
      'scanner does not report the 0.002 thickness area')

table = P::PartsTable.from_text(<<~CSV, '(memory)')
  part_code,product,count_rule,weight_kg_per_unit,price_gbp,graphic_weight,graphic_price_gbp,graphics_area,case_fill,supplier_part_no,notes
  FABRIC-STARTER-MIDI,Fabric,each,7.9,452,0.67419,245.16,2.043,0.23,,
CSV

# Even if a scan still carried the old 0.002 thickness area, the sheet wins.
usage = Struct.new(:part_code, :product, :qty, :rule, :length_mm, :side, :parent, :assembly, :source, :graphic_qty, :graphic_unit, keyword_init: true)
wrong = Struct.new(:usages, :items, :warnings).new(
  [usage.new(part_code: 'FABRIC-STARTER-MIDI', product: 'Fabric', qty: 1.0, rule: 'each', graphic_qty: 0.002, graphic_unit: 'm2')],
  {},
  []
)
rep = P::Report.build(wrong, table)
line = rep[:lines].find { |l| l[:part_code] == 'FABRIC-STARTER-MIDI' }
check(line && (line[:graphic_qty] - 2.043).abs < 0.0001,
      "Parts List Graphics qty is the sheet area 2.043 (got #{line && line[:graphic_qty]})")
check(line && (line[:graphic_qty] - 0.002).abs > 0.5, 'Parts List does not show 0.002')
check(line && line[:graphics_area] == 2.043, 'Graphics area stays the sheet value 2.043')

live = P::Report.build(scan, table)
live_line = live[:lines].find { |l| l[:part_code] == 'FABRIC-STARTER-MIDI' }
check(live_line && (live_line[:graphic_qty] - 2.043).abs < 0.0001,
      "a scanned fabric starter shows Graphics qty 2.043 (got #{live_line && live_line[:graphic_qty]})")

puts
if $failures.empty?
  puts 'ALL OK'
else
  puts "#{$failures.size} FAILURE(S)"
  exit 1
end
