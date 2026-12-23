# frozen_string_literal: true
# Numeric check of the left-hand return drawing against a tiny SketchUp stub.
# Run: ruby test_v01208_left_return.rb

ROOT = File.expand_path(__dir__)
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
    def initialize(*); end
  end
end

module Sketchup
  class Color
    def initialize(*); end
  end

  class Face
    attr_accessor :material, :back_material
    attr_reader :pts
    def initialize(pts)
      @pts = pts
    end
  end

  class Entities
    def initialize
      @list = []
    end
    def size
      @list.size
    end
    def clear!
      @list.clear
    end
    def grep(k)
      @list.select { |e| k === e }
    end
    def add_group
      g = Group.new
      @list << g
      g
    end
    def add_face(*pts)
      f = Face.new(pts.flatten)
      @list << f
      f
    end
  end

  class Group
    attr_accessor :name
    attr_reader :entities
    def initialize
      @entities = Entities.new
    end
  end

  class ComponentDefinition
    attr_accessor :name
    attr_reader :entities
    def initialize(name)
      @name = name
      @entities = Entities.new
    end
    def image?
      false
    end
  end

  class Defs
    def initialize
      @h = {}
    end
    def [](n)
      @h[n]
    end
    def add(n)
      @h[n] = ComponentDefinition.new(n)
    end
  end

  class Model
    attr_reader :definitions
    def initialize
      @definitions = Defs.new
    end
  end
end

module UI
  def self.inputbox(*); nil; end
  def self.messagebox(*); 1; end
  def self.start_timer(*); 1; end
end

module ISOframe
  module StandDesigner
    module Geometry
      def self.soften_placed!(_defn)
        true
      end
    end
    module License
      def self.require_active!
        true
      end
    end
    module Floorspace
      def self.require_defined!
        true
      end
      def self.module_base_z(_model)
        0
      end
    end
    module Constraints
      def self.mark_floor_slide!(_e); true; end
      def self.snap_floor_sitting_to_floor!(_e); true; end
    end
    module Attributes
      def self.get(_e, _k, default = nil)
        default
      end
    end
    class << self
      def constants
        []
      end
    end
  end
end

# Minimal constants used by fabric geometry via StandDesigner::Constants
module ISOframe
  module StandDesigner
    module Constants
      KEY_HEIGHT = 'height'
      KEY_FABRIC_WIDTH_MM = 'fabric_width_mm'
      KEY_TYPE = 'type'
      KEY_RANGE = 'range'
      KEY_FLOOR_SLIDE = 'floor_slide'
      KEY_FLEX = 'flex'
      TYPE_FABRIC_WALL = 'fabric_wall'
      RANGE_FABRIC = 'fabric'
      DICT = 'isoframe'
    end
  end
end

base = File.join(ROOT, 'isoframe_stand_designer')
load File.join(base, 'products/fabric/constants.rb')
load File.join(base, 'products/fabric/geometry.rb')
load File.join(base, 'products/fabric/left_return.rb')

LR = ISOframe::StandDesigner::Products::Fabric::LeftReturn
FC = ISOframe::StandDesigner::Products::Fabric::Constants
$model = Sketchup::Model.new

defn = LR.definition_for!($model, 'left', 900, 400, 400, 'midi')
groups = defn.entities.grep(Sketchup::Group)
posts = groups.select { |g| g.name.to_s.start_with?(FC::GROUP_POST) }
check(posts.size == 3, "900 x 400 left return has three posts (#{posts.size})")

def group_span_mm(group, axis)
  vals = []
  group.entities.grep(Sketchup::Face).each do |f|
    f.pts.each { |p| vals << p.send(axis) * 25.4 }
  end
  vals
end

front = groups.find { |g| g.name.to_s == FC::GROUP_GRAPHIC }
retg = groups.find { |g| g.name.to_s == LR::GROUP_GRAPHIC_RETURN }
check(!front.nil? && !retg.nil?, 'front and return outside sheets are drawn')

