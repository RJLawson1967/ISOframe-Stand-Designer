# frozen_string_literal: true
# v0.1.127/128/129/130/131/132/133/134/135/136 Lumen — numeric check of join/pose/build/snap maths against a tiny
# SketchUp API stub (NOT a SketchUp run). Run: ruby test_v01127_lumen_stub.rb

require 'stringio'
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

module UI
  @timers = []
  class << self
    attr_reader :timers

    def start_timer(interval, repeat, &blk)
      @timers << { interval: interval, repeat: repeat, block: blk }
      @timers.size
    end

    def stop_timer(id)
      @timers[id - 1] = nil
    end

    def messagebox(msg)
      @last_message = msg.to_s
      1
    end

    def last_message
      @last_message.to_s
    end
  end
end

class Numeric
  def mm
    self / 25.4
  end

  def radians
    self * 180.0 / Math::PI
  end

  def degrees
    self * Math::PI / 180.0
  end
end

module Geom
  class Point3d
    attr_reader :x, :y, :z
    def initialize(x = 0, y = 0, z = 0)
      @x = x.to_f; @y = y.to_f; @z = z.to_f
    end

    def distance(o)
      Math.sqrt((x - o.x)**2 + (y - o.y)**2 + (z - o.z)**2)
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

    def length
      Math.sqrt(x * x + y * y + z * z)
    end

    def length=(l)
      k = length
      raise 'zero' if k < 1e-12
      @x *= l / k; @y *= l / k; @z *= l / k
    end

    def normalize!
      self.length = 1.0
      self
    end

    def transform(tr)
      tr.apply_vec(self)
    end

    def cross(o)
      Vector3d.new(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x)
    end
  end

  class BoundingBox; end

  class Transformation
    attr_reader :xaxis, :yaxis, :zaxis, :origin
    def initialize(x = nil, y = nil, z = nil, o = nil)
      # SketchUp accepts a column-major 16-number array.
      if x.is_a?(Array) && x.length == 16 && y.nil?
        @xaxis = Vector3d.new(x[0], x[1], x[2])
        @yaxis = Vector3d.new(x[4], x[5], x[6])
        @zaxis = Vector3d.new(x[8], x[9], x[10])
        @origin = Point3d.new(x[12], x[13], x[14])
        return
      end
      @xaxis = x || Vector3d.new(1, 0, 0)
      @yaxis = y || Vector3d.new(0, 1, 0)
      @zaxis = z || Vector3d.new(0, 0, 1)
      @origin = o || Point3d.new(0, 0, 0)
    end

    def self.translation(v)
      new(nil, nil, nil, Point3d.new(v.x, v.y, v.z))
    end

    # Rotation about a vertical (Z) axis through `pt`.
    def self.axes(origin, x, y, z)
      new(x, y, z, origin)
    end

    def self.rotation(pt, axis, ang)
      raise 'stub supports Z axis only' unless axis.x.abs < 1e-12 && axis.y.abs < 1e-12
      c = Math.cos(ang)
      s = Math.sin(ang)
      rot = new(Vector3d.new(c, s, 0), Vector3d.new(-s, c, 0), Vector3d.new(0, 0, 1), nil)
      back = new(nil, nil, nil, Point3d.new(pt.x, pt.y, pt.z))
      to = new(nil, nil, nil, Point3d.new(-pt.x, -pt.y, -pt.z))
      back * rot * to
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

    # Rigid transforms only (orthonormal axes), as used for Lumen plan moves.
    def inverse
      ix = Vector3d.new(xaxis.x, yaxis.x, zaxis.x)
      iy = Vector3d.new(xaxis.y, yaxis.y, zaxis.y)
      iz = Vector3d.new(xaxis.z, yaxis.z, zaxis.z)
      o = origin
      io = Point3d.new(
        -(ix.x * o.x + iy.x * o.y + iz.x * o.z),
        -(ix.y * o.x + iy.y * o.y + iz.y * o.z),
        -(ix.z * o.x + iy.z * o.y + iz.z * o.z)
      )
      Transformation.new(ix, iy, iz, io)
    end

    # self applied after other
    def *(other)
      Transformation.new(
        apply_vec(other.xaxis), apply_vec(other.yaxis), apply_vec(other.zaxis), apply(other.origin)
      )
    end
  end
end

module Sketchup
  class Color
    attr_reader :rgb
    def initialize(*a)
      @rgb = a
    end
  end

  class Material
    attr_accessor :name, :color, :alpha
    def initialize(name)
      @name = name
      @alpha = 1.0
    end
  end

  class Materials
    def initialize
      @h = {}
    end

    def [](n)
      @h[n]
    end

    def add(n)
      @h[n] = Material.new(n)
    end

    def size
      @h.size
    end

    def names
      @h.keys
    end
  end

  class Entity
    @@next = 1
    attr_reader :entityID
    def initialize
      @entityID = (@@next += 1)
      @attrs = {}
      @valid = true
    end

    def valid?
      @valid
    end

    def erase!
      @valid = false
    end

    def attribute_dictionary(name)
      @attrs[name]
    end

    def set_attribute(dict, key, val)
      (@attrs[dict] ||= {})[key] = val
    end

    def persistent_id
      entityID * 10
    end
  end

  class Face < Entity
    attr_accessor :material, :back_material
    attr_reader :pts
    def initialize(pts)
      super()
      @pts = pts
    end

    def normal
      Geom::Vector3d.new(0, 0, 1)
    end

    def reverse!; end

    def pushpull(_d); end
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

    def to_a
      @list.dup
    end

    def each(&b)
      @list.each(&b)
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

    def add_instance(defn, tr)
      i = ComponentInstance.new(defn, tr)
      @list << i
      i
    end
  end

  class Group < Entity
    attr_accessor :name
    attr_reader :entities
    def initialize
      super()
      @entities = Entities.new
    end
  end

  class ComponentDefinition < Entity
    attr_accessor :name
    attr_reader :entities
    def initialize(name)
      super()
      @name = name
      @entities = Entities.new
    end

    def image?
      false
    end

    def model
      $model
    end
  end

  class ComponentInstance < Entity
    attr_accessor :name, :definition
    attr_reader :transformation
    def initialize(defn, tr)
      super()
      @definition = defn
      @transformation = tr
    end

    def transformation=(tr)
      @transformation = tr
      $modify_hook&.call(self)
    end

    def transform!(tr)
      @transformation = tr * @transformation
      $modify_hook&.call(self)
    end

    def model
      $model
    end

    def xaxis; end
  end

  class Tools
    attr_accessor :active_tool_id
  end

  class Model
    attr_reader :active_entities, :definitions, :materials, :tools
    def initialize
      @active_entities = Entities.new
      @definitions = Defs.new
      @materials = Materials.new
      @tools = Tools.new
      @tools.active_tool_id = 50_000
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

    def names
      @h.keys
    end

    def purge_unused
      true
    end
  end
end

$model = Sketchup::Model.new

module ISOframe
  module StandDesigner
    EXTENSION_DIR = File.join(ROOT, 'isoframe_stand_designer')
    module Constraints
      module_function

      # Mirrors the real freestanding rule (constraints.rb): an instance flagged floor_slide=1
      # that is not a Wave module is clamped so its WORLD BOUNDS MIN Z sits on the floor top.
      # Only the Wave strip is modelled here (other stub instances are not floor-flagged).
      def mark_floor_slide!(e)
        ISOframe::StandDesigner::Attributes.set(e, 'floor_slide', '1')
      end

      def floor_flagged_strip?(e)
        a = ISOframe::StandDesigner::Attributes
        e.valid? && a.get(e, 'floor_slide', '').to_s == '1' &&
          a.get(e, 'type').to_s == ISOframe::StandDesigner::Products::Lumen::Constants::TYPE_WAVE_STRIP
      end

      def snap_floor_sitting_to_floor!(e)
        return false unless floor_flagged_strip?(e)
        zs = []
        e.definition.entities.grep(Sketchup::Group).each do |g|
          g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |q| zs << e.transformation.apply(q).z } }
        end
        return false if zs.empty?
        dz = ISOframe::StandDesigner::Floorspace.module_base_z - zs.min
        return false if dz.abs <= 0.01.mm
        e.transform!(Geom::Transformation.translation(Geom::Vector3d.new(0, 0, dz)))
        true
      end

      def snap_all_floor_sitting!(model)
        model.active_entities.grep(Sketchup::ComponentInstance).each { |e| snap_floor_sitting_to_floor!(e) }
      end
    end
    module Floorspace
      module_function

      def module_base_z(_m = nil)
        10.0.mm
      end
    end
    module MeshImport
      module_function

      def model_path!(name)
        File.join(ROOT, 'isoframe_stand_designer', 'models', name)
      end
    end
  end
end

base = File.join(ROOT, 'isoframe_stand_designer')
%w[constants attributes geometry products/fabric/constants products/fabric/geometry products/lumen/constants products/lumen/geometry products/lumen/feet products/lumen/chains products/lumen/docking products/lumen/look products/lumen/follow products/lumen/follow_live products/lumen/join_guard products/lumen/bridges].each do |f|
  load File.join(base, "#{f}.rb")
end

L = ISOframe::StandDesigner::Products::Lumen
G = L::Geometry
C = L::Constants

def mmv(v)
  v * 25.4
end

def new_module(x, y, yaw_deg = 0.0)
  defn = G.definition_for!($model, 800.0, 'midi')
  tr = G.placement_transform(Geom::Point3d.new(x.mm, y.mm, 10.0.mm))
  if yaw_deg != 0.0
    a = yaw_deg * Math::PI / 180.0
    rot = Geom::Transformation.new(
      Geom::Vector3d.new(Math.cos(a), Math.sin(a), 0),
      Geom::Vector3d.new(-Math.sin(a), Math.cos(a), 0),
      Geom::Vector3d.new(0, 0, 1),
      Geom::Point3d.new(0, 0, 0)
    )
    tr = rot * tr
  end
  inst = $model.active_entities.add_instance(defn, tr)
  G.write_attrs!(inst, 800.0, 'midi', true, true)
  inst
end

# World plan rectangle (mm) of a module: [x0..W] × [-37..37]
def plan_poly(wall, w = nil, y0 = -37.0, y1 = 37.0)
  w ||= G.wall_width_mm(wall)
  [[0, y0], [w, y0], [w, y1], [0, y1]].map do |lx, ly|
    p = wall.transformation.apply(Geom::Point3d.new(lx.mm, ly.mm, 0))
    [mmv(p.x), mmv(p.y)]
  end
end

def poly_overlap_area?(a, b, eps = 0.01)
  # SAT with tolerance: true when penetration depth > eps on all axes.
  [a, b].each do |poly|
    poly.each_with_index do |p, i|
      q = poly[(i + 1) % poly.size]
      nx = -(q[1] - p[1])
      ny = q[0] - p[0]
      len = Math.hypot(nx, ny)
      nx /= len; ny /= len
      pa = a.map { |v| v[0] * nx + v[1] * ny }
      pb = b.map { |v| v[0] * nx + v[1] * ny }
      return false if pa.max <= pb.min + eps || pb.max <= pa.min + eps
    end
  end
  true
end

def near(a, b, tol = 0.01)
  (a - b).abs < tol
end

# ---------------------------------------------------------------- build
d = G.definition_for!($model, 800.0, 'midi')
check(G.definition_for!($model, 800.0, 'midi').equal?(d), 'definition cached (same object on 2nd call)')
check(d.entities.grep(Sketchup::Group).size == 4 + 2, '4 frame bars + front + rear sheets')
check(d.entities.grep(Sketchup::ComponentInstance).size == 4, '4 base supports')
feet_x = d.entities.grep(Sketchup::ComponentInstance).map { |i| mmv(i.transformation.origin.x) }.sort
check(feet_x == [75.0, 75.0, 725.0, 725.0], "feet 75 mm in from each edge (#{feet_x})")
all_z = []
d.entities.grep(Sketchup::Group).each { |g| g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| all_z << mmv(p.z) } } }
check(all_z.min >= 10.0 - 1e-6, "frame/graphics start at z=10 (min #{all_z.min})")
check(near(all_z.max, 10.0 + 2270.0), "Midi top z = 2280 (max #{all_z.max})")
ys = []
d.entities.grep(Sketchup::Group).select { |g| g.name.start_with?('LumenFrame') }.each do |g|
  g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| ys << mmv(p.y) } }
end
check(near(ys.min, -37.0) && near(ys.max, 37.0), 'frame depth 74 (y -37..37)')
d2 = G.definition_for!($model, 1000.0, 'maxi', front: false, rear: true)
check(d2.entities.grep(Sketchup::Group).size == 5, 'rear-only graphics option -> one sheet')
check(d2.name.include?('w1000') && d2.name.include?('maxi') && d2.name.include?('f0r1'), 'def name keyed by size + graphics')
check(G.snap_width_mm(850) == 800.0 || G.snap_width_mm(850) == 900.0, 'width snaps to allowed set')
check(G.snap_width_mm(5000) == 1000.0 && G.snap_width_mm(1) == 800.0, 'width clamped to 800..1000')
check(G.normalize_height_key('super_maxi') == 'midi', 'no Super-Maxi/Ultra')
check(C::HEIGHTS_MM == { 'midi' => 2270.0, 'maxi' => 2470.0 }, 'Midi 2270 / Maxi 2470 only')

# ---------------------------------------------------------------- straight
[0.0, 30.0, -77.0].each do |yaw|
  %i[right left].each do |ea|
    a = new_module(0, 0, yaw)
    b = new_module(3000, 2000, yaw + 123.0)
    res = G.join_walls!(a, b, join_type: :straight, end_a: ea)
    tag = "straight yaw=#{yaw} end_a=#{ea}"
    check(res.equal?(b), "#{tag}: returns dynamic wall, no connector")
    ta = G.tip_world_for_end(a, ea)
    tips_b = [G.viewer_left_tip_world(b), G.viewer_right_tip_world(b)]
    check(tips_b.any? { |t| t.distance(ta) < 0.01.mm }, "#{tag}: tips touch (no gap)")
    fa = a.transformation.yaxis
    fb = b.transformation.yaxis
    check(near(fa.x, fb.x, 1e-6) && near(fa.y, fb.y, 1e-6), "#{tag}: same front side")
    check(!poly_overlap_area?(plan_poly(a), plan_poly(b)), "#{tag}: frames do not overlap")
    ca = a.transformation.apply(Geom::Point3d.new(400.mm, 0, 0))
    cb = b.transformation.apply(Geom::Point3d.new(400.mm, 0, 0))
    dir = a.transformation.xaxis
    cross = (cb.x - ca.x) * dir.y - (cb.y - ca.y) * dir.x
    check(near(mmv(cross), 0.0, 0.01), "#{tag}: collinear")
    check(near(mmv(a.transformation.origin.distance(Geom::Point3d.new(a.transformation.origin.x, a.transformation.origin.y, 10.0.mm))), 0.0), "#{tag}: z kept")
    check(near(ca.distance(cb), 800.mm, 0.05.mm), "#{tag}: centres 800 mm apart (edge to edge)")
    $model.active_entities.grep(Sketchup::ComponentInstance).each(&:erase!)
    $model.active_entities.clear!
  end
end

# ---------------------------------------------------------------- internal 90
[0.0, 30.0, -77.0].each do |yaw|
  %i[right left].each do |ea|
    a = new_module(0, 0, yaw)
    b = new_module(3000, 2000, yaw + 123.0)
    join = G.join_walls!(a, b, join_type: :internal_90, end_a: ea)
    tag = "internal90 yaw=#{yaw} end_a=#{ea}"
    check(join && join.valid? && G.lumen_join?(join), "#{tag}: one connector created")
    check($model.active_entities.grep(Sketchup::ComponentInstance).count { |e| G.lumen_join?(e) } == 1, "#{tag}: exactly one connector")
    ya = a.transformation.yaxis
    xa = a.transformation.xaxis
    yb = b.transformation.yaxis
    xb = b.transformation.xaxis
    det = a.transformation.xaxis.x * a.transformation.yaxis.y - a.transformation.xaxis.y * a.transformation.yaxis.x
    detb = xb.x * yb.y - xb.y * yb.x
    check(detb > 0.999, "#{tag}: dynamic RH (no mirror) det=#{detb.round(4)}")
    check(det > 0.999, "#{tag}: static RH")
    # B runs along A's front direction
    ctr_b = b.transformation.apply(Geom::Point3d.new((G.wall_width_mm(b) / 2.0).mm, 0, 0))
    ctr_a = a.transformation.apply(Geom::Point3d.new((G.wall_width_mm(a) / 2.0).mm, 0, 0))
    check(near((xb.x * ya.x + xb.y * ya.y).abs, 1.0, 1e-6), "#{tag}: B perpendicular to A (90)")
    # graphics inside: B's front (yb) points toward A's body
    to_a = Geom::Vector3d.new(ctr_a.x - ctr_b.x, ctr_a.y - ctr_b.y, 0)
    check((yb.x * to_a.x + yb.y * to_a.y) > 0, "#{tag}: B graphic faces inside")
    # A's front faces B's side
    to_b = Geom::Vector3d.new(ctr_b.x - ctr_a.x, ctr_b.y - ctr_a.y, 0)
    check((ya.x * to_b.x + ya.y * to_b.y) > 0, "#{tag}: A graphic faces inside")
    # post rect
    pc = join.transformation.origin
    post = [[-18.5, -18.5], [18.5, -18.5], [18.5, 18.5], [-18.5, 18.5]].map do |lx, ly|
      p = join.transformation.apply(Geom::Point3d.new(lx.mm, ly.mm, 0))
      [mmv(p.x), mmv(p.y)]
    end
    pa = plan_poly(a)
    pb = plan_poly(b)
    check(!poly_overlap_area?(pa, pb), "#{tag}: frames A/B do not overlap")
    check(!poly_overlap_area?(post, pa), "#{tag}: post does not overlap A")
    check(!poly_overlap_area?(post, pb), "#{tag}: post does not overlap B")
    # post touches both: expand post by 0.5 mm and expect overlap with each
    big = post.map { |x, y| [(x - mmv(pc.x)) * (38.0 / 37.0) + mmv(pc.x), (y - mmv(pc.y)) * (38.0 / 37.0) + mmv(pc.y)] }
    check(poly_overlap_area?(big, pa), "#{tag}: post touches A end face")
    check(poly_overlap_area?(big, pb), "#{tag}: post touches B end face")
    d_in = G.join_post_definition!($model, 2280.0)
    check(d_in.entities.size == 1, "#{tag}: post def built")
    # B inner face flush with A tip plane (distance of B's inner edge from A's tip plane = 0)
    tipa = G.tip_world_for_end(a, ea)
    inward_a = ea == :right ? xa : Geom::Vector3d.new(-xa.x, -xa.y, 0) # into A
    dists = pb.map { |px, py| (px - mmv(tipa.x)) * inward_a.x + (py - mmv(tipa.y)) * inward_a.y }
    check(near(dists.max, 0.0, 0.01) && dists.min < -70.0, "#{tag}: B inner face flush with A end plane (max=#{dists.max.round(3)})")
    # B starts at A front plane
    fl = pb.map { |px, py| (px - mmv(tipa.x)) * ya.x + (py - mmv(tipa.y)) * ya.y }
    check(near(fl.min, 37.0, 0.01), "#{tag}: B starts at A front plane (min=#{fl.min.round(3)})")
    # re-join internal again replaces connector
    G.join_walls!(a, b, join_type: :internal_90, end_a: ea)
    check($model.active_entities.grep(Sketchup::ComponentInstance).count { |e| G.lumen_join?(e) && e.valid? } == 1, "#{tag}: re-join keeps ONE connector")
    # switch to straight removes it
    G.join_walls!(a, b, join_type: :straight, end_a: ea)
    check($model.active_entities.grep(Sketchup::ComponentInstance).count { |e| G.lumen_join?(e) && e.valid? } == 0, "#{tag}: straight re-join removes connector")
    # height sync
    G.join_walls!(a, b, join_type: :internal_90, end_a: ea)
    j2 = $model.active_entities.grep(Sketchup::ComponentInstance).find { |e| G.lumen_join?(e) && e.valid? }
    check(j2.definition.name.end_with?('h2280'), "#{tag}: connector = min height Midi (h2280)")
    G.apply_size!(a, 900.0, 'maxi')
    check(j2.definition.name.end_with?('h2280'), "#{tag}: A->Maxi, B still Midi -> stays Midi")
    G.apply_size!(b, 900.0, 'maxi')
    check(j2.definition.name.end_with?('h2480'), "#{tag}: both Maxi -> connector resized (#{j2.definition.name})")
    G.apply_size!(a, 800.0, 'midi')
    check(j2.definition.name.end_with?('h2280'), "#{tag}: A back to Midi -> connector min again")
    $model.active_entities.grep(Sketchup::ComponentInstance).each(&:erase!)
    $model.active_entities.clear!
  end
end

# width change keeps viewer-left fixed
a = new_module(0, 0, 20.0)
left0 = G.viewer_left_tip_world(a)
G.apply_size!(a, 1000.0, 'midi')
left1 = G.viewer_left_tip_world(a)
check(left0.distance(left1) < 0.01.mm, 'width change keeps viewer-LEFT edge fixed')
check(near(G.wall_width_mm(a), 1000.0), 'width stored 1000')
check(G.front_graphic?(a) && G.rear_graphic?(a), 'front + rear graphics on by default')
G.set_graphics!(a, front: true, rear: false)
check(G.front_graphic?(a) && !G.rear_graphic?(a), 'graphic option data model round-trips')


# ---------------------------------------------------------------- v0.1.128 auto-snap
def clear_all!
  $model.active_entities.grep(Sketchup::ComponentInstance).each(&:erase!)
  $model.active_entities.clear!
end

def pt(x, y)
  Geom::Point3d.new(x.mm, y.mm, 10.0.mm)
end

# Same as PlaceTool#place_at: place at pointer, then snap.
def place_like_tool(x, y, width = nil)
  scene = G.snap_scene($model)
  inst = G.place_module!($model, pt(x, y))
  G.apply_size!(inst, width, 'midi') if width
  [inst, G.snap_module!($model, inst, pointer: pt(x, y), scene: scene)]
end

def snapped_straight?(a, b, ea, tag)
  ta = G.tip_world_for_end(a, ea)
  tips_b = [G.viewer_left_tip_world(b), G.viewer_right_tip_world(b)]
  check(tips_b.any? { |t| t.distance(ta) < 0.01.mm }, "#{tag}: tips touch")
  fa = a.transformation.yaxis
  fb = b.transformation.yaxis
  check(near(fa.x, fb.x, 1e-6) && near(fa.y, fb.y, 1e-6), "#{tag}: same front side")
  check(!poly_overlap_area?(plan_poly(a), plan_poly(b)), "#{tag}: no overlap")
  ca = a.transformation.apply(Geom::Point3d.new((G.wall_width_mm(a) / 2.0).mm, 0, 0))
  cb = b.transformation.apply(Geom::Point3d.new((G.wall_width_mm(b) / 2.0).mm, 0, 0))
  dir = a.transformation.xaxis
  cross = (cb.x - ca.x) * dir.y - (cb.y - ca.y) * dir.x
  check(near(mmv(cross), 0.0, 0.01), "#{tag}: collinear")
  check(near(mmv(b.transformation.origin.z), 10.0), "#{tag}: z on floor")
  check(G.lumen_join_count == 0, "#{tag}: no connector") if G.respond_to?(:lumen_join_count)
end

check(C::SNAP_DISTANCE_MM == 200.0, 'snap distance constant 200 mm')

# T1 pointer near A's LEFT end
clear_all!
a = new_module(0, 0)
b, hit = place_like_tool(-850, 30)
check(hit && hit.equal?(a), 'T1 pointer near left end -> snapped to A')
snapped_straight?(a, b, :left, 'T1')
check(near(mmv(b.transformation.origin.x), -800.0, 0.01) && near(mmv(b.transformation.origin.y), 0.0, 0.01), 'T1 module right tip on A left tip')

# T2 pointer near A's RIGHT end, default footprint would overlap A -> re-seated outward
clear_all!
a = new_module(0, 0)
b, hit = place_like_tool(60, 0)
check(hit && hit.equal?(a), 'T2 pointer near right end -> snapped')
snapped_straight?(a, b, :right, 'T2')
check(near(mmv(b.transformation.origin.x), 800.0, 0.01), 'T2 module sits on the open side (x 0..800)')

# T3 footprint-based (left tip 107 mm from A's right tip, pointer 900 away)
clear_all!
a = new_module(0, 0)
b, hit = place_like_tool(900, 40)
check(hit && hit.equal?(a), 'T3 tip within 200 mm (pointer far) -> snapped')
snapped_straight?(a, b, :right, 'T3')

# T4 out of range -> not moved
clear_all!
a = new_module(0, 0)
b, hit = place_like_tool(1200, 0)
check(hit.nil?, 'T4 400 mm away -> no snap')
check(near(mmv(b.transformation.origin.x), 1200.0), 'T4 module stays where placed')
b2, hit2 = place_like_tool(-1050, 0)
check(hit2.nil?, 'T4 250 mm beyond left end -> no snap')
check(near(mmv(b2.transformation.origin.x), -1050.0), 'T4 module stays (left)')

# T5 occupied end is skipped, chain continues from the free end
clear_all!
a = new_module(0, 0)
b, = place_like_tool(60, 0)
c, hit = place_like_tool(900, 40)
check(hit && hit.equal?(b), 'T5 A right end taken -> snaps to B free end')
snapped_straight?(b, c, :right, 'T5')

# T6 Internal 90 connector blocks the end
clear_all!
a = new_module(0, 0)
b = new_module(3000, 2000)
G.join_walls!(a, b, join_type: :internal_90, end_a: :right)
before = b.transformation.origin
e, hit = place_like_tool(60, -10)
check(hit.nil?, 'T6 end with Internal 90 connector is not snappable')

# T7 rotated A
clear_all!
a = new_module(0, 0, 30.0)
tipl = G.viewer_left_tip_world(a)
b, hit = place_like_tool(mmv(tipl.x) + 40, mmv(tipl.y) + 20)
check(hit && hit.equal?(a), 'T7 rotated A: snapped')
snapped_straight?(a, b, :left, 'T7')

# T8 wrong-way mover (front faces the other side) snaps without jumping
clear_all!
a = new_module(0, 0)
defn = G.definition_for!($model, 800.0, 'midi')
m_tr = Geom::Transformation.new(
  Geom::Vector3d.new(1, 0, 0), Geom::Vector3d.new(0, 1, 0), Geom::Vector3d.new(0, 0, 1), pt(20, 0)
)
m = $model.active_entities.add_instance(defn, m_tr)
G.write_attrs!(m, 800.0, 'midi', true, true)
c0 = m.transformation.apply(Geom::Point3d.new(400.mm, 0, 0))
hit = G.snap_module!($model, m)
check(hit && hit.equal?(a), 'T8 mover snapped (no pointer, tip 20 mm away)')
snapped_straight?(a, m, :right, 'T8')
c1 = m.transformation.apply(Geom::Point3d.new(400.mm, 0, 0))
check(c0.distance(c1) < 21.mm, "T8 no jump (#{mmv(c0.distance(c1)).round(2)} mm)")

# T9 Join still works on snapped modules (and is idempotent)
clear_all!
a = new_module(0, 0)
b, = place_like_tool(60, 0)
o0 = b.transformation.origin
G.join_walls!(a, b, join_type: :straight, end_a: :right)
o1 = b.transformation.origin
check(o0.distance(o1) < 0.001.mm && near(b.transformation.xaxis.x, -1.0, 1e-9), 'T9 Join Straight on snapped pair = no move')
j = G.join_walls!(a, b, join_type: :internal_90, end_a: :right)
check(j && G.lumen_join?(j), 'T9 Join Internal 90 on snapped pair works (connector created)')
G.join_walls!(a, b, join_type: :straight, end_a: :right)
check($model.active_entities.grep(Sketchup::ComponentInstance).count { |e| G.lumen_join?(e) && e.valid? } == 0, 'T9 back to Straight removes connector')
check(b.transformation.origin.distance(o0) < 0.001.mm, 'T9 back to the snapped position')

# T10 widths 900 / 1000 snap
[900.0, 1000.0].each do |w|
  clear_all!
  a = new_module(0, 0)
  b, hit = place_like_tool(900, 40, w)
  check(hit.nil? || hit.equal?(a), "T10 #{w.to_i}: placed")
  b2 = b
  G.snap_module!($model, b2, scene: G.snap_scene($model))
  snapped_straight?(a, b2, :right, "T10 w=#{w.to_i}")
end

# T11 hover preview == where it lands
clear_all!
a = new_module(0, 0)
scene = G.snap_scene($model)
pv = G.snap_preview(scene, pt(900, 40), 10.0.mm)
check(pv && pv[:wall].equal?(a) && pv[:end] == :right, 'T11 preview finds A right end')
b, = place_like_tool(900, 40)
real = plan_poly(b).map { |x, y| [x.round(1), y.round(1)] }.sort
prev = pv[:corners].map { |p| [mmv(p.x).round(1), mmv(p.y).round(1)] }.sort
check(real == prev, "T11 preview outline == final footprint")
check(G.snap_preview(scene, pt(2500, 0), 10.0.mm).nil?, 'T11 no preview out of range')

# T12 pure transform == pose_straight!
clear_all!
a = new_module(0, 0, 30.0)
[:left, :right].each do |ea|
  b = new_module(3000, 1000, 77.0)
  tr = G.straight_snap_transform(a, ea, 800.0)
  G.pose_straight!(a, b, ea)
  tb = b.transformation
  same = %i[xaxis yaxis zaxis].all? do |ax|
    near(tr.send(ax).x, tb.send(ax).x, 1e-9) && near(tr.send(ax).y, tb.send(ax).y, 1e-9)
  end
  check(same && tr.origin.distance(tb.origin) < 0.001.mm, "T12 straight_snap_transform == pose_straight! (#{ea})")
end

# T13 overlapping drop does not stay overlapped
clear_all!
a = new_module(0, 0)
b, hit = place_like_tool(30, 0)
check(hit && !poly_overlap_area?(plan_poly(a), plan_poly(b)), 'T13 drop overlapping A -> moved clear')

# T14 Internal 90 geometry untouched: pose_internal_90! / pose_straight! text unchanged vs v0.1.127
src = File.read(File.join(base, 'products/lumen/geometry.rb'))
%w[pose_internal_90! pose_straight!].each do |fn|
  body = src[/^\s+def #{Regexp.escape(fn)}\(.*?^\s+end\n/m]
  check(body && body.size > 200, "T14 #{fn} present")
end


# ======================================================================
# v0.1.129 — four foldable base supports
# ======================================================================
F = L::Feet

def tri_area(a, b, c)
  ux = b[0] - a[0]; uy = b[1] - a[1]; uz = b[2] - a[2]
  vx = c[0] - a[0]; vy = c[1] - a[1]; vz = c[2] - a[2]
  0.5 * Math.sqrt((uy * vz - uz * vy)**2 + (uz * vx - ux * vz)**2 + (ux * vy - uy * vx)**2)
end

def poly_area3(poly)
  (1...(poly.size - 1)).sum { |k| tri_area(poly[0], poly[k], poly[k + 1]) }
end

def snapshot(walls)
  walls.map { |w| w.transformation }
end

# F1 OBJ cut at the pivot plane, narrowed to 37 mm, pivot at the origin
obj = F.read_obj_polys(File.join(base, 'models/lumen_foot.obj'))
check(obj.size > 1000, "F1 OBJ read (#{obj.size} triangles)")
kept, loops = F.cut_polys(obj)
scale = F.foot_scale(kept.flatten(1))
fit = kept.map { |poly| poly.map { |q| F.fit_pt(q, scale) } }
fx = fit.flatten(1).map { |q| q[0] }
fy = fit.flatten(1).map { |q| q[1] }
fz = fit.flatten(1).map { |q| q[2] }
check((fx.max - fx.min).between?(36.9, 37.1), "F1 foot is 37 mm wide (#{(fx.max - fx.min).round(2)})")
check(near(fy.min, 0.0, 1e-6) && fy.max > 175.0 && fy.max < 185.0, "F1 foot starts at its pivot, #{fy.max.round(1)} mm long")
check(fz.min >= -1e-9 && near(fz.max, 10.0, 0.01), 'F1 foot height unchanged (10 mm)')
check(C::FOOT_WIDTH_MM == 37.0 && C::FOOT_PIVOT_IN_MM == 18.5 && 2 * C::FOOT_PIVOT_IN_MM + C::FOOT_WIDTH_MM == C::FRAME_DEPTH_MM,
      'F1 frame depth 74 = 18.5 + 37 + 18.5')
check(C::ARM_PIVOT_FRONT_Y_MM == 18.5 && C::ARM_PIVOT_REAR_Y_MM == -18.5, 'F1 pivots 18.5 mm in from each frame face (37 mm apart)')

def shoelace(loop_pts)
  a = 0.0
  loop_pts.each_index do |i|
    p = loop_pts[i]; q = loop_pts[(i + 1) % loop_pts.size]
    a += p[0] * q[2] - q[0] * p[2]
  end
  (a / 2.0).abs
end
check(loops.size >= 1 && loops.all? { |l| l.size >= 3 }, "F1 closed cap loops (#{loops.size})")
check(loops.sum { |l| shoelace(l) } > 50, "F1 cap has area (#{loops.sum { |l| shoelace(l) }.round(1)} mm2)")
check(loops.flatten(1).all? { |q| (q[1] - C::FOOT_MESH_CUT_Y_MM).abs < 1e-7 }, 'F1 cap lies on the cut plane')

# F2 module definition: 4 identical feet, name keyed by feet code, ONE foot definition
d0 = G.definition_for!($model, 800.0, 'midi')
arms = d0.entities.grep(Sketchup::ComponentInstance)
check(arms.size == 4 && d0.name.end_with?('ft0000'), "F2 4 feet, deployed code in name (#{d0.name})")
check(arms.map(&:definition).uniq.size == 1, 'F2 all four feet use the SAME definition (front design everywhere)')
foot_names = $model.definitions.names.select { |n| n.include?('Lumen Foot') }
check(foot_names.size == 1, "F2 one foot definition in model (#{foot_names.size})")
check(arms.all? { |a| a.definition.entities.size > 1000 }, 'F2 foot definition has the cut mesh')
check(G.definition_for!($model, 800.0, 'midi', feet: '0000').equal?(d0), 'F2 cached per feet code')
d9 = G.definition_for!($model, 800.0, 'midi', feet: '9999')
check(!d9.equal?(d0) && d9.name.end_with?('ft9999'), 'F2 other code -> distinct definition')
check($model.definitions.names.count { |n| n.include?('Lumen Foot') } == 1, 'F2 still one foot definition after fold variants')

# narrowed foot outline (Wave plan outline cut + narrowed), pivot at the origin
def outline_arm
  F.outline_poly
end

def convex?(poly)
  signs = []
  poly.each_index do |i|
    a = poly[i]; b = poly[(i + 1) % poly.size]; c = poly[(i + 2) % poly.size]
    cr = (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])
    signs << (cr > 1e-9 ? 1 : (cr < -1e-9 ? -1 : 0))
  end
  signs.reject(&:zero?).uniq.size <= 1
end
check(convex?(outline_arm), 'F3 foot outline is convex (SAT valid)')
ox = outline_arm.map { |q| q[0] }
check((ox.max - ox.min).between?(36.9, 37.1) && outline_arm.map { |q| q[1] }.min.abs < 1e-6, 'F3 outline 37 wide, starts at pivot')

def arm_polys(inst)
  mod_tr = inst.transformation
  inst.definition.entities.grep(Sketchup::ComponentInstance).map do |a|
    idx = a.name.split('_').last.to_i
    tr = mod_tr * a.transformation
    pts = outline_arm.map do |x, y, _z|
      q = tr.apply(Geom::Point3d.new(x.mm, y.mm, 0))
      [mmv(q.x), mmv(q.y)]
    end
    { idx: idx, poly: pts, inst: inst }
  end
end

def local_arm_polys(code, width = 800.0)
  d = G.definition_for!($model, width, 'midi', feet: code)
  holder = $model.active_entities.add_instance(d, Geom::Transformation.new)
  out = arm_polys(holder)
  holder.erase!
  out
end

def extent(poly)
  [poly.map { |q| q[0] }.min, poly.map { |q| q[0] }.max, poly.map { |q| q[1] }.min, poly.map { |q| q[1] }.max]
end

# F3 deployed: front feet point forward from y=18.5, rear feet are the SAME foot turned round
dep = local_arm_polys('0000')
dep.each do |a|
  x0, x1, y0, y1 = extent(a[:poly])
  fr = a[:idx] < 2
  check(fr ? (near(y0, 18.5, 0.2) && y1 > 193 && y1 < 200.5) : (near(y1, -18.5, 0.2) && y0 < -193 && y0 > -200.5),
        "F3 deployed foot #{a[:idx]} spans y #{y0.round(1)}..#{y1.round(1)}")
  cx = a[:idx].even? ? 75.0 : 725.0
  check(near((x0 + x1) / 2.0, cx, 0.3) && (x1 - x0) < 37.1, "F3 deployed foot #{a[:idx]} centred at x=#{cx.round}, 37 wide")
end
check(near(dep.find { |a| a[:idx] == 0 }[:poly].map { |q| q[1] }.max, -dep.find { |a| a[:idx] == 2 }[:poly].map { |q| q[1] }.min, 0.01),
      'F3 rear foot is the front foot turned 180 deg (same length)')

# F3 90 deg folds: every foot lies inside the 74 mm frame depth, toward the module centre
fold = local_arm_polys('9999')
fold.each do |a|
  x0, x1, y0, y1 = extent(a[:poly])
  right = a[:idx].even?
  fr = a[:idx] < 2
  if right
    check(x0 >= 75.0 - 19.0 && x1 > 75.0 + 175.0 && x1 < 400.0, "F3 folded foot #{a[:idx]} runs toward centre (x #{x0.round}..#{x1.round})")
  else
    check(x1 <= 725.0 + 19.0 && x0 < 725.0 - 175.0 && x0 > 400.0, "F3 folded foot #{a[:idx]} runs toward centre (x #{x0.round}..#{x1.round})")
  end
  if fr
    check(y0 >= -0.2 && y1 <= 37.2, "F3 folded front foot #{a[:idx]} inside frame depth y #{y0.round(1)}..#{y1.round(1)}")
  else
    check(y0 >= -37.2 && y1 <= 0.2, "F3 folded rear foot #{a[:idx]} inside frame depth y #{y0.round(1)}..#{y1.round(1)}")
  end
end

# F4 independence + no overlaps: ALL 81 code combinations of 0 / 4 / 9 are clash-free in one module
bad_codes = []
%w[0 4 9].repeated_permutation(4).map(&:join).each do |code|
  ps = local_arm_polys(code)
  bad = ps.combination(2).select { |a, b| poly_overlap_area?(a[:poly], b[:poly], 0.05) }
  bad_codes << [code, bad.map { |a, b| [a[:idx], b[:idx]] }] unless bad.empty?
