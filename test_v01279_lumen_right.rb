# frozen_string_literal: true
# v0.1.279: a Lumen Internal 90 keeps the left-hand side still and moves the right.
# Numeric check against the SketchUp stub. Not a SketchUp run.

ROOT = File.expand_path(__dir__)
src = File.read(File.join(ROOT, 'test_v01127_lumen_stub.rb'))
cut = src.index('# H1 a row of 8')
eval(src[0...cut], binding, 'stub_head')

def build_right_row(n, x, y, yaw = 0.0)
  mods = [new_module(x, y, yaw)]
  (n - 1).times do |i|
    m = new_module(x + 7000 + 300 * i, y + 4000 - 200 * i, yaw + 37.0 * (i + 1))
    joined = G.join_walls_with_feet!(mods.last, m, join_type: :straight, end_a: :right)
    raise "straight join failed: #{CH.last_error}" unless joined
    mods << m
  end
  mods
end

clear_all!
row = build_right_row(4, 0, 0, 15.0)
before = snapshot(row)
check(CH.joined_end(graph_now, row[1], row[2]) == :right, 'the left module meets the join on its right end')
check(CH.joined_end(graph_now, row[2], row[1]) == :left, 'the right module meets the join on its left end')

# Click the right-hand module first. The left-hand side still stays.
res = G.join_walls_with_feet!(row[2], row[1], join_type: :internal_90, end_a: :left)
check(res && G.lumen_join?(res), "right-first Internal 90 made the post (#{CH.last_error.inspect})")
check(tr_close?(before[0], row[0].transformation) && tr_close?(before[1], row[1].transformation),
      'right-first Internal 90 leaves the left-hand modules still')
check(!tr_close?(before[2], row[2].transformation) && !tr_close?(before[3], row[3].transformation),
      'right-first Internal 90 moves the modules on the right of the join')
rel = row[2].transformation.inverse * row[3].transformation
check(tr_close?(rel, before[2].inverse * before[3]), 'the right-hand modules move as one piece')
ax = row[1].transformation.xaxis
bx = row[2].transformation.xaxis
check((ax.x * bx.x + ax.y * bx.y).abs < 1e-6, 'the join is 90 degrees')
check(CH.component(graph_now, row[0]).size == 4, 'the four modules stay one group')

clear_all!
row = build_right_row(4, 0, 0, 15.0)
before = snapshot(row)
res = G.join_walls_with_feet!(row[1], row[2], join_type: :internal_90, end_a: :right)
check(res && G.lumen_join?(res), "left-first Internal 90 made the post (#{CH.last_error.inspect})")
check(tr_close?(before[0], row[0].transformation) && tr_close?(before[1], row[1].transformation),
      'left-first Internal 90 leaves the left-hand modules still')
check(!tr_close?(before[2], row[2].transformation) && !tr_close?(before[3], row[3].transformation),
      'left-first Internal 90 moves the modules on the right of the join')

# Artwork stored on the run is painted again after the join.
clear_all!
row = build_right_row(3, 0, 0, 0.0)
row.each { |w| ISOframe::StandDesigner::Attributes.set(w, ISOframe::StandDesigner::Constants::KEY_ARTWORK_PATH, '/tmp/lumen.jpg') }
painted = []
sheet = Module.new do
  define_singleton_method(:expand_lumen_run) { |_model, walls| walls }
  define_singleton_method(:reapply_lumen_run!) { |inst| painted << inst.entityID }
end
ISOframe::StandDesigner::Products::SheetArtwork = sheet unless ISOframe::StandDesigner::Products.const_defined?(:SheetArtwork)
G.join_walls_with_feet!(row[2], row[1], join_type: :internal_90, end_a: :left)
check(painted.uniq.size == 3, "artwork on the run is drawn again after the join (#{painted.uniq.size})")

puts $failures.empty? ? "\nALL OK" : "\nFAILURES: #{$failures.size}"
exit($failures.empty? ? 0 : 1)
