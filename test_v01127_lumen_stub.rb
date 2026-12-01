# frozen_string_literal: true
# v0.1.127 Lumen — numeric check of join/pose/build maths against a tiny
# SketchUp API stub (NOT a SketchUp run). Run: ruby test_v01127_lumen_stub.rb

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
  end

  class BoundingBox; end

  class Transformation
    attr_reader :xaxis, :yaxis, :zaxis, :origin
    def initialize(x = nil, y = nil, z = nil, o = nil)
      @xaxis = x || Vector3d.new(1, 0, 0)
      @yaxis = y || Vector3d.new(0, 1, 0)
      @zaxis = z || Vector3d.new(0, 0, 1)
      @origin = o || Point3d.new(0, 0, 0)
    end

    def self.translation(v)
      new(nil, nil, nil, Point3d.new(v.x, v.y, v.z))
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
    def initialize(*_a); end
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
    end

    def transform!(tr)
      @transformation = tr * @transformation
    end

    def model
      $model
    end

    def xaxis; end
  end

  class Model
    attr_reader :active_entities, :definitions
    def initialize
      @active_entities = Entities.new
      @definitions = Defs.new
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
  end
end

$model = Sketchup::Model.new

module ISOframe
  module StandDesigner
    EXTENSION_DIR = File.join(ROOT, 'isoframe_stand_designer')
    module Constraints
      module_function

      def mark_floor_slide!(_e); end
      def snap_floor_sitting_to_floor!(_e); end
    end
    module Floorspace
      module_function

      def module_base_z(_m = nil)
        10.0.mm
      end
    end
    module MeshImport
      module_function

      def definition_from_obj!(model, name, _file, color: nil)
        d = model.definitions[name] || model.definitions.add(name)
        d.entities.add_face([Geom::Point3d.new(0, 0, 0)]) if d.entities.size == 0
        d
      end
    end
  end
end

base = File.join(ROOT, 'isoframe_stand_designer')
%w[constants attributes products/lumen/constants products/lumen/geometry].each do |f|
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
check(d.entities.grep(Sketchup::ComponentInstance).size == 2, '2 base supports')
feet_x = d.entities.grep(Sketchup::ComponentInstance).map { |i| mmv(i.transformation.origin.x) }.sort
check(feet_x == [75.0, 725.0], "feet 75 mm in from each edge (#{feet_x})")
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

puts $failures.empty? ? "\nALL OK" : "\nFAILURES: #{$failures.size}"
exit($failures.empty? ? 0 : 1)