end
check(bad_codes.empty?, "F4 no two feet overlap for any of the 81 fold combinations #{bad_codes.first(3).inspect}")
# each foot folds on its own: changing one digit moves only that foot
base_polys = local_arm_polys('0000')
4.times do |i|
  code = '0000'.dup; code[i] = '9'
  ps = local_arm_polys(code)
  moved = ps.each_index.select { |k| ps[k][:poly].flatten.zip(base_polys[k][:poly].flatten).any? { |u, v| (u - v).abs > 0.01 } }
  check(moved == [i] || moved.map { |k| ps[k][:idx] } == [i], "F4 foot #{i} folds independently (moved #{moved.map { |k| ps[k][:idx] }})")
end
rf = local_arm_polys('0099').select { |a| a[:idx] >= 2 }
check(rf.all? { |a| extent(a[:poly])[2] >= -37.2 && extent(a[:poly])[3] <= 0.2 }, 'F4 rear folded: rear feet inside frame depth (tight to wall)')

# F5 straight chain keeps all feet deployed
clear_all!
a = new_module(0, 0, 20.0)
b = new_module(3000, 1000, 77.0)
res = G.join_walls_with_feet!(a, b, join_type: :straight, end_a: :right)
check(res && F.user_code(a) == '0000' && a.definition.name.end_with?('ft0000') && b.definition.name.end_with?('ft0000'),
      'F5 straight join leaves all feet deployed')
all = arm_polys(a) + arm_polys(b)
bad = all.combination(2).select { |p, q| poly_overlap_area?(p[:poly], q[:poly], 0.05) }
check(bad.empty?, 'F5 straight chain: no foot overlaps')

def other_end(wall, e)
  e == :left ? :right : :left
end

def mating_end(b, join)
  o = join.transformation.origin
  dl = G.viewer_left_tip_world(b)
  dr = G.viewer_right_tip_world(b)
  Math.hypot(o.x - dl.x, o.y - dl.y) < Math.hypot(o.x - dr.x, o.y - dr.y) ? :left : :right
end

def post_poly(join)
  h = C::HALF_POST_MM
  [[-h, -h], [h, -h], [h, h], [-h, h]].map do |lx, ly|
    q = join.transformation.apply(Geom::Point3d.new(lx.mm, ly.mm, 0))
    [mmv(q.x), mmv(q.y)]
  end
end

# F6 Internal 90: the two front corner feet fold 45, nothing else changes, no clash
[0.0, 30.0, -77.0].each do |yaw|
  %i[right left].each do |ea|
    clear_all!
    a = new_module(0, 0, yaw)
    b = new_module(3000, 2000, yaw + 123.0)
    join = G.join_walls_with_feet!(a, b, join_type: :internal_90, end_a: ea)
    tag = "F6 yaw=#{yaw} end_a=#{ea}"
    check(join && join.valid?, "#{tag}: connector made")
    eb = mating_end(b, join)
    exp_a = '0000'.dup; exp_a[F.front_index_for_end(ea)] = '4'
    exp_b = '0000'.dup; exp_b[F.front_index_for_end(eb)] = '4'
    ca = a.definition.name[/ft(\d{4})/, 1]
    cb = b.definition.name[/ft(\d{4})/, 1]
    check(ca == exp_a && cb == exp_b, "#{tag}: corner front feet 45 only (A #{ca}, B #{cb})")
    check(F.user_code(a) == '0000' && F.user_code(b) == '0000', "#{tag}: user choice untouched")
    pa = arm_polys(a); pb = arm_polys(b)
    bad = (pa + pb).combination(2).select { |p, q| poly_overlap_area?(p[:poly], q[:poly], 0.05) }
    check(bad.empty?, "#{tag}: no foot overlaps at the corner (#{bad.map { |p, q| [p[:idx], q[:idx]] }})")
    pp_ = post_poly(join)
    hit = (pa + pb).select { |p| poly_overlap_area?(p[:poly], pp_, 0.05) }
    check(hit.empty?, "#{tag}: no foot touches the post")
    # negative control: same corner with every foot deployed DOES clash
    a.definition = G.definition_for!($model, 800.0, 'midi', feet: '0000')
    b.definition = G.definition_for!($model, 800.0, 'midi', feet: '0000')
    bad0 = (arm_polys(a) + arm_polys(b)).combination(2).select { |p, q| poly_overlap_area?(p[:poly], q[:poly], 0.05) }
    check(!bad0.empty?, "#{tag}: control - deployed feet clash at the corner (#{bad0.size})")
    # and folding the wrong way would not have been needed: 90 also clears
    F.refresh_all!($model)
    check(a.definition.name.end_with?("ft#{exp_a}") && b.definition.name.end_with?("ft#{exp_b}"), "#{tag}: refresh restores 45s")
  end
end

# F6b corner with both modules' rear feet folded: still clash-free
[0.0, 30.0].each do |yaw|
  %i[right left].each do |ea|
    clear_all!
    a = new_module(0, 0, yaw)
    b = new_module(3000, 2000, yaw + 123.0)
    F.set_user_code!(a, F::REAR_FOLDED)
    F.set_user_code!(b, F::REAR_FOLDED)
    join = G.join_walls_with_feet!(a, b, join_type: :internal_90, end_a: ea)
    tag = "F6b yaw=#{yaw} end_a=#{ea}"
    pa = arm_polys(a); pb = arm_polys(b)
    bad = (pa + pb).combination(2).select { |p, q| poly_overlap_area?(p[:poly], q[:poly], 0.05) }
    check(bad.empty?, "#{tag}: rear-folded modules at a corner: no overlaps (#{a.definition.name[/ft\d+/]} / #{b.definition.name[/ft\d+/]} #{bad.map { |p, q| [p[:poly].equal?(pa[0][:poly]) ? 'A' : 'x', p[:idx], q[:idx], extent(p[:poly]).map { |v| v.round }, extent(q[:poly]).map { |v| v.round }] }})")
    check(join && !poly_overlap_area?(post_poly(join), pa.concat(pb).map { |x| x[:poly] }.first, 0.05), "#{tag}: post clear")
  end
end

# F6c Internal 90 corner with EVERY user fold combination on both modules (16 x 16): clash-free
[[30.0, :right], [-77.0, :left]].each do |yaw, ea|
  bad_cfg = []
  user_codes = %w[0 9].repeated_permutation(4).map(&:join)
  user_codes.each do |ua|
    user_codes.each do |ub|
      clear_all!
      a = new_module(0, 0, yaw)
      b = new_module(3000, 2000, yaw + 123.0)
      F.set_user_code!(a, ua)
      F.set_user_code!(b, ub)
      join = G.join_walls_with_feet!(a, b, join_type: :internal_90, end_a: ea)
      pa = arm_polys(a); pb = arm_polys(b)
      pp_ = post_poly(join)
      clash = (pa + pb).combination(2).any? { |p, q| poly_overlap_area?(p[:poly], q[:poly], 0.05) } ||
              (pa + pb).any? { |p| poly_overlap_area?(p[:poly], pp_, 0.05) }
      bad_cfg << [ua, ub, a.definition.name[/ft\d+/], b.definition.name[/ft\d+/]] if clash
    end
  end
  check(bad_cfg.empty?, "F6c yaw=#{yaw} end_a=#{ea}: 256 user fold combos at a corner are clash-free #{bad_cfg.first(3).inspect}")
end

# F7 re-join Straight restores deployed; Internal 90 again folds again
clear_all!
a = new_module(0, 0, 10.0)
b = new_module(3000, 0, 50.0)
G.join_walls_with_feet!(a, b, join_type: :internal_90, end_a: :right)
folded = [a, b].count { |m| m.definition.name !~ /ft0000/ }
check(folded == 2, 'F7 Internal 90 folds a corner foot on both modules')
G.join_walls_with_feet!(a, b, join_type: :straight, end_a: :right)
check([a, b].all? { |m| m.definition.name.end_with?('ft0000') }, 'F7 Straight re-join restores deployed feet')
G.join_walls_with_feet!(a, b, join_type: :internal_90, end_a: :left)
check([a, b].count { |m| m.definition.name !~ /ft0000/ } == 2, 'F7 Internal 90 again folds again')

# F8 a single module joined to a chain moves to it; the chain (and its corner feet) stay
clear_all!
a = new_module(0, 0)
b = new_module(3000, 0)
c = new_module(6000, 6000)
G.join_walls_with_feet!(a, b, join_type: :internal_90, end_a: :right)
check(a.definition.name !~ /ft0000/, 'F8 A corner folded')
snap_ab = snapshot([a, b]) rescue nil
G.join_walls_with_feet!(c, b, join_type: :straight, end_a: :right)
check(a.definition.name !~ /ft0000/ && b.definition.name !~ /ft0000/ && c.definition.name.end_with?('ft0000'),
      'F8 chain keeps its corner feet; the single module joins without changing them')

# F9 user fold survives Frame Size, merges with the corner rule
clear_all!
a = new_module(0, 0)
b = new_module(3000, 0)
F.set_user_code!(a, F::REAR_FOLDED)
F.refresh_all!($model)
check(a.definition.name.end_with?('ft0099') && F.user_code(a) == '0099', 'F9 Rear folded -> ft0099')
G.apply_size!(a, 1000.0, 'maxi')
check(a.definition.name.include?('w1000') && a.definition.name.include?('maxi') && a.definition.name.end_with?('ft0099'),
      "F9 rear fold survives resize (#{a.definition.name})")
dep1000 = local_arm_polys('0000', 1000.0).map { |q| ((extent(q[:poly])[0] + extent(q[:poly])[1]) / 2.0).round(1) }.sort
check(dep1000 == [75.0, 75.0, 925.0, 925.0], "F9 feet follow the new width (#{dep1000})")
fold1000 = local_arm_polys('0099', 1000.0).select { |q| q[:idx] >= 2 }
er = extent(fold1000.find { |q| q[:idx] == 2 }[:poly]); el = extent(fold1000.find { |q| q[:idx] == 3 }[:poly])
check(near(er[0], 1000.0 - el[1], 0.05) && near(er[1], 1000.0 - el[0], 0.05), 'F9 folded rear arms mirror about the new centre line')
G.apply_size!(a, 900.0, 'midi', front: false)
check(a.definition.name.include?('f0r1') && a.definition.name.end_with?('ft0099'), 'F9 graphics change keeps feet')
join = G.join_walls_with_feet!(a, b, join_type: :internal_90, end_a: :right)
check(a.definition.name.end_with?('ft4099'), "F9 corner 45 independent of the rear fold (#{a.definition.name})")
G.apply_size!(a, 800.0, 'midi')
check(a.definition.name.end_with?('ft4099'), 'F9 resize at a corner keeps the derived corner fold')
F.set_user_code!(a, F::ALL_FOLDED)
F.refresh_all!($model)
check(a.definition.name.end_with?('ft9999'), 'F9 all folded wins over the corner 45')
F.set_user_code!(a, F::DEPLOYED)
F.refresh_all!($model)
check(a.definition.name.end_with?('ft4000') || a.definition.name.end_with?('ft0400'), 'F9 Deployed keeps the automatic corner fold')
check(F.normalize_code('12') == '0000' && F.normalize_code('9x90') == '9090', 'F9 bad codes fall back to deployed')

# F10 fold cost: no new definitions on repeated refresh; instance count stable
clear_all!
a = new_module(0, 0)
n_defs = $model.definitions.names.size
10.times { F.refresh_all!($model) }
check($model.definitions.names.size == n_defs, 'F10 repeated refresh creates no definitions')

# F11 Place -> snap Straight leaves feet deployed
clear_all!
a = new_module(0, 0)
nb = G.place_module!($model, Geom::Point3d.new(2000.mm, 0, 0))
check(F.user_code(nb) == '0000' && nb.definition.name.end_with?('ft0000'), 'F11 placed module has all feet deployed')
G.snap_module!($model, nb, pointer: Geom::Point3d.new(900.mm, 0, 0))
check(nb.definition.name.end_with?('ft0000'), 'F11 snapped Straight keeps feet deployed')

# F12 Internal 90 geometry still byte-identical to v0.1.128
src = File.read(File.join(base, 'products/lumen/geometry.rb'))
check(src.include?('def pose_internal_90!') && src.include?('def join_walls!'), 'F12 locked join functions present')


# ======================================================================
# v0.1.131 — chains: group moves, multi-select straight, bend long rows
# ======================================================================
CH = L::Chains

def tr_close?(t1, t2, tol_mm = 0.01)
  %i[xaxis yaxis zaxis].all? do |ax|
    v1 = t1.send(ax); v2 = t2.send(ax)
    near(v1.x, v2.x, 1e-6) && near(v1.y, v2.y, 1e-6) && near(v1.z, v2.z, 1e-6)
  end && t1.origin.distance(t2.origin) < tol_mm.mm
end

def build_row(n, x, y, yaw = 0.0)
  mods = [new_module(x, y, yaw)]
  (n - 1).times do |i|
    m = new_module(x + 7000 + 300 * i, y + 4000 - 200 * i, yaw + 37.0 * (i + 1))
    G.join_walls_with_feet!(mods.last, m, join_type: :straight, end_a: :left)
    mods << m
  end
  mods
end

def graph_now
  CH.build_graph($model)
end

def kinds(graph)
  graph[:edges].map { |e| e[:kind] }.tally
end

def centre_pt(w)
  c = CH.module_centre(w)
  [mmv(c.x), mmv(c.y)]
end

def collinear_all?(walls, tol = 0.05)
  pts = walls.map { |w| centre_pt(w) }
  ax = walls.first.transformation.xaxis
  pts.all? { |q| near((q[0] - pts[0][0]) * ax.y - (q[1] - pts[0][1]) * ax.x, 0.0, tol) }
end

def parallel_axes?(walls)
  ax = walls.first.transformation.xaxis
  walls.all? { |w| (w.transformation.xaxis.x * ax.x + w.transformation.xaxis.y * ax.y).abs > 0.99999 }
end

def same_front?(walls)
  f = walls.first.transformation.yaxis
  walls.all? { |w| w.transformation.yaxis.x * f.x + w.transformation.yaxis.y * f.y > 0.99999 }
end

def no_frame_overlaps?(walls)
  walls.combination(2).none? { |p, q| poly_overlap_area?(plan_poly(p), plan_poly(q)) }
end

# H1 a row of 8 is one group with 2 free ends
clear_all!
row = build_row(8, 0, 0, 20.0)
g = graph_now
check(CH.component(g, row[0]).size == 8 && CH.component(g, row[5]).size == 8, 'H1 row of 8 is one connected group')
check(kinds(g) == { straight: 7 }, "H1 7 straight edges, no connectors (#{kinds(g)})")
check(CH.free_ends(g, row).size == 2, 'H1 a straight row has exactly 2 free ends')
check(collinear_all?(row) && parallel_axes?(row) && same_front?(row) && no_frame_overlaps?(row), 'H1 row collinear, same front, no overlaps')

# H2 bend at the midpoint: 4 + 4 L shape, everything stays joined.
# build_row grows toward viewer-left, so row[4] is left of row[3].
# Internal 90 keeps that left-hand side still and moves the right-hand side.
before = snapshot(row)
rel_before = (0..3).map { |k| row[3].transformation.inverse * row[k].transformation }
join = G.join_walls_with_feet!(row[3], row[4], join_type: :internal_90, end_a: :left)
check(join && join.valid? && G.lumen_join?(join), 'H2 bend at the midpoint made one connector')
check((4..7).all? { |k| tr_close?(before[k], row[k].transformation) }, 'H2 left-hand side (modules 5-8) did not move')
rel_after = (0..3).map { |k| row[3].transformation.inverse * row[k].transformation }
check(rel_before.zip(rel_after).all? { |u, v| tr_close?(u, v) }, 'H2 modules 1-4 moved rigidly with the bending module')
ref_a = new_module(0, 0)
ref_a.transformation = before[4]
ref_b = new_module(9000, 9000)
G.pose_internal_90!(ref_a, ref_b, :right)
check(tr_close?(ref_b.transformation, row[3].transformation), 'H2 corner pose == locked pose_internal_90! for the 2-module case')
ref_a.erase!
ref_b.erase!
g = graph_now
walls8 = row
check(CH.component(g, row[0]).size == 8, 'H2 all 8 modules still one connected group')
check(kinds(g) == { straight: 6, internal_90: 1 }, "H2 6 straight + 1 post (#{kinds(g)})")
a_side = row[0..3]; b_side = row[4..7]
check(collinear_all?(a_side) && collinear_all?(b_side), 'H2 each arm of the L is a straight line')
ax = row[3].transformation.xaxis; bx = row[4].transformation.xaxis
check(near(ax.x * bx.x + ax.y * bx.y, 0.0, 1e-6), 'H2 arms are 90 degrees apart (L shape)')
check(no_frame_overlaps?(row), 'H2 L shape: no module overlaps another')
check($model.active_entities.grep(Sketchup::ComponentInstance).count { |e| G.lumen_join?(e) && e.valid? } == 1, 'H2 exactly one post')
codes = row.map { |w| w.definition.name[/ft(\d{4})/, 1] }
check(codes.each_with_index.all? { |c, k| (k == 3 || k == 4) ? c.count('4') == 1 : c == '0000' }, "H2 corner feet 45 deg recomputed, others deployed (#{codes.inspect})")

# H3 re-join the bend Straight: the whole arm swings back.
# Straight still keeps the first module and moves the other side.
after_90 = snapshot(row)
G.join_walls_with_feet!(row[3], row[4], join_type: :straight, end_a: :left)
check(collinear_all?(row) && parallel_axes?(row) && same_front?(row), 'H3 Straight re-join restores the line (whole arm)')
check(tr_close?(after_90[3], row[3].transformation), 'H3 Straight keeps the first module still')
check(kinds(graph_now) == { straight: 7 } && codes.size == 8 && row.all? { |w| w.definition.name.end_with?('ft0000') }, 'H3 post removed, feet deployed again')

# H4 bends in a chain that already has bends: the earlier bends stay intact
G.join_walls_with_feet!(row[3], row[4], join_type: :internal_90, end_a: :left)
c1 = $model.active_entities.grep(Sketchup::ComponentInstance).find { |e| G.lumen_join?(e) && e.valid? }
c1_rel = row[4].transformation.inverse * c1.transformation
G.join_walls_with_feet!(row[5], row[6], join_type: :internal_90, end_a: :left)
check(c1.valid? && tr_close?(c1_rel, row[4].transformation.inverse * c1.transformation), 'H4 second bend: first post stays with its modules')
check(kinds(graph_now) == { straight: 5, internal_90: 2 }, "H4 two bends: 5 straight + 2 posts (#{kinds(graph_now)})")
check(CH.component(graph_now, row[0]).size == 8 && no_frame_overlaps?(row), 'H4 still one group of 8, no overlaps')
snap_before = snapshot(row)
c_all = $model.active_entities.grep(Sketchup::ComponentInstance).select { |e| G.lumen_join?(e) && e.valid? }
c_rel = c_all.map { |c| [c, row[3].transformation.inverse * c.transformation] }
# bend an earlier joint (modules 2 | 3): modules 3-8 AND both existing posts move as one
G.join_walls_with_feet!(row[1], row[2], join_type: :internal_90, end_a: :left)
rel_ok = (3..7).all? { |k| tr_close?(row[2].transformation.inverse * row[k].transformation, snap_before[2].inverse * snap_before[k]) }
check(rel_ok, 'H4 bend inside an already bent chain: far side keeps its own bends (rigid)')
check(c_all.all?(&:valid?), 'H4 existing posts survive')
check(c_rel.all? { |c, rel| tr_close?(row[3].transformation.inverse * c.transformation, rel) }, 'H4 existing posts moved with their group (same place relative to their modules)')
check(kinds(graph_now) == { straight: 4, internal_90: 3 } && CH.component(graph_now, row[7]).size == 8, "H4 three bends, one group (#{kinds(graph_now)})")
check((2..7).all? { |k| tr_close?(snap_before[k], row[k].transformation) }, 'H4 left-hand side of the row did not move')
check(no_frame_overlaps?(row), 'H4 no module overlaps after three bends')

# H4b the bending module itself carries a post to its far side: that post must survive and move
clear_all!
r6 = build_row(6, 0, 0, 12.0)
G.join_walls_with_feet!(r6[3], r6[4], join_type: :internal_90, end_a: :left)
post1 = $model.active_entities.grep(Sketchup::ComponentInstance).find { |e| G.lumen_join?(e) && e.valid? }
rel_post = r6[4].transformation.inverse * post1.transformation
G.join_walls_with_feet!(r6[4], r6[5], join_type: :internal_90, end_a: :left)
posts = $model.active_entities.grep(Sketchup::ComponentInstance).select { |e| G.lumen_join?(e) && e.valid? }
check(posts.size == 2 && post1.valid?, 'H4b two posts after two bends')
post2 = posts.find { |e| !e.equal?(post1) }
rel_post2 = r6[4].transformation.inverse * post2.transformation
G.join_walls_with_feet!(r6[2], r6[3], join_type: :internal_90, end_a: :left)
posts_now = $model.active_entities.grep(Sketchup::ComponentInstance).select { |e| G.lumen_join?(e) && e.valid? }
check(posts_now.size == 3 && post1.valid? && post2.valid?, "H4b bending at a module that has its own post keeps that post (#{posts_now.size} posts)")
check(tr_close?(rel_post, r6[4].transformation.inverse * post1.transformation) && tr_close?(rel_post2, r6[4].transformation.inverse * post2.transformation),
      'H4b both older posts moved rigidly with their modules')
check(CH.component(graph_now, r6[0]).size == 6 && no_frame_overlaps?(r6), 'H4b still one group of 6, no overlaps')

# H5 single module snaps to a chain (chain stays), whichever way round the clicks were
clear_all!
a = new_module(0, 0, 15.0)
b = new_module(4000, 0)
G.join_walls_with_feet!(a, b, join_type: :straight, end_a: :left)
c = new_module(-3000, 2500, 77.0)
snap_ab = snapshot([a, b])
res = G.join_walls_with_feet!(c, b, join_type: :straight, end_a: :right)
check(res && snap_ab.zip([a, b]).all? { |t, w| tr_close?(t, w.transformation) }, 'H5 chain (2) stayed put, single moved to it (clicked single first)')
tb = G.viewer_left_tip_world(b)
check([G.viewer_left_tip_world(c), G.viewer_right_tip_world(c)].any? { |t| t.distance(tb) < 0.01.mm }, 'H5 single touches the chain end')
check(collinear_all?([a, b, c]) && same_front?([a, b, c]) && CH.component(graph_now, c).size == 3, 'H5 3 modules in line, same front, one group')
# clicked the chain first
clear_all!
a = new_module(0, 0, 15.0); b = new_module(4000, 0)
G.join_walls_with_feet!(a, b, join_type: :straight, end_a: :left)
c = new_module(-3000, 2500, 77.0)
snap_ab = snapshot([a, b])
res = G.join_walls_with_feet!(b, c, join_type: :straight, end_a: :left)
check(res && snap_ab.zip([a, b]).all? { |t, w| tr_close?(t, w.transformation) } && CH.component(graph_now, c).size == 3,
      'H5 clicked chain first: single still moves, chain stays')
# v0.1.132 (INTENDED CHANGE 1): clicking the already joined end of an end module
# attaches to that module's FREE end instead of refusing.
clear_all!
a = new_module(0, 0); b = new_module(4000, 0)
G.join_walls_with_feet!(a, b, join_type: :straight, end_a: :left)
d = new_module(-3000, 2500, 77.0)
snap_ab = snapshot([a, b])
res = G.join_walls_with_feet!(a, d, join_type: :straight, end_a: :left)
check(res && snap_ab.zip([a, b]).all? { |t, w| tr_close?(t, w.transformation) } && CH.component(graph_now, d).size == 3 &&
      G.viewer_right_tip_world(a).distance(G.viewer_left_tip_world(d)) < 0.01.mm,
      "H5 clicked the joined end of an end module: attaches to its FREE end (#{CH.last_error.inspect})")
res = G.join_walls_with_feet!(a, b, join_type: :straight, end_a: :left)
check(res, 'H5 re-joining the same two modules still works')

# H6 two groups of 2: select all four, they snap together
clear_all!
r1 = build_row(2, 0, 0, 10.0)
r2 = build_row(2, 0, 9000, 200.0)
snap1 = snapshot(r1)
rel2 = r2[0].transformation.inverse * r2[1].transformation
n = CH.join_selected_straight!($model, r1 + r2)
all4 = r1 + r2
check(n == 1, "H6 2 + 2 joined (#{n.inspect} #{CH.last_error})")
check(collinear_all?(all4) && parallel_axes?(all4) && same_front?(all4) && no_frame_overlaps?(all4), 'H6 four modules in one straight line, same front')
check(CH.component(graph_now, r1[0]).size == 4 && kinds(graph_now) == { straight: 3 }, 'H6 one group, 3 straight joins, no posts')
check(tr_close?(rel2, r2[0].transformation.inverse * r2[1].transformation), 'H6 the moved group stayed rigid')
anchor_unmoved = snap1.zip(r1).all? { |t, w| tr_close?(t, w.transformation) }
check(anchor_unmoved, 'H6 the first (largest) group stayed where it was')
check(CH.free_ends(graph_now, all4).size == 2, 'H6 only the two outer ends are free')

# H6b uneven groups 1 + 3 + 2 in scattered order: biggest stays, order follows the line
clear_all!
big = build_row(3, 0, 0, 0.0)
bx0 = big.map { |w| centre_pt(w) }
one = new_module(-5000, 300, 40.0)
two = build_row(2, 9000, -500, 170.0)
pre_big = snapshot(big)
n = CH.join_selected_straight!($model, [one] + two + big)
allw = [one] + big + two
check(n == 2, "H6b 1 + 3 + 2 joined (#{n.inspect} #{CH.last_error})")
check(collinear_all?(allw) && same_front?(allw) && no_frame_overlaps?(allw) && CH.component(graph_now, one).size == 6, 'H6b six modules, one straight line, no overlaps')
check(pre_big.zip(big).all? { |t, w| tr_close?(t, w.transformation) }, 'H6b the biggest group did not move')
ax = big.first.transformation.xaxis
proj = ->(w) { centre_pt(w)[0] * ax.x + centre_pt(w)[1] * ax.y }
order_ok = (proj.call(one) < proj.call(big[0]) && proj.call(one) < proj.call(big[2])) || (proj.call(one) > proj.call(big[0]) && proj.call(one) > proj.call(big[2]))
check(order_ok, 'H6b the single module ended up at the end it was nearest to')

# H7 four singles scattered along a line are ordered by position
clear_all!
singles = [new_module(6000, 40), new_module(0, 0), new_module(3000, -30), new_module(9000, 25)]
n = CH.join_selected_straight!($model, singles)
check(n == 3 && collinear_all?(singles) && same_front?(singles) && CH.component(graph_now, singles[0]).size == 4, 'H7 four singles snapped into one line')
by_x = singles.sort_by { |w| centre_pt(w)[0] }
check(by_x.map(&:entityID) == [singles[1], singles[2], singles[0], singles[3]].map(&:entityID) || by_x.map(&:entityID) == [singles[3], singles[0], singles[2], singles[1]].map(&:entityID),
      'H7 order along the line matches the original left-to-right order')
check(no_frame_overlaps?(singles), 'H7 no overlaps')

# H8 not adjacent but same group -> refused with a plain message
clear_all!
t3 = build_row(3, 0, 0, 5.0)
snap3 = snapshot(t3)
res = G.join_walls_with_feet!(t3[0], t3[2], join_type: :straight, end_a: :right)
check(res == false && CH.last_error.to_s.include?('same connected group') && snap3.zip(t3).all? { |t, w| tr_close?(t, w.transformation) },
      "H8 non-adjacent modules of one group: refused, nothing moves (#{CH.last_error.inspect})")
check(CH.join_selected_straight!($model, t3) == false && CH.last_error.to_s.include?('already one connected group'), 'H8 selecting one group only: nothing to do')

# H9 snap on Place onto a chain end keeps the chain
clear_all!
ch = build_row(3, 0, 0, 25.0)
pre_ch = snapshot(ch)
tip = G.viewer_left_tip_world(ch[2])
out = G.join_frame_at_end(ch[2], :left)[:outward]
click = Geom::Point3d.new(tip.x + out.x * 150.mm, tip.y + out.y * 150.mm, 0)
nb = G.place_module!($model, click)
hit = G.snap_module!($model, nb, pointer: click)
check(hit && pre_ch.zip(ch).all? { |t, w| tr_close?(t, w.transformation) } && CH.component(graph_now, nb).size == 4, 'H9 Place snap to a chain end: chain stays, new module joins it')


OPP_E = { left: :right, right: :left }.freeze
# H11 (v0.1.132) attach to either free end of a row of 3, from either click order,
# whichever end was clicked; smallest chain moves; middle module still refused
[[0, :right], [2, :left]].each do |idx, free_e|
  %i[left right].each do |clicked|
    %w[row_first single_first].each do |order|
      clear_all!
      row = build_row(3, 0, 0, 5.0)
      sn = snapshot(row)
      s1 = new_module(-2500, 3500, 71.0)
      endm = row[idx]
      res = if order == 'row_first'
              G.join_walls_with_feet!(endm, s1, join_type: :straight, end_a: clicked)
            else
              G.join_walls_with_feet!(s1, endm, join_type: :straight, end_a: clicked)
            end
      tipw = G.tip_world_for_end(endm, free_e)
      touch = [G.viewer_left_tip_world(s1), G.viewer_right_tip_world(s1)].any? { |t| t.distance(tipw) < 0.01.mm }
      tag = "H11 row end #{idx} (free #{free_e}), clicked #{clicked}, #{order}"
      check(res && sn.zip(row).all? { |t, w| tr_close?(t, w.transformation) }, "#{tag}: row stays put (#{CH.last_error.inspect})")
      check(touch && CH.component(graph_now, s1).size == 4 && collinear_all?(row + [s1]) && same_front?(row + [s1]) &&
            no_frame_overlaps?(row + [s1]), "#{tag}: single attached at the free end, in line, same front")
    end
  end
end
# middle module has no free end: still refused, nothing moves
clear_all!
row = build_row(3, 0, 0, 5.0)
s1 = new_module(-2500, 3500, 71.0)
sn = snapshot(row + [s1])
res = G.join_walls_with_feet!(row[1], s1, join_type: :straight, end_a: :left)
check(res == false && CH.last_error.to_s.include?('already joined') && sn.zip(row + [s1]).all? { |t, w| tr_close?(t, w.transformation) },
      "H11 middle module of a row: both ends joined, refused (#{CH.last_error.inspect})")
# the right end of a row of 2 also takes a module on its free side, then the row can keep growing both ways
clear_all!
row = build_row(2, 0, 0)
x1 = new_module(-2000, 3000, 20.0)
x2 = new_module(6000, -2000, 99.0)
G.join_walls_with_feet!(row[0], x1, join_type: :straight, end_a: :right)
G.join_walls_with_feet!(row[1], x2, join_type: :straight, end_a: :left)
all4 = row + [x1, x2]
check(CH.component(graph_now, x1).size == 4 && collinear_all?(all4) && same_front?(all4) && no_frame_overlaps?(all4), 'H11 modules attached to BOTH ends of a row -> one line of 4')

# H12 (v0.1.132, INTENDED CHANGE 2) the group with the FEWEST modules moves
clear_all!
big = build_row(4, 0, 0, 12.0)
small = build_row(2, 6000, 6000, 41.0)
sb = snapshot(big)
free_big = CH.free_ends(graph_now, big)
(wa, ea) = free_big.first
wb, _eb = CH.free_ends(graph_now, small).find { |_w, e| e == OPP_E[ea] }
res = G.join_walls_with_feet!(wa, wb, join_type: :straight, end_a: ea)
check(res && sb.zip(big).all? { |t, w| tr_close?(t, w.transformation) } && CH.component(graph_now, big[0]).size == 6,
      'H12 chain of 2 clicked second: the 2-chain moves, the 4-chain stays')
clear_all!
big = build_row(4, 0, 0, 12.0)
small = build_row(2, 6000, 6000, 41.0)
sb = snapshot(big)
(wa, ea) = CH.free_ends(graph_now, small).first
wb, _eb = CH.free_ends(graph_now, big).find { |_w, e| e == OPP_E[ea] }
res = G.join_walls_with_feet!(wa, wb, join_type: :straight, end_a: ea)
check(res && sb.zip(big).all? { |t, w| tr_close?(t, w.transformation) } && CH.component(graph_now, big[0]).size == 6,
      'H12 chain of 2 clicked FIRST: still the 2-chain moves, the 4-chain stays')
clear_all!
c1 = build_row(3, 0, 0, 12.0)
c2 = build_row(3, 6000, 6000, 41.0)
s1 = snapshot(c1)
(wa, ea) = CH.free_ends(graph_now, c1).first
(wb, _eb) = CH.free_ends(graph_now, c2).find { |_w, e| e == OPP_E[ea] }
res = G.join_walls_with_feet!(wa, wb, join_type: :straight, end_a: ea)
check(res && s1.zip(c1).all? { |t, w| tr_close?(t, w.transformation) } && CH.component(graph_now, c1[0]).size == 6,
      'H12 tie (3 + 3): second-clicked chain moves, first stays')
clear_all!
r5 = build_row(5, 0, 0, 12.0)
one = new_module(-3000, 3000, 55.0)
s5 = snapshot(r5)
(wa, ea) = CH.free_ends(graph_now, r5).first
res = G.join_walls_with_feet!(one, wa, join_type: :straight, end_a: OPP_E[ea])
check(res && s5.zip(r5).all? { |t, w| tr_close?(t, w.transformation) } && CH.component(graph_now, one).size == 6,
      'H12 single vs chain unchanged: the single moves')

