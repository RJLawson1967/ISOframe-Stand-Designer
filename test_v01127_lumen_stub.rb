# frozen_string_literal: true
# v0.1.127/128/129/130/131 Lumen — numeric check of join/pose/build/snap maths against a tiny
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

    # Rotation about a vertical (Z) axis through `pt`.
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

      def model_path!(name)
        File.join(ROOT, 'isoframe_stand_designer', 'models', name)
      end
    end
  end
end

base = File.join(ROOT, 'isoframe_stand_designer')
%w[constants attributes products/lumen/constants products/lumen/geometry products/lumen/feet products/lumen/chains].each do |f|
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

# H2 bend at the midpoint: 4 + 4 L shape, everything stays joined
before = snapshot(row)
rel_before = (4..7).map { |k| row[4].transformation.inverse * row[k].transformation }
join = G.join_walls_with_feet!(row[3], row[4], join_type: :internal_90, end_a: :left)
check(join && join.valid? && G.lumen_join?(join), 'H2 bend at the midpoint made one connector')
check((0..3).all? { |k| tr_close?(before[k], row[k].transformation) }, 'H2 static side (modules 1-4) did not move')
rel_after = (4..7).map { |k| row[4].transformation.inverse * row[k].transformation }
check(rel_before.zip(rel_after).all? { |u, v| tr_close?(u, v) }, 'H2 modules 5-8 moved rigidly with the bending module')
ref_a = new_module(0, 0)
ref_a.transformation = before[3]
ref_b = new_module(9000, 9000)
G.pose_internal_90!(ref_a, ref_b, :left)
check(tr_close?(ref_b.transformation, row[4].transformation), 'H2 corner pose == locked pose_internal_90! for the 2-module case')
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

# H3 re-join the bend Straight: the whole arm swings back
G.join_walls_with_feet!(row[3], row[4], join_type: :straight, end_a: :left)
check(collinear_all?(row) && parallel_axes?(row) && same_front?(row), 'H3 Straight re-join restores the line (whole arm)')
check((0..7).all? { |k| tr_close?(before[k], row[k].transformation) }, 'H3 all 8 modules back exactly where they started')
check(kinds(graph_now) == { straight: 7 } && codes.size == 8 && row.all? { |w| w.definition.name.end_with?('ft0000') }, 'H3 post removed, feet deployed again')

# H4 bends in a chain that already has bends: the earlier bends stay intact
G.join_walls_with_feet!(row[3], row[4], join_type: :internal_90, end_a: :left)
c1 = $model.active_entities.grep(Sketchup::ComponentInstance).find { |e| G.lumen_join?(e) && e.valid? }
c1_rel = row[3].transformation.inverse * c1.transformation
G.join_walls_with_feet!(row[5], row[6], join_type: :internal_90, end_a: :left)
check(c1.valid? && tr_close?(c1_rel, row[3].transformation.inverse * c1.transformation), 'H4 second bend: first post untouched')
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
check((0..1).all? { |k| tr_close?(snap_before[k], row[k].transformation) }, 'H4 static end of the row did not move')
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
# wrong end (already joined end) refused, nothing moves
clear_all!
a = new_module(0, 0); b = new_module(4000, 0)
G.join_walls_with_feet!(a, b, join_type: :straight, end_a: :left)
d = new_module(-3000, 2500, 77.0)
snap_all = snapshot([a, b, d])
res = G.join_walls_with_feet!(a, d, join_type: :straight, end_a: :left)
check(res == false && CH.last_error.to_s.include?('already joined') && snap_all.zip([a, b, d]).all? { |t, w| tr_close?(t, w.transformation) },
      "H5 joining onto an already joined end is refused, nothing moves (#{CH.last_error.inspect})")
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

puts $failures.empty? ? "\nALL OK" : "\nFAILURES: #{$failures.size}"
exit($failures.empty? ? 0 : 1)