fx = group_span_mm(front, :x)
fy = group_span_mm(front, :y)
rx = group_span_mm(retg, :x)
ry = group_span_mm(retg, :y)
check(fx.any? && (fx.min - 0.0).abs < 0.2, 'front sheet starts at the right-hand outer face')
check(fx.any? && (fx.max - 903.0).abs < 0.2, "front sheet meets the return sheet 1 mm off the corner post (#{fx.max.round(2)})")
check(rx.any? && (rx.min - 901.0).abs < 0.2, "return sheet sits 1 mm off the return posts (#{rx.min.round(2)})")
check(ry.any? && ry.min < -380.0, "return sheet covers the 400 mm return (min y #{ry.min.round(2)})")
check(fy.any? && ry.any? && (fy.max - ry.max).abs < 0.2,
      'the two outside sheets meet at the same outer corner plane')
check(fx.any? && rx.any? && (fx.max - rx.max).abs < 0.2,
      'the two outside sheets meet at the same outer corner edge')

zs = group_span_mm(front, :z)
check(zs.any? && (zs.min - 10.0).abs < 0.05 && (zs.max - 2275.0).abs < 0.05,
      'Midi left return uses the fabric graphic height')

check((fy.max - fy.min - 2.0).abs < 0.05, "front sheet is 2 mm thick (#{(fy.max - fy.min).round(2)})")
check((rx.max - rx.min - 2.0).abs < 0.05, "return sheet is 2 mm thick (#{(rx.max - rx.min).round(2)})")
check(ISOframe::StandDesigner::Products::Fabric::Geometry.snap_width_mm(4000) == 3900.0,
      'a typed 4000 mm front snaps to 3900 mm')
check(LR.snap_return_width_mm(4000) == 3900.0, 'a typed 4000 mm return snaps to 3900 mm')
check(LR.snap_return_width_mm(400) == 400.0, 'a 400 mm return stays 400 mm')

rh = LR.definition_for!($model, 'right', 900, 400, 400, 'midi')
rh_right = rh.entities.grep(Sketchup::Group).find { |g| g.name.to_s == LR::GROUP_GRAPHIC_RETURN_RIGHT }
check(!rh_right.nil?, 'a right-hand return draws the right outside sheet')
rhx = group_span_mm(rh_right, :x)
check(rhx.any? && (rhx.max + 1.0).abs < 0.2, "right return sheet sits 1 mm off the return posts (#{rhx.max.round(2)})")
check(LR.junction_end_for?('left', 'front', :left) && !LR.junction_end_for?('left', 'front', :right),
      'a left-hand return front takes a right-hand base support and not a left-hand one')
check(!LR.junction_end_for?('left', 'left', :left) && LR.junction_end_for?('left', 'left', :right),
      'the left-hand return leg takes a left-hand base support away from the corner')
check(LR.junction_end_for?('both', 'front', :left) && LR.junction_end_for?('both', 'front', :right),
      'a left and right return takes no side base support on the front ends')
both = LR.definition_for!($model, 'both', 900, 400, 400, 'midi')
both_groups = both.entities.grep(Sketchup::Group)
check(both_groups.any? { |g| g.name.to_s == LR::GROUP_GRAPHIC_RETURN } &&
      both_groups.any? { |g| g.name.to_s == LR::GROUP_GRAPHIC_RETURN_RIGHT },
      'a left and right return draws both outside sheets')
check(both_groups.none? { |g| g.name.to_s == FC::GROUP_GRAPHIC_REAR },
      'a return module has no rear graphic sheet')

check(LR.width_allowed?(1234) && LR.width_allowed?(50), 'any typed width from 50 mm up is allowed')
check(!LR.width_allowed?(49), 'a width under 50 mm is rejected')
check(LR.parse_width('875 mm') == 875.0, 'a typed special length is read')

wide = LR.definition_for!($model, 'left', 1234, 875, 400, 'maxi')
wposts = wide.entities.grep(Sketchup::Group).select { |g| g.name.to_s.start_with?(FC::GROUP_POST) }
check(wposts.size >= 4, "a typed 1234 x 875 return adds posts for the longer legs (#{wposts.size})")
wfront = wide.entities.grep(Sketchup::Group).find { |g| g.name.to_s == FC::GROUP_GRAPHIC }
wfx = group_span_mm(wfront, :x)
check(wfx.any? && wfx.max > 1234.0, 'a typed front width is drawn at that length')

if $failures.empty?
  puts "\nALL OK"
else
  puts "\nFAILURES: #{$failures.size}"
  exit 1
end