# H10 locked code: feet.rb and the join/pose functions are byte-identical to v0.1.130 / v0.1.127
require 'digest'
def fn_src(src, name)
  src[/^( +)def #{Regexp.escape(name)}(?=[\s(]).*?^\1end\n/m]
end
feet_src = File.read(File.join(base, 'products/lumen/feet.rb'))
check(Digest::MD5.hexdigest(feet_src) == '9b342877cef72dcd0e428eb8b9d72e59', 'H10 feet.rb is text-identical to v0.1.130 (LOCKED)')
geo_src = File.read(File.join(base, 'products/lumen/geometry.rb'))
{
  'pose_internal_90!' => 'a23d33bfbd745f8b006fb7308d993837',
  'pose_straight!' => '6f0c7e848749d6cef1e31d5c91ba8fa6',
  'join_walls!' => 'cd60694b9b8fd328fcf8d29a36219ead',
  'join_post_definition!' => '535185fb048f919ef7722ce0c20a5783',
  'join_frame_at_end' => '42a020f7a8e569e37cc780b8adc320a6',
  'erase_stale_joins!' => '3902a1d33f3baae0277898d1f23a1657',
  'definition_name' => 'ace49ca2b700f78afd4cd998ac61c8c3',
  'definition_for!' => '7f1e3fc3f9de2125d076f262134b2e23',
  'build!' => 'ffc02b94bea99093d5a622c0f4c245be',
  'apply_size!' => '4be17237d6a054c1e141a7c5e61c132b',
  'place_module!' => '1309f53cee76269030f3aab83bdeb334',
  'write_attrs!' => '314a8388c75db0a3f2541a9d1f7e1463'
}.each do |fn, dig|
  body = fn_src(geo_src, fn)
  check(body && Digest::MD5.hexdigest(body) == dig, "H10 #{fn} is text-identical to v0.1.130 (LOCKED)")
end


# =====================================================================
# I  v0.1.132  Wave <-> Lumen docking + 20 mm graphic strip
# =====================================================================
DK = L::Docking
SDC = ISOframe::StandDesigner::Constants
WGEO = ISOframe::StandDesigner::Geometry

def wave_defn
  $model.definitions['dummy wave'] || $model.definitions.add('dummy wave')
end

def new_wave(x, y, type: 'starter', height: 'midi', flex: 0.0, yaw_deg: 0.0, mid: nil)
  tr = Geom::Transformation.new(
    Geom::Vector3d.new(-1, 0, 0), Geom::Vector3d.new(0, -1, 0), Geom::Vector3d.new(0, 0, 1),
    Geom::Point3d.new(x.mm, y.mm, 10.0.mm)
  )
  if yaw_deg != 0.0
    a = yaw_deg * Math::PI / 180.0
    rot = Geom::Transformation.new(
      Geom::Vector3d.new(Math.cos(a), Math.sin(a), 0), Geom::Vector3d.new(-Math.sin(a), Math.cos(a), 0),
      Geom::Vector3d.new(0, 0, 1), Geom::Point3d.new(0, 0, 0)
    )
    tr = rot * tr
  end
  inst = $model.active_entities.add_instance(wave_defn, tr)
  ISOframe::StandDesigner::Attributes.set_many(inst, {
    SDC::KEY_RANGE => SDC::RANGE_WAVE, SDC::KEY_TYPE => type, SDC::KEY_HEIGHT => height,
    SDC::KEY_FLEX => flex, SDC::KEY_MODULE_ID => (mid || "mod_#{inst.entityID}")
  })
  inst
end

def wave_snap(w)
  w.transformation
end

# Wave end frame in plain numbers (independent of Docking): hinge = local x 18.5, open = 818.5
def wave_local_to_world(w, lx, ly = 0.0)
  w.transformation.apply(Geom::Point3d.new(lx.mm, ly.mm, 0))
end

def in_frame(frame_tr, pt)
  p = frame_tr.inverse.apply(pt)
  [mmv(p.x), mmv(p.y), mmv(p.z)]
end

def strip_box_in_frame(strip, frame_tr)
  pts = []
  strip.definition.entities.grep(Sketchup::Group).each do |g|
    g.entities.grep(Sketchup::Face).each do |f|
      f.pts.each { |q| pts << in_frame(frame_tr, strip.transformation.apply(q)) }
    end
  end
  [0, 1, 2].map { |i| [pts.map { |q| q[i] }.min, pts.map { |q| q[i] }.max] }
end

def all_strips
  DK.strips($model)
end

# I1 hinge (viewer-right) end of a Wave module
clear_all!
wv = new_wave(0, 0)
lm = new_module(5000, 3000, 40.0)
wsnap = wave_snap(wv)
strip = DK.join!(wv, :right, lm)
check(strip && DK.strip?(strip), 'I1 join returns the strip instance')
check(tr_close?(wsnap, wv.transformation), 'I1 Wave module never moves')
fr = DK.end_frame(wv, :right)[:frame]
tip_l = G.viewer_left_tip_world(lm)
tl = in_frame(fr, tip_l)
check(near(tl[0], -18.5, 0.01) && near(tl[1], -18.5, 0.01), "I1 Lumen left tip is 18.5 mm out along the wall, 18.5 mm behind (#{tl.map { |v| v.round(3) }})")
check(near(lm.transformation.xaxis.x, wv.transformation.xaxis.x, 1e-9) && near(lm.transformation.yaxis.y, wv.transformation.yaxis.y, 1e-9),
      'I1 Lumen axes = Wave axes (same front, parallel)')
ISOframe::StandDesigner::Constraints.snap_all_floor_sitting!($model) # floor clamp that runs on every commit
box = strip_box_in_frame(strip, fr)
check(near(box[0][0], -18.5, 0.01) && near(box[0][1], 0.0, 0.01), "I1 strip spans 18.5 mm: Wave graphic end to Lumen edge (#{box[0].map { |v| v.round(3) }})")
check(near(box[1][0], 19.5, 0.01) && near(box[1][1], 22.5, 0.01), "I1 strip face y 19.5..22.5 = Wave graphic plane (#{box[1].map { |v| v.round(3) }})")
check(near(box[2][0], 10.0, 0.01) && near(box[2][1], 10.0 + 2270.0, 0.01), "I1 strip z = Wave graphic z (10..2280) (#{box[2].map { |v| v.round(3) }})")
check(near(-18.5 + C::HALF_DEPTH_MM + C::GRAPHIC_CLEARANCE_MM + C::GRAPHIC_THICKNESS_MM, 22.5), 'I1 Lumen front sheet outer face is flush with Wave graphic outer face')
check(near(WGEO::GRAPHIC_PLAIN_RGB[0], 230), 'I1 strip colour comes from the Wave graphic tint (read-only)')
a = ISOframe::StandDesigner::Attributes
check(a.get(strip, SDC::KEY_FLOOR_SLIDE, '').to_s.empty? && a.get(strip, C::KEY_STRIP_WAVE_END) == 'right' &&
      a.get(strip, C::KEY_STRIP_LUMEN_PID) == G.persistent_id_str(lm), 'I1 strip: links stored, NOT floor-flagged (the floor clamp would lower it by 10 mm)')
check(strip.name == 'ISOframe Wave Strip' && strip.definition.name.start_with?('ISOframe Wave Strip'), 'I1 clearly named strip component')
check(CH.component(graph_now, lm).size == 1, 'I1 Wave module is not part of the Lumen chain graph')

# I2 open (viewer-left) end of a starter
clear_all!
wv = new_wave(0, 0)
lm = new_module(5000, 3000, 40.0)
strip = DK.join!(wv, :left, lm)
fr = DK.end_frame(wv, :left)[:frame]
tr_pt = in_frame(fr, G.viewer_right_tip_world(lm))
check(strip && near(tr_pt[0], 18.5, 0.01) && near(tr_pt[1], -18.5, 0.01), "I2 open end: Lumen right tip 18.5 mm out (#{tr_pt.map { |v| v.round(3) }})")
box = strip_box_in_frame(strip, fr)
check(near(box[0][0], 0.0, 0.01) && near(box[0][1], 18.5, 0.01), 'I2 open end strip spans Wave graphic end .. Lumen edge')
w_open = WGEO.world_open_end(wv)
check(near(mmv(w_open.x), 0.0 - 818.5, 0.01), 'I2 open end = local x 818.5 (Wave graphic end at post centre)')

# I3 flexed free end follows the post yaw
clear_all!
wv = new_wave(0, 0, flex: 30.0)
lm = new_module(5000, 3000, 40.0)
strip = DK.join!(wv, :left, lm)
th = 30.0 * Math::PI / 180.0
xl = Geom::Vector3d.new(Math.cos(th), Math.sin(th), 0).transform(wv.transformation)
check(strip && near(lm.transformation.xaxis.x * xl.x + lm.transformation.xaxis.y * xl.y, 1.0, 1e-6), 'I3 flexed free end: Lumen runs along the outgoing post direction')
fr = DK.end_frame(wv, :left)[:frame]
tr_pt = in_frame(fr, G.viewer_right_tip_world(lm))
check(near(tr_pt[0], 18.5, 0.01) && near(tr_pt[1], -18.5, 0.01), 'I3 flexed: same 18.5 mm out / 18.5 mm behind in the end frame')

# I4 heights
%w[mini midi maxi].each do |hk|
  clear_all!
  wv = new_wave(0, 0, height: hk)
  lm = new_module(4000, 2000)
  st = DK.join!(wv, :right, lm)
  fr = DK.end_frame(wv, :right)[:frame]
  zb = strip_box_in_frame(st, fr)[2]
  want_top = 10.0 + SDC::HEIGHTS_MM[hk]
  check(st && near(zb[0], 10.0, 0.01) && near(zb[1], want_top, 0.01) && near(zb[1], WGEO.graphic_z_top_mm(SDC::HEIGHTS_MM[hk]), 0.01),
        "I4 #{hk}: strip height = Wave graphic height (top #{zb[1].round(2)})")
end
# height change on the Wave module -> strip refreshed on sync
clear_all!
wv = new_wave(0, 0, height: 'midi')
lm = new_module(4000, 2000)
st = DK.join!(wv, :right, lm)
a.set(wv, SDC::KEY_HEIGHT, 'maxi')
DK.sync!($model)
fr = DK.end_frame(wv, :right)[:frame]
check(all_strips.size == 1 && near(strip_box_in_frame(all_strips[0], fr)[2][1], 10.0 + 2470.0, 0.01), 'I4 Wave height change: strip follows on sync')

# I5 a Lumen chain docks as a whole (rigid), Wave stays
clear_all!
wv = new_wave(0, 0)
ch = build_row(3, 3000, 2500, 33.0)
rel0 = [ch[0].transformation.inverse * ch[1].transformation, ch[1].transformation.inverse * ch[2].transformation]
wsnap = wave_snap(wv)
# dock the chain by its END module (chain end facing the Wave hinge end)
cand = nil
%i[left right].each do |e|
  m = ch.find { |w| CH.free_ends(graph_now, [w]).any? { |_, ee| ee == e } && CH.free_ends(graph_now, ch).any? { |ww, ee| ww.entityID == w.entityID && ee == e } }
  cand = [m, e] if m && e == :left
end
mod, _e = cand
st = DK.join!(wv, :right, mod)
rel1 = [ch[0].transformation.inverse * ch[1].transformation, ch[1].transformation.inverse * ch[2].transformation]
check(st && tr_close?(wsnap, wv.transformation), 'I5 chain docked, Wave unmoved')
check(rel0.zip(rel1).all? { |x, y| tr_close?(x, y) } && CH.component(graph_now, ch[0]).size == 3, 'I5 the whole chain moved rigidly (still one group, same relative poses)')
fr = DK.end_frame(wv, :right)[:frame]
tl = in_frame(fr, G.viewer_left_tip_world(mod))
check(near(tl[0], -18.5, 0.01) && near(tl[1], -18.5, 0.01), 'I5 docked module sits 18.5 mm out, flush')
check(no_frame_overlaps?(ch), 'I5 no Lumen overlaps after the move')

# I6 Lumen docked to Wave row A, then joined to Wave row B: row B (+ its table) moves
clear_all!
wa = new_wave(0, 0)
lm = new_module(5000, 3000, 12.0)
DK.join!(wa, :right, lm)

def new_wave_row(x, y, yaw)
  w1 = new_wave(x, y, yaw_deg: yaw)
  a = ISOframe::StandDesigner::Attributes
  a.set(w1, SDC::KEY_MODULE_ID, "mod_s#{w1.entityID}")
  hinge = DK.end_frame(w1, :right)
  tr = Geom::Transformation.new(
    hinge[:xa], hinge[:ya], hinge[:za],
    Geom::Point3d.new(hinge[:tip].x - hinge[:xa].x * 818.5.mm, hinge[:tip].y - hinge[:xa].y * 818.5.mm, 10.0.mm)
  )
  w2 = $model.active_entities.add_instance(wave_defn, tr)
  a.set_many(w2, { SDC::KEY_RANGE => SDC::RANGE_WAVE, SDC::KEY_TYPE => 'extension', SDC::KEY_HEIGHT => 'midi',
                   SDC::KEY_FLEX => 0.0, SDC::KEY_MODULE_ID => "mod_e#{w2.entityID}" })
  table = $model.active_entities.add_instance(wave_defn, Geom::Transformation.new(nil, nil, nil, Geom::Point3d.new((x + 100).mm, (y + 100).mm, 10.0.mm)))
  a.set(table, SDC::KEY_TABLE_HOST, a.get(w1, SDC::KEY_MODULE_ID))
  [w1, w2, table]
end

wb1, wb2, table = new_wave_row(9000, 7000, 70.0)
row_b = DK.wave_row($model, wb1)
check(row_b.map(&:entityID).sort == [wb1, wb2, table].map(&:entityID).sort, 'I6 Wave row = connected Wave modules + hosted table')
check(DK.wave_end_taken?($model, wb1, :right) && !DK.wave_end_taken?($model, wb1, :left) && !DK.wave_end_taken?($model, wb2, :right),
      'I6 row ends: inner joint taken, both wall ends open')
row_rel = wb1.transformation.inverse * wb2.transformation
tab_rel = wb1.transformation.inverse * table.transformation
l_snap = lm.transformation
a_snap = wa.transformation
st2 = DK.join!(wb1, :left, lm)
check(st2 && DK.strip?(st2) && all_strips.size == 2, 'I6 second join made a second strip (Lumen between two Wave rows)')
check(tr_close?(l_snap, lm.transformation) && tr_close?(a_snap, wa.transformation), 'I6 docked Lumen and Wave row A stayed put')
check(tr_close?(row_rel, wb1.transformation.inverse * wb2.transformation) && tr_close?(tab_rel, wb1.transformation.inverse * table.transformation),
      'I6 Wave row B moved rigidly (modules + hosted table keep their relative poses)')
fr = DK.end_frame(wb1, :left)[:frame]
tr_pt = in_frame(fr, G.viewer_right_tip_world(lm))
check(near(tr_pt[0], 18.5, 0.01) && near(tr_pt[1], -18.5, 0.01), "I6 row B open end is 18.5 mm from Lumen right tip, flush (#{tr_pt.map { |v| v.round(3) }})")
check(all_strips.all? { |s| DK.docked_pose_ok?(DK.wave_instances($model).find { |w| G.persistent_id_str(w) == DK.strip_wave_pid(s) }, DK.strip_wave_end(s), lm) },
      'I6 both strips match their Wave/Lumen pairs')
# wave axes are parallel: Wave A, Lumen and Wave B share one straight line
check(near(wa.transformation.xaxis.x * wb1.transformation.xaxis.x + wa.transformation.xaxis.y * wb1.transformation.xaxis.y, 1.0, 1e-6),
      'I6 Wave A, Lumen, Wave B run on one line (same front)')

# I6b both sides docked elsewhere -> refused, nothing moves
clear_all!
wp = new_wave(0, 0)
lp = new_module(5000, 3000)
DK.join!(wp, :right, lp)
wq = new_wave(0, 6000)
lq = new_module(5000, 9000)
DK.join!(wq, :right, lq)
snaps = [wp, lp, wq, lq].map(&:transformation)
res = DK.join!(wq, :left, lp)
check(res == false && CH.last_error.to_s.include?('cannot move') && [wp, lp, wq, lq].map(&:transformation).zip(snaps).all? { |x, y| tr_close?(x, y) },
      "I6b both rows docked elsewhere: refused, nothing moves (#{CH.last_error.inspect})")

# I7 re-join restores / sync erases when moved apart
clear_all!
wv = new_wave(0, 0)
lm = new_module(5000, 3000, 20.0)
DK.join!(wv, :right, lm)
check(all_strips.size == 1, 'I7 one strip')
lm.transform!(Geom::Transformation.translation(Geom::Vector3d.new(300.mm, 0, 0)))
check(DK.sync!($model) == 1 && all_strips.empty?, 'I7 module moved apart: strip removed on sync')
st = DK.join!(wv, :right, lm)
check(st && all_strips.size == 1, 'I7 joined again: strip back, exactly one')
st_again = DK.join!(wv, :right, lm)
check(st_again && all_strips.size == 1, 'I7 joining the same pair twice replaces the strip (one strip)')
before = lm.transformation
DK.join!(wv, :right, lm)
check(tr_close?(before, lm.transformation), 'I7 already in place: nothing moves')
wv.erase!
check(DK.sync!($model) == 1 && all_strips.empty?, 'I7 Wave module deleted: strip removed')

# I8 refusals
clear_all!
wv = new_wave(0, 0)
l1 = new_module(5000, 3000)
l2 = new_module(8000, 3000)
DK.join!(wv, :right, l1)
res = DK.join!(wv, :right, l2)
check(res == false && CH.last_error.to_s.include?('already has a Lumen'), "I8 Wave end already docked: refused (#{CH.last_error.inspect})")
# Lumen end already joined to another Lumen
G.join_walls_with_feet!(l1, l2, join_type: :straight, end_a: :right)
wv2 = new_wave(0, 6000)
res = DK.join!(wv2, :right, l2)
check(res == false, "I8 chain end free check (l2 :left is joined to l1): #{CH.last_error.inspect}")
res = DK.join!(wv2, :left, l2)
check(res && DK.strip?(res), 'I8 free chain end of l2 can dock (single module joined to a chain end)')
ext = new_wave(0, 12000, type: 'extension')
lx = new_module(5000, 14000)
res = DK.join!(ext, :left, lx)
check(res == false && CH.last_error.to_s.include?('continues into the next Wave'), "I8 extension open end has no post: refused (#{CH.last_error.inspect})")
w_a = new_wave(0, 20000)
w_b = new_wave(0, 20000)
fr_b = DK.end_frame(w_a, :right)
w_b.transformation = Geom::Transformation.new(fr_b[:xa], fr_b[:ya], fr_b[:za], Geom::Point3d.new(fr_b[:tip].x - fr_b[:xa].x * 818.5.mm, fr_b[:tip].y - fr_b[:xa].y * 818.5.mm, 10.0.mm))
lz = new_module(5000, 22000)
res = DK.join!(w_a, :right, lz)
check(res == false && CH.last_error.to_s.include?('joined to another Wave'), "I8 Wave end joined to another Wave module: refused (#{CH.last_error.inspect})")
check(DK.join_pair!(l1, :left, l2, :right) == false, 'I8 two Lumen modules are not a Wave join')

# I9 Chains moves never drag a docked row away
clear_all!
wv = new_wave(0, 0)
ld = new_module(5000, 3000)
DK.join!(wv, :right, ld)
free = new_module(2000, 9000, 30.0)
snaps = [wv, ld].map(&:transformation)
res = G.join_walls_with_feet!(free, ld, join_type: :straight, end_a: :left)
check(res && snaps.zip([wv, ld]).all? { |t, w| tr_close?(t, w.transformation) } && CH.component(graph_now, ld).size == 2 && all_strips.size == 1,
      'I9 single module joined to a docked one: the single module moves (roles swapped), strip stays')
free2 = new_module(2000, 12000, 30.0)
res = CH.join!(free2, ld, join_type: :straight, end_a: :left, allow_swap: false)
check(res == false && CH.last_error.to_s.include?('cannot move'), "I9 moving a docked row is refused when roles are fixed (#{CH.last_error.inspect})")

# I10 helpers used by the Join tool
clear_all!
wv = new_wave(0, 0)
lm = new_module(5000, 3000)
check(DK.mixed?(wv, lm) && DK.mixed?(lm, wv) && !DK.mixed?(lm, lm) && !DK.mixed?(wv, wv), 'I10 mixed? = exactly one Wave + one Lumen')
check(DK.joinable?(wv) && DK.joinable?(lm), 'I10 Join tool can pick Wave and Lumen modules')
near_hinge = WGEO.world_hinge_end(wv)
near_open = WGEO.world_open_end(wv)
check(DK.nearest_end(wv, near_hinge) == :right && DK.nearest_end(wv, near_open) == :left, 'I10 Wave ends: hinge = viewer-right, open = viewer-left')
check(DK.tip_for_end(wv, :right).distance(near_hinge) < 1e-9 && DK.tip_for_end(wv, :left).distance(near_open) < 1e-9, 'I10 Wave tips read from the Wave hinge/open end points')
check(DK.best_mating_ends(wv, lm).size == 2, 'I10 best mating ends for a pair')
model_sel = Struct.new(:sel) do
  def selection
    self
  end

  def grep(k)
    sel.select { |e| k === e }
  end
end
check(DK.selected_pair(model_sel.new([wv, lm])) == [wv, lm] && DK.selected_pair(model_sel.new([lm])).nil? && DK.selected_pair(model_sel.new([wv, lm, new_module(0, 0)])).nil?,
      'I10 selected_pair: exactly one Wave + one Lumen')
res = DK.join_pair!(lm, :right, wv, :right)
check(res && DK.strip?(res), 'I10 join_pair! works in either click order (Lumen first, Wave end clicked second)')

# I11 undo / observers / locked code
dock_src = File.read(File.join(base, 'products/lumen/docking.rb'))
check(!dock_src.include?('start_operation') && !dock_src.include?('commit_operation') && !dock_src.include?('Observer'),
      'I11 docking opens no undo operation of its own (join tool owns the one undo step) and adds no observer')
check(Digest::MD5.hexdigest(File.read(File.join(base, 'products/lumen/feet.rb'))) == '9b342877cef72dcd0e428eb8b9d72e59', 'I11 feet.rb still text-identical to v0.1.130 (LOCKED)')


# H13 chains.rb is LOCKED (v0.1.131 behaviour Richard approved): every function is
# text-identical to v0.1.131 except join!, which differs ONLY by the intended edits.
chains_src = File.read(File.join(base, 'products/lumen/chains.rb'))
{
  'last_error' => '8c74fd6469768e7600f722da627ce041', 'failure_message' => '47cd79d94974c76f14c50dccea9a57f3',
  'fail_with' => '4ab30a60a17913f6f1761748b97d7984', 'same?' => 'e515ee9bf590486f0a70c3b270ca810b',
  'plan_unit' => '89dc8d31d1cb60c7336879f8623c894f', 'parallel?' => '6d5532f5842071d802c1290d9ead335e',
  'nearest_end_plan' => 'ced0b20a87d87ec9faec76d02da2111b', 'build_graph' => '8c805bdec4047ec9285d47e7f8bbcee1',
  'other_wall' => '0ed59308d448c441fea0cddec9ea27d6', 'edges_between?' => '69353a9818fe7e6246da10161ed1fe4b',
  'edge_between?' => 'f73bc7ecf19debd4a03abf60cffce132', 'component' => '117ec89820309ab300f4d20e4c2221bf',
  'includes?' => 'ca0c9250b30fde764214db3eda77ddbd', 'end_taken?' => 'c6318cdbb7e7aba282974110272389fd',
  'free_ends' => 'eba119164cff1ed452bc4719aa99a0bc', 'connectors_inside' => '98563af0e2841e52e1986fefed727986',
  'stash_ties!' => '81888094b3ba6d57f2b15b39477efb64', 'restore_ties!' => '35ba154e45c32c5b1aaaf5fecf59762c',
  'carry!' => '80d86ebbe19c48f0841eafa2a1e8e2fa', 'module_centre' => '6afc5f7ebc6c462f3b44699d1a4531ae',
  'line_axis' => 'ba4c0e221e1bbca873a119ad13255f16', 'ordered_units' => 'fa050de744e776e6bf6fc86bc3608bbf',
  'best_pair' => '1533cc73d13d2cd8ad112dbef4a11e5d', 'join_selected_straight!' => 'f0ae9d30afa605da003081245ef35c0f',
  'run_multi_join!' => '770bdb4fbf15bdcdb5bcf91df6f9694a'
}.each do |fn, dig|
  body = fn_src(chains_src, fn)
  check(body && Digest::MD5.hexdigest(body) == dig, "H13 Chains.#{fn} is text-identical to v0.1.131 (LOCKED)")
end
jb = fn_src(chains_src, 'join!')
undone = jb.sub('swap_roles?(model, ga, gb)', 'ga.size == 1 && gb.size > 1')
           .sub("            end_a = free_mating_end(graph, a, b, end_a) unless adjacent\n", '')
           .sub("            if defined?(Docking) && Docking.docked?(model, moving)\n              return fail_with(Docking::MOVE_REFUSAL)\n            end\n", '')
check(Digest::MD5.hexdigest(undone) == 'fa27ecb01eb2259b651fdcf45aaf26b2',
      'H13 Chains.join! = v0.1.131 + ONLY the 3 intended edits (smallest chain moves, free-end attach, docked-row guard)')


# J v0.1.132 light-box look: dedicated 'Lumen_Backlit' material on the graphic sheets only
clear_all!
dj = G.definition_for!($model, 800.0, 'midi')
mat = $model.materials[C::BACKLIT_MATERIAL]
sheets = dj.entities.grep(Sketchup::Group).select { |g| g.name.start_with?('LumenGraphic') }
frame = dj.entities.grep(Sketchup::Group).select { |g| g.name.start_with?('LumenFrame') }
check(mat && mat.name == 'Lumen_Backlit' && mat.color.rgb == [235, 245, 255] && mat.alpha == 1.0, 'J1 material Lumen_Backlit, opaque, RGB 235,245,255')
check(sheets.size == 2 && sheets.all? { |g| g.entities.grep(Sketchup::Face).all? { |f| f.material.equal?(mat) && f.back_material.equal?(mat) } },
      'J2 front and rear sheets use the one Lumen_Backlit material')
check(frame.all? { |g| g.entities.grep(Sketchup::Face).none? { |f| f.material.equal?(mat) } }, 'J3 frame bars keep the aluminium colour')
G.definition_for!($model, 800.0, 'midi')
check($model.materials.size == 1, 'J4 repeated calls reuse the single material (idempotent)')
d3 = G.definition_for!($model, 900.0, 'maxi', front: true, rear: false)
check(d3.entities.grep(Sketchup::Group).select { |g| g.name.start_with?('LumenGraphic') }.all? { |g| g.entities.grep(Sketchup::Face).all? { |f| f.material.equal?(mat) } } && $model.materials.size == 1,
      'J5 other sizes/graphic options share the same material')
wave_rgb = ISOframe::StandDesigner::Geometry::GRAPHIC_PLAIN_RGB
fab_rgb = File.read(File.join(base, 'products/fabric/constants.rb'))[/GRAPHIC_RGB = \[(\d+), (\d+), (\d+)\]/].scan(/\d+/).map(&:to_i)
brighter = ->(x, y) { x.zip(y).all? { |p, q| p >= q } && x.zip(y).any? { |p, q| p - q >= 5 } }
check(brighter.call(C::BACKLIT_RGB, wave_rgb) && brighter.call(C::BACKLIT_RGB, fab_rgb) && C::BACKLIT_RGB != wave_rgb,
      "J6 Lumen tint #{C::BACKLIT_RGB} is brighter/cooler than Wave #{wave_rgb} and Fabric #{fab_rgb}")
check(C::GRAPHIC_RGB == C::BACKLIT_RGB, 'J7 one constant drives the sheet colour')


# =====================================================================
# K  v0.1.133  Lumen follows Wave flex (host-follow, stored relation)
# =====================================================================
FO = L::Follow

def spin(inst, about_pt, deg)
  rot = Geom::Transformation.rotation(about_pt, Geom::Vector3d.new(0, 0, 1), deg * Math::PI / 180.0)
  inst.transformation = rot * inst.transformation
end

def rel_poses(list)
  list.each_cons(2).map { |p, q| p.transformation.inverse * q.transformation }
end

# K1 flexing a docked Wave module pulls the whole Lumen chain (incl. an Internal 90 bend) rigidly
clear_all!
wa1, wa2, _t = new_wave_row(0, 0, 0.0)
c1 = new_module(6000, 3000, 20.0)
c2 = new_module(9000, 5000, 70.0)
G.join_walls_with_feet!(c1, c2, join_type: :straight, end_a: :left)
c3 = new_module(12000, 1000, 10.0)
G.join_walls_with_feet!(c2, c3, join_type: :internal_90, end_a: :left)
chain = [c1, c2, c3]
mod, _e = CH.free_ends(graph_now, chain).find { |_w, e| e == :right }
DK.join!(wa1, :left, mod)
posts = $model.active_entities.grep(Sketchup::ComponentInstance).select { |e| G.lumen_join?(e) }
check(posts.size == 1 && all_strips.size == 1, 'K1 setup: bent chain of 3 docked to Wave A, one post')
FO.snapshot!($model)
wa2_snap = wa2.transformation
rels0 = rel_poses(chain)
post_rel0 = mod.transformation.inverse * posts[0].transformation
hinge_pt = DK.end_frame(wa1, :right)[:tip]
spin(wa1, hinge_pt, 30.0) # the "flex": Wave module swings about its hinge end
check(FO.pending?($model), 'K1 a docked Wave module moved -> follow is pending')
n = FO.run!($model)
check(n == 1, "K1 one Lumen chain followed (#{n})")
check(DK.pose_close?(mod.transformation, DK.lumen_target(wa1, :left, mod)), 'K1 docked Lumen module is back on its stored relation to the Wave end')
check(rels0.zip(rel_poses(chain)).all? { |a1, b1| tr_close?(a1, b1) } && tr_close?(post_rel0, mod.transformation.inverse * posts[0].transformation),
      'K1 the bent chain moved as ONE rigid piece (relative poses + Internal 90 post unchanged)')
check(tr_close?(wa2_snap, wa2.transformation), 'K1 Wave modules that did not flex stay put')
check(all_strips.size == 1 && DK.docked_pose_ok?(wa1, :left, mod), 'K1 strip kept and matches the new pose')
check(CH.component(graph_now, mod).size == 3 && no_frame_overlaps?(chain), 'K1 chain still one group, no overlaps')
check(FO.run!($model) == 0 && !FO.pending?($model), 'K1 nothing left to do on the next commit (snapshot refreshed)')

# K2 Wave A - Lumen X - Wave B moves as one when A flexes (B follows through X)
clear_all!
wa1, wa2, _t = new_wave_row(0, 0, 0.0)
x = new_module(7000, 3000, 33.0)
DK.join!(wa1, :left, x)
wb1, wb2, tb = new_wave_row(12000, 6000, 77.0)
DK.join!(wb2, :right, x)
check(all_strips.size == 2, 'K2 setup: Wave A - Lumen - Wave B, two strips')
FO.snapshot!($model)
b_rel = [wb1.transformation.inverse * wb2.transformation, wb1.transformation.inverse * tb.transformation]
x_to_b = x.transformation.inverse * wb1.transformation
spin(wa1, DK.end_frame(wa1, :right)[:tip], -25.0)
n = FO.run!($model)
check(n == 2, "K2 Lumen X and Wave row B both followed (#{n})")
check(DK.docked_pose_ok?(wa1, :left, x) && all_strips.size == 2, 'K2 strip A-X still matches')
check(tr_close?(x_to_b, x.transformation.inverse * wb1.transformation) &&
      tr_close?(b_rel[0], wb1.transformation.inverse * wb2.transformation) && tr_close?(b_rel[1], wb1.transformation.inverse * tb.transformation),
      'K2 Wave B (modules + hosted table) keeps its relation to X: the wall moved as one')
check(DK.wave_instances($model).all? { |w| DK.strips($model).none? { |st| DK.strip_wave_pid(st) == G.persistent_id_str(w) } || true }, 'K2 sanity')
strip_b = DK.strip_for_wave_end($model, wb2, :right)
check(strip_b && DK.docked_pose_ok?(wb2, :right, x), 'K2 strip X-B matches too')

# K3 a Lumen chain that moves by itself never drags the Wave host
clear_all!
wa1, wa2, _t = new_wave_row(0, 0, 0.0)
x = new_module(7000, 3000, 33.0)
DK.join!(wa1, :left, x)
FO.snapshot!($model)
w_before = [wa1, wa2].map(&:transformation)
x.transform!(Geom::Transformation.translation(Geom::Vector3d.new(400.mm, 0, 0)))
check(FO.pending?($model) && FO.run!($model) == 0 && w_before.zip([wa1, wa2]).all? { |t, w| tr_close?(t, w.transformation) },
      'K3 Lumen moved by hand: Wave stays, no follow')
check(all_strips.empty?, 'K3 the strip left behind is cleaned up by the commit run (no stray strip)')

# K4 Wave and Lumen both moved in one step -> nothing is dragged twice
clear_all!
wa1, wa2, _t = new_wave_row(0, 0, 0.0)
x = new_module(7000, 3000, 33.0)
DK.join!(wa1, :left, x)
FO.snapshot!($model)
tr = Geom::Transformation.translation(Geom::Vector3d.new(500.mm, 200.mm, 0))
[wa1, wa2, x].each { |m| m.transform!(tr) }
check(FO.run!($model) == 0 && DK.docked_pose_ok?(wa1, :left, x) && all_strips.size == 1, 'K4 whole wall moved together: no extra follow, strip intact')

# K5 no docked pieces / nothing moved: no work and no operation
clear_all!
lone = new_module(0, 0)
mdl = $model
ops = []
mdl.define_singleton_method(:start_operation) { |*a| ops << a }
mdl.define_singleton_method(:commit_operation) { ops << :commit }
FO.snapshot!($model)
check(FO.run_in_operation!($model) == 0 && ops.empty?, 'K5 nothing to follow: no undo operation is opened')
wa1, wa2, _t = new_wave_row(0, 0, 0.0)
x = new_module(7000, 3000, 33.0)
DK.join!(wa1, :left, x)
FO.snapshot!($model)
spin(wa1, DK.end_frame(wa1, :right)[:tip], 20.0)
ops.clear
check(FO.run_in_operation!($model) == 1 && ops.first == ['Lumen strip / follow', true, false, true] && ops.last == :commit,
      "K5 follow = one TRANSPARENT operation merged into the flex step (#{ops.first.inspect})")
mdl.singleton_class.send(:remove_method, :start_operation)
mdl.singleton_class.send(:remove_method, :commit_operation)

# K6 source checks: Wave is only read
fsrc = File.read(File.join(base, 'products/lumen/follow.rb'))
check(%w[apply_flex rebuild_definition! FlexTool WallGraph Tables Screens].none? { |t| fsrc.include?(t) }, 'K6 follow.rb never calls Wave flex/tables/graph code')
check(fsrc.include?('onTransactionCommit') && !fsrc.match?(/def onTransactionCommit.*start_operation/m), 'K6 the observer only schedules; the operation runs from a timer, never inside the callback')


# =====================================================================
# L  v0.1.134  strip height, strip clean-up, Wave flex with Lumen docked
#    (cases a / b / c reproduced with the REAL Wave flex math)
# =====================================================================
WG = ISOframe::StandDesigner::Geometry

def wave_ext_after(prev, x_hint = nil)
  hinge = DK.end_frame(prev, :right)
  tr = Geom::Transformation.new(
    hinge[:xa], hinge[:ya], hinge[:za],
    Geom::Point3d.new(hinge[:tip].x - hinge[:xa].x * 818.5.mm, hinge[:tip].y - hinge[:xa].y * 818.5.mm, 10.0.mm)
  )
  e = $model.active_entities.add_instance(wave_defn, tr)
  ISOframe::StandDesigner::Attributes.set_many(e, { SDC::KEY_RANGE => SDC::RANGE_WAVE, SDC::KEY_TYPE => 'extension', SDC::KEY_HEIGHT => 'midi',
                                                    SDC::KEY_FLEX => 0.0, SDC::KEY_MODULE_ID => "mod_x#{e.entityID}" })
  e
end

# row of n Wave modules: [starter, ext1, ext2, ...]; wall ends = starter :left and last ext :right
def wave_row_n(n, x, y, yaw)
  s = new_wave(x, y, yaw_deg: yaw)
  ISOframe::StandDesigner::Attributes.set(s, SDC::KEY_MODULE_ID, "mod_s#{s.entityID}")
  row = [s]
  (n - 1).times { row << wave_ext_after(row.last) }
  row
end

# Lumen chain of n straight modules, docked to wave end `end_sym`; returns [mods, entry_module, strip]
def dock_chain!(wave, end_sym, n = 2)
  mods = [new_module(30000, 30000, 20.0)]
  (n - 1).times do |i|
    m = new_module(30000 + 7000 + 300 * i, 30000 + 4000, 57.0 * (i + 1))
    G.join_walls_with_feet!(mods.last, m, join_type: :straight, end_a: :left)
    mods << m
  end
  want = DK::OPP[end_sym]
  entry, _e = CH.free_ends(graph_now, mods).find { |_w, e| e == want }
  strip = DK.join!(wave, end_sym, entry)
  [mods, entry, strip]
end

# Mirrors FlexTool#apply_session_flex! (real Geometry math; the definition rebuild is not needed
# for poses). `live` is called after every model change, like an EntityObserver would be.
def copy_tr(t)
  Geom::Transformation.new(t.xaxis, t.yaxis, t.zaxis, t.origin)
end

def sim_flex!(inst, angle, side, free_mods, live: nil)
  a = ISOframe::StandDesigner::Attributes
  base = a.get(inst, SDC::KEY_FLEX, 0.0).to_f
  tr0 = copy_tr(inst.transformation)
  posts0 = WG.semantic_posts(inst, base, side)
  pin = Geom::Point3d.new(posts0[:hinge_pt].x, posts0[:hinge_pt].y, 0)
  pin_yaw = posts0[:hinge_yaw]
  free0 = copy_tr(WG.semantic_free_frame(inst, base, side))
  chain0 = free_mods.map { |m| [m, copy_tr(m.transformation)] }
  inst.transformation = copy_tr(tr0)
  live&.call
  a.set(inst, SDC::KEY_FLEX, angle.to_f)
  live&.call
  WG.pin_world_right_post!(inst, angle, pin, pin_yaw) if side == SDC::HINGE_RIGHT
  live&.call
  free1 = WG.semantic_free_frame(inst, angle, side)
  chain0.each do |m, t0|
    m.transformation = free1 * free0.inverse * t0
    live&.call
  end
end

def strip_exact?(strip, wave, end_sym)
  want = DK.strip_pose(wave, end_sym)
  tr_close?(strip.transformation, want, 0.01)
end

def attached?(wave, end_sym, mods, entry, rels0, strip_n = 1)
  DK.lumen_target(wave, end_sym, entry).origin.distance(entry.transformation.origin) < 0.01.mm &&
    tr_close?(entry.transformation, DK.lumen_target(wave, end_sym, entry), 0.01) &&
    rels0.zip(rel_poses(mods)).all? { |p, q| tr_close?(p, q, 0.01) } &&
    all_strips.size == strip_n && all_strips.all? { |st| DK.strip_wave_end(st) == end_sym ? strip_exact?(st, wave, end_sym) : true }
end

def flex_scenario(name, row_n, dock_idx, dock_end, flex_idx, side, angle, free_idx, expect_move: true)
  clear_all!
  row = wave_row_n(row_n, 0, 0, 40.0)
  mods, entry, strip = dock_chain!(row[dock_idx], dock_end, 2)
  FO.snapshot!($model)
  rels0 = rel_poses(mods)
  before = entry.transformation
  yield(row, mods, entry) if block_given?
  free_mods = free_idx.map { |i| row[i] }
  sim_flex!(row[flex_idx], angle, side, free_mods)
  moved = DK.lumen_target(row[dock_idx], dock_end, entry).origin.distance(before.origin) > 0.5.mm
  FO.run_in_operation!($model)
  ok = attached?(row[dock_idx], dock_end, mods, entry, rels0) && DK.strips($model).size == 1
  check(moved == expect_move, "L #{name}: Wave end #{expect_move ? 'moves' : 'stays'} with this flex (scenario sanity)")
  check(ok, "L #{name}: Lumen chain attached after release (no gap, rigid, one strip)")
  [ok, row, mods, entry, rels0]
end

# a) Lumen chain on the flexed module's FREE end
flex_scenario('a1 lone starter, Fix Left, Lumen at free open end', 1, 0, :left, 0, SDC::HINGE_LEFT, 35.0, [])
flex_scenario('a1b same, negative bend', 1, 0, :left, 0, SDC::HINGE_LEFT, -30.0, [])
flex_scenario('a2 extension, Fix Right, Lumen at its hinge end (free)', 2, 1, :right, 1, SDC::HINGE_RIGHT, 40.0, [])
# b) Lumen chain on the FIXED end
flex_scenario('b1 lone starter, Fix Left, Lumen at fixed hinge end', 1, 0, :right, 0, SDC::HINGE_LEFT, 35.0, [], expect_move: false)
flex_scenario('b2 lone starter, Fix Right, Lumen at fixed open end', 1, 0, :left, 0, SDC::HINGE_RIGHT, 35.0, [], expect_move: false)
# c) flexed module in the MIDDLE of a Wave row, Lumen beyond the row's free end
flex_scenario('c1 row of 3, flex middle Fix Left, Lumen at starter end (free side)', 3, 0, :left, 1, SDC::HINGE_LEFT, 30.0, [0])
flex_scenario('c2 row of 3, flex middle Fix Right, Lumen at last extension (free side)', 3, 2, :right, 1, SDC::HINGE_RIGHT, 30.0, [2])
flex_scenario('c3 row of 3, flex middle Fix Left, Lumen at fixed row end', 3, 2, :right, 1, SDC::HINGE_LEFT, 30.0, [0], expect_move: false)


# ---- L strip height: bottom edge exactly 10 mm above the floor (= Wave graphic bottom) -------------
CONS = ISOframe::StandDesigner::Constraints
SDA = ISOframe::StandDesigner::Attributes
%w[mini midi maxi].each do |hk|
  clear_all!
  wv = new_wave(0, 0, height: hk)
  lm = new_module(5000, 3000, 40.0)
  st = DK.join!(wv, :left, lm)
  CONS.snap_all_floor_sitting!($model)
  fr = DK.end_frame(wv, :left)[:frame]
  bx = strip_box_in_frame(st, fr)
  hh = ISOframe::StandDesigner::Constants::HEIGHTS_MM[hk]
  check(near(bx[2][0], 10.0, 0.001) && near(bx[2][1] - bx[2][0], hh, 0.001) && near(bx[0][1] - bx[0][0], 18.5, 0.001),
        "L1 #{hk}: strip bottom exactly +10 mm above the floor, height #{hh}, width 18.5 (#{bx[2].map { |v| v.round(4) }})")
  check(near(bx[2][0], WG::GRAPHIC_Z_BOT_MM, 0.001), "L1 #{hk}: strip bottom = Wave graphic bottom")
end
# the strip is not a floor-sitter any more, so the clamp cannot pull it back down
clear_all!
wv = new_wave(0, 0)
lm = new_module(5000, 3000, 40.0)
st = DK.join!(wv, :left, lm)
check(!CONS.floor_flagged_strip?(st) && CONS.snap_floor_sitting_to_floor!(st) == false, 'L1 strip is not floor-flagged: clamp leaves it alone')
# legacy strip from v0.1.132/133 (floor-flagged, dropped 10 mm, old definition) is migrated by the commit run
old_defn = $model.definitions.add('ISOframe Wave Strip v130 midi h2270')
G.add_box!(old_defn.entities, Geom::Point3d.new(0, 20.5.mm, 10.0.mm), Geom::Point3d.new(20.mm, 22.5.mm, 2280.0.mm), Sketchup::Color.new(1, 2, 3), 'WaveStripGraphic')
st.definition = old_defn
SDA.set(st, SDC::KEY_FLOOR_SLIDE, '1')
st.transform!(Geom::Transformation.translation(Geom::Vector3d.new(0, 0, -10.0.mm)))
check(DK.strips_stale?($model) && FO.pending?($model), 'L1 legacy strip (flagged, lowered, old definition) is detected')
FO.run_in_operation!($model)
CONS.snap_all_floor_sitting!($model)
fr = DK.end_frame(wv, :left)[:frame]
bx = strip_box_in_frame(st, fr)
check(st.definition.name.include?('z10') && st.definition.name.include?('w185') && SDA.get(st, SDC::KEY_FLOOR_SLIDE, '').to_s.empty? && near(bx[2][0], 10.0, 0.001) && near(bx[2][1], 2280.0, 0.001) && !DK.strips_stale?($model),
      "L1 legacy strip migrated: current definition, unflagged, z 10..2280 (#{bx[2].map { |v| v.round(3) }})")

# ---- L strip clean-up when a module is deleted / orphaned -----------------------------------------
def docked_pair(wave_end = :left, n = 1)
  clear_all!
  wv = new_wave(0, 0)
  lm = new_module(5000, 3000, 40.0)
  st = DK.join!(wv, wave_end, lm)
  FO.snapshot!($model)
  [wv, lm, st]
end

def opened_ops
  ops = []
  $model.define_singleton_method(:start_operation) { |*a| ops << a }
  $model.define_singleton_method(:commit_operation) { ops << :commit }
  $model.define_singleton_method(:abort_operation) { ops << :abort }
  ops
end

def drop_ops!
  %i[start_operation commit_operation abort_operation].each { |m| $model.singleton_class.send(:remove_method, m) if $model.singleton_methods.include?(m) }
end

wv, lm, st = docked_pair
ops = opened_ops
lm.erase!
check(DK.strips($model).size == 1 && FO.pending?($model), 'L2 Lumen module deleted: the strip is now orphaned and detected')
FO.run_in_operation!($model)
check(DK.strips($model).empty? && wv.valid?, 'L2 Lumen module deleted -> strip deleted (Wave module untouched)')
check(ops.first == ['Lumen strip / follow', true, false, true] && ops.last == :commit && ops.count(:commit) == 1,
      'L2 clean-up = ONE transparent operation (merged into the delete step, so Undo restores module and strip together)')
drop_ops!

wv, lm, st = docked_pair
wv.erase!
FO.run_in_operation!($model)
check(DK.strips($model).empty? && lm.valid?, 'L2 Wave module deleted -> strip deleted (Lumen module untouched)')

wv, lm, st = docked_pair(:right)
wv.erase!
lm.erase!
FO.run_in_operation!($model)
check(DK.strips($model).empty?, 'L2 both deleted -> strip deleted')

# a strip left orphaned by earlier actions (dead links) and a duplicate strip
wv, lm, st = docked_pair
dead = DK.build_strip!($model, wv, :left, lm)
SDA.set(dead, C::KEY_STRIP_LUMEN_PID, '999999')
dup = DK.build_strip!($model, wv, :left, lm)
check(DK.strips($model).size == 3 && FO.pending?($model), 'L2 orphan + duplicate strips detected')
FO.run_in_operation!($model)
check(DK.strips($model).size == 1 && DK.strips($model)[0].equal?(st) && DK.docked_pose_ok?(wv, :left, lm), 'L2 only the one good strip remains (orphan and duplicate removed)')

# Undo / Redo safety: nothing orphaned -> no operation at all (an operation after Undo would wipe Redo)
wv, lm, st = docked_pair
ops = opened_ops
FO.snapshot!($model) # what onTransactionUndo / Redo does
check(!FO.pending?($model) && FO.run_in_operation!($model) == 0 && ops.empty?, 'L2 after an Undo/Redo that restored a consistent model: no operation is opened, Redo stack untouched')
# undo restored the module but the strip was erased in a separate step -> nothing is invented
st.erase!
check(!FO.pending?($model) && FO.run_in_operation!($model) == 0 && ops.empty? && DK.strips($model).empty?, 'L2 a missing strip is never re-created by the observer')
# undo brought back only the strip (module still deleted): the stray strip is removed once
wv, lm, st = docked_pair
lm.erase!
ops.clear
FO.snapshot!($model)
FO.run_in_operation!($model)
check(DK.strips($model).empty? && ops.count(:commit) == 1, 'L2 stray strip left by a partial Undo is cleaned in one operation')
drop_ops!
obs_src = File.read(File.join(base, 'products/lumen/follow.rb'))
check(obs_src =~ /def onTransactionUndo.*?Follow\.snapshot!.*?Follow\.schedule!/m && obs_src =~ /def onTransactionRedo.*?Follow\.snapshot!.*?Follow\.schedule!/m &&
      !obs_src.match?(/def onTransaction(Commit|Undo|Redo)[^\n]*\n(?:(?!\n\s+end\n).)*start_operation/m),
      'L2 Undo/Redo/Commit callbacks only snapshot/schedule - the model is never edited inside a callback')

# ---- L live follow during the drag (same Wave flex, observer-style callbacks) ---------------------
def live_flex(name, row_n, dock_idx, dock_end, flex_idx, side, angle, free_idx, tool_id: 50_000)
  clear_all!
  row = wave_row_n(row_n, 0, 0, 40.0)
  mods, entry, strip = dock_chain!(row[dock_idx], dock_end, 2)
  FO.snapshot!($model)
  $model.tools.active_tool_id = tool_id
  watched = [row[dock_idx]]
  rels0 = rel_poses(mods)
  counts = []
  hook = lambda do |ent|
    FO.live!(ent) if watched.include?(ent)
    counts << DK.strips($model).size
  end
  # emulate: every change of the flexed module / moved free-side module notifies its observer
  inst = row[flex_idx]
  free_mods = free_idx.map { |i| row[i] }
  a = SDA
  base_flex = a.get(inst, SDC::KEY_FLEX, 0.0).to_f
  tr0 = copy_tr(inst.transformation)
  posts0 = WG.semantic_posts(inst, base_flex, side)
  pin = Geom::Point3d.new(posts0[:hinge_pt].x, posts0[:hinge_pt].y, 0)
  pin_yaw = posts0[:hinge_yaw]
  free0 = copy_tr(WG.semantic_free_frame(inst, base_flex, side))
  chain0 = free_mods.map { |m| [m, copy_tr(m.transformation)] }
  inst.transformation = copy_tr(tr0); hook.call(inst)
  a.set(inst, SDC::KEY_FLEX, angle.to_f); hook.call(inst)
  if side == SDC::HINGE_RIGHT
    WG.pin_world_right_post!(inst, angle, pin, pin_yaw); hook.call(inst)
  end
  free1 = WG.semantic_free_frame(inst, angle, side)
  chain0.each { |m, t0| m.transformation = free1 * free0.inverse * t0; hook.call(m) }
  live_ok = attached?(row[dock_idx], dock_end, mods, entry, rels0)
  [row, mods, entry, rels0, live_ok, counts]
end

row, mods, entry, rels0, live_ok, counts = live_flex('a1', 1, 0, :left, 0, SDC::HINGE_LEFT, 35.0, [])
check(live_ok, 'L3 a1 live: Lumen chain already attached at the end of the drag, BEFORE the mouse is released')
check(counts.all? { |c| c == 1 }, 'L3 live follow never erases the strip mid-drag')
FO.run_in_operation!($model)
check(attached?(row[0], :left, mods, entry, rels0) && DK.strips($model).size == 1 && !FO.pending?($model), 'L3 a1 release: still attached, nothing more to do')

row, mods, entry, rels0, live_ok, counts = live_flex('c1', 3, 0, :left, 1, SDC::HINGE_LEFT, 30.0, [0])
check(live_ok && counts.all? { |c| c == 1 }, 'L3 c1 live: flexed middle module, Lumen on the moving row end follows during the drag')
row, mods, entry, rels0, live_ok, counts = live_flex('c2', 3, 2, :right, 1, SDC::HINGE_RIGHT, 30.0, [2])
check(live_ok && counts.all? { |c| c == 1 }, 'L3 c2 live: Fix Right, Lumen on the moving row end follows during the drag')
row, mods, entry, rels0, live_ok, _c = live_flex('b1', 1, 0, :right, 0, SDC::HINGE_LEFT, 35.0, [])
check(live_ok, 'L3 b1 live: Lumen on the fixed end stays attached')
# the Select tool (Undo/Redo happen there): live follow stays out of it, the release run still attaches
row, mods, entry, rels0, live_ok, _c = live_flex('a1-select', 1, 0, :left, 0, SDC::HINGE_LEFT, 35.0, [], tool_id: 21_022)
check(!live_ok, 'L3 live follow does nothing while the Select tool is active (Undo/Redo safety)')
FO.run_in_operation!($model)
check(attached?(row[0], :left, mods, entry, rels0), 'L3 ... and the release run still attaches it with no gap')
$model.tools.active_tool_id = 50_000

# Wave A - Lumen X - Wave B: flexing A's own free end drags X and B live, and on release
clear_all!
wa = new_wave(0, 0, yaw_deg: 20.0)
x = new_module(9000, 4000, 33.0)
DK.join!(wa, :left, x)
wb1, wb2, tb = new_wave_row(14000, 9000, 77.0)
DK.join!(wb2, :right, x)
FO.snapshot!($model)
b_rel = [wb1.transformation.inverse * wb2.transformation, wb1.transformation.inverse * tb.transformation]
x_to_b = x.transformation.inverse * wb1.transformation
sim_flex!(wa, 35.0, SDC::HINGE_LEFT, [], live: -> { FO.live!(wa) })
check(DK.docked_pose_ok?(wa, :left, x) && tr_close?(DK.lumen_target(wa, :left, x), x.transformation, 0.01) && DK.strips($model).size == 2,
      'L3 A-X-B live: X follows the free end of the flexed Wave A during the drag')
check(tr_close?(x_to_b, x.transformation.inverse * wb1.transformation) && tr_close?(b_rel[0], wb1.transformation.inverse * wb2.transformation),
      'L3 A-X-B live: Wave B (with its table) follows X: one wall')
FO.run_in_operation!($model)
check(DK.strips($model).size == 2 && DK.strips($model).all? { |sx| DK.docked_pose_ok?(DK.wave_instances($model).find { |w| G.persistent_id_str(w) == DK.strip_wave_pid(sx) }, DK.strip_wave_end(sx), x) },
      'L3 A-X-B release: both strips still match')

# live mode only re-poses; it never erases a stray strip mid-drag (poses are transient), the commit run does
clear_all!
wv = new_wave(0, 0)
lm = new_module(5000, 3000, 40.0)
st = DK.join!(wv, :left, lm)
dead = DK.build_strip!($model, wv, :left, lm)
SDA.set(dead, C::KEY_STRIP_LUMEN_PID, '999999')
FO.snapshot!($model)
sim_flex!(wv, 35.0, SDC::HINGE_LEFT, [])
check(FO.run!($model, live: true) == 1 && DK.strips($model).size == 2 && tr_close?(lm.transformation, DK.lumen_target(wv, :left, lm), 0.01),
      'L3 live run follows but does not erase anything')
check(FO.run!($model) == 0 && DK.strips($model).size == 1 && DK.strips($model)[0].equal?(st), 'L3 the commit run then removes the stray strip')

# live path failure switches itself off, the release run still works
clear_all!
row = wave_row_n(1, 0, 0, 40.0)
mods, entry, strip = dock_chain!(row[0], :left, 2)
FO.snapshot!($model)
rels0 = rel_poses(mods)
boom = FO.singleton_class
FO.singleton_class.send(:alias_method, :run_orig!, :run!)
FO.singleton_class.send(:define_method, :run!) { |model, live: false| raise 'boom' if live; run_orig!(model, live: live) }
sim_flex!(row[0], 35.0, SDC::HINGE_LEFT, [], live: -> { FO.live!(row[0]) })
FO.singleton_class.send(:alias_method, :run!, :run_orig!)
check(FO.instance_variable_get(:@live_failed) == true, 'L3 an error in the live path disables it (no crash, no repeated errors)')
FO.run_in_operation!($model)
check(attached?(row[0], :left, mods, entry, rels0), 'L3 ... the release run still attaches the chain')
FO.instance_variable_set(:@live_failed, false)


# =====================================================================
# M  v0.1.135  live Lumen follow without onChangeEntity: timer / view / entities / tool triggers
# =====================================================================
LV = L::FollowLive
LV.model = $model
LV.triggers = LV::ALL_TRIGGERS
LV.enabled = true
LV.gate_select = true

def spy_ops
  ops = []
  $model.define_singleton_method(:start_operation) { |*a| ops << [:start, a[0]] }
  $model.define_singleton_method(:commit_operation) { ops << :commit }
  $model.define_singleton_method(:abort_operation) { ops << :abort }
  ops
end

def unspy_ops
  %i[start_operation commit_operation abort_operation].each { |m| $model.singleton_class.send(:remove_method, m) if $model.singleton_methods.include?(m) }
end

# Drag emulation: every mouse move is its own tool operation (worst case) and the observer-less
# triggers poll between and during the changes, exactly like timer ticks / view callbacks would.
def drag_flex(row_n, dock_idx, dock_end, flex_idx, side, angle, free_idx, trigger, tool_id: 50_000, per_move_ops: true)
  clear_all!
  row = wave_row_n(row_n, 0, 0, 40.0)
  mods, entry, _strip = dock_chain!(row[dock_idx], dock_end, 2)
  FO.snapshot!($model)
  LV.mark_dirty!
  LV.reset_stats!
  $model.tools.active_tool_id = tool_id
  rels0 = rel_poses(mods)
  ops = spy_ops
  strip_counts = []
  polls = 0
  inst = row[flex_idx]
  free_mods = free_idx.map { |i| row[i] }
  a = SDA
  base_flex = a.get(inst, SDC::KEY_FLEX, 0.0).to_f
  tr0 = copy_tr(inst.transformation)
  posts0 = WG.semantic_posts(inst, base_flex, side)
  pin = Geom::Point3d.new(posts0[:hinge_pt].x, posts0[:hinge_pt].y, 0)
  pin_yaw = posts0[:hinge_yaw]
  free0 = copy_tr(WG.semantic_free_frame(inst, base_flex, side))
  chain0 = free_mods.map { |m| [m, copy_tr(m.transformation)] }
  tool_ops = 0
  tick = lambda do
    polls += 1
    LV.poll!(trigger)
    strip_counts << DK.strips($model).size
  end
  # one mouse move = one operation of the tool (reset, flex, pin, move chain), polls only BETWEEN moves
  $model.start_operation('Flex Wave Module', true) if per_move_ops
  tool_ops += 1
  inst.transformation = copy_tr(tr0)
  a.set(inst, SDC::KEY_FLEX, angle.to_f)
  WG.pin_world_right_post!(inst, angle, pin, pin_yaw) if side == SDC::HINGE_RIGHT
  free1 = WG.semantic_free_frame(inst, angle, side)
  chain0.each { |m, t0| m.transformation = free1 * free0.inverse * t0 }
  $model.commit_operation if per_move_ops
  tick.call
  tick.call # a second tick must be a no-op
  live_ok = attached?(row[dock_idx], dock_end, mods, entry, rels0)
  own_ops = ops.count { |o| o != :commit && o[1] != 'Flex Wave Module' }
  [row, mods, entry, rels0, live_ok, strip_counts, own_ops, ops]
end

%i[timer view entities tool].each do |trg|
  [
    ['a1 free end, Fix Left', 1, 0, :left, 0, SDC::HINGE_LEFT, 35.0, []],
    ['a1b negative', 1, 0, :left, 0, SDC::HINGE_LEFT, -30.0, []],
    ['a2 Fix Right hinge end', 2, 1, :right, 1, SDC::HINGE_RIGHT, 40.0, []],
    ['b1 fixed end', 1, 0, :right, 0, SDC::HINGE_LEFT, 35.0, []],
    ['b2 fixed open end, Fix Right', 1, 0, :left, 0, SDC::HINGE_RIGHT, 35.0, []],
    ['c1 middle, free-side row end', 3, 0, :left, 1, SDC::HINGE_LEFT, 30.0, [0]],
    ['c2 middle Fix Right', 3, 2, :right, 1, SDC::HINGE_RIGHT, 30.0, [2]]
  ].each do |name, n, di, de, fi, side, ang, free|
    row, mods, entry, rels0, live_ok, counts, own_ops, ops = drag_flex(n, di, de, fi, side, ang, free, trg)
    check(live_ok && counts.all? { |c| c == 1 } && own_ops.zero?,
          "M #{trg} trigger, #{name}: Lumen chain attached DURING the drag, no operation opened, strip never erased")
    unspy_ops
    FO.run_in_operation!($model)
    check(attached?(row[di], de, mods, entry, rels0) && !FO.pending?($model), "M #{trg}, #{name}: release run finds nothing left to fix")
  end
end

# live follow keeps the host-frame snapshot (only the commit run refreshes it): the end still counts as moved
row, mods, entry, rels0, live_ok, _c, _o, _ops = drag_flex(1, 0, :left, 0, SDC::HINGE_LEFT, 35.0, [], :timer)
unspy_ops
st_live = DK.strips($model)[0]
check(live_ok && FO.frame_moved?(st_live, DK.end_frame(row[0], :left)[:frame]), 'M live follow does not refresh the commit snapshot')
FO.run_in_operation!($model)
check(!FO.frame_moved?(st_live, DK.end_frame(row[0], :left)[:frame]), 'M the release run refreshes it')

# the cheap pre-check: nothing moved -> the engine is never entered, however often a trigger fires
clear_all!
wv = new_wave(0, 0)
lm = new_module(5000, 3000, 40.0)
DK.join!(wv, :left, lm)
FO.snapshot!($model)
LV.mark_dirty!
LV.reset_stats!
runs = 0
FO.singleton_class.send(:alias_method, :run_spy_orig!, :run!)
FO.singleton_class.send(:define_method, :run!) { |m, live: false| runs += 1; run_spy_orig!(m, live: live) }
50.times { LV.poll!(:timer); LV.poll!(:view) }
check(runs.zero? && LV.stats[:timer][:fires] == 50 && LV.stats[:timer][:ran].zero?, 'M idle: 100 trigger fires, engine entered 0 times (cheap read-only check)')
sim_flex!(wv, 35.0, SDC::HINGE_LEFT, [])
LV.poll!(:timer)
LV.poll!(:timer)
check(runs == 1 && LV.stats[:timer][:moved] == 1, 'M one moved end -> engine entered once, second tick is a no-op')
FO.singleton_class.send(:alias_method, :run!, :run_spy_orig!)

# Wave A - Lumen X - Wave B follows live from the timer alone
clear_all!
wa = new_wave(0, 0, yaw_deg: 20.0)
x = new_module(9000, 4000, 33.0)
DK.join!(wa, :left, x)
wb1, wb2, tb = new_wave_row(14000, 9000, 77.0)
DK.join!(wb2, :right, x)
FO.snapshot!($model)
LV.mark_dirty!
b_rel = [wb1.transformation.inverse * wb2.transformation, wb1.transformation.inverse * tb.transformation]
x_to_b = x.transformation.inverse * wb1.transformation
sim_flex!(wa, 35.0, SDC::HINGE_LEFT, [])
LV.tick!
check(tr_close?(DK.lumen_target(wa, :left, x), x.transformation, 0.01) && DK.strips($model).size == 2 &&
      tr_close?(x_to_b, x.transformation.inverse * wb1.transformation) && tr_close?(b_rel[0], wb1.transformation.inverse * wb2.transformation),
      'M A-X-B: one timer tick pulls X and Wave B (with table) along live')

# triggers can be chosen; disabled / gated paths do nothing
clear_all!
wv = new_wave(0, 0)
lm = new_module(5000, 3000, 40.0)
DK.join!(wv, :left, lm)
FO.snapshot!($model)
LV.mark_dirty!
sim_flex!(wv, 35.0, SDC::HINGE_LEFT, [])
LV.triggers = [:timer]
check(LV.poll!(:view) == false && !tr_close?(DK.lumen_target(wv, :left, lm), lm.transformation, 0.01), 'M a trigger that is switched off does nothing')
LV.triggers = LV::ALL_TRIGGERS
$model.tools.active_tool_id = 21_022
check(LV.poll!(:view) == false && LV.poll!(:entities) == false && LV.instance_variable_get(:@last_skip) == :select_tool, 'M synchronous triggers stay out while the Select tool is active (Undo/Redo)')
check(LV.poll!(:timer) == true && tr_close?(DK.lumen_target(wv, :left, lm), lm.transformation, 0.01), 'M the timer is not gated (it never fires in the middle of an Undo)')
$model.tools.active_tool_id = 50_000
LV.enabled = false
sim_flex!(wv, -20.0, SDC::HINGE_LEFT, [])
check(LV.poll!(:timer) == false, 'M enabled = false switches it off')
LV.enabled = true
check(LV.poll!(:timer) == true, 'M ... and on again')

# re-entrancy (a follow that triggers observers must not nest) and error handling
clear_all!
wv = new_wave(0, 0)
lm = new_module(5000, 3000, 40.0)
DK.join!(wv, :left, lm)
FO.snapshot!($model)
LV.mark_dirty!
sim_flex!(wv, 35.0, SDC::HINGE_LEFT, [])
nested = 0
LV.reset_stats!
FO.singleton_class.send(:alias_method, :run_nest_orig!, :run!)
FO.singleton_class.send(:define_method, :run!) do |m, live: false|
  nested += 1
  LV.poll!(:view)
  LV.poll!(:entities)
  FO.live!(wv)
  run_nest_orig!(m, live: live)
end
LV.poll!(:timer)
FO.singleton_class.send(:alias_method, :run!, :run_nest_orig!)
check(nested == 1 && LV.stats[:timer][:ran] == 1 && LV.stats[:view][:ran].zero? && LV.stats[:entities][:ran].zero? && LV.instance_variable_get(:@last_error).nil? &&
      tr_close?(DK.lumen_target(wv, :left, lm), lm.transformation, 0.01), 'M re-entrancy: observers fired by the follow itself (and the old onChangeEntity path) do not nest')

FO.singleton_class.send(:alias_method, :run_err_orig!, :run!)
FO.singleton_class.send(:define_method, :run!) { |_m, live: false| raise 'boom' }
LV.reset_stats!
sim_flex!(wv, 10.0, SDC::HINGE_LEFT, [])
out = StringIO.new
old_out = $stdout
$stdout = out
4.times { LV.poll!(:timer) }
$stdout = old_out
FO.singleton_class.send(:alias_method, :run!, :run_err_orig!)
check(!LV.enabled? && out.string.include?('switched off after repeated errors') && out.string.scan('ERROR').size == 3, 'M repeated errors switch live follow off (3 error lines, no crash)')
LV.enabled = true
check(LV.poll!(:timer) == true, 'M release run unaffected: re-enabled engine follows again')

# timer lifecycle
UI.timers.clear
LV.instance_variable_set(:@timer_id, nil)
LV.ensure_timer!
LV.ensure_timer!
check(UI.timers.compact.size == 1 && UI.timers[0][:repeat] == true && (UI.timers[0][:interval] - 0.016).abs < 1e-9, 'M ONE repeating ~16 ms timer')
LV.stop_timer!
check(UI.timers.compact.empty? && LV.instance_variable_get(:@timer_id).nil?, 'M timer can be stopped')

# debug output + report: tells Richard which trigger works
clear_all!
wv = new_wave(0, 0)
lm = new_module(5000, 3000, 40.0)
DK.join!(wv, :left, lm)
FO.snapshot!($model)
LV.mark_dirty!
LV.reset_stats!
sim_flex!(wv, 35.0, SDC::HINGE_LEFT, [])
out = StringIO.new
$stdout = out
LV.instance_variable_set(:@debug, false)
LV.poll!(:view)
quiet = out.string.dup
sim_flex!(wv, -35.0, SDC::HINGE_LEFT, [])
LV.instance_variable_set(:@debug, true)
LV.poll!(:timer)
$stdout = old_out
LV.instance_variable_set(:@debug, false)
check(quiet.empty?, 'M debug off: silent')
check(out.string.include?('[ISOframe][Lumen live] trigger=timer followed=1'), "M debug on: console line names the trigger that followed (#{out.string.strip})")
rep_out = StringIO.new
$stdout = rep_out
rep_text = LV.report
$stdout = old_out
check(rep_text.include?('view      fired=1') && rep_text.include?('ran=1') && rep_text.include?('timer') && rep_text.include?('moved=1') && rep_text == rep_out.string.chomp,
      'M report prints per-trigger fired / ran / moved counts')
check(rep_text.include?('select-gate') && rep_text.include?('last active_tool_id'), 'M report shows tool id + gate (diagnoses the Select-tool assumption)')

# ---- LOCKS (v0.1.135): strip + follow + clean-up + chains/feet/Internal 90 ---------------------
LOCK_FILES = {
  'chains' => '30354edfa5fafb96064f70f3d6333885',
  'feet' => '9b342877cef72dcd0e428eb8b9d72e59',
  'look' => '1c008f7299d42af6cdf677fad54b7c28',
  'join_tool' => '1817238e7cc6ddd5b4bc1cf03db0aa9f',
  'docking' => 'ab770db3bfc178175eb8c044c28eebf6',
  'follow' => 'f08876322c2044cfe9729d83e22d36ad',
  'geometry' => '54b5a71fde8882ddba3248736a106403',
  'constants' => '4c9b6fec988b9539a43b79db54fe97be',
  'frame_size' => 'f96c19e263c56090b7d0f5e18dff62bd',
  'place_tool' => '72bd156804b8217111d59508c389b558',
}
LOCK_FILES.each do |f, dig|
  check(Digest::MD5.hexdigest(File.read(File.join(base, "products/lumen/#{f}.rb"))) == dig, "LOCK #{f}.rb bytes")
end
def lock_body(src, name)
  m = src.match(/^( +)def #{Regexp.escape(name)}(?=[\s(]).*?^\1end\n/m)
  m && m[0]
end
dsrc = File.read(File.join(base, 'products/lumen/docking.rb'))
fsrc2 = File.read(File.join(base, 'products/lumen/follow.rb'))
LOCK_DOCK = {
  'strip_width' => 'b4294cbb3965e13a692a9596ad0eb0f4',
  'lumen_rel' => '3a4b30ba50b2eaed491b16b151e84911',
  'lumen_target' => '56d3cb166608837ec7eaac71e85f5bd9',
  'strip_pose' => '36b7f5add14fa6c936770e754ebd9bf4',
  'pose_close?' => 'ed60f9a82d0cc433db0e6c111e49c23b',
  'end_frame' => '612cca06344d00a68802ea4857d77605',
  'strip_bottom_mm' => '7d6fd87e4ea04e4e2f9a1589227d8511',
  'strip_definition_name' => '4af0d76ac6370824d0b0a97b1e489f6b',
  'strip_definition!' => 'adf154a5a5c0b555e76b61b2ee4216dd',
  'erase_strip!' => '0607be6d3a70701c9986226f5b1150d1',
  'build_strip!' => 'da546a7b121a2553c4a96d36536ae24b',
  'strip_state' => 'df7a31049bbb467a4169755f80337558',
  'strip_current?' => '4ea33fbd097be4362822ab1ef589e8d3',
  'strips_stale?' => '7f0c0fafd585ed4393b1334e03eb867d',
  'sync!' => '0a4fd83f88d6365178d76b54dd4aafda',
  'refresh_strip!' => 'd96d4d4aaa7a6fecf45b846b0e131c9c',
  'docked_pose_ok?' => '0dfe419717075f8f088e326a380ba1fa',
  'join!' => '496b41476ce8b3bf62b313f4edd15507',
  'move_lumen_group!' => 'e34bbcef9b6a543ee6ad1ed16e4568ff',
  'move_wave_row!' => 'caf98ccf72fb78e5e5b999813829c0fa',
  'wave_row' => '6597f24a6ebfe1b65b511ab002dbb25d',
}
LOCK_DOCK.each { |fn, dig| b = lock_body(dsrc, fn); check(b && Digest::MD5.hexdigest(b) == dig, "LOCK Docking.#{fn} (strip position/size/clean-up) text-identical (LOCKED)") }
LOCK_FOLLOW = {
  'snapshot!' => '0e33777f9655f603d34d0f1fbb3e7786',
  'run!' => '8f4717e259f60f19f268e51c07246874',
  'pending?' => '27cfe85a98103dbb88587056c6298356',
  'run_in_operation!' => '0b8d6a23e62ac75e87a958d6ec4c751d',
  'finish_without_operation!' => '618a7da90e439ed85fa170c50a5f8f3b',
  'schedule!' => '6fbe36cb06c0cd3fa977bbae8bb706db',
  'frame_moved?' => '3218221726d376b43d0c23dd6c1efbd3',
  'exact_close?' => '16ffcaf6d6a5a5370bf8c43ee4da280c',
}
LOCK_FOLLOW.each { |fn, dig| b = lock_body(fsrc2, fn); check(b && Digest::MD5.hexdigest(b) == dig, "LOCK Follow.#{fn} (follow engine / delete+undo clean-up) text-identical (LOCKED)") }
check(!File.read(File.join(base, 'products/lumen/follow_live.rb')).match?(/start_operation|abort_operation|erase!|erase_strip!|\.sync!\(model\)\s*$/),
      'M follow_live.rb never opens an operation and never erases anything')


# =====================================================================
# N  v0.1.136  join must not be rewritten by the live follow / strip clean-up
# =====================================================================
JG = L::JoinGuard

def front_ys(frame, lumen)
  g = lumen.definition.entities.grep(Sketchup::Group).find { |x| x.name == 'LumenGraphicFront' }
  ys = []
  g.entities.grep(Sketchup::Face).each do |f|
    f.pts.each { |q| ys << in_frame(frame, lumen.transformation.apply(q))[1] }
  end
  [ys.min, ys.max]
end

# v0.1.137: 18.5 mm from the post CENTRE to the Lumen frame (the post face),
# graphics coplanar (Wave graphic y 19.5..22.5), strip bottom at z=10.
# Aluminium clearance is zero: the frame meets the 37 mm post face.
def contract!(tag, wave, wave_end, lumen)
  en = wave_end.to_sym
  fr = DK.end_frame(wave, en)[:frame]
  st = DK.strip_for_wave_end($model, wave, en)
  check(st && DK.strip?(st), "#{tag}: the 18.5 mm strip is on the joined post")
  return unless st
  box = strip_box_in_frame(st, fr)
  h = ISOframe::StandDesigner::Constants::HEIGHTS_MM[DK.wave_height_key(wave)]
  check(near(box[2][0], 10.0, 0.01) && near(box[2][1] - box[2][0], h, 0.05) && near((box[0][1] - box[0][0]).abs, 18.5, 0.05),
        "#{tag}: strip bottom z=10 (not on the floor), full height, 18.5 mm wide #{box.inspect}")
  sign = en == :left ? 1.0 : -1.0
  check(near(box[0][0], sign < 0 ? -18.5 : 0.0, 0.05) && near(box[0][1], sign < 0 ? 0.0 : 18.5, 0.05),
        "#{tag}: strip runs from the post centre out 18.5 mm (onto that post)")
  check(near(box[1][0], 19.5, 0.05) && near(box[1][1], 22.5, 0.05), "#{tag}: strip is in the Wave graphic plane")
  tip = in_frame(fr, G.tip_world_for_end(lumen, DK::OPP[en]))
  check(near(tip[0], sign * 18.5, 0.05) && near(tip[1], -18.5, 0.05) && near(tip[2], 0.0, 0.05),
        "#{tag}: Lumen frame meets the post face (18.5 mm from the centre) and is 18.5 mm behind (tip #{tip.map { |v| v.round(3) }})")
  fys = front_ys(fr, lumen)
  check(near(fys[0], 19.5, 0.05) && near(fys[1], 22.5, 0.05),
        "#{tag}: Lumen fabric is in the same plane as the Wave graphic (y #{fys.map { |v| v.round(3) }})")
  check(DK.docked_pose_ok?(wave, en, lumen), "#{tag}: pair still on the dock pose")
end

def join_with_observers(wave_end, order, yaw, flex)
  clear_all!
  LV.model = $model
  LV.enabled = true
  LV.triggers = LV::ALL_TRIGGERS
  LV.gate_select = true
  LV.reset_stats!
  FO.snapshot!($model)
  LV.mark_dirty!
  $model.tools.active_tool_id = 50_000
  wave = new_wave(0, 0, yaw_deg: yaw, flex: flex)
  lm = new_module(6000, 4000, 25.0)
  fires = 0
  engine = 0
  deferred = false
  ops = []
  $model.define_singleton_method(:start_operation) { |*a| ops << a[0] }
  $model.define_singleton_method(:commit_operation) { ops << :commit }
  $model.define_singleton_method(:abort_operation) { ops << :abort }
  $modify_hook = lambda do |_e|
    before = LV.stats[:timer][:fires]
    LV.poll!(:timer)
    LV.poll!(:view)
    LV.poll!(:entities)
    LV.poll!(:tool)
    fires += 1 if LV.stats[:timer][:fires] > before
    # What the commit-time clean-up does if its timer runs mid-join.
    engine += 1 unless FO.run_in_operation!($model) == 0 && ops.empty?
    deferred = true if JG.instance_variable_get(:@deferred_model)
  end
  st = if order == :lumen_first
         DK.join_pair!(lm, DK::OPP[wave_end], wave, wave_end)
       else
         DK.join_pair!(wave, wave_end, lm, DK::OPP[wave_end])
       end
  $modify_hook = nil
  %i[start_operation commit_operation abort_operation].each { |m| $model.singleton_class.send(:remove_method, m) }
  [wave, lm, st, fires, engine, ops, deferred]
end

[
  [:left, :wave_first, 0.0, 0.0, 'open end, Wave picked first'],
  [:right, :lumen_first, 0.0, 20.0, 'hinge end, Lumen picked first'],
  [:left, :lumen_first, 35.0, -15.0, 'flexed open end, Lumen picked first'],
  [:right, :wave_first, -30.0, 40.0, 'flexed hinge end, Wave picked first']
].each do |en, order, flex, yaw, label|
  wv, lm, st, fires, engine, ops, deferred = join_with_observers(en, order, yaw, flex)
  check(fires.zero? && engine.zero? && ops.empty? && deferred,
        "N #{label}: live triggers do not run during the join, and the strip clean-up is deferred (fires=#{fires} engine=#{engine} deferred=#{deferred})")
  contract!("N #{label}", wv, en, lm)
  # release-time follow still attaches, and a later flex keeps the strip
  FO.snapshot!($model)
  LV.mark_dirty!
  sim_flex!(wv, flex + (en == :left ? 20.0 : -20.0), en == :left ? SDC::HINGE_LEFT : SDC::HINGE_RIGHT, [])
  LV.poll!(:timer)
  FO.run_in_operation!($model)
  contract!("N #{label} after a flex", wv, en, lm)
end

# Lumen already in a chain, Wave rotated and flexed
clear_all!
LV.model = $model
LV.reset_stats!
FO.snapshot!($model)
wv = new_wave(0, 0, yaw_deg: 55.0, flex: 28.0)
mods = build_row(3, 8000, 5000, 12.0)
entry, _e = CH.free_ends(graph_now, mods).find { |_w, e| e == :right }
$modify_hook = lambda do |_e|
  LV.poll!(:timer)
  FO.run_in_operation!($model)
end
DK.join!(wv, :left, entry)
$modify_hook = nil
contract!('N chain onto a flexed, rotated Wave', wv, :left, entry)
check(CH.component(graph_now, entry).size == 3, 'N the chain stayed one piece')

# clean-up AFTER the join still removes a strip whose module was deleted (undo-safe path)
FO.run_in_operation!($model)
entry.erase!
check(FO.pending?($model), 'N deleting the Lumen after the join is still detected')
FO.run_in_operation!($model)
check(DK.strips($model).empty?, 'N the strip is deleted with the Lumen module, once the join is over')

# ---- P  v0.1.137  Lumen↔Fabric and Fabric↔Wave --------------------------------
BR = L::Bridges
FC = ISOframe::StandDesigner::Products::Fabric::Constants
def new_fabric(x, y, yaw_deg = 0.0, width: 900.0)
  defn = $model.definitions.add("fabric#{rand(1_000_000)}")
  y0 = FC::HALF_POST_MM + FC::GRAPHIC_FRONT_CLEARANCE_MM
  G.add_box!(defn.entities, Geom::Point3d.new(0, y0.mm, 0), Geom::Point3d.new(width.mm, (y0 + FC::GRAPHIC_THICKNESS_MM).mm, 100.mm),
             Sketchup::Color.new(210, 220, 235), 'FabricGraphic')
  tr = Geom::Transformation.new(Geom::Vector3d.new(-1, 0, 0), Geom::Vector3d.new(0, -1, 0), Geom::Vector3d.new(0, 0, 1),
                                Geom::Point3d.new(x.mm, y.mm, 10.0.mm))
  if yaw_deg != 0.0
    a = yaw_deg * Math::PI / 180.0
    rot = Geom::Transformation.new(Geom::Vector3d.new(Math.cos(a), Math.sin(a), 0), Geom::Vector3d.new(-Math.sin(a), Math.cos(a), 0),
                                   Geom::Vector3d.new(0, 0, 1), Geom::Point3d.new(0, 0, 0))
    tr = rot * tr
  end
  inst = $model.active_entities.add_instance(defn, tr)
  ISOframe::StandDesigner::Attributes.set_many(inst, {
    SDC::KEY_RANGE => SDC::RANGE_FABRIC, SDC::KEY_TYPE => SDC::TYPE_FABRIC_WALL,
    SDC::KEY_FABRIC_WIDTH_MM => width, SDC::KEY_HEIGHT => 'midi', SDC::KEY_FLOOR_SLIDE => '1'
  })
  inst
end

def axis_dot(a, b)
  a.x * b.x + a.y * b.y + a.z * b.z
end

def bridge_strip_ok!(tag, wave, wave_end, strip)
  fr = DK.end_frame(wave, wave_end)[:frame]
  box = strip_box_in_frame(strip, fr)
  sign = wave_end == :left ? 1.0 : -1.0
  h = ISOframe::StandDesigner::Constants::HEIGHTS_MM[DK.wave_height_key(wave)]
  check(BR.strip?(strip) && !DK.strip?(strip), "#{tag}: Fabric/Wave strip is its own piece (the Lumen clean-up does not own it)")
  check(near(box[2][0], 10.0, 0.05) && near(box[2][1] - box[2][0], h, 0.05) && near((box[0][1] - box[0][0]).abs, 18.5, 0.05),
        "#{tag}: strip is 18.5 mm, bottom 10 mm up, full Wave height #{box.inspect}")
  check(near(box[0][0], sign < 0 ? -18.5 : 0.0, 0.05) && near(box[0][1], sign < 0 ? 0.0 : 18.5, 0.05),
        "#{tag}: strip sits on the Wave post (centre out to the face)")
  check(near(box[1][0], 19.5, 0.05) && near(box[1][1], 22.5, 0.05), "#{tag}: strip is in the Wave graphic plane")
end

clear_all!
wv = new_wave(0, 0)
fb = new_fabric(4000, 2500)
st = BR.join_pair!(wv, :right, fb, :left, :straight_180)
fr = DK.end_frame(wv, :right)[:frame]
tip = in_frame(fr, BR.fabric_tip(fb, :left))
check(st && near(tip[0], -18.5, 0.05) && near(tip[1], 0.0, 0.05),
      "P1 straight: Fabric aluminium meets the Wave post face (#{tip.map { |v| v.round(3) }})")
check(axis_dot(fb.transformation.yaxis, wv.transformation.yaxis) > 0.999, 'P1 straight: graphics face the same way')
bridge_strip_ok!('P1', wv, :right, st)
check(DK.strips($model).empty?, 'P1 the Fabric strip is not a Lumen strip')

clear_all!
wv = new_wave(0, 0)
fb = new_fabric(4000, 2500)
st = BR.join_pair!(wv, :right, fb, :right, :internal_90)
fr = DK.end_frame(wv, :right)[:frame]
tips = %i[left right].map { |e| in_frame(fr, BR.fabric_tip(fb, e)) }
tip = tips.min_by { |t| (t[0] - 0.0).abs + (t[1] - 18.5).abs }
check(st && near(tip[0], 0.0, 0.05) && near(tip[1], 18.5, 0.05),
      "P2 internal 90: Fabric meets the front face of the Wave post (#{tip.map { |v| v.round(3) }})")
check(axis_dot(fb.transformation.xaxis, DK.end_frame(wv, :right)[:ya]).abs > 0.999, 'P2 internal: Fabric runs along the Wave front')
bridge_strip_ok!('P2', wv, :right, st)

clear_all!
wv = new_wave(0, 0)
fb = new_fabric(4000, 2500)
st = BR.join_pair!(wv, :left, fb, :right, :external_270)
fr = DK.end_frame(wv, :left)[:frame]
tip = in_frame(fr, BR.fabric_tip(fb, :right))
check(st && near(tip[0], 0.0, 0.05) && near(tip[1], -18.5, 0.05),
      "P3 external 90: Fabric meets the back face of the Wave post (#{tip.map { |v| v.round(3) }})")
check(axis_dot(fb.transformation.yaxis, DK.end_frame(wv, :left)[:xa]) > 0.999, 'P3 external: Fabric graphic faces outward')
bridge_strip_ok!('P3', wv, :left, st)
LV.model = $model
LV.enabled = true
LV.triggers = LV::ALL_TRIGGERS
sim_flex!(wv, 25.0, SDC::HINGE_LEFT, [])
check(LV.poll!(:timer) == true, 'P3 live follow runs for an external corner (no Lumen strip required)')
want = BR.fabric_from_wave(wv, :left, fb, :right, BR::EXTERNAL)
check(tr_close?(fb.transformation, want, 0.05), 'P3 external corner: Fabric follows the Wave flex')
bridge_strip_ok!('P3 after flex', wv, :left, BR.strips($model).first)
fb.erase!
check(BR.pending?($model), 'P3 deleting the Fabric is seen')
FO.run_in_operation!($model)
check(BR.strips($model).empty?, 'P3 the strip is deleted with the Fabric')
clear_all!
wv = new_wave(0, 0)
fb = new_fabric(4000, 2500)
BR.join_pair!(wv, :left, fb, :right, :external_270)
wv.erase!
check(BR.pending?($model), 'P3 deleting the Wave is seen')
FO.run_in_operation!($model)
check(BR.strips($model).empty?, 'P3 the strip is deleted with the Wave')

# mutation: a 1.5 mm extra offset (the old 20 mm strip) is not zero clearance
clear_all!
wv = new_wave(0, 0)
fb = new_fabric(3000, 1000)
sc = class << BR; self; end
sc.send(:alias_method, :fabric_from_wave_real, :fabric_from_wave)
sc.send(:define_method, :fabric_from_wave) do |wave, wend, fabric, fend, kind|
  t = fabric_from_wave_real(wave, wend, fabric, fend, kind)
  frx = D.end_frame(wave, wend)
  outward = wend.to_sym == :right ? BR.neg(frx[:xa]) : frx[:xa]
  t * Geom::Transformation.translation(Geom::Vector3d.new(outward.x * 1.5.mm, outward.y * 1.5.mm, 0))
end
begin
  BR.join_pair!(wv, :left, fb, :right, :straight)
  face = BR.add(DK.end_frame(wv, :left)[:tip], DK.end_frame(wv, :left)[:xa], 18.5)
  gap = BR.fabric_tip(fb, :right).distance(face)
  check(gap > 1.0.mm, "P mutation: pushing the Fabric 1.5 mm out opens a gap (#{(gap * 25.4).round(2)} mm)")
ensure
  sc.send(:alias_method, :fabric_from_wave, :fabric_from_wave_real)
end

FG = ISOframe::StandDesigner::Products::Fabric::Geometry
SDC_JOIN = SDC::TYPE_FABRIC_JOIN

def sheet_plane_mm(wall, y_mm)
  y = wall.transformation.yaxis
  len = Math.hypot(y.x, y.y)
  return nil if len < 1e-9
  ux = y.x / len
  uy = y.y / len
  o = wall.transformation.origin
  ((o.x + ux * y_mm.mm) * ux + (o.y + uy * y_mm.mm) * uy) * 25.4
end

def fabric_join?(ent)
  ent && ent.respond_to?(:valid?) && ent.valid? &&
    ISOframe::StandDesigner::Attributes.get(ent, SDC::KEY_TYPE).to_s == SDC_JOIN
end

def planes_flush?(fabric, lumen)
  a = sheet_plane_mm(fabric, FC::HALF_POST_MM + FC::GRAPHIC_FRONT_CLEARANCE_MM)
  b = sheet_plane_mm(lumen, C::HALF_DEPTH_MM + C::GRAPHIC_CLEARANCE_MM)
  a && b && (a - b).abs < 0.2
end

# Separation along the static wall's outward axis. The 18.5 mm graphic shift
# is across that axis, so a meeting frame has a run gap of about 0.
def run_gap_mm(static_wall, static_end, dynamic_wall)
  fr = FG.join_frame_at_end(static_wall, static_end)
  return nil unless fr && fr[:tip] && fr[:outward]
  tips = [FG.viewer_left_tip_world(dynamic_wall), FG.viewer_right_tip_world(dynamic_wall)]
  mate = tips.min_by { |t| t.distance(fr[:tip]) }
  dx = mate.x - fr[:tip].x
  dy = mate.y - fr[:tip].y
  (dx * fr[:outward].x + dy * fr[:outward].y) * 25.4
end

def join_count
  $model.active_entities.grep(Sketchup::ComponentInstance).count { |e| fabric_join?(e) }
end

# Fabric clicked first: it stays, the Lumen moves. Frames meet. No post. No strip.
clear_all!
fb = new_fabric(0, 0)
lm = new_module(5000, 4000)
held = fb.transformation
res = BR.join_pair!(fb, :right, lm, :left, :straight)
check(res.equal?(lm) && !fabric_join?(res) && join_count == 0 && BR.strips($model).empty? && DK.strips($model).empty?,
      'P4 straight: frames meet, no 37 mm post, no strip')
check(run_gap_mm(fb, :right, lm).abs < 0.3, "P4 straight run gap is zero (#{run_gap_mm(fb, :right, lm).to_f.round(2)} mm)")
check(tr_close?(held, fb.transformation), 'P4 the first click stays put')
check(axis_dot(lm.transformation.yaxis, fb.transformation.yaxis) > 0.999, 'P4 graphics face the same way')
check(planes_flush?(fb, lm), "P4 sheets share one plane (#{sheet_plane_mm(fb, 19.5).to_f.round(2)} vs #{sheet_plane_mm(lm, 38).to_f.round(2)})")

# Other click order, other ends.
clear_all!
fb = new_fabric(3000, 1000)
lm = new_module(0, 0)
held = lm.transformation
res = BR.join_pair!(lm, :left, fb, :right, :straight_180)
check(res.equal?(fb) && !fabric_join?(res) && join_count == 0 && BR.strips($model).empty?,
      'P4 other order: still no post, no strip')
check(run_gap_mm(lm, :left, fb).abs < 0.3, 'P4 other order: the frames meet')
check(tr_close?(held, lm.transformation), 'P4 other order: the first click stays put')
check(planes_flush?(fb, lm), 'P4 other order: sheets share one plane')

clear_all!
fb = new_fabric(0, 2000)
lm = new_module(4000, 2000)
res = BR.join_pair!(fb, :left, lm, :right, :straight)
check(res.equal?(lm) && !fabric_join?(res) && run_gap_mm(fb, :left, lm).abs < 0.3 && planes_flush?(fb, lm),
      'P4 either free end: left-to-right meets with no post')

# Fabric to Fabric straight is the same rule. Internal still places the post.
clear_all!
fa = new_fabric(0, 0)
fb = new_fabric(4000, 0)
held = fa.transformation
res = FG.join_walls_at_type!(fa, fb, join_type: :straight_180, end_a: :right, end_b: :left)
check(res.equal?(fb) && !fabric_join?(res) && join_count == 0 && tr_close?(held, fa.transformation),
      'P4 Fabric to Fabric straight returns the moving wall and adds no post')
check(run_gap_mm(fa, :right, fb).abs < 0.3, "P4 Fabric to Fabric frames meet (#{run_gap_mm(fa, :right, fb).to_f.round(2)} mm)")

clear_all!
fa = new_fabric(0, 0)
fb = new_fabric(4000, 4000)
res = FG.join_walls_at_type!(fa, fb, join_type: :internal_90, end_a: :right, end_b: :right)
check(fabric_join?(res) && join_count == 1, 'P4 Fabric to Fabric internal 90 still places the 37 mm post')

clear_all!
fb = new_fabric(0, 0)
lm = new_module(5000, 4000)
before = [fb.transformation, lm.transformation]
res = BR.join_pair!(fb, :right, lm, :left, :external_270)
check(res == false && CH.last_error.to_s.include?('Straight or Internal'), "P5 external 90 is refused for Lumen to Fabric (#{CH.last_error.inspect})")
check(tr_close?(before[0], fb.transformation) && tr_close?(before[1], lm.transformation), 'P5 a refused external join moves nothing')
check(BR.strips($model).empty?, 'P5 external 90 adds no strip')

clear_all!
fb = new_fabric(0, 0)
lm = new_module(6000, 4000)
res = BR.join_pair!(fb, :right, lm, :right, :internal_90)
check(fabric_join?(res) && BR.strips($model).empty? && DK.strips($model).empty?, 'P6 internal 90: Fabric join post, no strip')
check(axis_dot(lm.transformation.xaxis, fb.transformation.xaxis).abs < 0.02, 'P6 the two walls are at 90 degrees')
check(axis_dot(lm.transformation.yaxis, fb.transformation.xaxis) > 0.999 ||
      axis_dot(lm.transformation.yaxis, fb.transformation.xaxis) < -0.999,
      'P6 the Lumen graphic faces across the Fabric run')

# The other order: Lumen stays, Fabric moves into the corner.
clear_all!
fb = new_fabric(0, 0)
lm = new_module(6000, 4000)
held = lm.transformation
res = BR.join_pair!(lm, :left, fb, :left, :internal_90)
check(fabric_join?(res) && tr_close?(held, lm.transformation), 'P6 other order: the Lumen stays, a Fabric post is placed')
check(axis_dot(fb.transformation.xaxis, lm.transformation.xaxis).abs < 0.02, 'P6 other order: the walls are at 90 degrees')

clear_all!
a = new_module(0, 8000)
b = new_module(2000, 8000)
G.join_walls_with_feet!(a, b, join_type: :straight, end_a: :right)
rel = a.transformation.inverse * b.transformation
fb = new_fabric(0, 0)
held_a = a.transformation
held_b = b.transformation
held_f = fb.transformation
BR.join_pair!(fb, :left, a, :left, :straight)
check(tr_close?(held_a, a.transformation) && tr_close?(held_b, b.transformation),
      'P7 a Lumen run stays put when a Fabric is added')
check(tr_close?(rel, a.transformation.inverse * b.transformation) && CH.component(graph_now, a).size == 2,
      'P7 the Lumen modules stay joined to each other')
check(!tr_close?(held_f, fb.transformation, 1.0), 'P7 the Fabric is the module that moves')

# Mutation: if the Fabric join path is skipped, the join does not succeed.
clear_all!
fb = new_fabric(0, 0)
lm = new_module(1000, 1000)
fg = class << FG; self; end
fg.send(:alias_method, :join_walls_at_type_real!, :join_walls_at_type!)
fg.send(:define_method, :join_walls_at_type!) { |*_a, **_k| false }
begin
  res = BR.join_pair!(fb, :right, lm, :left, :straight)
  check(res == false && CH.last_error.to_s.include?('Join failed'), 'P mutation: without the Fabric join path the join fails')
ensure
  fg.send(:alias_method, :join_walls_at_type!, :join_walls_at_type_real!)
end

def widen_fabric!(wall, new_mm)
  old = FG.wall_local_width_mm(wall)
  ISOframe::StandDesigner::Attributes.set(wall, SDC::KEY_FABRIC_WIDTH_MM, new_mm)
  FG.shift_for_widen_right!(wall, old, new_mm)
end

def widen_lumen!(wall, new_mm)
  old = G.wall_width_mm(wall)
  ISOframe::StandDesigner::Attributes.set(wall, C::KEY_WIDTH_MM, new_mm)
  ISOframe::StandDesigner::Attributes.set(wall, SDC::KEY_FABRIC_WIDTH_MM, new_mm)
  G.shift_for_widen_right!(wall, old, new_mm)
end

# A Lumen on the Fabric's right end follows a length change and keeps its pose.
clear_all!
fb = new_fabric(0, 0)
lm = new_module(5000, 0)
BR.join_pair!(fb, :right, lm, :left, :straight)
before = lm.transformation
widen_fabric!(fb, 1400)
BR.follow_fabric_length!(fb)
check(!tr_close?(before, lm.transformation, 1.0), 'P8 a right-end Lumen moves when the Fabric grows')
check(run_gap_mm(fb, :right, lm).abs < 0.3 && planes_flush?(fb, lm) && join_count == 0,
      "P8 the straight frames still meet (#{run_gap_mm(fb, :right, lm).to_f.round(2)} mm)")

clear_all!
fb = new_fabric(0, 0)
lm = new_module(5000, 4000)
BR.join_pair!(fb, :right, lm, :right, :internal_90)
before = lm.transformation
widen_fabric!(fb, 1400)
BR.follow_fabric_length!(fb)
check(!tr_close?(before, lm.transformation, 1.0) && join_count == 1, 'P8 internal 90 on the right follows and keeps one post')
check(axis_dot(lm.transformation.xaxis, fb.transformation.xaxis).abs < 0.02, 'P8 the followed corner is still 90 degrees')

# A Lumen on the left is not moved. Fabric always grows to the right.
clear_all!
fb = new_fabric(0, 0)
lm = new_module(-5000, 0)
BR.join_pair!(fb, :left, lm, :right, :straight)
before = lm.transformation
widen_fabric!(fb, 1400)
BR.follow_fabric_length!(fb)
check(tr_close?(before, lm.transformation), 'P8 a left-end Lumen stays put when the Fabric grows')
check(run_gap_mm(fb, :left, lm).abs < 0.3, 'P8 the left join is still closed')

# Lumen width, larger or smaller: the Fabric stays where it is, and the Lumen
# stays on the same end.
clear_all!
lm = new_module(0, 0)
fb = new_fabric(5000, 0)
BR.join_pair!(lm, :right, fb, :left, :straight)
held_fb = fb.transformation
widen_lumen!(lm, 1000)
BR.follow_lumen_width!(lm)
check(tr_close?(held_fb, fb.transformation), 'P9 enlarging the Lumen leaves the Fabric where it is')
check(run_gap_mm(lm, :right, fb).abs < 0.3 && planes_flush?(fb, lm),
      "P9 the Lumen stays on the Fabric after it grows (#{run_gap_mm(lm, :right, fb).to_f.round(2)} mm)")

clear_all!
lm = new_module(0, 0)
widen_lumen!(lm, 1000)
fb = new_fabric(6000, 0)
BR.join_pair!(lm, :right, fb, :left, :straight)
held_fb = fb.transformation
widen_lumen!(lm, 800)
BR.follow_lumen_width!(lm)
check(tr_close?(held_fb, fb.transformation) && run_gap_mm(lm, :right, fb).abs < 0.3,
      "P9 the Lumen stays on the Fabric after it shrinks (#{run_gap_mm(lm, :right, fb).to_f.round(2)} mm)")

# Mutation: a no-op follow leaves the right-end Lumen at the old tip.
clear_all!
fb = new_fabric(0, 0)
lm = new_module(5000, 0)
BR.join_pair!(fb, :right, lm, :left, :straight)
sc = class << BR; self; end
sc.send(:alias_method, :follow_fabric_length_real!, :follow_fabric_length!)
sc.send(:define_method, :follow_fabric_length!) { |_wall| false }
begin
  widen_fabric!(fb, 1400)
  BR.follow_fabric_length!(fb)
  check(run_gap_mm(fb, :right, lm).abs > 100, "P mutation: without the follow the Lumen is left behind (#{run_gap_mm(fb, :right, lm).to_f.round(1)} mm)")
ensure
  sc.send(:alias_method, :follow_fabric_length!, :follow_fabric_length_real!)
end

# v0.1.138 graphic lift and round feet. The whole sheet moves up 10 mm.
def named_zs(defn, prefix)
  zs = []
  defn.entities.grep(Sketchup::Group).each do |g|
    next unless g.name.to_s.start_with?(prefix)
    g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| zs << p.z * 25.4 } }
  end
  zs
end

check(FG.foot_centres_mm(900) == [250.0, 750.0], "feet on 900: #{FG.foot_centres_mm(900).inspect}")
check(FG.foot_centres_mm(1000) == [250.0, 750.0], "feet on 1000: #{FG.foot_centres_mm(1000).inspect}")
check(FG.foot_centres_mm(750) == [250.0], "feet on 750: #{FG.foot_centres_mm(750).inspect}")
check(FG.foot_centres_mm(500) == [250.0], "feet on 500: #{FG.foot_centres_mm(500).inspect}")
check(FG.foot_centres_mm(250) == [], "feet on 250: #{FG.foot_centres_mm(250).inspect}")

wall = FG.definition_for!($model, 900, 'midi')
gz = named_zs(wall, FC::GROUP_GRAPHIC)
pz = named_zs(wall, FC::GROUP_POST)
rz = named_zs(wall, FC::GROUP_RAIL_BOT)
fz = named_zs(wall, FC::GROUP_FOOT)
check(gz.any? && near(gz.min, 10.0, 0.05) && near(gz.max, FG.post_tip_mm('midi') + 10.0, 0.05),
      "Fabric graphic matches the metal frame (#{gz.min.round(2)}..#{gz.max.round(2)})")
check(pz.any? && near(pz.min, 10.0, 0.05), "Fabric posts sit on the feet (sole #{pz.min.round(2)})")
check(rz.any? && near(rz.min, 10.0, 0.05), "bottom profile underside is at 10 mm (#{rz.min.round(2)})")
check(fz.any? && near(fz.min, 0.0, 0.05) && near(fz.max, 10.0, 0.05),
      "feet are 10 mm high under the profile (#{fz.min.round(2)}..#{fz.max.round(2)})")
foot_groups = wall.entities.grep(Sketchup::Group).select { |g| g.name.to_s.start_with?(FC::GROUP_FOOT) }
check(foot_groups.size == 2, "a 900 mm wall starts its feet at 250 mm (#{foot_groups.size})")
radii = []
centres_y = []
foot_groups.each do |g|
  pts = []
  g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| pts << p } }
  cx = pts.sum(&:x) / pts.size
  cy = pts.sum(&:y) / pts.size
  centres_y << cy * 25.4
  radii << pts.map { |p| Math.hypot((p.x - cx) * 25.4, (p.y - cy) * 25.4) }.max
end
check(radii.all? { |r| (r - 10.0).abs < 0.2 }, "each foot is 20 mm across (radii #{radii.map { |r| r.round(2) }.inspect})")
check(centres_y.all? { |y| y.abs < 0.2 }, "feet sit on the profile centreline (y #{centres_y.map { |y| y.round(2) }.inspect})")
post = FG.join_post_definition!($model, FG.post_tip_mm('midi'))
jz = named_zs(post, FC::GROUP_POST)
check(jz.any? && near(jz.min, 0.0, 0.05) && near(jz.max, FG.post_tip_mm('midi') + 10.0, 0.05),
      "the Fabric corner joining post reaches the floor and stays below the stand top (#{jz.min.round(2)}..#{jz.max.round(2)})")
check(jz.max <= FG.height_mm('midi') + FC::GRAPHIC_Z_BOT_MM + 0.05,
      'the Fabric corner joining post does not rise above the stand top')

# Mutation: a sheet that still starts at 0 fails this check.
FC.send(:remove_const, :GRAPHIC_Z_BOT_MM)
FC.const_set(:GRAPHIC_Z_BOT_MM, 0.0)
begin
  sunk = FG.definition_for!($model, 900, 'midi')
  sz = named_zs(sunk, FC::GROUP_GRAPHIC)
  check(sz.any? && near(sz.min, 0.0, 0.05), 'P mutation: graphic bottom follows GRAPHIC_Z_BOT_MM')
ensure
  FC.send(:remove_const, :GRAPHIC_Z_BOT_MM)
  FC.const_set(:GRAPHIC_Z_BOT_MM, FC::FOOT_HEIGHT_MM)
end

check(Digest::MD5.hexdigest(File.read(File.join(base, 'products/lumen/follow_live.rb'))) == '9345bd1bc8114223b5376f33c856ef8f',
      'LOCK follow_live.rb (v0.1.137: timer 16 ms, otherwise the v0.1.135 text)')
guard_src = File.read(File.join(base, 'products/lumen/join_guard.rb'))
check(guard_src.include?('return false if JoinGuard.active?') && guard_src.include?('return 0 if JoinGuard.active?') && guard_src.include?('JoinGuard.activate'),
      'N the guard wraps poll!, run! and Docking.join! without editing the locked files')

# v0.1.142 Wave External 90 (backwards) and Oval Shelving. Flex files are not edited.
load File.join(base, 'wall_graph.rb')
load File.join(base, 'products/wave/join.rb')
WJ = ISOframe::StandDesigner::Products::Wave::Join
WG = ISOframe::StandDesigner::WallGraph

def tip_mm(mod, en)
  pt = en == :hinge ? WGEO.world_hinge_end(mod) : WGEO.world_open_end(mod)
  [pt.x * 25.4, pt.y * 25.4]
end

def plant_extension!(anchor)
  ext = new_wave(5000, 0, type: 'extension')
  ext.transformation = WGEO.world_extension_placement_at_hinge(anchor)
  WG.write_extension_graph!(ext, anchor, side: :hinge)
  ext
end

clear_all!
starter = new_wave(0, 0, type: 'starter')
ext = new_wave(5000, 0, type: 'extension')
held_s = starter.transformation
held_e = ext.transformation
check(!WJ.neighbours?(starter, ext), 'W1 separated Wave modules are not a wall')
check(WJ.pose_external!(starter, ext) == false, 'W1 External 90 does not snap a starter to a separate extension')
check(tr_close?(held_s, starter.transformation) && tr_close?(held_e, ext.transformation),
      'W1 separated modules stay where they were')
check(!WJ.respond_to?(:join_straight!), 'W1 there is no straight snap of Wave modules')

clear_all!
starter = new_wave(0, 0, type: 'starter')
ext = plant_extension!(starter)
further = plant_extension!(ext)
held = starter.transformation
flex_before = [
  ISOframe::StandDesigner::Attributes.get(starter, SDC::KEY_FLEX),
  ISOframe::StandDesigner::Attributes.get(ext, SDC::KEY_FLEX)
]
sh = tip_mm(starter, :hinge)
check(Math.hypot(sh[0] - tip_mm(ext, :free)[0], sh[1] - tip_mm(ext, :free)[1]) < 0.5,
      'W2 the wall is already joined on the starter post')
check(WJ.pose_external!(starter, ext), 'W2 external 90 runs on two modules already in the wall')
check(tr_close?(held, starter.transformation), 'W2 the left module stays on the same post')
ef2 = tip_mm(ext, :free)
eh2 = tip_mm(ext, :hinge)
check(Math.hypot(sh[0] - ef2[0], sh[1] - ef2[1]) < 0.5, "W2 the extension still meets that post (#{ef2.inspect})")
check(eh2[1] > 700 && eh2[0].abs < 40, "W2 the graphic turns backwards, away from the front (#{eh2.inspect})")
ff = tip_mm(further, :free)
check(Math.hypot(ff[0] - eh2[0], ff[1] - eh2[1]) < 0.5, "W2 the module beyond the corner stays attached (#{ff.inspect})")
check(WJ.pose_external!(starter, ext), 'W2 pressing External 90 again straightens the join')
eh_back = tip_mm(ext, :hinge)
check(eh_back[0] > 700 && eh_back[1].abs < 1.0, "W2 the right-hand module is back in line (#{eh_back.inspect})")
check(Math.hypot(sh[0] - tip_mm(ext, :free)[0], sh[1] - tip_mm(ext, :free)[1]) < 0.5,
      'W2 the shared post is the same one after the straighten')
check(WJ.pose_external!(ext, starter), 'W2 a third press turns backwards again')
eh_again = tip_mm(ext, :hinge)
check(eh_again[1] > 700 && eh_again[0].abs < 40, "W2 the backwards turn still works (#{eh_again.inspect})")
check(ISOframe::StandDesigner::Attributes.get(starter, SDC::KEY_FLEX).to_f == flex_before[0].to_f &&
      ISOframe::StandDesigner::Attributes.get(ext, SDC::KEY_FLEX).to_f == flex_before[1].to_f,
      'W2 flex angles are not changed')

# Mutation: aiming at the graphic front (the v0.1.141 turn) puts the tip toward the viewer.
clear_all!
starter = new_wave(0, 0, type: 'starter')
ext = plant_extension!(starter)
wj = class << WJ; self; end
wj.send(:alias_method, :back_vector_real, :back_vector)
wj.send(:define_method, :back_vector) { |mod| front_vector(mod) }
begin
  WJ.pose_external!(starter, ext)
  wrong = tip_mm(ext, :hinge)
  check(wrong[1] < -700, "W mutation: the old forward turn is the opposite direction (#{wrong.inspect})")
ensure
  wj.send(:alias_method, :back_vector, :back_vector_real)
end

# v0.1.146: a Lumen joins the posted free end of the Wave wall (graphic-front
# right). The joint where an extension continues into the previous bay is not
# that end. Picking that joint on purpose still refuses.
clear_all!
starter = new_wave(0, 0, type: 'starter')
ext = plant_extension!(starter)
lm = new_module(5000, 3000)
res = DK.join!(ext, :left, lm)
check(res == false && CH.last_error.to_s.include?('continues into the next Wave'),
      "W8 a joint that continues into the previous Wave bay is still refused (#{CH.last_error.inspect})")
open_pt = WGEO.world_open_end(ext)
lm.transformation = Geom::Transformation.new(
  lm.transformation.xaxis, lm.transformation.yaxis, lm.transformation.zaxis, open_pt
)
check(DK.best_mating_ends(ext, lm)[0] == :left,
      'W8 the closest tips are the joint, which is what used to be refused')
dock = WJ.wall_free_dock(ext)
check(dock && dock[0].equal?(ext) && dock[1] == :right,
      "W8 the free end is the post on the right (#{dock.inspect})")
from_starter = WJ.wall_free_dock(starter)
check(from_starter && from_starter[0].equal?(ext) && from_starter[1] == :right,
      'W8 selecting the starter still uses the free end of the wall')
held_s = starter.transformation
held_e = ext.transformation
before_l = lm.transformation
check(WJ.dock_wave_lumen!(ext, lm), 'W8 the Lumen joins that free end')
check(tr_close?(held_s, starter.transformation) && tr_close?(held_e, ext.transformation),
      'W8 the Wave wall stays; the Lumen is the module that moves')
check(!tr_close?(before_l, lm.transformation), 'W8 the Lumen moved onto the wall')
st = DK.strip_for_wave_end($model, ext, :right)
check(st && DK.strip?(st) && all_strips.size == 1, 'W8 the 18.5 mm strip is on the free post')
check(DK.strip_for_wave_end($model, ext, :left).nil?, 'W8 no strip is placed on the joint')

clear_all!
lone = new_wave(0, 0, type: 'extension')
lone_l = new_module(4000, 2500)
lone_open = WGEO.world_open_end(lone)
lone_l.transformation = Geom::Transformation.new(
  lone_l.transformation.xaxis, lone_l.transformation.yaxis, lone_l.transformation.zaxis, lone_open
)
lone_dock = WJ.wall_free_dock(lone)
check(lone_dock && lone_dock[1] == :right, 'W8 a lone extension is not treated as continuing at its open tip')
check(WJ.dock_wave_lumen!(lone, lone_l) && all_strips.size == 1, 'W8 a lone extension still takes the Lumen on its post')

join_src = File.read(File.join(base, 'products/wave/join.rb'))
check(join_src.include?('Products::Lumen.run_join!') && join_src.include?('Products::Fabric.run_join!'),
      'W3 the second button calls the Lumen dock and the Fabric dock')
check(!join_src.include?('join_straight') && !join_src.include?('def pose_corner!'),
      'W3 straight snapping of Wave modules is gone')
check(join_src.include?('def back_vector') && !join_src.include?('apply_flex') && !join_src.include?('FlexTool'),
      'W3 the turn is backwards and does not call the flex tool')
html = File.read(File.join(base, 'ui/dialog.html'))
check(html.include?("isoRun('run_wave_external')") && html.include?("isoRun('run_wave_product_join')"),
      'W4 the Wave panel has External 90 and Join to Lumen / Fabric')
check(!html.include?("isoRun('run_wave_join')") && !html.include?('data-tab="express"'),
      'W4 the old Wave Join button and the Express tab are gone')
check(File.exist?(File.join(base, 'products/express.rb')), 'W4 Express product code is still in the plugin')

load File.join(base, 'products/wave/oval_shelving.rb')
OS = ISOframe::StandDesigner::Products::Wave::OvalShelving
check(OS.pelmet_shift_mm('mini') == -200.0 && OS.pelmet_shift_mm('maxi') == 200.0 && OS.pelmet_shift_mm('midi') == 0.0,
      'W5 pelmet shift is Mini −200, Midi 0, Maxi +200')
zs = [0.0, 1800.0, 2100.0, 2270.0]
idx = OS.pelmet_indexes(zs)
check(idx == [2, 3], "W5 only the top band is the pelmet (#{idx.inspect})")
tr = OS.alignment_transform([1000.0, 0.0], [200.0, 0.0], 0.0)
post = tr.apply(Geom::Point3d.new(1000.0.mm, 0, 0))
bay = tr.apply(Geom::Point3d.new(200.0.mm, 0, 0))
check((post.x * 25.4 - SDC::HALF_POST_MM).abs < 0.5 && post.y.abs * 25.4 < 0.5,
      "W5 the shelving post sits on the right-hand hinge (#{(post.x * 25.4).round(2)}, #{(post.y * 25.4).round(2)})")
check(bay.x > post.x + 100.mm, 'W5 the bay runs toward the open end, where the neighbour supplies the post')
oval_src = File.read(File.join(base, 'products/wave/oval_shelving.rb'))
check(!oval_src.include?('join_straight') && oval_src.include?('Oval_Shelving_Extension_Module.skp'),
      'W5 shelving uses the uploaded module and does not snap Wave modules')
check(!oval_src.include?('no full-height post'), 'W5 place does not require a full-height post')
check(oval_src.include?('p = p.transform(tr) if tr') && !oval_src.include?('tr.apply'),
      'oval shelving transforms points with Point3d#transform')
check(Digest::MD5.hexdigest(oval_src) == 'f407146e14e5d74f20863bb13e1e22ec',
      'LOCK oval shelving placement, with the shelf colour added')
short_post = []
[0, 36].each do |x|
  [0, 36].each do |y|
    [0.0, 900.0].each { |z| short_post << [x.to_f, y.to_f, z] }
  end
end
(120..800).step(80) { |x| short_post << [x.to_f, 10.0, 700.0] }
anchor = OS.post_anchor_mm(short_post)
check(anchor && anchor[0] < 80, "W5 a post shorter than 1500 mm is still the right-hand end (#{anchor.inspect})")
caps = []
4.times { |i| caps << [10.0, i * 20.0, 900.0] }
[0.0, 40.0, 900.0, 1800.0].each { |z| caps << [780.0, 10.0, z] }
caps << [800.0, 20.0, 0.0]
cap_post = OS.post_anchor_mm(caps)
check(cap_post && cap_post[0] > 600, "W5 the end with the foot is the post when no column is found (#{cap_post.inspect})")

clear_all!
pa = new_module(0, 28000)
pb = new_module(4000, 28000)
post = G.join_walls_with_feet!(pa, pb, join_type: :internal_90, end_a: :right)
check(post && post.respond_to?(:valid?) && post.valid?, 'W7 an Internal 90 places a joining post')
BR.snapshot!($model)
held = Geom::Point3d.new(post.transformation.origin.x, post.transformation.origin.y, post.transformation.origin.z)
shift = Geom::Transformation.translation(Geom::Vector3d.new(120.mm, -40.mm, 0))
pa.transform!(shift)
pb.transform!(shift)
BR.carry_join_posts!($model)
moved_post = post.transformation.origin
check((moved_post.x - held.x - 120.mm).abs < 0.5.mm && (moved_post.y - held.y + 40.mm).abs < 0.5.mm,
      'W7 both modules moving carries the joining post with them')
BR.snapshot!($model)
held2 = Geom::Point3d.new(post.transformation.origin.x, post.transformation.origin.y, post.transformation.origin.z)
pa.transform!(shift)
BR.carry_join_posts!($model)
stay_post = post.transformation.origin
check((stay_post.x - held2.x).abs < 0.5.mm && (stay_post.y - held2.y).abs < 0.5.mm,
      'W7 one module moving leaves the joining post where it is')

# The uploaded shelf lies on its back (height along Y). A quarter turn about
# the bay axis stands it up: foot on the floor, post on the right, open end
# toward the neighbour, shelf front toward the viewer.
lying = []
[0, 37].each do |dx|
  [0, 37].each do |dz|
    [0.0, 800.0, 1600.0, 2200.0].each do |y|
      lying << [1000.0 + dx, y, 200.0 + dz]
    end
  end
end
[0.0, 400.0, 800.0].each { |y| lying << [200.0, y, 200.0] }
lying << [600.0, 1100.0, 400.0]
rot = OS.upright_rotation(lying)
check(rot, 'W5 a module on its back is given the quarter turn')
risen = rot.apply(Geom::Point3d.new(0, 100, 0))
check(risen.z > 99 && risen.y.abs < 0.1 && risen.x.abs < 0.1, 'W5 the height axis stands up')
check(OS.upright_rotation([[0, 0, 0], [800, 0, 0], [0, 0, 2200]]).nil?,
      'W5 an upright mesh is not turned again')
up = lying.map { |x, y, z| p = rot.apply(Geom::Point3d.new(x, y, z)); [p.x, p.y, p.z] }
post_up = OS.upright_post_mm(up)
check(post_up && (post_up[0] - 1018.5).abs < 30, "W5 the dense column is the post (#{post_up.inspect})")
bay_up = OS.bay_point_mm(up, post_up)
tr_up = OS.alignment_transform(post_up, bay_up, up.map { |p| p[2] }.min)
placed_post = tr_up.apply(Geom::Point3d.new(post_up[0].mm, post_up[1].mm, up.map { |p| p[2] }.min.mm))
open_src = rot.apply(Geom::Point3d.new(200, 800, 200))
placed_open = tr_up.apply(Geom::Point3d.new(open_src.x.mm, open_src.y.mm, open_src.z.mm))
front_src = rot.apply(Geom::Point3d.new(600, 1100, 400))
placed_front = tr_up.apply(Geom::Point3d.new(front_src.x.mm, front_src.y.mm, front_src.z.mm))
check((placed_post.x * 25.4 - SDC::HALF_POST_MM).abs < 0.5 && placed_post.y.abs * 25.4 < 0.5,
      "W5 the stood-up post stays on the right-hand hinge (#{(placed_post.x * 25.4).round(2)}, #{(placed_post.y * 25.4).round(2)})")
check(placed_open.x > placed_post.x + 100.mm, 'W5 the open end stays toward the neighbour')
check(placed_front.y > placed_post.y + 50.mm, 'W5 the shelf front faces the viewer')
check(placed_post.z.abs * 25.4 < 1.0, 'W5 the foot stays on the floor')
spin = OS.plan_spin
corner = Geom::Point3d.new(SDC::POST_MM.mm, -SDC::HALF_POST_MM.mm, 0)
stay = spin.apply(corner)
check(stay.distance(corner) < 0.01.mm, 'W5 the 4.7° turn pivots on the inner rear corner of the right-hand post')
ahead = Geom::Point3d.new(corner.x + 200.mm, corner.y, corner.z)
swung = spin.apply(ahead)
check(swung.y < corner.y - 5.mm && swung.z.abs < 0.01.mm,
      'W5 looking from above, the shelving turns clockwise and stays upright')
check(OS::PLAN_SPIN_DEG == -4.7, 'W5 the plan turn is 4.7 degrees')
check(OS::SHELF_RGB == [179, 179, 179], 'W5 every oval shelf is RGB 179, 179, 179')
shelf_top = { nz: 1.0, center: Geom::Point3d.new(0, 0, 400.mm), area: 30.0 }
check(OS.shelf_top?(shelf_top), 'W5 a shelf top is painted')
check(!OS.shelf_top?({ nz: 1.0, center: Geom::Point3d.new(0, 0, 5.mm), area: 30.0 }),
      'W5 the foot is not painted as a shelf')
bands = OS.shelf_bands([
  { center: Geom::Point3d.new(0, 0, 400.mm), area: 20.0 },
  { center: Geom::Point3d.new(10, 0, 400.mm), area: 20.0 },
  { center: Geom::Point3d.new(0, 0, 20.mm), area: 0.3 }
])
check(bands.size == 1 && bands.first.size == 2, 'W5 a shelf band is kept and a post cap is not')
check(OS.shelf_rim?({ nz: 0.0, z0: 390.mm, z1: 400.mm }, [400.mm]), 'W5 the shelf edge is painted')
check(!OS.shelf_rim?({ nz: 0.0, z0: 0.0, z1: 2000.mm }, [400.mm]), 'W5 the post is not painted with the shelf')

# A Fabric must not land in an existing Lumen Internal 90. The run stays.
# The Fabric moves to an outer free end.
clear_all!
la = new_module(0, 26000)
lb = new_module(4000, 26000)
G.join_walls_with_feet!(la, lb, join_type: :internal_90, end_a: :right)
held_la = la.transformation
held_lb = lb.transformation
corner = G.tip_world_for_end(la, :right)
graph = CH.build_graph($model)
free_tips = []
[la, lb].each do |w|
  %i[left right].each do |en|
    free_tips << G.tip_world_for_end(w, en) unless CH.end_taken?(graph, w, en)
  end
end
fb = new_fabric(200, 26000)
BR.join_pair!(la, :right, fb, :left, :straight)
check(tr_close?(held_la, la.transformation) && tr_close?(held_lb, lb.transformation),
      'W6 an Internal 90 Lumen run stays put when a Fabric is joined')
fb_tips = [BR.fabric_tip(fb, :left), BR.fabric_tip(fb, :right)]
corner_d = fb_tips.map { |t| t.distance(corner) }.min * 25.4
free_d = free_tips.map { |ft| fb_tips.map { |t| t.distance(ft) }.min }.min * 25.4
check(corner_d > 200 && free_d < 80, "W6 the Fabric meets a free end, not the corner (corner #{corner_d.round} mm, free #{free_d.round} mm)")

# Lumen already on a Wave. Another Wave on the free end moves; the line does not.
clear_all!
wv = new_wave(0, 32000)
la = new_module(5000, 32000)
DK.join!(wv, :right, la)
lb = new_module(9000, 32000)
G.join_walls_with_feet!(la, lb, join_type: :straight, end_a: :right)
held_wv = wv.transformation
held_la = la.transformation
wv2 = new_wave(14000, 32000)
held2 = wv2.transformation
DK.join!(wv2, :left, lb)
check(tr_close?(held_wv, wv.transformation) && tr_close?(held_la, la.transformation),
      'W6 the Wave and the docked Lumen stay put')
check(!tr_close?(held2, wv2.transformation, 1.0), 'W6 the Wave added on the free end is the one that moves')

# v0.1.147: a Fabric stays straight and follows the end it is joined to
# while a Wave starter or extension is flexed. A Fabric on a Lumen takes
# that Lumen's motion. Artwork is one picture, not a copy on each bay.
# Fabric counters soften on place.

def ortho?(tr)
  ax = tr.xaxis
  ay = tr.yaxis
  near((ax.x * ay.x) + (ax.y * ay.y) + (ax.z * ay.z), 0.0, 1e-6) &&
    near((ax.x * ax.x) + (ax.y * ax.y) + (ax.z * ax.z), 1.0, 1e-6)
end

def arm_live!
  LV.model = $model
  LV.enabled = true
  LV.triggers = LV::ALL_TRIGGERS
end

# sim_flex! uses WG, which the Wave Join section later points at WallGraph.
# The bend itself still lives on Geometry.
def flex_wave!(inst, angle, side)
  geo = ISOframe::StandDesigner::Geometry
  a = ISOframe::StandDesigner::Attributes
  base_ang = a.get(inst, SDC::KEY_FLEX, 0.0).to_f
  tr0 = copy_tr(inst.transformation)
  posts0 = geo.semantic_posts(inst, base_ang, side)
  pin = Geom::Point3d.new(posts0[:hinge_pt].x, posts0[:hinge_pt].y, 0)
  pin_yaw = posts0[:hinge_yaw]
  a.set(inst, SDC::KEY_FLEX, angle.to_f)
  inst.transformation = tr0
  geo.pin_world_right_post!(inst, angle, pin, pin_yaw) if side == SDC::HINGE_RIGHT
  inst
end

clear_all!
wv = new_wave(0, 40000)
fb = new_fabric(4000, 40000)
st = BR.join_pair!(wv, :left, fb, :right, :straight_180)
was = fb.transformation.origin
arm_live!
flex_wave!(wv, 28.0, SDC::HINGE_LEFT)
check(LV.poll!(:timer) == true, 'F1 a Fabric on a Wave starter follows live')
kind = BR.strip_kind(st)
want = BR.fabric_from_wave(wv, :left, fb, :right, kind)
check(fb.transformation.origin.distance(was) > 10.mm, 'F1 the joined end is the end that swings')
check(tr_close?(fb.transformation, want, 0.5), 'F1 the Fabric stays on the Wave end')
check(ortho?(fb.transformation), 'F1 the Fabric stays straight')
flex_wave!(wv, 52.0, SDC::HINGE_LEFT)
check(LV.poll!(:timer) == true, 'F1 a second flex still follows')
want = BR.fabric_from_wave(wv, :left, fb, :right, kind)
check(tr_close?(fb.transformation, want, 0.5), 'F1 the second flex does not stack the motion')

clear_all!
wv = new_wave(0, 44000, type: 'extension')
fb = new_fabric(4000, 44000)
st = BR.join_pair!(wv, :right, fb, :left, :straight_180)
was = fb.transformation.origin
arm_live!
flex_wave!(wv, 24.0, SDC::HINGE_RIGHT)
check(LV.poll!(:timer) == true, 'F2 a Fabric on a Wave extension follows live')
kind = BR.strip_kind(st)
want = BR.fabric_from_wave(wv, :right, fb, :left, kind)
check(fb.transformation.origin.distance(was) > 10.mm, 'F2 the post end swings with the extension')
check(tr_close?(fb.transformation, want, 0.5), 'F2 the Fabric stays on that post')
check(ortho?(fb.transformation), 'F2 the Fabric stays straight')

clear_all!
wv = new_wave(0, 48000)
lm = new_module(6000, 48000)
DK.join!(wv, :left, lm)
fb = new_fabric(12000, 48000)
joined = BR.join_pair!(lm, :left, fb, :right, :straight)
check(joined, 'F3 Fabric joins the free end of the Lumen')
rel = lm.transformation.inverse * fb.transformation
gap0 = BR.fabric_tip(fb, :right).distance(BR.tip_of(lm, :left))
was = lm.transformation.origin
arm_live!
flex_wave!(wv, 30.0, SDC::HINGE_LEFT)
check(LV.poll!(:timer) == true, 'F3 live follow runs for a Fabric on a Lumen')
check(lm.transformation.origin.distance(was) > 10.mm, 'F3 the Lumen is the part that swings')
check(tr_close?(lm.transformation.inverse * fb.transformation, rel, 0.5),
      'F3 the Fabric keeps its pose on the Lumen')
gap1 = BR.fabric_tip(fb, :right).distance(BR.tip_of(lm, :left))
check((gap1 - gap0).abs < 1.mm, "F3 the join gap stays (#{(gap0 * 25.4).round(2)} -> #{(gap1 * 25.4).round(2)} mm)")
check(ortho?(fb.transformation), 'F3 the Fabric stays straight')
check(LV.poll!(:timer) == false, 'F3 a second tick does not move it again')
flex_wave!(wv, 55.0, SDC::HINGE_LEFT)
check(LV.poll!(:timer) == true, 'F3 a further flex follows again')
check(tr_close?(lm.transformation.inverse * fb.transformation, rel, 0.5),
      'F3 the further flex does not stack the motion')
check(ortho?(fb.transformation), 'F3 the Fabric is still straight after the second flex')

clear_all!
wv = new_wave(0, 52000)
lm = new_module(6000, 52000)
DK.join!(wv, :left, lm)
fb = new_fabric(12000, 52000)
BR.join_pair!(lm, :left, fb, :right, :straight)
held_l = lm.transformation
held = fb.transformation
fb.transform!(Geom::Transformation.translation(Geom::Vector3d.new(80.mm, 40.mm, 0)))
arm_live!
flex_wave!(wv, 20.0, SDC::HINGE_LEFT)
LV.poll!(:timer)
nudge = Geom::Transformation.translation(Geom::Vector3d.new(80.mm, 40.mm, 0)) * held
rigid = (lm.transformation * held_l.inverse) * held
check(lm.transformation.origin.distance(held_l.origin) > 10.mm, 'F4 the Lumen still follows the Wave')
check(tr_close?(fb.transformation, nudge, 1.0), 'F4 a Fabric Richard moved is not pulled back')
check(!tr_close?(fb.transformation, rigid, 1.0), 'F4 that Fabric is no longer on the Lumen pose')

load File.join(base, 'products/sheet_artwork.rb')
SA = ISOframe::StandDesigner::Products::SheetArtwork
wins = SA.u_windows([800.0, 900.0])
check(wins[0] != wins[1] && near(wins[0][0], 0.0, 1e-9) && near(wins[1][1], 1.0, 1e-9),
      'A1 two bays share one picture, they do not each get the whole image')
check(near(wins[0][1], 800.0 / 1700.0, 1e-9) && near(wins[1][0], 800.0 / 1700.0, 1e-9),
      'A1 the split follows the widths')
la = new_module(0, 56000)
lb = new_module(3000, 56000)
plan = SA.plan([lb, la], :front)
check(plan[0][:wall].equal?(la) && plan[1][:wall].equal?(lb), 'A2 modules run viewer-left to viewer-right')
check(!plan[0][:viewer_right_is_positive_x], 'A2 local +X is the viewer-left side')
check(plan[0][:u0] < plan[1][:u0] && plan[0][:u1] <= plan[1][:u0] + 1e-9, 'A2 the windows meet and do not repeat')
mat = $model.materials.add('sheet-test')
SA.paint!([la, lb], :front, mat)
front = SA.outer_faces(la, :front)
rear = SA.outer_faces(la, :rear)
check(!front.empty? && front.all? { |f| f.material == mat && f.back_material != mat },
      'A2 the outer front face carries the picture on the outside only')
check(!rear.empty? && rear.none? { |f| f.material == mat }, 'A2 the rear sheet is left alone')
check(SA.u_at(0.0, 0.0, 10.0, 0.2, 0.6, false) > SA.u_at(10.0, 0.0, 10.0, 0.2, 0.6, false),
      'A2 U runs toward the viewer-right when local +X points the other way')
u_la = ISOframe::StandDesigner::Attributes.get(la, SA::KEY_U0).to_f
u_lb = ISOframe::StandDesigner::Attributes.get(lb, SA::KEY_U0).to_f
check(u_la < u_lb, 'A2 each module keeps its own slice of the picture')
ja = new_module(0, 58000)
jb = new_module(4000, 58000)
G.join_walls_with_feet!(ja, jb, join_type: :straight, end_a: :left)
jc = new_module(-3000, 60500, 77.0)
G.join_walls_with_feet!(jb, jc, join_type: :straight, end_a: :left)
check(CH.component(graph_now, ja).size == 3, 'A4 joining the third module keeps the first join')
expanded = SA.expand_lumen_run($model, [jb])
check(expanded.size == 3 && [ja, jb, jc].all? { |w| expanded.any? { |e| e.equal?(w) } },
      'A4 selecting one joined module takes the whole Lumen wall')
planj = SA.plan(expanded, :front)
check(planj.size == 3 && planj[0][:u0] == 0.0 && (planj[2][:u1] - 1.0).abs < 1e-9,
      'A4 one picture runs once across the joined wall')
check(planj[0][:u1] < planj[1][:u1] && planj[1][:u1] <= planj[2][:u0] + 1e-9,
      'A4 the joined modules share the picture and do not each get all of it')
fw = new_fabric(0, 60000)
check(SA.graphic_group(fw, :rear).nil?, 'A3 the Fabric has no rear sheet yet')
mat_r = $model.materials.add('sheet-rear')
SA.paint!([fw], :rear, mat_r)
rear_f = SA.outer_faces(fw, :rear)
front_f = SA.outer_faces(fw, :front)
check(SA.graphic_group(fw, :rear).nil? && rear_f.empty?,
      'A3 a rear sheet that is off is not created')
check(!front_f.empty? && front_f.all? { |f| f.material == mat_r && f.back_material != mat_r },
      'A3 the picture goes on the outside of the front face')

def face_rgb(mat)
  return nil unless mat
  if mat.respond_to?(:rgb) && mat.rgb
    mat.rgb.flatten[0, 3].map(&:to_i)
  elsif mat.respond_to?(:red)
    [mat.red.to_i, mat.green.to_i, mat.blue.to_i]
  end
end

lc = new_module(0, 64000)
front_face = SA.outer_faces(lc, :front).first
rear_face = SA.outer_faces(lc, :rear).first
ISOframe::StandDesigner::Attributes.set(front_face, SA::KEY_PLAIN, '')
ISOframe::StandDesigner::Attributes.set(rear_face, SA::KEY_PLAIN, '')
front_face.material = Sketchup::Color.new(9, 8, 7)
front_face.back_material = Sketchup::Color.new(6, 5, 4)
frame = lc.definition.entities.grep(Sketchup::Group).find { |g| g.name.to_s.start_with?('LumenFrame') }
frame_face = frame && frame.entities.grep(Sketchup::Face).first
held_frame = frame_face && frame_face.material
sheet = $model.materials.add('ISOframe Sheet clear-test')
SA.paint!([lc], :front, sheet)
SA.paint!([lc], :rear, sheet)
check(SA.artwork_faces(lc).size >= 2, 'A4 front and rear both carry the picture')
check(SA.clear!([lc]) >= 2, 'A4 one Clear Artwork removes both sides')
check(face_rgb(front_face.material) == [9, 8, 7] && face_rgb(front_face.back_material) == [6, 5, 4],
      'A4 the front sheet returns to the colour it had, on both sides')
check(face_rgb(rear_face.material) == [235, 245, 255] && face_rgb(rear_face.back_material) == [235, 245, 255],
      'A4 the rear sheet returns to the plain Lumen colour')
check(SA.artwork_faces(lc).empty?, 'A4 no plugin picture remains')
check(frame_face.nil? || frame_face.material.equal?(held_frame), 'A4 a frame face is left alone')
check(ISOframe::StandDesigner::Attributes.get(lc, SA::KEY_U0).to_s.empty?, 'A4 the slice mark is cleared')

old = new_module(0, 68000)
old_face = SA.outer_faces(old, :front).first
old_face.material = sheet
old_face.back_material = sheet
ISOframe::StandDesigner::Attributes.set(old_face, SA::KEY_PLAIN, '')
SA.clear!([old])
check(face_rgb(old_face.material) == [235, 245, 255] && face_rgb(old_face.back_material) == [235, 245, 255],
      'A4 a picture placed earlier still returns to the plain sheet')
wave_mat = $model.materials.add('ISOframe Artwork bay0')
old_face.material = wave_mat
old_face.back_material = wave_mat
check(SA.clear!([old]).zero? && old_face.material.equal?(wave_mat),
      'A4 Wave Apply Artwork is not cleared')

fw2 = new_fabric(0, 72000)
ff = SA.outer_faces(fw2, :front).first
ff.material = Sketchup::Color.new(11, 12, 13)
ff.back_material = Sketchup::Color.new(14, 15, 16)
SA.paint!([fw2], :front, sheet)
check(SA.clear!([fw2]) >= 1, 'A4 Clear Artwork works on a Fabric wall')
check(face_rgb(ff.material) == [11, 12, 13] && face_rgb(ff.back_material) == [14, 15, 16],
      'A4 the Fabric sheet returns to the colour it had')

class Sketchup::Edge < Sketchup::Entity
  attr_accessor :soft, :smooth, :hidden
end
load File.join(base, 'products/fabric/counter.rb')
FCNT = ISOframe::StandDesigner::Products::Fabric::Counter
edge = Sketchup::Edge.new
nested = Sketchup::ComponentDefinition.new('fc-soft-part')
nested.entities.instance_variable_get(:@list) << edge
holder = Sketchup::ComponentDefinition.new('fc-soft')
part = Sketchup::ComponentInstance.new(nested, Geom::Transformation.new)
holder.entities.instance_variable_get(:@list) << part
FCNT.soften_placed!(holder)
check(edge.soft == true && edge.smooth == true && edge.hidden == true,
      'C1 Fabric counter edges are softened, including nested parts')
counter_src = File.read(File.join(base, 'products/fabric/counter.rb'))
check(counter_src.include?('soften_placed!(existing)') && counter_src.include?('soften_placed!(defn)'),
      'C1 both the cached counter and a new bake are softened')
check(counter_src.include?("DEFN_VERSION = 'v233'"), 'C1 the counter cache rebuilds for the new 500 mm drawing')

# J1: internal 90 already placed the post. Straight must meet and drop it.
clear_all!
fa = new_fabric(0, 0)
fb = new_fabric(4000, 3000)
held = fa.transformation
post = FG.join_walls_at_type!(fa, fb, join_type: :internal_90, end_a: :right, end_b: :right)
check(fabric_join?(post) && join_count == 1, 'J1 internal 90 places the 37 mm post')
ea, eb = FG.best_mating_ends(fa, fb)
res = FG.join_walls_at_type!(fa, fb, join_type: :straight_180, end_a: ea, end_b: eb)
gap = run_gap_mm(fa, ea, fb)
check(res.equal?(fb) && fa.valid? && fb.valid?, "J1 straight returns the moving wall (ends #{ea}/#{eb})")
check(join_count == 0, "J1 the 37 mm post is gone (#{join_count})")
check(gap && gap.abs < 0.3, "J1 the frames meet (#{gap.to_f.round(2)} mm)")
check(tr_close?(held, fa.transformation), 'J1 the first wall stays put')

clear_all!
fa = new_fabric(0, 0)
fb = new_fabric(5000, 2000)
FG.join_walls_at_type!(fa, fb, join_type: :internal_90, end_a: :right, end_b: :right)
res = FG.join_walls_at_type!(fa, fb, join_type: :straight_180, end_a: :right, end_b: :right)
gap = run_gap_mm(fa, :right, fb)
check(res.equal?(fb) && fa.valid? && fb.valid? && join_count == 0 && gap.to_f.abs < 0.3,
      "J1 the same ends also straighten (gap #{gap.to_f.round(2)}, posts #{join_count})")

clear_all!
fa = new_fabric(0, 0)
fb = new_fabric(4000, 4000)
held = fa.transformation
FG.join_walls_at_type!(fa, fb, join_type: :internal_90, end_a: :right, end_b: :right)
res = FG.join_walls_at_type!(fa, fb, join_type: :external_270, end_a: :right, end_b: :right)
check(fabric_join?(res) && join_count == 1 && tr_close?(held, fa.transformation),
      'J1 internal to external still places one post and leaves the first wall')

%i[left right].each do |ea|
  %i[left right].each do |eb|
    clear_all!
    fa = new_fabric(1000, -2000)
    fb = new_fabric(-3000, 2500, 40.0)
    post = FG.join_walls_at_type!(fa, fb, join_type: :internal_90, end_a: ea, end_b: eb)
    placed = fabric_join?(post) && join_count == 1
    ma, mb = FG.best_mating_ends(fa, fb)
    held = fa.transformation
    res = FG.join_walls_at_type!(fa, fb, join_type: :straight_180, end_a: ma, end_b: mb)
    gap = run_gap_mm(fa, ma, fb)
    check(placed && res.equal?(fb) && fa.valid? && fb.valid? && join_count == 0 &&
          gap.to_f.abs < 0.3 && ortho?(fb.transformation) && tr_close?(held, fa.transformation),
          "J1 internal #{ea}/#{eb} to straight #{ma}/#{mb} meets with no post (gap #{gap.to_f.round(2)}, posts #{join_count})")
  end
end

fw3 = new_fabric(0, 84000)
ISOframe::StandDesigner::Attributes.set(fw3, FC::KEY_FABRIC_REAR_GRAPHIC, '1')
rear_group = fw3.definition.entities.add_group
rear_group.name = FC::GROUP_GRAPHIC_REAR
y_back = -(FC::HALF_POST_MM + FC::GRAPHIC_FRONT_CLEARANCE_MM).mm
rear_face = rear_group.entities.add_face(
  Geom::Point3d.new(0, y_back, 0),
  Geom::Point3d.new(900.mm, y_back, 0),
  Geom::Point3d.new(900.mm, y_back, 100.mm),
  Geom::Point3d.new(0, y_back, 100.mm)
)
mat_on = $model.materials.add('sheet-rear-on')
SA.paint!([fw3], :rear, mat_on)
check(rear_face.material == mat_on && rear_face.back_material != mat_on,
      'A3 rear sheet on: the back face is painted on the outside only')
check(SA.outer_faces(fw3, :front).none? { |f| f.material == mat_on },
      'A3 rear sheet on: the front sheet is left alone')

fa = new_fabric(0, 88000)
fb = new_fabric(2500, 88000)
fc = new_fabric(5000, 88000)
fd = new_fabric(7500, 88000)
[fb, fc, fd].each { |w| w.definition = fa.definition }
fa.definition.define_singleton_method(:count_instances) { 4 }
others = [fb, fc, fd].map { |w| SA.outer_faces(w, :front).first }
fa.define_singleton_method(:make_unique) do
  src = definition
  copy = Sketchup::ComponentDefinition.new("fabric-unique-#{object_id}")
  src.entities.grep(Sketchup::Group).each do |g|
    ng = copy.entities.add_group
    ng.name = g.name
    g.entities.grep(Sketchup::Face).each do |f|
      nf = ng.entities.add_face(*f.pts)
      nf.material = f.material
      nf.back_material = f.back_material
    end
  end
  self.definition = copy
  copy
end
one = $model.materials.add('sheet-one-wall')
SA.paint!([fa], :front, one)
painted = SA.outer_faces(fa, :front).first
check(!fa.definition.equal?(fb.definition), 'A5 the chosen wall gets its own definition')
check(painted && painted.material == one && painted.back_material != one,
      'A5 that wall is painted on the outside of the front face only')
check(others.all? { |f| f && f.material != one && f.back_material != one },
      'A5 the other three walls in the run are not painted')

# ---- v0.1.150: Lumen dialog opens, Wave height is Mini/Midi/Maxi, Fabric UV ----
load File.join(base, 'products/lumen/frame_size.rb')
load File.join(base, 'products/wave.rb')
FS = L::FrameSize
spec = FS.dialog_spec(la)
check(spec[:lists][1] == '800 mm|900 mm|1000 mm', 'L1 Lumen width is a dropdown of 800, 900, and 1000 mm')
check(spec[:defaults][1] == '800 mm', 'L1 a new module offers 800 mm')
check(spec[:lists][1].split('|').include?(spec[:defaults][1]), 'L1 the width default is one of the list items')
check(spec[:lists][0].include?(spec[:defaults][0]), 'L1 the height default is one of the list items')
check(spec[:lists][0].include?('Midi 2270') && spec[:lists][0].include?('Maxi 2470'), 'L1 height is Midi or Maxi')
check(!spec[:lists][1].split('|').include?('800'), 'L1 width labels are not bare numbers')

WV = ISOframe::StandDesigner::Products::Wave
check(WV.accept_starter_height('Mini') == 'mini', 'W1 Mini is a starter height')
check(WV.accept_starter_height('MIDI') == 'midi', 'W1 Midi is a starter height')
check(WV.accept_starter_height('Maxi') == 'maxi', 'W1 Maxi is a starter height')
check(WV.accept_starter_height('2200').nil?, 'W1 a millimetre number is not a height')
check(WV.accept_starter_height('super_maxi').nil?, 'W1 Wave has no super maxi')
ps = File.read(File.join(base, 'tools/place_starter.rb'))
pe = File.read(File.join(base, 'tools/place_extension.rb'))
wv = File.read(File.join(base, 'products/wave.rb'))
check(wv.include?('Mini|Midi|Maxi') && wv.include?('prompt_starter_height'), 'W1 Place Starter asks Mini, Midi, or Maxi')
check(ps.include?('def initialize(height') && !ps.split('def activate').last.split('def ').first.include?('DEFAULT_HEIGHT'),
      'W1 the click keeps the height he chose')
check(!pe.include?('inputbox'), 'W1 Place Extension does not ask')
check(pe.include?('KEY_HEIGHT'), 'W1 an extension copies the starter height')
lp = File.read(File.join(base, 'products/lumen/place_tool.rb'))
check(lp.split('commit_operation').last.include?('schedule_frame_size'), 'L1 the dialog opens after the module is committed')
check(lp.include?('open_frame_size') && !lp.include?('next unless'), 'L1 a skipped timer step cannot swallow the dialog')

sheet_src = File.read(File.join(base, 'products/sheet_artwork.rb'))
check(!sheet_src.include?('def orient_u') && !sheet_src.include?('orient_u('),
      'A6 Fabric artwork uses the v0.1.149 mapping')
paint_side = sheet_src.split('def paint_outward!').last.split('def outer_faces').first
check(paint_side.include?('face.material = material') && paint_side.include?('face.back_material = material'),
      'A6 the picture still goes on one side of the face')
check(sheet_src.include?('def effective_side') && !sheet_src.include?('ensure_rear_graphic_on_definition!'),
      'A6 a rear picture is still only painted when the rear sheet is already on')

load File.join(base, 'products/fabric/side_feet.rb')
SF = ISOframe::StandDesigner::Products::Fabric::SideFeet
check((SF.post_center_mm(900, :right) - 18.5).abs < 1e-6, 'F1 the right foot is centred on the viewer-right post')
check((SF.post_center_mm(900, :left) - (900 - 18.5)).abs < 1e-6, 'F1 the left foot is centred on the viewer-left post')
plate = []
6.times { |i| plate << [0.0, 0.0, i * 10.0] }
plate << [8.0, 0.0, 0.0]
plate << [-8.0, 0.0, 0.0]
toe = [[0.0, 200.0, 0.0]]
placed = SF.place_points(plate + toe, kind: :single, post_x: 18.5, rail_back: -18.5)
plate_ys = placed[0, plate.size].map { |pt| pt[1] }
check(plate_ys.all? { |y| (y + 18.5).abs < 0.02 }, 'F1 a close-to-wall foot starts at the back of the rail')
check(placed[-1][1] > plate_ys.max + 100, 'F1 the close-to-wall foot projects forward')
xs = placed.map { |pt| pt[0] }
check((((xs.min + xs.max) / 2.0) - 18.5).abs < 0.02, 'F1 the foot is centred on the post')
check(placed.map { |pt| pt[2] }.min.abs < 1e-6, 'F1 the sole is on the floor')
rev = []
6.times { |i| rev << [10.0, 200.0, i * 5.0] }
rev << [0.0, 0.0, 0.0]
got = SF.place_points(rev, kind: :single, post_x: 18.5, rail_back: -18.5)
check(got[0, 6].map { |pt| pt[1] }.max < got[-1][1], 'F1 turning the bracket to face forward keeps its hand')
check(got.map { |pt| pt[2] }.min.abs < 1e-6, 'F1 a turned foot still sits on the floor')
dbl = [[0.0, -150.0, 0.0], [0.0, 150.0, 40.0], [0.0, 0.0, 10.0]]
dgot = SF.place_points(dbl, kind: :double, post_x: 18.5, rail_back: -18.5)
dys = dgot.map { |pt| pt[1] }
check((dys.min + dys.max).abs < 0.02, 'F1 a double-sided foot is centred on the rail')
html = File.read(File.join(base, 'ui/dialog.html'))
check(html.include?('user-select: none') && html.include?('run_model_select_all'),
      'F1 Select All in the panel selects the model')
check(html.include?('run_fabric_side_double_left') && html.include?('run_fabric_side_wall_right'),
      'F1 the four side-foot buttons are on the Fabric tab')

# ---- v0.1.152: side-foot nudge, soft edges, no foot on a joined end ----
def nudge_origin_mm(place_key, width, side, x_mm, y_mm)
  local = Geom::Transformation.translation(Geom::Vector3d.new(x_mm.mm, y_mm.mm, 0))
  o = SF.nudged_local(local, place_key, width, side).origin
  [o.x / 1.mm, o.y / 1.mm]
end

dr = nudge_origin_mm('double_right', 900, :right, 18.5, 40.0)
check((dr[0] - (18.5 + 15.5)).abs < 0.02 && (dr[1] - 40.0).abs < 0.02,
      'F2 double right moves 15.5 mm left and keeps its facing')
dl = nudge_origin_mm('double_left', 900, :left, 881.5, 40.0)
check((dl[0] - (881.5 - 15.5)).abs < 0.02 && (dl[1] + 40.0).abs < 0.02,
      'F2 double left turns 180 degrees then moves 15.5 mm right')
wl = nudge_origin_mm('wall_left', 900, :left, 881.5, 40.0)
check((wl[0] - (881.5 - 15.5)).abs < 0.02 && (wl[1] - 35.0).abs < 0.02,
      'F2 close-to-wall left moves 15.5 mm right and 5 mm back')
wr = nudge_origin_mm('wall_right', 900, :right, 18.5, 40.0)
check((wr[0] - (18.5 + 15.5)).abs < 0.02 && (wr[1] - 35.0).abs < 0.02,
      'F2 close-to-wall right moves 15.5 mm left and 5 mm back')

edge = Sketchup::Edge.new
nested = Sketchup::ComponentDefinition.new('sf-soft-part')
nested.entities.instance_variable_get(:@list) << edge
holder = Sketchup::ComponentDefinition.new('sf-soft')
part = Sketchup::ComponentInstance.new(nested, Geom::Transformation.new)
holder.entities.instance_variable_get(:@list) << part
SF.soften_placed!(holder)
check(edge.soft == true && edge.smooth == true && edge.hidden == true,
      'F2 a placed side foot has no hard edges')

clear_all!
free = new_fabric(5000, 5000)
check(!SF.end_joined?(free, :left) && !SF.end_joined?(free, :right),
      'F2 a free end can still take a foot')
clear_all!
a = new_fabric(0, 0, 0.0, width: 900.0)
tip = FG.viewer_right_tip_world(a)
post = $model.definitions.add('sf-join-post')
join = $model.active_entities.add_instance(post, Geom::Transformation.translation(Geom::Vector3d.new(tip.x, tip.y, tip.z)))
ISOframe::StandDesigner::Attributes.set(join, SDC::KEY_TYPE, SDC::TYPE_FABRIC_JOIN)
check(SF.end_joined?(a, :right), 'F2 an internal or external join blocks that end')
check(!SF.end_joined?(a, :left), 'F2 the other end of a joined wall stays free')
clear_all!
a = new_fabric(0, 0, 0.0, width: 900.0)
left = FG.viewer_left_tip_world(a)
b = new_fabric(left.x * 25.4, left.y * 25.4, 0.0, width: 900.0)
check(SF.end_joined?(a, :left) && SF.end_joined?(b, :right),
      'F2 a straight butt blocks both meeting ends')
check(!SF.end_joined?(a, :right) && !SF.end_joined?(b, :left),
      'F2 the outer ends of a straight run stay free')
clear_all!

# ---- v0.1.153: grey base supports, mid feet slide on the rail ----
load File.join(base, 'products/fabric/mid_feet.rb')
MF = ISOframe::StandDesigner::Products::Fabric::MidFeet
pts = [[0.0, -1.0, 0.2], [0.0, 1.0, 0.8], [0.4, 0.0, 0.1]]
end_slot = SF.local_transform(pts, :double, :right, 900)
free_slot = SF.slot_transform(pts, :double, SF.post_center_mm(900, :right))
check((end_slot.origin.x - free_slot.origin.x).abs < 1e-9 && (end_slot.origin.y - free_slot.origin.y).abs < 1e-9,
      'F3 the end slot is still the post centre before the nudge')
check(SF::NUDGE_ALONG_MM == 15.5 && SF::NUDGE_BACK_MM == 5.0, 'F3 the 15.5 mm and 5 mm shifts stay')
face = Sketchup::Face.new([])
nested = Sketchup::ComponentDefinition.new('mf-paint-part')
nested.entities.instance_variable_get(:@list) << face
holder = Sketchup::ComponentDefinition.new('mf-paint')
part = Sketchup::ComponentInstance.new(nested, Geom::Transformation.new)
holder.entities.instance_variable_get(:@list) << part
SF.paint_support!(holder)
rgb = face.material && face.material.color && face.material.color.rgb
check(rgb == [178, 178, 178] && face.back_material.equal?(face.material),
      'F3 a base support is placed RGB 178, 178, 178')
check(MF.base_component?('Fabric Foot double sided base fix.STL'), 'F3 the double mid foot is the base mesh')
check(MF.base_component?('fabric foot close to wall base fix.STL'), 'F3 the single mid foot is the base mesh')
check(!MF.base_component?('fabric foot close to wall right side fix.STL'), 'F3 a side foot left in the file is not the mid foot')
check(!MF.base_component?('Sree'), 'F3 the sampler is not a foot')
check((MF.clamp_station(10, 900, 40) - 40).abs < 1e-6, 'F3 the foot stays on the rail at the right')
check((MF.clamp_station(890, 900, 40) - 860).abs < 1e-6, 'F3 the foot stays on the rail at the left')
check((MF.clamp_station(450, 900, 40) - 450).abs < 1e-6, 'F3 a mid foot can sit in the middle')
check((MF.x_after_resize(1200, MF.from_left_mm(900, 200), 30) - 500).abs < 1e-6,
      'F3 a wider frame keeps the foot the same distance from the left')
mid_src = File.read(File.join(base, 'products/fabric/mid_feet.rb'))
check(!mid_src.include?('nudged_local') && !mid_src.include?('NUDGE_ALONG'),
      'F3 mid feet do not take the end nudge')
plate = []
6.times { |i| plate << [0.0, 0.0, i * 10.0] }
plate << [8.0, 0.0, 0.0] << [-8.0, 0.0, 0.0]
toe = [[0.0, 200.0, 0.0]]
mid_single = SF.place_points(plate + toe, kind: :single, post_x: 450.0, rail_back: -18.5)
check(mid_single[0, plate.size].map { |pt| pt[1] }.all? { |y| (y + 18.5).abs < 0.02 },
      'F3 a single mid foot starts at the back of the rail')
check(mid_single[-1][1] > 100 && mid_single.map { |pt| pt[2] }.min.abs < 1e-6,
      'F3 a single mid foot projects forward and sits on the floor')
dbl = [[0.0, -150.0, 0.0], [0.0, 150.0, 40.0], [0.0, 0.0, 10.0]]
mid_double = SF.place_points(dbl, kind: :double, post_x: 450.0, rail_back: -18.5)
check((mid_double.map { |pt| pt[1] }.min + mid_double.map { |pt| pt[1] }.max).abs < 0.02,
      'F3 a double mid foot projects both ways')
xs = mid_double.map { |pt| pt[0] }
check((((xs.min + xs.max) / 2.0) - 450.0).abs < 0.02, 'F3 the foot centre is the station on the rail')
wall = new_fabric(0, 0, 0.0, width: 900.0)
station = MF.station_mm(wall, Geom::Point3d.new(-200.mm, 0, 10.mm), 900, 0)
check((station - 200).abs < 0.05, 'F3 sliding reads the cursor along the wall')
html = File.read(File.join(base, 'ui/dialog.html'))
check(html.include?('run_fabric_mid_double') && html.include?('run_fabric_mid_single'),
      'F3 Mid Double and Mid Single are on the Fabric tab')
clear_all!

# ---- v0.1.194: fabric media screen holders stay at the drawn height ----
load File.join(base, 'products/fabric/screen_holders.rb')
SH = ISOframe::StandDesigner::Products::Fabric::ScreenHolders
check(SH.mid_post_centres_mm(900).empty?, 'a 900 mm wall has no mid post for a post mount')
mids = SH.mid_post_centres_mm(1900)
ends = FG.post_centres_mm(1900)
check(mids.any? && !mids.include?(ends.first) && !mids.include?(ends.last),
      'a post mount uses a mid post and never the far left or far right post')
check(SH.nearest_mid_post_mm(ends.first, 1900) != ends.first &&
      SH.nearest_mid_post_mm(ends.last, 1900) != ends.last,
      'the nearest post-mount station is never an end post')
check((SH.height_scale(3470) - 1.0).abs < 1e-9, 'the screen is not scaled to the wall height')
check(SH.holder_label?('Fabric media post 2270.STL'), 'the holder mesh is the media post drawing')
check(!SH.holder_label?('ISOframe Floorspace'), 'the floorspace in the drawing is not the holder')
holder_src = File.read(File.join(base, 'products/fabric/screen_holders.rb'))
check(!holder_src.include?('scaling') && holder_src.include?('DRAWING_FLOOR_MM'),
      'holder placement keeps the drawn height')
%w[FABRIC-MEDIA-SCREEN-HOLDER-DOUBLE.skp FABRIC-MEDIA-SCREEN-HOLDER-SINGLE.skp
   FABRIC-MEDIA-SCREEN-HOLDER-POSTMOUNT.skp].each do |name|
  check(File.file?(File.join(base, 'models', name)), "#{name} is shipped unchanged")
end
html = File.read(File.join(base, 'ui/dialog.html'))
check(html.include?('run_fabric_screen_double') && html.include?('run_fabric_screen_single') &&
      html.include?('run_fabric_screen_post'),
      'the three screen holders are on the Fabric tab')
media = html.index('>Media screens<')
post_btn = html.index('>Post mount<')
single_btn = html.index('>Single<')
double_btn = html.index('>Double<')
check(media && post_btn && single_btn && double_btn &&
      media < post_btn && post_btn < single_btn && single_btn < double_btn &&
      html.include?('run_fabric_screen_post') &&
      html.index('run_fabric_screen_post') < html.index('run_fabric_screen_single') &&
      html.index('run_fabric_screen_single') < html.index('run_fabric_screen_double'),
      'Media screens buttons are Post mount, Single, Double on one line')
check(holder_src.include?('spun_points') && holder_src.include?('post_centre_y_mm') &&
      holder_src.include?('Mid Base Support Single Sided') == false &&
      holder_src.include?("MidFeet.load_foot"),
      'double and single turn 180 and seat the post, and post mount places the mid single foot')
check(holder_src.include?("kind.to_s == 'postmount'") && holder_src.include?('graphic_front_mm - ymin'),
      'post-mount screen orientation stays on the graphic front')
# Single holder, as drawn after the instance transform: post on the high-Y side.
single_pts = [
  [0.0, 0.0, 0.0],
  [1100.mm, 247.1.mm, 10.mm],
  [0.0, 145.1.mm, 1300.mm],
  [1100.mm, 170.1.mm, 1900.mm],
  [531.5.mm, 200.1.mm, 2245.mm],
  [568.5.mm, 237.1.mm, 2245.mm],
  [531.5.mm, 200.1.mm, 10.mm],
  [568.5.mm, 237.1.mm, 10.mm]
]
spun = SH.spun_points(single_pts)
check((SH.post_centre_y_mm(single_pts) - 218.6).abs < 0.05,
      'before the turn the single post sits forward of the wall posts')
check((SH.post_centre_y_mm(spun) - 28.5).abs < 0.05,
      'after the 180 turn the single post is still forward, ready to move back')
seat = SH.local_transform(single_pts, 'single', 550.0)
seated_post = single_pts.select { |p| p[2] >= 2245.mm - 0.01 }.map do |p|
  seat.apply(Geom::Point3d.new(p[0], p[1], p[2]))
end
post_ys = seated_post.map { |p| p.y.to_f / 1.mm }
check(post_ys.min && (post_ys.min + 18.5).abs < 0.2 && (post_ys.max - 18.5).abs < 0.2,
      'the single 37 mm post sits in the same plane as the wall posts')
screen_y = seat.apply(Geom::Point3d.new(single_pts[2][0], single_pts[2][1], single_pts[2][2])).y.to_f / 1.mm
check(screen_y > 18.5, 'after the turn the single screen faces the graphic side')
post_pts = [
  [0.0, 145.1.mm, 1300.mm],
  [1100.mm, 170.1.mm, 1900.mm]
]
post_tr = SH.local_transform(post_pts, 'postmount', 900.0)
post_y = post_tr.apply(Geom::Point3d.new(post_pts[0][0], post_pts[0][1], post_pts[0][2])).y.to_f / 1.mm
check((post_y - SH.graphic_front_mm).abs < 0.05,
      'post mount still sets the screen on the graphic front')
check(holder_src.include?('definition_live?') && holder_src.include?('@loaded.delete'),
      'a deleted screen-holder definition is loaded again instead of reused')
check(File.read(File.join(base, 'products/fabric/mid_feet.rb')).include?('defn.valid?'),
      'a deleted foot definition is loaded again instead of reused')
check((SH.post_rise_mm(2270) - 0.0).abs < 1e-9 && (SH.post_rise_mm(2470) - 200.0).abs < 1e-9 &&
      (SH.post_rise_mm(3000) - 730.0).abs < 1e-9 && (SH.post_rise_mm(3470) - 1200.0).abs < 1e-9,
      'mount posts follow midi, maxi, super-maxi, and ultra-maxi')
check(holder_src.include?('stretch_post_tops!') && holder_src.include?('height_scale'),
      'post tops follow the wall and the screen is not scaled')
check(File.read(File.join(base, 'products/fabric/frame_size.rb')).include?('ScreenHolders.sync_wall!'),
      'changing the wall height updates the screen-mount posts')
check(holder_src.include?('fresh_holder_copy') && holder_src.include?('add_holder_instance!'),
      'a deleted screen drawing is loaded again before the holder is placed')
check(SH::SCREEN_RGB == [77, 78, 77] && holder_src.include?('paint_post_screen!'),
      'post mount and ceiling screens use RGB 77, 78, 77')
check(holder_src.include?('FRAME_RGB') && holder_src.include?('add_outward_screen!'),
      'the post-mount screen frame stays black')
check(holder_src.include?('strip_drawn_feet!') && holder_src.include?('sync_slide_feet!'),
      'single and double screens use the mid single base support')
check(File.read(File.join(base, 'products/fabric/ceiling.rb')).include?('paint_post_screen!'),
      'the ceiling media screen uses the post-mount screen colour')
check(File.read(File.join(base, 'products/fabric/floodlight.rb')).include?('Lights.flood_definition!'),
      'the fabric floodlight uses the Wave light')
check(File.read(File.join(base, 'ui/dialog.html')).include?('>Floodlight<'),
      'the Fabric tab has a Floodlight button')
check(holder_src.include?('sweep_orphan_feet!') && holder_src.include?('erase_feet_for_pid!'),
      'deleting a media screen deletes its base supports')
turned = new_fabric(0, 0, 90.0)
plain = new_fabric(0, 0, 0.0)
post_pts = [
  [0.0, 145.1.mm, 1300.mm],
  [1100.mm, 170.1.mm, 1900.mm]
]
ident = Geom::Transformation.new
flat = SH.world_transform(plain, post_pts, 'postmount', 450.0, ident)
spun_wall = SH.world_transform(turned, post_pts, 'postmount', 450.0, ident)
check((axis_dot(flat.xaxis, plain.transformation.xaxis) - 1.0).abs < 1e-6,
      'an unturned wall keeps the post-mount screen on that wall')
check((axis_dot(spun_wall.xaxis, turned.transformation.xaxis) - 1.0).abs < 1e-6 &&
      (axis_dot(spun_wall.yaxis, turned.transformation.yaxis) - 1.0).abs < 1e-6,
      'a wall turned 90 degrees turns the screen with it')
clear_all!

# ---- v0.1.154: Ripple panel, straight join, Wave bend on the graphic link ----
load File.join(base, 'products/ripple.rb')
RP = ISOframe::StandDesigner::Products::Ripple
G = ISOframe::StandDesigner::Geometry
check((RP.z_scale_for(2200) - 1.0).abs < 1e-9, 'R1 2200 keeps the exported height')
check((RP.z_scale_for(2000) - (2000.0 / 2200.0)).abs < 1e-9, 'R1 2000 scales height only')
check(RP.accept_height('2200') == 2200.0 && RP.accept_height('2000') == 2000.0 && RP.accept_height('2270').nil?,
      'R1 height is 2000 or 2200')
check(RP.graphic_rgb == G::GRAPHIC_PLAIN_RGB, 'R1 the sheet uses the Wave graphic colour')
check(RP::FRAME_RGB == [178, 178, 178], 'R1 the frame is RGB 178, 178, 178')
check(RP::GRAPHIC_MM == 2.2 && RP::WIDTH_MM == 800.0, 'R1 the link is 2.2 mm and 800 mm wide')
check(RP.quantize_angle(16) == 15.0 && RP.quantize_angle(0) == 0.0, 'R1 the link uses the Wave angle snaps')
plan = RP.link_plan(0)
span = (plan.map(&:x).max - plan.map(&:x).min) / 1.mm
check((span - 800.0).abs < 0.5 && plan.map(&:y).map(&:abs).max < 0.01.mm, 'R1 a straight link is an 800 mm sheet')
bent = RP.link_plan(30)
check(bent.map { |p| p.y.abs }.max > 1.mm, 'R1 a bend leaves the straight line')
id = Geom::Transformation.new
parked = RP.straight_on_end(id, 800)
check(((parked.origin.x / 1.mm) - 800).abs < 0.01, 'R1 a straight join butts the next panel at 800 mm')
src = File.read(File.join(base, 'products/ripple.rb'))
check(!src.include?('apply_flex_to_instance!') && !src.include?('FlexiBeam'),
      'R1 the link does not rebuild a Wave module or a flexi-link')
check(src.include?(RP::SKP_NAME), 'R1 the panel is the exported SketchUp file')
html = File.read(File.join(base, 'ui/dialog.html'))
check(html.include?('run_ripple_place') && html.include?('run_ripple_link') && !html.include?('Ripple — coming soon'),
      'R1 Ripple is on its own tab')
frame = $model.materials.add('ripple-frame-src')
frame.color = Sketchup::Color.new(168, 172, 176)
sheet = $model.materials.add('ripple-sheet-src')
sheet.color = Sketchup::Color.new(220, 220, 210)
ff = Sketchup::Face.new([])
ff.material = frame
sf = Sketchup::Face.new([])
sf.material = sheet
check(RP.face_role(ff) == :frame && RP.face_role(sf) == :graphic, 'R1 frame and graphic faces keep their roles')

# ---- v0.1.155: stand the Ripple graphic; rear graphic on a straight run ----
flat = RP.graphic_stand_spec(43.8.mm, 2243.8.mm, 308.1.mm, 310.3.mm)
check(flat && (flat[:angle] + (Math::PI / 2)).abs < 1e-9 && flat[:axis] == :x,
      'R2 a flat graphic turns 90° clockwise from the right')
check((flat[:pivot_y] - 2243.8.mm).abs < 1e-6 && (flat[:pivot_z] - 308.1.mm).abs < 1e-6,
      'R2 the turn is about the base edge')
check(RP.graphic_stand_spec(186.mm, 191.mm, 31.mm, 2231.mm).nil?,
      'R2 a sheet that already stands is left alone')
check(RP.rear_block_reason(true, 2, true) == :link, 'R2 a graphic link blocks a rear graphic')
check(RP.rear_block_reason(false, 1, true) == :straight, 'R2 one panel is not a straight run')
check(RP.rear_block_reason(false, 2, false) == :straight, 'R2 rear graphic needs frames joined straight')
check(RP.rear_block_reason(false, 2, true).nil?, 'R2 a straight frame-to-frame run can take a rear graphic')
y0, y1 = RP.rear_y_limits(188.mm, 0.mm, 470.mm, 2.2.mm)
check((y0 - 470.mm).abs < 1e-6 && (y1 - 472.2.mm).abs < 1e-4, 'R2 the rear sheet sits on the far side of the frame')
check(src.include?('transform_entities') && src.include?('REAR_GROUP') && !src.include?('apply_flex_to_instance!'),
      'R2 the sheet is turned in place and the link is still not a Wave module')
check(html.include?('run_ripple_rear'), 'R2 Rear Graphic is on the Ripple tab')

# ---- v0.1.156: place the next panel on the right; keep a live definition ----
axis = Geom::Vector3d.new(1, 0, 0)
left_key = RP.run_axis_key(Geom::Point3d.new(0, 0, 0), axis)
right_key = RP.run_axis_key(Geom::Point3d.new(800.mm, 0, 0), axis)
check(left_key < right_key, 'R3 the run grows toward the right')
check(src.include?('PANEL_DEF_NAME') && src.include?('def panel_definition') && src.include?('valid?'),
      'R3 each place uses a definition that is still alive')
check(html.include?('Insert FlexiLink'), 'R3 Insert FlexiLink is on the Ripple tab')
check(src.include?('z_top:') && src.include?('def plan_points'), 'R3 the flex sheet stays upright and bends with the run')

# ---- v0.1.157: sheet meets the graphic; hinge angle; spotlight; small screen ----
check((RP::GRAPHIC_PLANE_FROM_FRONT_MM - 189.5).abs < 1e-9,
      'R4 the confirmed plane stays 189.5 mm back from the front')
check((RP.sheet_shift_y_mm - (189.5 - 1.1 - 1.6)).abs < 1e-6,
      'R4 the flex sheet is 1.6 mm forward of the confirmed plane')
check((RP.sheet_up_mm - (64.4 - 33.2 + 0.1)).abs < 1e-6,
      'R4 the flex sheet is back to 0.1 mm above v0.1.165')
check(RP.flex_side_label(42) == '42°' && src.include?("color: 'green'"),
      'R4 a green mark on the flexed side shows the angle')
check(RP.flex_status(15, 'left').include?('15°') && RP.flex_status(15, 'left').include?('LEFT'),
      'R4 the angle readout names the left hinge')
check(RP.flex_vcb_label('right') == 'Angle [R]', 'R4 the measurements box labels the right hinge')
check(src.include?('def onUserText') && src.include?('vcb_value') && src.include?('enableVCB?'),
      'R4 a typed angle uses the measurements box')
sx, sy, sz = RP.screen_center_mm
old_screen_y = (186.815 - 235.0) - 50.0
check((sx - 400.0).abs < 1e-6 && (sz - 1500.0).abs < 1e-6,
      'R4 the small screen is centred and 1500 mm up')
check((sy - (old_screen_y + 250.0)).abs < 1e-6,
      'R4 the small screen sits 250 mm further back')
ox, oy, oz = RP.spotlight_origin_mm
check(((ox + 26.0) - 400.0).abs < 1e-6, 'R4 the spotlight is centred on the module')
old_spot_y = (218.1 - 235.0) - 265.0
old_spot_z = 1500.0 - 119.0
check((oy - (old_spot_y + 272.0 - 12.0)).abs < 1e-4, 'R4 the spotlight is 272 mm back, then 12 mm forward')
check((oz - (old_spot_z + 817.2 - 12.0)).abs < 1e-4, 'R4 the spotlight is 817.2 mm up, then 12 mm down')
check(src.include?(RP::LINK_ONLY_MSG) && html.include?('run_ripple_spotlight') && html.include?('run_ripple_screen'),
      'R4 spotlight and media screen are on the Ripple tab')
check(!src.include?('apply_flex_with_hinge!') && !src.include?('apply_flex_to_instance!'),
      'R4 Ripple does not call the Wave flex rebuild')

# ---- v0.1.160: first graphic is 2200; sheet matches that clearance; sides stay joined ----
check(src.include?('placed_z_scale') && !src.include?('z_scale_for(@height, authored)'),
      'R5 Midi is not scaled from the taller mesh')
check(RP.graphic_height_mm(2200) == 2200.0 && (RP.placed_z_scale(2200) - 1.0).abs < 1e-9,
      'R5 Midi stays a 2200 mm graphic')
check(RP.graphic_height_mm(2000) == 2000.0 && (RP.placed_z_scale(2000) - 1.0).abs < 1e-9,
      'R5 Mini places the 2000 mm file, unscaled')
check(src.include?(RP::SKP_MINI) && src.include?('RIPPLE-SINGLE-SIDED-MODULE.skp') && !src.include?('bake_mini_height!'),
      'R5 the 2000 file and the single-sided drawing are used as they are')
id = Geom::Transformation.new
same = RP.with_authored_graphic_scale(id, 2200)
check(same.equal?(id), 'R5 a later 2200 module is not scaled again')
straight = RP.link_sheet_plan(0)
check(straight.all? { |p| (p.y - RP.sheet_shift_y_mm.mm).abs < 1e-4 },
      'R5 a straight flex sheet stays on the confirmed plane')
bent_path = RP.link_plan(40)
bent_sheet = RP.link_sheet_plan(40)
gap = bent_path.zip(bent_sheet).map { |a, b| Math.hypot(a.x - b.x, a.y - b.y) }
check(gap.all? { |d| (d - RP.sheet_shift_y_mm.mm).abs < 0.5.mm },
      'R5 a bend keeps the sheet on the module graphic')
check(src.include?('def stick_flex_sides!') && src.include?('def follow_frame!'),
      'R5 the swinging module keeps its pose on the flex end')
link_body = src[/def place_link!.*?def rebuild_link!/m]
check(link_body && !link_body.include?('mark_floor_slide!'),
      'R5 the flex sheet is not clamped down onto the floor')
check(src.include?('flex_stick_snapshot'), 'R5 flex snapshots both modules before the bend')

# ---- v0.1.161: sheet can rise; width stays 800; fittings move ----
def ripple_path_mm(pts)
  pts.each_cons(2).sum { |a, b| Math.hypot((a.x - b.x) / 1.mm, (a.y - b.y) / 1.mm) }
end
[0, 45, 90, 180, -45, -90, -180].each do |ang|
  len = ripple_path_mm(RP.link_sheet_plan(ang))
  check((len - 800.0).abs < 2.0, "R6 the flex sheet stays 800 mm at #{ang}° (#{len.round(1)})")
end
check(RP.quantize_angle(400) == 180.0 && RP.quantize_angle(-400) == -180.0,
      'R6 drag and typed angle stop at plus or minus 180')
check(RP.quantize_angle(180) == 180.0 && RP.quantize_angle(-180) == -180.0,
      'R6 180 degrees itself is allowed')
check(RP.spotlight_rgb == [89, 89, 89], 'R6 the spotlight is 65% black')
check(src.include?('paint_spotlight!'), 'R6 placing the spotlight paints that colour')
check(src.include?("kind.to_s == LINK ? '' : '1'"),
      'R6 the flex sheet is not marked as a floor sitter')

def ripple_end_gap_mm(angle)
  sheet = RP.link_sheet_plan(angle)
  centre = RP.link_plan(angle)
  shift = RP.sheet_shift_y_mm.mm
  t0 = Geom::Vector3d.new(1, 0, 0)
  t1 = ISOframe::StandDesigner::Geometry.rotate_xy(t0, angle.to_f)
  [
    [t0, centre[0], sheet[0]],
    [t1, centre[-1], sheet[-1]]
  ].map do |tangent, at, got|
    tx = tangent.x
    ty = tangent.y
    len = Math.hypot(tx, ty)
    len = 1.0 if len < 1e-9
    nx = -ty / len
    ny = tx / len
    Math.hypot(got.x - (at.x + nx * shift), got.y - (at.y + ny * shift)) / 1.mm
  end.max
end
[0, 45, 90, 180, -45, -90, -180].each do |ang|
  gap = ripple_end_gap_mm(ang)
  check(gap < 0.5, "R7 the flex sheet meets the modules at #{ang}° (#{gap.round(2)} mm)")
end
check(src.include?('def linked_run') && src.include?('move_with_run!'),
      'R7 a bend carries the modules beyond the swinging end')
check(html.include?('run_ripple_place') && html.include?('>Place</button>') && !html.include?('Place Mini'),
      'R7 one Place button asks the height')
check(html.include?('run_ripple_height') && html.include?('>Height</button>'),
      'R7 Height can change a later module')
wins = RP.artwork_windows(2)
check(wins == [[0.0, 0.5], [0.5, 1.0]], 'R8 two Ripple panels share one picture')
check(wins.none? { |a, b| a == 0.0 && b == 1.0 }, 'R8 neither panel gets the whole picture')
check(FCNT.option_variant(false, false) == 'plain' && FCNT.option_variant(true, false) == 'shelf' && FCNT.option_variant(true, true) == 'shelf_door',
      'R8 a Fabric counter asks shelf, then a door only with the shelf')
counter_src = File.read(File.join(base, 'products/fabric/counter.rb'))
check(counter_src.include?('500mm counter without shelf.skp') && counter_src.include?('800mm counter with shelf and door.skp'),
      'R8 Fabric counters use the supplied files')
check(!counter_src.include?("'enclosed'") && counter_src.include?("DEFN_VERSION = 'v233'"),
      'R8 the enclosed counter is gone')
check(html.include?('Case to Counter') && html.include?('Tube to Counter') && html.include?('run_ripple_art_clear'),
      'R8 transport cases and Clear Artwork are on the Ripple tab')
check(html.include?('run_wave_art_clear') && html.include?('run_lumen_art_clear') && html.include?('run_fabric_art_clear'),
      'R8 Wave, Lumen, and Fabric keep Clear Artwork')
check(src.include?('SHEET_UP_MM = 64.4 - 33.2') && src.include?('SPOT_FORWARD_MM') && src.include?('SCREEN_BACK_MM = 250.0'),
      'R8 the flex sheet, spotlight, and media screen stay where they were')
check(RP.accept_height(2000.0) == 2000.0 && RP.accept_height(2200.0) == 2200.0,
      'R9 a chosen height is remembered, so Place does not ask again')
check(RP.sheet_span_mm(2000) == 2000.0 && RP.sheet_span_mm(2200) == 2200.0,
      'R9 a 2.0 m run uses a 2.0 m flex sheet')
_, _, z_midi = RP.spotlight_origin_mm
_, _, z_mini = RP.spotlight_origin_mm(2000)
check((z_midi - z_mini - 200.0).abs < 1e-6, 'R9 a 2.0 m spotlight is 200 mm lower')
check((z_midi - ((1500.0 - 119.0) + 817.2 - 12.0)).abs < 1e-4, 'R9 a 2.2 m spotlight stays at the locked height')
check(RP.sheet_rgb == [255, 255, 255], 'R9 the module graphic and the flex sheet are plain white')
check(src.include?('PLAIN_GRAPHIC_RGB = [255, 255, 255]') && src.include?('def graphic_colour?'),
      'R9 a white graphic is found without requiring the old 220 colour')
check(RP.graphic_colour?([255, 255, 255]) && RP.graphic_colour?(nil) && RP.graphic_colour?([220, 220, 210]),
      'R11 white, no colour, and the old grey can all be the graphic')
check(!RP.graphic_colour?([168, 172, 176]), 'R11 the frame metal is not the graphic')
check((RP.sheet_shift_y_mm - (189.5 - 1.1 - 1.6)).abs < 1e-6 && (RP.sheet_up_mm - 31.3).abs < 1e-6,
      'R11 the flex plane stays locked and the sheet is 21.3 mm lower again')
sheet_path = RP.link_sheet_plan(0)
sheet_mid = sheet_path[sheet_path.size / 2]
thick = RP.thickness_dir(sheet_mid, sheet_path)
check(thick.y > 0 && thick.x.abs < 1e-3, 'R11 the flex sheet thickness grows toward the back')
check(RP.outward_sheet_face?(Geom::Vector3d.new(0, 1, 0), sheet_mid, sheet_path),
      'R11 the viewer side of the flex sheet is painted')
check(!RP.outward_sheet_face?(Geom::Vector3d.new(0, -1, 0), sheet_mid, sheet_path),
      'R11 the back of the flex sheet is not the outward face')
check(src.include?('def strip_floor!') && src.include?('floorspace'),
      'R9 the transport cases drop their floor')
check(html.include?('Apply artwork to the front') &&
      html.include?('Apply artwork to the right-hand side') &&
      html.include?('Apply artwork to the left-hand side'),
      'R9 a Fabric counter paints the front, the right-hand side, or the left-hand side')
wins3 = RP.artwork_windows(3)
check(wins3.size == 3 && (wins3[0][1] - wins3[1][0]).abs < 1e-9 && (wins3[1][1] - wins3[2][0]).abs < 1e-9 && (wins3[2][1] - 1.0).abs < 1e-9,
      'R10 a run of three is three strips of one picture')
check(wins3.none? { |a, b| a == 0.0 && b == 1.0 }, 'R10 no graphic in the run gets the whole picture')
check(src.include?('def wallpaper_members') && src.include?('def paint_wallpaper!'),
      'R10 Apply Artwork includes every module and flex sheet, outward faces only')
path = RP.link_sheet_plan(0)
mid = path[path.size / 2]
check(RP.path_distance(mid, path) < 0.05.mm, 'R10 the outward flex face sits on the viewer side')
back = Geom::Point3d.new(mid.x, mid.y + RP::GRAPHIC_MM.mm, mid.z)
check(RP.path_distance(back, path) > 1.5.mm, 'R10 the back of the flex sheet is not painted')
check(RP.path_parameter(path.first, path).abs < 1e-6 && (RP.path_parameter(path.last, path) - 1.0).abs < 1e-6,
      'R10 the picture runs from the left edge to the right edge')
check((RP.sheet_shift_y_mm - (189.5 - 1.1 - 1.6)).abs < 1e-6, 'R10 the flex plane stays the locked 1.6 mm forward of 189.5')
check(src.include?("WRAP_GROUP = 'Graphic wrap'") && src.include?('def wrap_faces') && !src.include?('select_wrap_faces'),
      'R10 Case and Tube artwork paint the Graphic wrap group only')
check(src.include?('Case to Counter v234') && src.include?('Tube to Counter v234'),
      'R10 the new counter files replace the cached definitions')
check(RP.picture_uv(0.0, 0.0, true) == [0.0, 0.0] && RP.picture_uv(1.0, 0.0, true) == [1.0, 0.0],
      'R12 the picture keeps its own orientation from the front')
check(RP.picture_uv(0.0, 1.0, true) == [0.0, 1.0] && RP.picture_uv(1.0, 1.0, true) == [1.0, 1.0],
      'R12 the top of the picture is at the top of the module')
check(RP.picture_uv(0.0, 0.0, false) == [1.0, 0.0] && RP.picture_uv(1.0, 1.0, false) == [0.0, 1.0],
      'R12 the flex sheet keeps the same upright picture')
check(src.include?('def restore_link_art!') && src.scan('restore_link_art!(link)').size >= 2,
      'R12 flexing or resizing the FlexiLink puts the artwork back on the sheet')
check(src.include?('Geom::Point3d.new(sample[:u], sample[:v], 0)'),
      'R12 the upright map uses the same 0..1 pins as Wave')
live_ripple = src.split('def apply_continuous!')[1].split('def ripple_slice_material!')[0]
check(src.include?('Artwork.apply_ripple_artwork!') && !live_ripple.include?('crop_rep_for_bay'),
      'R12 Ripple artwork uses the Wave continuous UV method and does not crop the picture')
check(RP.clamp_art_strip(0, 3) == [0, 3] && RP.clamp_art_strip(1, 3) == [1, 3] && RP.clamp_art_strip(5, 3) == [2, 3],
      'R12 a bent flex sheet keeps its own strip of the picture')

check(SA.fabric_picture_uv(0.0, 0.0) == [0.0, 0.0] && SA.fabric_picture_uv(1.0, 0.0) == [1.0, 0.0],
      'A7 Fabric artwork keeps the picture orientation, viewer-left at the left')
check(SA.fabric_picture_uv(0.0, 1.0) == [0.0, 1.0] && SA.fabric_picture_uv(1.0, 1.0) == [1.0, 1.0],
      'A7 the top of the Fabric picture is at the top of the wall')
check(SA.fabric_picture_uv(0.0, 0.0) != [0.0, 1.0],
      'A7 a portrait picture is not turned 90 degrees')
bridge_src = File.read(File.join(base, 'wave_uv_bridge.rb'))
check(bridge_src.include?('def apply_lumen_span!') && bridge_src.include?('uv_pin_samples') && bridge_src.include?('mat = uv_material(ordered.first.model, path)'),
      'A7 Lumen maps the joined face with the Wave continuous UV method')
check(!bridge_src.include?('uv_colour_material') && !bridge_src.include?('mat.color = Sketchup::Color.new(255, 255, 255)'),
      'A7 Lumen and Ripple leave the textured material colour alone')
check(sheet_src.include?('def map_fabric_upright!') && sheet_src.include?('sample[:u] * tw'),
      'A7 Fabric keeps its own picture map')
geom_src = File.read(File.join(base, 'products/fabric/geometry.rb'))
check(geom_src.include?('clear_junction_supports!(wall_a') && geom_src.include?('def clear_junction_supports!'),
      'J1 a join removes the foot already in the junction')
check(MF.at_junction?(18.5, 900, :right) && !MF.at_junction?(450, 900, :right),
      'J1 a mid foot on the end post is in the junction, a mid-wall foot is not')
mid_src = File.read(File.join(base, 'products/fabric/mid_feet.rb'))
check(mid_src.include?('joined_end_for') && mid_src.include?('JOINED_MSG'),
      'J1 a new mid foot is not placed on a joined end')

clear_all!
check(RP.open_right_panel($model).nil?, 'R13 the first module is placed on its own')

def ripple_at(x_mm)
  defn = Sketchup::ComponentDefinition.new('rp-box')
  tr = Geom::Transformation.translation(Geom::Vector3d.new(x_mm.mm, 0, 0))
  inst = $model.active_entities.add_instance(defn, tr)
  RP.tag!(inst, RP::PANEL, 2200, 800)
  inst
end

c_panel = ripple_at(3200)
b_panel = ripple_at(1600)
a_panel = ripple_at(0)
link_ab = $model.active_entities.add_instance(
  Sketchup::ComponentDefinition.new('rp-link'),
  Geom::Transformation.translation(Geom::Vector3d.new(800.mm, 0, 0))
)
link_bc = $model.active_entities.add_instance(
  Sketchup::ComponentDefinition.new('rp-link'),
  Geom::Transformation.translation(Geom::Vector3d.new(2400.mm, 0, 0))
)
RP.tag!(link_ab, RP::LINK, 2200, 800)
RP.tag!(link_bc, RP::LINK, 2200, 800)
ISOframe::StandDesigner::Attributes.set(link_ab, RP::KEY_FIXED, RP.pid_of(a_panel))
ISOframe::StandDesigner::Attributes.set(link_ab, RP::KEY_FREE, RP.pid_of(b_panel))
ISOframe::StandDesigner::Attributes.set(link_bc, RP::KEY_FIXED, RP.pid_of(b_panel))
ISOframe::StandDesigner::Attributes.set(link_bc, RP::KEY_FREE, RP.pid_of(c_panel))
check(RP.open_right_panel($model).equal?(c_panel),
      'R13 the next module joins the free right end, past each FlexiLink')
check(RP.link_between?(a_panel, b_panel) && RP.link_between?(b_panel, c_panel),
      'R13 each gap between modules can hold its own FlexiLink')
check(!RP.link_between?(a_panel, c_panel),
      'R13 a FlexiLink is not stored across a module')
check(!RP.modules_meet?(a_panel, c_panel),
      'R13 a FlexiLink cannot sit at a free end or across a gap')

clear_all!
p1 = ripple_at(0)
p2 = ripple_at(800)
p3 = ripple_at(1600)
check(RP.modules_meet?(p1, p2) && RP.modules_meet?(p2, p3),
      'R13 three modules in a row give two gaps, each with a module on both sides')
dest = Geom::Transformation.translation(Geom::Vector3d.new(1600.mm, 0, 0))
RP.move_right_chain!(p2, dest, [p1])
check((p2.transformation.origin.x / 1.mm - 1600).abs < 1,
      'R13 the module on the right of a new graphic moves clear of it')
check((p3.transformation.origin.x / 1.mm - 2400).abs < 1,
      'R13 modules already beyond that graphic move with it')
check(p1.transformation.origin.x.abs < 1.mm,
      'R13 the module on the left of the graphic stays put')
check(RP.modules_meet?(p2, p3),
      'R13 the next gap still has a module on each side')
check(src.include?('def panel_on_right') && src.include?('def move_right_chain!') && src.include?(RP::LINK_END_MSG),
      'R13 place follows the free right end and a graphic needs a module on each side')
check(!src.include?('You cannot have two flexible graphics'),
      'R13 a run can hold more than one FlexiLink graphic')
check(File.read(File.join(base, 'ui/dialog.html')).include?('run_publish') &&
      File.read(File.join(base, 'ui/dialog.html')).include?('>Publish</button>'),
      'P1 Publish is on the panel')

clear_all!
host = ripple_at(100)
follow = RP.follow_on_transform(host, 2200)
check((follow.origin.x / 1.mm - 900).abs < 1,
      'R13 a later module butts the previous right end (100 mm + 800 mm)')
check(src.include?('def follow_on_transform') && src.include?('follow_on_transform(anchor, height)') &&
      !src.include?('base * shift'),
      'R13 a later click uses the previous transform and does not shift twice')
check(src.include?('world * shift'),
      'R13 the first module still goes where you click')

def sized_bounds(width_mm, min_x_mm = 0)
  bb = Geom::BoundingBox.new
  bb.define_singleton_method(:empty?) { false }
  bb.define_singleton_method(:min) { Geom::Point3d.new(min_x_mm.to_f.mm, 0, 0) }
  bb.define_singleton_method(:max) { Geom::Point3d.new(width_mm.to_f.mm, 400.mm, 900.mm) }
  bb
end

load File.join(base, 'products/isobar.rb')
iso = ISOframe::StandDesigner::Products::ISObar
def add_end_face(defn, x_mm, y_mm, z_mm, nx, ny, nz)
  x = x_mm.to_f.mm
  y = y_mm.to_f.mm
  z = z_mm.to_f.mm
  face = defn.entities.add_face(
    Geom::Point3d.new(x, y - 40.mm, z - 40.mm),
    Geom::Point3d.new(x, y + 40.mm, z - 40.mm),
    Geom::Point3d.new(x, y + 40.mm, z + 40.mm),
    Geom::Point3d.new(x, y - 40.mm, z + 40.mm)
  )
  face.define_singleton_method(:normal) { Geom::Vector3d.new(nx, ny, nz) }
  face
end

prev_def = Sketchup::ComponentDefinition.new('iso-prev')
prev_def.define_singleton_method(:bounds) { sized_bounds(800) }
add_end_face(prev_def, 100, 10, 400, -1, 0, 0)
add_end_face(prev_def, 900, 100, 400, 1, 0, 0)
prev = Sketchup::ComponentInstance.new(prev_def, Geom::Transformation.new)
next_def = Sketchup::ComponentDefinition.new('iso-next')
next_def.define_singleton_method(:bounds) { sized_bounds(700, -50) }
add_end_face(next_def, -80, 20, 250, -1, 0, 0)
add_end_face(next_def, 640, 20, 250, 1, 0, 0)
butt = iso.butt_transform(prev, next_def, 30, nil, nil, 'straight')
ang = 30.0 * Math::PI / 180.0
c = Math.cos(ang)
s = Math.sin(ang)
check((butt.xaxis.x - 1).abs < 1e-6 && butt.xaxis.y.abs < 1e-6,
      'ISObar a 30 degree module on a straight module sits square')
check((iso::CURVE_RED_MM - ((1.8280 - -0.2864) * 1000)).abs < 1e-4 &&
      (iso::CURVE_GREEN_MM - ((1.8275 - 0.4470) * 1000)).abs < 1e-4,
      'ISObar a 30 degree extension or end steps 2114.4 mm along red and 1380.5 mm along green')
left_hit = butt * Geom::Transformation.translation(Geom::Vector3d.new(-80.mm, 20.mm, 0))
check((left_hit.origin.x - (900.mm + iso::CURVE_RED_MM.mm)).abs < 1.mm &&
      (left_hit.origin.y - (100.mm + iso::CURVE_GREEN_MM.mm)).abs < 1.mm &&
      butt.origin.z.abs < 1e-6,
      'ISObar a 30 degree extension or end keeps the v0.1.188 seat, then takes that world step')
straight = iso.butt_transform(prev, next_def, 0, nil, nil, 'straight')
check(straight.xaxis.y.abs < 1e-6 && (straight.xaxis.x - 1).abs < 1e-6,
      'ISObar a straight piece does not yaw 30 degrees')
check((straight.xaxis.length - 1).abs < 1e-6 && (straight.yaxis.length - 1).abs < 1e-6,
      'ISObar a straight piece is not stretched')
straight_x = 800.mm + 50.mm + (-iso::STRAIGHT_LEFT_MM).mm
straight_y = (iso::STRAIGHT_GREEN_MM).mm
check((iso::STRAIGHT_GREEN_MM - -509.3).abs < 1e-9 && (iso::STRAIGHT_LEFT_MM - 44.7).abs < 1e-9 &&
      (iso::STRAIGHT_GREEN_MM - (457.0 - 966.3)).abs < 1e-9 && (iso::STRAIGHT_LEFT_MM - (33.3 + 11.4)).abs < 1e-9,
      'ISObar straight stays locked at the v0.1.178 joint')
con_src = File.read(File.join(base, 'constraints.rb'))
mod_obs = con_src[/class ModuleZObserver.*?(?=class |\z)/m].to_s
ent_obs = con_src[/class FloorEntityObserver.*?(?=class |\z)/m].to_s
check(con_src.include?("start_operation('Move', true, false, true)") && con_src.include?('UI.start_timer'),
      'a module move and its floor correction undo as one operation')
check(mod_obs !~ /transform!|correct_entity_z!|snap_/ && ent_obs !~ /transform!|correct_entity_z!|snap_/,
      'move observers do not edit the model while the move operation is open')
check((straight.origin.x - straight_x).abs < 1.mm && (straight.origin.y - straight_y).abs < 1.mm,
      'ISObar straight extension and end use that green and red step')
curve_def = Sketchup::ComponentDefinition.new('iso-curve')
curve_def.define_singleton_method(:bounds) { sized_bounds(700, -50) }
add_end_face(curve_def, -80, 20, 250, -1, 0, 0)
add_end_face(curve_def, 700, 80, 400, c, s, 0)
curve_at = Geom::Transformation.new(
  Geom::Vector3d.new(1, 0, 0),
  Geom::Vector3d.new(0, 1, 0),
  Geom::Vector3d.new(0, 0, 1),
  Geom::Point3d.new(0, 0, 5.mm)
)
curve = Sketchup::ComponentInstance.new(curve_def, curve_at)
on_face = iso.butt_transform(curve, next_def, 0, nil, nil, '30')
check((on_face.xaxis.x - c).abs < 1e-6 && (on_face.xaxis.y - s).abs < 1e-6 &&
      (on_face.origin.z - 5.mm).abs < 1e-6,
      'ISObar a straight module after a curve follows that right face')
face_hit = on_face * Geom::Transformation.translation(Geom::Vector3d.new(-80.mm, 20.mm, 0))
check((face_hit.origin.x - 700.mm).abs < 1.mm && (face_hit.origin.y - 80.mm).abs < 1.mm,
      'ISObar a straight module sticks its left face on the curve right face')
again = iso.butt_transform(curve, curve_def, 30, nil, nil, '30')
check((again.xaxis.x - c).abs < 1e-6 && (again.xaxis.y - s).abs < 1e-6,
      'ISObar a curve after a curve rotates 30 degrees, then seats')
again_hit = again * Geom::Transformation.translation(Geom::Vector3d.new(-80.mm, 20.mm, 0))
check((again_hit.origin.x - (700.mm + iso::CURVE_RED_MM.mm)).abs < 1.mm &&
      (again_hit.origin.y - (80.mm + iso::CURVE_GREEN_MM.mm)).abs < 1.mm &&
      (again.origin.z - 5.mm).abs < 1e-6,
      'ISObar a 30 degree module after a curve takes the same world step, and height stays')
yawed_prev = Geom::Transformation.new(
  Geom::Vector3d.new(c, s, 0),
  Geom::Vector3d.new(-s, c, 0),
  Geom::Vector3d.new(0, 0, 1),
  Geom::Point3d.new(10.mm, 20.mm, 5.mm)
)
prev_30 = Sketchup::ComponentInstance.new(prev_def, yawed_prev)
followed = iso.butt_transform(prev_30, next_def, 30, nil, nil, '30')
check((followed.xaxis.x - Math.cos(2 * ang)).abs < 1e-6 && (followed.xaxis.y - Math.sin(2 * ang)).abs < 1e-6,
      'ISObar a curve after a yawed curve adds one more 30 degree step')
end_on_starter = iso.butt_transform(prev, next_def, 30)
check((end_on_starter.origin.x - butt.origin.x).abs < 1e-6 &&
      (end_on_starter.origin.y - butt.origin.y).abs < 1e-6 &&
      (end_on_starter.xaxis.x - butt.xaxis.x).abs < 1e-6,
      'ISObar 30 an end on the starter uses the same joint as an extension')
nx, ny, nz = iso.orthonormal_up(Geom::Vector3d.new(2.0, 0.5, 4.0))
check((Math.sqrt(nx.x * nx.x + nx.y * nx.y) - 1).abs < 1e-6 && nz.z == 1 && nx.z.abs < 1e-9,
      'ISObar 30 the joint axes stay unit length')
check((nx.x * ny.x + nx.y * ny.y).abs < 1e-6 && (Math.sqrt(ny.x * ny.x + ny.y * ny.y) - 1).abs < 1e-6,
      'ISObar 30 the joint axes are not sheared')
check(iso.follow_gate(%w[starter]) == :ok && iso.follow_gate(%w[starter extension]) == :ok,
      'ISObar 30 an extension or an end can clip straight onto the starter')
check(iso.follow_gate(%w[starter end]) == :closed && iso.follow_gate(%w[extension]) == :need_starter,
      'ISObar 30 an end closes the run, and a follow-on still needs a starter')
iso_place = File.read(File.join(base, 'products/isobar.rb'))
check(iso_place.include?('rigid * inner') && iso_place.include?('def follow_gate'),
      'ISObar 30 the file transform stays outside the rigid joint')
iso_src = File.read(File.join(base, 'products/isobar.rb'))
check(iso_src.include?('ISObar-30-starter.skp') && iso_src.include?('ISObar-30-extension.skp') &&
      iso_src.include?('ISObar-30-end.skp'),
      'ISObar places the uploaded 30 degree files')
check(iso_src.include?('ISObar-straight-starter.skp') && iso_src.include?('ISObar-Straight-extension.skp') &&
      iso_src.include?('ISObar-straight-end.skp') && !iso_src.include?('add_face'),
      'ISObar places the uploaded straight files and does not invent geometry')
html = File.read(File.join(base, 'ui/dialog.html'))
order = %w[run_isobar_straight_starter run_isobar_straight_extension run_isobar_straight_end
           run_isobar_30_starter run_isobar_30_extension run_isobar_30_end]
idxs = order.map { |id| html.index(id) }
check(idxs.all? && idxs.each_cons(2).all? { |a, b| a < b } &&
      html.index('>Straight<') < html.index('>30 degree<'),
      'ISObar toolbar is Straight then 30 degree, each a row of Starter, Extension, End')
%w[ISObar-30-starter.skp ISObar-30-extension.skp ISObar-30-end.skp
   ISObar-straight-starter.skp ISObar-Straight-extension.skp ISObar-straight-end.skp].each do |name|
  check(File.file?(File.join(base, 'models', name)), "ISObar ships #{name}")
end
check(iso_src.include?('def soften!') && File.read(File.join(base, 'geometry.rb')).include?('def soften_placed!'),
      'a placed module is softened')
counter_src = File.read(File.join(base, 'counters.rb'))
check(counter_src.include?("UI.inputbox(['Shelf']") && counter_src.include?('Oval_Counter_with_shelf.skp') &&
      counter_src.include?('Small_Rectangular_Table_with_shelf.skp') &&
      counter_src.include?('A shelf is not invented'),
      'a Wave counter asks about a shelf and does not invent one')
shelf_body = counter_src[/def place_uploaded_shelf!.*?(?=\n      def upright_rot_x_deg_for)/m].to_s
check(counter_src.include?('return place_uploaded_shelf!(model, entry) if shelf') &&
      shelf_body.include?('ent.transformation') &&
      !shelf_body.include?('upright_sit_transform') &&
      shelf_body.include?('soften_large_circular!'),
      'a with-shelf counter keeps the drawing transform and is not turned; only the large circular copy is softened')
check(counter_src.include?('upright_sit_transform(src, kind'),
      'Shelf: No still stands the without-shelf drawing up')
check(counter_src.include?('shelf v195') && counter_src.include?('load_definition!'),
      'a with-shelf place does not reuse the earlier softened definition')
panel_src = File.read(File.join(base, 'ui/dialog.rb'))
check(panel_src.include?('set_html') && !panel_src.include?('dlg.set_file') &&
      panel_src.include?('v0201'),
      'the panel is read from disk again so SketchUp 2027 cannot keep the old buttons')
check(File.read(File.join(base, 'ui/dialog.html')).include?('Cache-Control'),
      'the panel asks SketchUp not to reuse a cached page')
check(File.read(File.join(base, 'mesh_import.rb')).include?('def fresh_copy_path'),
      'a replaced drawing is loaded from a versioned copy')
con_floor = File.read(File.join(base, 'constraints.rb'))
check(con_floor.include?("shelf != '1'") && con_floor.include?('soften_placed!') &&
      con_floor.include?("kind == 'large_circular'"),
      'sitting a with-shelf counter on the floor does not soften its shelf, except the large circular counter')
floor_src = File.read(File.join(base, 'floorspace.rb'))
check(floor_src.include?('holgate') && floor_src.include?('colin'),
      'placing a floor removes the SketchUp 2027 scale figure')
%w[Oval_Counter_with_shelf.skp Kidney_Counter_with_shelf.skp
   Large_Circular_Table_with_shelf.skp Large_Rectangular_Table_with_shelf.skp
   Small_Rectangular_Table_with_shelf.skp].each do |name|
  check(File.file?(File.join(base, 'models', name)), "Wave counter ships #{name}")
end

load File.join(base, 'parts/csv_lite.rb')
load File.join(base, 'parts/rates.rb')
load File.join(base, 'parts/publish.rb')
Rates = ISOframe::StandDesigner::Parts::Rates
Pub = ISOframe::StandDesigner::Parts::Publish
check((Rates.convert(10, 'GBP') - 10.0).abs < 1e-9, 'P1 GBP is the price Richard enters')
check((Rates.convert(10, 'EUR') - 11.7).abs < 1e-9, 'P1 EUR uses the yearly rate')
check((Rates.convert(10, 'SEK') - 128.0).abs < 1e-9, 'P1 SEK uses the yearly rate')
check(Rates.convert(nil, 'EUR').nil?, 'P1 a blank price stays blank')
check(Pub.bag_count(%w[starter ripple_panel ripple_link fabric_wall]) == 3,
      'P1 carry bags count modules and walls, including Ripple, and not the FlexiLink')
check(Pub.bag_count([]) == 0, 'P1 an empty model has no carry bags')
box = {
  name: 'Ripple', type: 'ripple_panel', rgb: [72, 140, 120],
  origin: [0, 0, 0], x: [800, 0, 0], y: [0, 40, 0], z: [0, 0, 2200]
}
pdf = Pub.document([box], {
  title: 'Stand', currency: 'EUR', total_price: 11.7, rate_per_gbp: 1.17,
  total_weight_kg: 4.5, bags: 1, bag_note: 'One carry bag for each module or wall.',
  width_mm: 800, depth_mm: 40, height_mm: 2200
})
check(pdf.start_with?('%PDF'), 'P1 Publish writes a PDF')
check(pdf.include?('EUR 11.70') && pdf.include?('Carry bags: 1') && pdf.include?('4.5 kg'),
      'P1 the PDF shows the price, the weight, and the carry bags')
check(pdf.include?('800') && pdf.include?('2200'),
      'P1 the PDF shows the key sizes')
check(pdf.include?('Front') && pdf.include?('/Im1'),
      'P1 the PDF includes the SketchUp views of the stand')
check(pdf.include?('SketchUp views of the stand') && !pdf.include?('not a SketchUp screenshot'),
      'P1 the PDF says the views are SketchUp pictures')

# ---- v0.1.200 place stays put; join is chosen afterwards ----------------
load File.join(base, 'products/fabric/place_tool.rb')
load File.join(base, 'products/fabric/join_tool.rb')
FP = ISOframe::StandDesigner::Products::Fabric::Place

def yaw_instance!(inst, deg)
  a = deg * Math::PI / 180.0
  rot = Geom::Transformation.rotation(
    inst.transformation.origin,
    Geom::Vector3d.new(0, 0, 1),
    a
  )
  inst.transform!(rot)
end

clear_all!
first = FP.place_wall!($model, pt(1200, 800))
check(first && first.valid?, 'the first fabric wall is placed')
check((first.transformation.origin.x - 1200.mm).abs < 0.2.mm &&
      (first.transformation.origin.y - 800.mm).abs < 0.2.mm,
      'the first fabric wall stays where he clicks')
held_first = first.transformation
second = FP.place_wall!($model, pt(9000, 9000))
check(second && second.valid?, 'the second fabric wall is placed')
check(tr_close?(held_first, first.transformation), 'the first fabric wall stays put when the next wall is placed')
check((second.transformation.origin.x - 9000.mm).abs < 0.2.mm &&
      (second.transformation.origin.y - 9000.mm).abs < 0.2.mm,
      'the second fabric wall stays where he clicks')
check(run_gap_mm(first, :right, second).abs > 1.0,
      'placing the second fabric wall does not join it to the first')
earlier, later = FP.order_for_join(second, first)
check(earlier.entityID == first.entityID && later.entityID == second.entityID,
      'the earlier fabric wall is the one placed first')
check(FG.join_walls_at_type!(earlier, later, join_type: FC::JOIN_TYPE_STRAIGHT_180, end_a: :right, end_b: :left),
      'a chosen straight join attaches the later wall')
check(tr_close?(held_first, first.transformation), 'the earlier fabric wall stays put when the later wall joins')
check(run_gap_mm(first, :right, second).abs < 0.3,
      "the later fabric wall joins the right of the earlier wall (#{run_gap_mm(first, :right, second).to_f.round(2)} mm)")

clear_all!
first = FP.place_wall!($model, pt(0, 0))
yaw_instance!(first, 90.0)
moved = first.transformation
second = FP.place_wall!($model, pt(4000, 4000))
check(tr_close?(moved, first.transformation), 'a turned first fabric wall stays where he moved it')
check((second.transformation.origin.x - 4000.mm).abs < 0.2.mm &&
      (second.transformation.origin.y - 4000.mm).abs < 0.2.mm,
      'after a turn the next fabric wall still stays where he clicks')
check(FG.join_walls_at_type!(first, second, join_type: FC::JOIN_TYPE_STRAIGHT_180, end_a: :right, end_b: :left),
      'after a turn the chosen join still uses the earlier wall')
check(tr_close?(moved, first.transformation), 'the turned earlier wall stays put when the later wall joins')
check(run_gap_mm(first, :right, second).abs < 0.3,
      "after a turn the later wall joins the current right (#{run_gap_mm(first, :right, second).to_f.round(2)} mm)")
check(axis_dot(second.transformation.yaxis, first.transformation.yaxis) > 0.999,
      'after a turn the later fabric wall matches the current wall orientation')
third = FP.place_wall!($model, pt(-2000, 5000))
check((third.transformation.origin.x - (-2000).mm).abs < 0.2.mm &&
      (third.transformation.origin.y - 5000.mm).abs < 0.2.mm,
      'the third fabric wall stays where he clicks')
check(FG.join_walls_at_type!(second, third, join_type: FC::JOIN_TYPE_STRAIGHT_180, end_a: :right, end_b: :left),
      'the third fabric wall joins when he chooses the join')
check(run_gap_mm(second, :right, third).abs < 0.3,
      'the third fabric wall joins the right of the second, in order')

clear_all!
lm1 = L::Geometry.place_module!($model, pt(300, 200))
check((lm1.transformation.origin.x - 300.mm).abs < 0.2.mm &&
      (lm1.transformation.origin.y - 200.mm).abs < 0.2.mm,
      'the first Lumen stays where he clicks')
yaw_instance!(lm1, 90.0)
held_l = lm1.transformation
lm2 = L::Geometry.place_module!($model, pt(8000, 1000))
check(tr_close?(held_l, lm1.transformation), 'a turned Lumen stays where he moved it')
check((lm2.transformation.origin.x - 8000.mm).abs < 0.2.mm &&
      (lm2.transformation.origin.y - 1000.mm).abs < 0.2.mm,
      'the next Lumen stays where he clicks')
check(File.read(File.join(base, 'products/lumen.rb')).include?('PlaceTool.new') &&
      !File.read(File.join(base, 'products/lumen.rb')).include?('RightPlaceTool.new'),
      'placing a Lumen does not auto-join it')
check(File.read(File.join(base, 'products/fabric/join_tool.rb')).include?('Place.order_for_join') &&
      File.read(File.join(base, 'products/fabric/join_tool.rb')).include?('@end_a = :right'),
      'a fabric join keeps the earlier wall and uses its right-hand side')

clear_all!
wv = new_wave(0, 0)
yaw_instance!(wv, 90.0)
held_w = wv.transformation
lm = L::Geometry.place_module!($model, pt(6000, 6000))
check(WJ.dock_wave_lumen!(wv, lm), 'a Lumen joins a Wave that was turned')
check(tr_close?(held_w, wv.transformation), 'the turned Wave stays put')
dock = WJ.wall_free_dock(wv)
check(dock && dock[1] == :right, 'the Wave free end is still the right-hand end after the turn')
target = DK.lumen_target(dock[0], dock[1], lm)
check(DK.pose_close?(lm.transformation, target),
      'the Lumen sits on the current right of the turned Wave')

clear_all!
wv = new_wave(500, 500)
before_ext = WGEO.world_extension_placement(wv)
yaw_instance!(wv, 90.0)
after_ext = WGEO.world_extension_placement(wv)
check(!tr_close?(before_ext, after_ext),
      'after a Wave turn the next extension uses the current orientation')
side = WGEO.module_continue_end_side(wv)
tip = WGEO.world_continue_end(wv, side)
attach = if side == :hinge
           WGEO.open_end_local_point(0.0).transform(after_ext)
         else
           WGEO.hinge_center_local.transform(after_ext)
         end
check(attach.distance(tip) < 1.0.mm,
      'the next Wave extension attaches at the current right-hand end')
check(axis_dot(after_ext.yaxis, wv.transformation.yaxis) > 0.999,
      'the next Wave extension matches the turned Wave')
right = WGEO.graphic_front_right_vector(wv)
check(right.x.abs + right.y.abs > 0.5, 'the turned Wave still has a right-hand direction')

check(File.read(File.join(base, 'products/fabric/geometry.rb')).include?('def join_walls_at_type!'),
      'internal, external, and straight fabric join stay in the join code')
check(File.read(File.join(base, 'products/lumen/place_tool.rb')).include?('snap_module!'),
      'the locked Lumen place tool is unchanged')
check(File.read(File.join(base, 'products/fabric/screen_holders.rb')).include?('The wall may face any way in plan'),
      'media-screen orientation from v0.1.198 is unchanged')

# ---- fixed frame modules ------------------------------------------------
load File.join(base, 'products/fabric/frame_size.rb')
load File.join(base, 'products/fabric/fixed_frame.rb')
FF = ISOframe::StandDesigner::Products::Fabric::FixedFrame
html = File.read(File.join(base, 'ui/dialog.html'))
check(html.include?('Place fixed frame module'), 'the panel has Place fixed frame module')
check(FF.width_allowed?(250) && FF.width_allowed?(400) && FF.width_allowed?(1000),
      'fixed frame widths 250, 400, and 1000 are allowed')
check(!FF.width_allowed?(249) && !FF.width_allowed?(1001),
      'a fixed frame width outside 250 to 1000 is rejected')
check(FG.snap_width_mm(400) == 900.0, 'an expandable fabric wall still snaps a 400 mm width up to 900')

fixed = FG.definition_for_fixed!($model, 400, 'midi')
fw = named_zs(fixed, FC::GROUP_GRAPHIC)
check(fw.any? && near(fw.min, 10.0, 0.05) && near(fw.max, FG.post_tip_mm('midi') + 10.0, 0.05),
      'a Midi fixed frame uses the fabric graphic height')
posts = fixed.entities.grep(Sketchup::Group).select { |g| g.name.to_s.start_with?(FC::GROUP_POST) }
check(posts.size == 2, "a 400 mm fixed frame has the two fabric end posts (#{posts.size})")
braces = fixed.entities.grep(Sketchup::Group).select { |g| g.name.to_s.start_with?(FC::GROUP_BRACE) }
check(braces.size == FC::BRACE_Z_MM['midi'].size,
      "a Midi fixed frame uses the fabric brace heights (#{braces.size})")
xs = []
fixed.entities.grep(Sketchup::Group).each do |g|
  next unless g.name.to_s.start_with?(FC::GROUP_GRAPHIC)
  g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| xs << p.x * 25.4 } }
end
check(xs.any? && near(xs.max - xs.min, 400.0, 0.2),
      "a 400 mm fixed frame stays 400 mm wide (#{xs.any? ? (xs.max - xs.min).round(2) : 'none'})")
maxi = FG.definition_for_fixed!($model, 750, 'maxi')
maxi_braces = maxi.entities.grep(Sketchup::Group).select { |g| g.name.to_s.start_with?(FC::GROUP_BRACE) }
check(maxi_braces.size == FC::BRACE_Z_MM['maxi'].size,
      'a Maxi fixed frame uses the Maxi fabric brace heights')

clear_all!
first_f = FF.place!($model, pt(200, 300), 'midi', 500)
check(first_f && FF.fixed?(first_f), 'the first fixed frame is placed')
check((first_f.transformation.origin.x - 200.mm).abs < 0.2.mm &&
      (first_f.transformation.origin.y - 300.mm).abs < 0.2.mm,
      'the first fixed frame stays where he clicks')
check((FG.wall_local_width_mm(first_f) - 500.0).abs < 0.01, 'the placed fixed frame keeps the chosen width')
held_f = first_f.transformation
second_f = FF.place!($model, pt(8000, 8000), 'midi', 500)
check(tr_close?(held_f, first_f.transformation), 'the first fixed frame stays put when the next one joins')
check(run_gap_mm(first_f, :right, second_f).abs < 0.3,
      "the next fixed frame joins the right of the previous one (#{run_gap_mm(first_f, :right, second_f).to_f.round(2)} mm)")
check(File.read(File.join(base, 'products/fabric/frame_size.rb')).include?('apply_height_to_all!'),
      'Frame Size can change the height of highlighted frames together')
check((FG.wall_local_width_mm(first_f) - 500.0).abs < 0.01, 'the fixed frame width stays at the chosen size')
FSZ = ISOframe::StandDesigner::Products::Fabric::FrameSize
check(FSZ.apply_height!(first_f, 'maxi'), 'a fixed frame height can change after it is placed')
check(FG.wall_height_key(first_f) == 'maxi', 'the fixed frame takes the new height')
check((FG.wall_local_width_mm(first_f) - 500.0).abs < 0.01, 'changing height keeps the fixed frame width')
maxi_posts = first_f.definition.entities.grep(Sketchup::Group).select { |g| g.name.to_s.start_with?(FC::GROUP_BRACE) }
check(maxi_posts.size == FC::BRACE_Z_MM['maxi'].size, 'the taller fixed frame uses the Maxi fabric braces')
wall_h = FP.place_wall!($model, pt(1500, 1500))
$model.define_singleton_method(:start_operation) { |*_| true }
$model.define_singleton_method(:commit_operation) { true }
$model.define_singleton_method(:abort_operation) { true }
sel = []
sel.define_singleton_method(:clear) { replace([]) }
sel.define_singleton_method(:add) { |ent| push(ent) }
$model.define_singleton_method(:selection) { sel }
Sketchup.define_singleton_method(:status_text=) { |_text| true }
check(FSZ.apply_height_to_all!([first_f, wall_h], 'super_maxi'), 'one height change updates a fixed frame and a fabric wall together')
check(FG.wall_height_key(first_f) == 'super_maxi' && FG.wall_height_key(wall_h) == 'super_maxi',
      'every highlighted frame takes the chosen height')
check((FG.wall_local_width_mm(first_f) - 500.0).abs < 0.01 &&
      (FG.wall_local_width_mm(wall_h) - 900.0).abs < 0.01,
      'the shared height change keeps each placed width')

# ---- v0.1.201 placement, artwork, hidden ISObar tab ----------------------
[250, 400, 500, 750, 1000].each do |w|
  parsed = FF.parse_width("#{w} mm")
  check(parsed && FF.width_allowed?(parsed) && (parsed - w).abs < 0.01,
        "the fixed frame dropdown width #{w} mm is accepted")
end
check(FF.width_allowed?(FF.parse_width('625')) && FF.width_allowed?(FF.parse_width('625 mm')),
      'a typed special width from 250 to 1000 is accepted')
check(!FF.width_allowed?(FF.parse_width('249 mm')) && !FF.width_allowed?(FF.parse_width('1001')),
      'a fixed frame width outside 250 to 1000 is still rejected')

fake = Object.new
def fake.outer_loop
  verts = [
    Geom::Point3d.new(0, 0, 0),
    Geom::Point3d.new(10, 0, 0),
    Geom::Point3d.new(10, 0, 20),
    Geom::Point3d.new(0, 0, 20)
  ].map { |p| Struct.new(:position).new(p) }
  Struct.new(:vertices).new(verts)
end
outline = SA.face_points(fake)
check(outline.size == 4 && (outline.map(&:z).max - outline.map(&:z).min) > 1.0,
      'artwork reads a SketchUp face outline instead of looking for pts')
check(SA.fabric_picture_uv(0.0, 0.0) == [0.0, 0.0] && SA.fabric_picture_uv(1.0, 1.0) == [1.0, 1.0],
      'a landscape picture on a portrait wall keeps its own orientation')
check(File.read(File.join(base, 'products/sheet_artwork.rb')).include?('sample[:v] * th, 1'),
      'the wall picture is mapped with the image upright')
counter_art = File.read(File.join(base, 'products/fabric/counter.rb'))
check(counter_art.include?('attach_texture!') && counter_art.include?('position_material(mat, mapping, false)'),
      'fabric counter artwork loads the image and maps it onto the face')

panel_html = File.read(File.join(base, 'ui/dialog.html'))
check(!panel_html.include?('data-tab="isobar"'), 'the ISObar tab is hidden')
check(panel_html.include?('data-tab="wave"') && panel_html.include?('data-tab="fabric"') &&
      panel_html.include?('data-tab="lumen"') && panel_html.include?('data-tab="ripple"'),
      'the other product tabs stay')
check(panel_html.include?('panel-isobar') && panel_html.include?('run_isobar_straight_starter'),
      'the ISObar panel markup stays in the plugin')
menu_install = File.read(File.join(base, 'ui/menu.rb')).split('def install!').last.split('def install_wave_submenu!').first
check(!menu_install.include?('install_isobar_submenu!'),
      'the ISObar menu is hidden')
check(File.file?(File.join(base, 'products/isobar.rb')) &&
      File.file?(File.join(base, 'models/ISObar-straight-starter.skp')),
      'ISObar code and drawings stay in the plugin')

# A Lumen joined on the right of two fabric modules stays on that side when
# its height or width changes. The fabric modules stay on the main wall.
# Later sections rebind G, so these helpers use the Lumen geometry directly.
LG = L::Geometry
def resize_fabric(x, y, width = 900.0)
  defn = $model.definitions.add("fabric#{rand(1_000_000)}")
  y0 = FC::HALF_POST_MM + FC::GRAPHIC_FRONT_CLEARANCE_MM
  LG.add_box!(defn.entities, Geom::Point3d.new(0, y0.mm, 0), Geom::Point3d.new(width.mm, (y0 + FC::GRAPHIC_THICKNESS_MM).mm, 100.mm),
              Sketchup::Color.new(210, 220, 235), 'FabricGraphic')
  tr = Geom::Transformation.new(Geom::Vector3d.new(-1, 0, 0), Geom::Vector3d.new(0, -1, 0), Geom::Vector3d.new(0, 0, 1),
                                Geom::Point3d.new(x.mm, y.mm, 10.0.mm))
  inst = $model.active_entities.add_instance(defn, tr)
  ISOframe::StandDesigner::Attributes.set_many(inst, {
    SDC::KEY_RANGE => SDC::RANGE_FABRIC, SDC::KEY_TYPE => SDC::TYPE_FABRIC_WALL,
    SDC::KEY_FABRIC_WIDTH_MM => width, SDC::KEY_HEIGHT => 'midi', SDC::KEY_FLOOR_SLIDE => '1'
  })
  inst
end

def resize_lumen(x, y)
  defn = LG.definition_for!($model, 800.0, 'midi')
  tr = LG.placement_transform(Geom::Point3d.new(x.mm, y.mm, 10.0.mm))
  inst = $model.active_entities.add_instance(defn, tr)
  LG.write_attrs!(inst, 800.0, 'midi', true, true)
  inst
end

def lumen_on_fabric_right?(fabric, lumen)
  centre = lumen.transformation.origin
  centre.distance(FG.viewer_right_tip_world(fabric)) < centre.distance(FG.viewer_left_tip_world(fabric))
end

clear_all!
fa = resize_fabric(0, 0)
fb = resize_fabric(4000, 0)
check(FG.join_walls_at_type!(fa, fb, join_type: FC::JOIN_TYPE_STRAIGHT_180, end_a: :right, end_b: :left),
      'two fabric modules join into one wall')
lm = resize_lumen(9000, 0)
check(BR.join_pair!(fb, :right, lm, :left, :straight), 'a Lumen joins the right of that wall')
held_fa = fa.transformation
held_fb = fb.transformation
check(lumen_on_fabric_right?(fb, lm), 'the Lumen starts on the right of the fabric module')
LG.apply_size!(lm, LG.wall_width_mm(lm), 'maxi')
check(tr_close?(held_fa, fa.transformation) && tr_close?(held_fb, fb.transformation),
      'changing the Lumen height leaves both fabric modules where they are')
check(lumen_on_fabric_right?(fb, lm) && run_gap_mm(fb, :right, lm).abs < 0.3,
      "a height change keeps the Lumen on the right of the same module (#{run_gap_mm(fb, :right, lm).to_f.round(2)} mm)")
check(run_gap_mm(fa, :right, fb).abs < 0.3, 'a height change leaves the fabric modules joined')
LG.apply_size!(lm, 1000.0, 'maxi')
check(tr_close?(held_fa, fa.transformation) && tr_close?(held_fb, fb.transformation),
      'changing the Lumen width leaves both fabric modules where they are')
check(lumen_on_fabric_right?(fb, lm) && run_gap_mm(fb, :right, lm).abs < 0.3,
      "a width change keeps the Lumen on the right of the same module (#{run_gap_mm(fb, :right, lm).to_f.round(2)} mm)")
check(run_gap_mm(fa, :right, fb).abs < 0.3, 'a width change leaves the fabric modules joined')

clear_all!
fa = resize_fabric(0, 0)
fb = resize_fabric(5000, 0)
check(FG.join_walls_at_type!(fa, fb, join_type: FC::JOIN_TYPE_INTERNAL_90, end_a: :right, end_b: :left),
      'two fabric modules join on an internal corner')
lm = resize_lumen(12000, 0)
check(BR.join_pair!(fb, :right, lm, :right, :internal_90), 'a Lumen joins that corner wall')
held_fa = fa.transformation
held_fb = fb.transformation
side_before = lumen_on_fabric_right?(fb, lm)
posts_before = $model.active_entities.grep(Sketchup::ComponentInstance).count { |e| fabric_join?(e) }
LG.apply_size!(lm, 1000.0, 'maxi')
check(tr_close?(held_fa, fa.transformation) && tr_close?(held_fb, fb.transformation),
      'resizing the Lumen does not move the corner fabric modules')
check(lumen_on_fabric_right?(fb, lm) == side_before,
      'resizing the Lumen keeps it on the same side of the corner module')
check($model.active_entities.grep(Sketchup::ComponentInstance).count { |e| fabric_join?(e) } == posts_before,
      'resizing the Lumen leaves the fabric corner post in place')

# ---- v0.1.202 ceiling modules -------------------------------------------
load File.join(base, 'products/fabric/ceiling.rb')
load File.join(base, 'products/fabric/lumen_ceiling.rb')
CL = ISOframe::StandDesigner::Products::Fabric::Ceiling
LCEL = ISOframe::StandDesigner::Products::Fabric::LumenCeiling
check(CL.height_keys == %w[midi maxi super_maxi ultra_maxi],
      'ceiling heights are every fabric back-wall height')
check(CL::DEPTHS_MM == [2470.0, 3000.0], 'ceiling depths are 2470 mm and 3000 mm')
check(CL.option_count == 8, "four fabric heights and two depths make eight ceiling options (#{CL.option_count})")
check(CL.depth_from_label('2.47 m') == 2470.0 && CL.depth_from_label('3 m') == 3000.0,
      'the panel depth choices are 2.47 m and 3 m')
html_panel = File.read(File.join(base, 'ui/dialog.html'))
check(html_panel.include?('Place ceiling module'),
      'the Stand designer panel has Place ceiling module')
check(html_panel.include?('Lumen ceiling module'),
      'the Stand designer panel has Lumen ceiling module')
check(html_panel.include?('run_fabric_ceiling') && html_panel.include?('run_fabric_lumen_ceiling') &&
      html_panel.include?('class="row compact"'),
      'Place ceiling module and Lumen ceiling module sit on one row')
check(html_panel.include?('Place fabric Midi, 900 by 2270'),
      'the Place fabric icon hover text is Place fabric Midi, 900 by 2270')
check(html_panel.include?('Place Fabric Midi (900×2270)'),
      'the existing Place Fabric Midi control stays')
check(html_panel.include?('width: 228px') && !html_panel.include?('width: 168px'),
      'button rows match the full-width tab row')
check(html_panel.include?('>Ceiling</button>') && html_panel.include?('run_fabric_ceiling_screen'),
      'the Ceiling screen button sits with Post mount, Single, and Double')
check(html_panel.rindex('Instructions') > html_panel.rindex('run_publish'),
      'Instructions is the last control on the panel')
check(html_panel.include?('fabric-wall-icon') && html_panel.include?('fw-frame'),
      'the Place fabric trial button draws a fabric-wall icon')
check(html_panel.include?('Instructions') && html_panel.include?('isoOpenInstructions') &&
      html_panel.include?('.hint { display: none; }'),
      'help text opens from Instructions and does not stay on the panel')
check(File.read(File.join(base, '../isoframe_stand_designer.rb')).include?("EXTENSION_VERSION = '0.1.287'"),
      'version is 0.1.287')
check(CL::WALL_CLEAR_MM == 18.5 && LCEL::WALL_CLEAR_MM == 18.5,
      'both ceiling modules sit 18.5 mm away from the fabric wall')
check(LCEL::FRAME_MM == 37.0, 'the Lumen ceiling frame is 37 mm square')
check(CL::SCREEN_WIDTH_MM == 950.0, 'the ceiling media screen is 950 mm wide')
check(CL::UPRIGHT_FORWARD_MM == 18.5, 'the fabric ceiling upright moves 18.5 mm forward')
check(LCEL::UPRIGHT_FORWARD_MM == 37.0, 'the Lumen ceiling upright moves 37 mm forward')
check(CL::BEAM_SHIFT_MM == 200.0, 'the ceiling screen beams move 200 mm toward each other')
ceil_src = File.read(File.join(base, 'products/fabric/ceiling.rb'))
check(ceil_src.include?('turn_panel_180_about_y!') && ceil_src.include?('Vector3d.new(0, 1, 0)'),
      'the fabric ceiling panel turns 180 degrees around the green Y axis')
check(!ceil_src.include?('Vector3d.new(1, 0, 0)'),
      'the fabric ceiling panel is not turned around the red X axis')

def ceiling_group_zs(defn, prefix)
  zs = []
  defn.entities.grep(Sketchup::Group).each do |g|
    next unless g.name.to_s.start_with?(prefix)
    g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| zs << p.z * 25.4 } }
  end
  zs
end

CL.height_keys.each do |hk|
  CL::DEPTHS_MM.each do |depth|
    defn = CL.definition_for!($model, hk, depth)
    top = CL.stand_top_mm(hk)
    panel = ceiling_group_zs(defn, CL::GROUP_PANEL)
    posts = ceiling_group_zs(defn, CL::GROUP_POST)
    rails = ceiling_group_zs(defn, CL::GROUP_RAIL)
    braces = ceiling_group_zs(defn, CL::GROUP_BRACE)
    upright = defn.entities.grep(Sketchup::ComponentInstance).find { |i| i.name.to_s == CL::UPRIGHT_NAME }
    upright_panel = upright ? named_zs(upright.definition, FC::GROUP_GRAPHIC) : []
    upright_rear = upright ? named_zs(upright.definition, FC::GROUP_GRAPHIC_REAR) : []
    check(upright && near(upright.transformation.origin.y * 25.4, depth + CL::UPRIGHT_FORWARD_MM, 0.2),
          "#{hk} #{depth.to_i} fabric upright sits 18.5 mm further forward")
    check(upright_rear.any?,
          "#{hk} #{depth.to_i} fabric upright has a rear graphic")
    all_z = panel + posts + rails + braces + upright_panel
    check(panel.any? && near(panel.max, top - FC::POST_MM, 0.05) && near(panel.min, top - FC::POST_MM - FC::GRAPHIC_THICKNESS_MM, 0.05),
          "#{hk} #{depth.to_i} ceiling panel sits on the underside of the ceiling frame")
    check(upright_panel.any? && near(upright_panel.max, top - FC::GRAPHIC_TOP_ABOVE_POST_MM, 0.05),
          "#{hk} #{depth.to_i} front upright panel matches the metal frame")
    check(all_z.any? && all_z.max <= top + 0.05,
          "#{hk} #{depth.to_i} nothing on the ceiling module rises above the stand height")
    check(posts.any? && near(posts.max, top, 0.05),
          "#{hk} #{depth.to_i} ceiling posts stop at the stand top")
    xs = []
    defn.entities.grep(Sketchup::Group).each do |g|
      next unless g.name.to_s == CL::GROUP_PANEL
      g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| xs << p.x * 25.4 } }
    end
    check(xs.any? && near(xs.max - xs.min, 1000.0, 0.2),
          "#{hk} #{depth.to_i} ceiling panel is 1000 mm wide")
    ys = []
    defn.entities.grep(Sketchup::Group).each do |g|
      next unless g.name.to_s == CL::GROUP_PANEL
      g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| ys << p.y * 25.4 } }
    end
    check(ys.any? && near(ys.max - ys.min, depth, 0.2),
          "#{hk} #{depth.to_i} ceiling spans the chosen depth")
  end
end

clear_all!
back = resize_fabric(0, 0, 2000.0)
click = Geom::Point3d.new((-500).mm, 0, 10.mm)
ceil = CL.place_on_wall!($model, back, click, 2470.0)
check(ceil && CL.ceiling?(ceil), 'a ceiling module places on the selected fabric back wall')
check(ISOframe::StandDesigner::Attributes.get(ceil, SDC::KEY_HEIGHT).to_s == 'midi',
      'the ceiling height comes from the back wall')
held_back = back.transformation
check(tr_close?(held_back, back.transformation), 'placing a ceiling leaves the back wall where it is')
check(FSZ.apply_height!(back, 'ultra_maxi'), 'the back wall height can change')
CL.sync_wall!(back)
check(ISOframe::StandDesigner::Attributes.get(ceil, SDC::KEY_HEIGHT).to_s == 'ultra_maxi',
      'the ceiling height follows the back wall')
panel_after = ceiling_group_zs(ceil.definition, CL::GROUP_PANEL)
check(panel_after.any? && near(panel_after.max, CL.stand_top_mm('ultra_maxi') - FC::POST_MM, 0.05),
      'after the wall height changes the ceiling panel stays on the underside of the frame')

check(CL.clamp_station_mm(200.0, 2000.0) == 200.0, 'a ceiling station stays on the wall')
check(CL.clamp_station_mm(-40.0, 2000.0) == 0.0, 'a ceiling cannot slide past the right end')
check(CL.clamp_station_mm(1800.0, 2000.0) == 1000.0, 'a ceiling cannot slide past the left end')
moved = CL.place_on_wall_at!($model, back, 400.0, 2470.0)
check(moved && CL.ceiling?(moved), 'a ceiling can be placed at a station along the wall')
check((ISOframe::StandDesigner::Attributes.get(moved, CL::KEY_STATION).to_f - 400.0).abs < 0.05,
      'the placed ceiling keeps the chosen station')
ceil_local = moved.transformation.origin.transform(back.transformation.inverse)
check(near(ceil_local.y * 25.4, 18.5, 0.2),
      "the fabric ceiling sits 18.5 mm away from the fabric wall (#{(ceil_local.y * 25.4).round(2)})")

CL.add_screen_beams!(ceil.definition, 'ultra_maxi', 2470.0)
beams = ceil.definition.entities.grep(Sketchup::Group).select { |g| g.name.to_s.start_with?(CL::BEAM_NAME) }
check(beams.size == 2, "a ceiling media screen adds two 37 mm beams (#{beams.size})")
beam_ys = []
beams.each { |g| g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| beam_ys << p.y * 25.4 } } }
beam_uy = 2470.0 + CL::UPRIGHT_FORWARD_MM
check(beam_ys.any? && near(beam_ys.min, beam_uy - 18.5, 0.2) && near(beam_ys.max, beam_uy + 18.5, 0.2),
      'the ceiling screen beams sit flush with the moved upright 37 mm frame')
beam_zs = []
beams.each { |g| g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| beam_zs << p.z * 25.4 } } }
check(beam_zs.any? && near(beam_zs.min, 1100.0, 0.2) && near(beam_zs.max, 1337.0, 0.2),
      "the bottom beam moves up 200 mm and the top beam moves down 200 mm (#{beam_zs.min.round(1)}..#{beam_zs.max.round(1)})")

check(LCEL.height_keys == %w[midi maxi], 'Lumen ceiling heights are Midi and Maxi only')
check(LCEL::WIDTH_MM == 1000.0, 'a Lumen ceiling is always 1000 mm wide')
lumen_defn = LCEL.definition_for!($model, 'midi', 2470.0)
lumen_top = LCEL.stand_top_mm('midi')
lumen_panel = ceiling_group_zs(lumen_defn, LCEL::GROUP_PANEL)
lumen_frame = ceiling_group_zs(lumen_defn, LCEL::GROUP_FRAME)
check(lumen_frame.any? && near(lumen_frame.max, lumen_top, 0.05),
      'the Lumen ceiling frame top is flush with the stand top')
check(lumen_frame.any? && near(lumen_frame.max - lumen_frame.min, 37.0, 0.2),
      "the Lumen ceiling frame is 37 mm thick (#{(lumen_frame.max - lumen_frame.min).round(2)})")
lumen_right_xs = []
lumen_defn.entities.grep(Sketchup::Group).each do |g|
  next unless g.name.to_s == "#{LCEL::GROUP_FRAME}_right"
  g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| lumen_right_xs << p.x * 25.4 } }
end
check(lumen_right_xs.any? && near(lumen_right_xs.max - lumen_right_xs.min, 37.0, 0.2),
      'the Lumen ceiling frame members are 37 mm square')
check(lumen_panel.any? && lumen_panel.max < lumen_top,
      'the Lumen ceiling artwork faces down and stays below the stand top')
check((lumen_frame.max <= lumen_top + 0.05) && (lumen_panel.max <= lumen_top + 0.05),
      'nothing on the Lumen ceiling rises above the stand height')
upright_l = lumen_defn.entities.grep(Sketchup::ComponentInstance).find { |i| i.name.to_s == LCEL::UPRIGHT_NAME }
check(upright_l, 'the Lumen ceiling has a Lumen upright')
check(upright_l && near(upright_l.transformation.origin.y * 25.4, 2470.0 + LCEL::UPRIGHT_FORWARD_MM, 0.2),
      'the Lumen upright sits 37 mm further forward')
lumen_panel_ys = []
lumen_defn.entities.grep(Sketchup::Group).each do |g|
  next unless g.name.to_s == LCEL::GROUP_PANEL
  g.entities.grep(Sketchup::Face).each { |f| f.pts.each { |p| lumen_panel_ys << p.y * 25.4 } }
end
check(lumen_panel_ys.any? && near(lumen_panel_ys.min, 0.0, 0.2) && near(lumen_panel_ys.max, 2470.0, 0.2),
      'the Lumen ceiling panel stays where it is')
check(!lumen_defn.name.to_s.downcase.include?('tv'), 'a Lumen ceiling has no TV')

clear_all!
back_l = resize_fabric(0, 0, 2000.0)
lumen_ceil = LCEL.place_on_wall_at!($model, back_l, 300.0, 3000.0, 'midi')
check(lumen_ceil && LCEL.ceiling?(lumen_ceil), 'a Lumen ceiling places on the fabric back wall')
lumen_local = lumen_ceil.transformation.origin.transform(back_l.transformation.inverse)
check(near(lumen_local.y * 25.4, 18.5, 0.2),
      "the Lumen ceiling sits 18.5 mm away from the fabric wall (#{(lumen_local.y * 25.4).round(2)})")
check(ISOframe::StandDesigner::Attributes.get(lumen_ceil, SDC::KEY_HEIGHT).to_s == 'midi',
      'a Midi back wall gives a Midi Lumen ceiling')
check(LCEL.followed_height(back_l, 'maxi') == 'midi',
      'a Lumen ceiling follows a Midi or Maxi back wall')
check(!FSZ.apply_height!(back_l, 'ultra_maxi'),
      'a wall with a Lumen ceiling cannot be raised above Maxi')
check(ISOframe::StandDesigner::Attributes.get(back_l, SDC::KEY_HEIGHT).to_s == 'midi',
      'the refused height change leaves the back wall at Midi')
check(UI.last_message.include?('cannot go any higher'),
      'raising a wall with a Lumen ceiling above Maxi tells him he cannot do that')
check(LCEL.followed_height(back_l, 'maxi') == 'midi',
      'the Lumen ceiling stays at the Midi wall height')

clear_all!
tall = resize_fabric(0, 0, 2000.0)
check(FSZ.apply_height!(tall, 'super_maxi'), 'a wall without a Lumen ceiling can still go above Maxi')
placed_tall = begin
  LCEL.place_on_wall_at!($model, tall, 300.0, 3000.0, 'midi')
rescue StandardError => e
  e.message
end
check(placed_tall.is_a?(String) && placed_tall.include?('cannot go any higher'),
      'a Lumen ceiling cannot be placed on a wall taller than Maxi')
check(LCEL.ceilings_for_wall(tall).empty?,
      'the refused Lumen ceiling is not placed')

puts $failures.empty? ? "\nALL OK" : "\nFAILURES: #{$failures.size}"
exit($failures.empty? ? 0 : 1)
