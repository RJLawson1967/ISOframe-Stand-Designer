# frozen_string_literal: true
# Ripple artwork uses Richard's uploaded UV bridge pins.
# Wave artwork stays on the bridge loaded before this file.

module ISOframe::StandDesigner
  module RippleUVArtwork
    Segment = UVArtworkBridge::Segment
    PlacementError = UVArtworkBridge::PlacementError
    EPS = UVArtworkBridge::EPS
    A = Attributes
    PATH = Constants::KEY_ARTWORK_PATH
    MAT = 'artwork_mat_name'

    def apply_ripple_artwork!(members, path, side = :front)
      model = members.first.model
      title = side.to_s == 'rear' ? 'Ripple Rear Artwork' : 'Ripple Artwork'
      ok = uv_operation(model, title) do
        apply_ripple_span!(members, path, side)
      end
      Sketchup.status_text = "Ripple artwork: one picture across #{members.size} #{members.size == 1 ? 'panel' : 'panels'}." if ok
      ok
    end

    def apply_ripple_span!(members, path, side = :front)
      ordered = ripple_chain_order(members)
      fail_with('Select a Ripple panel or FlexiLink.') if ordered.empty?
      ordered.each do |inst|
        Products::Ripple.unique_instance!(inst)
        Products::Ripple.unique_nested!(inst.definition)
      end
      ordered = ripple_chain_order(ordered)
      # Same GraphicHint strip and UV pins as a Wave wall.
      # The rear uses that same span, lined up with the front of the run.
      mat = uv_material(ordered.first.model, path)
      rows = ordered.map { |inst| [inst, ripple_run_strip(inst, side, ordered)] }
      total = rows.sum { |_, strip| strip.sum(&:length) }
      total = 1.0 if total <= 1e-9
      height = rows.map { |_, strip| strip.first.start_point.distance(strip.first.top_a.transform(strip.first.transform)).to_f }.max
      at = 0.0
      rows.each do |inst, strip|
        lo = at / total
        at += strip.sum(&:length)
        hi = at / total
        painted = ripple_kit_draw!(inst, mat, lo, hi, path, side, strip, height)
        fail_with('No GraphicHint faces found to paint.') if painted.to_i <= 0
      end
      true
    end

    def ripple_kit_hints(inst, side = :front)
      fail_with('Select a Ripple panel or FlexiLink.') unless inst && inst.valid?
      found = []
      root_tr = inst.model.edit_transform * inst.transformation
      ripple_collect_hints(inst.definition.entities, root_tr, [], found, 0)
      fail_with('Expected a GraphicHint on that Ripple panel.') if found.empty?
      rear = side.to_s == 'rear'
      picked = found.select { |row| row[:rear] == rear }
      picked = found if picked.empty? && !rear && found.size == 1
      fail_with(rear ? 'Expected a rear GraphicHint.' : 'Expected a front GraphicHint.') if picked.empty?
      picked
    end

    def ripple_collect_hints(entities, tr, labels, found, depth)
      return if entities.nil? || depth > 12
      entities.each do |ent|
        next unless container?(ent)
        child = tr * ent.transformation
        name = ent.name.to_s
        defn_name = ent.definition ? ent.definition.name.to_s : ''
        next_labels = labels + [name, defn_name]
        if name == Geometry::GROUP_GRAPHIC
          rear = next_labels.any? { |label| label.to_s =~ /rear/i }
          found << { hint: ent, transform: child, rear: rear }
        else
          ripple_collect_hints(ent.definition.entities, child, next_labels, found, depth + 1)
        end
      end
    end

    def ripple_kit_strip(inst, side = :front)
      hints = ripple_kit_hints(inst, side)
      fail_with('Expected one GraphicHint on that side.') unless hints.size == 1
      hint = hints.first[:hint]
      uv_unique(hint)
      if Products::Ripple.link_instance?(inst)
        angle = Attributes.get(inst, Constants::KEY_FLEX, 0).to_f
        # A bent sheet is no longer the straight GraphicHint. Paint it from
        # the bent faces. Do not ask for a four-corner vertical face.
        if angle.abs > 0.01
          link_graphic_strip(hint, hints.first[:transform])
        else
          begin
            graphic_strip(hint, hints.first[:transform])
          rescue StandardError
            link_graphic_strip(hint, hints.first[:transform])
          end
        end
      else
        graphic_strip(hint, hints.first[:transform])
      end
    end

    # One rear picture across the joined modules, in the same order as the front.
    def ripple_run_strip(inst, side, ordered)
      strip = ripple_kit_strip(inst, side)
      axis = ordered.first.transformation.xaxis
      strip = ripple_align_strip(strip, axis)
      ripple_paint_side!(strip, inst, side)
      strip
    end

    def ripple_align_strip(strip, axis)
      return strip if strip.nil? || strip.size < 1 || axis.nil?
      start = strip.first.start_point
      finish = strip.last.end_point
      along = (finish.x - start.x) * axis.x + (finish.y - start.y) * axis.y
      return strip if along >= 0.0
      strip.reverse.map { |seg| reverse_segment(seg) }
    end

    # Front keeps the Wave print side. The rear paints the face away from the module.
    def ripple_paint_side!(strip, inst, side)
      return strip unless side.to_s == 'rear' && inst && inst.valid?
      centre = inst.bounds.center
      strip.each do |seg|
        face = seg.face
        next unless face && face.valid?
        normal = face.normal.transform(seg.transform)
        mid = seg.start_point
        outward = Geom::Vector3d.new(mid.x - centre.x, mid.y - centre.y, mid.z - centre.z)
        facing = normal.dot(outward) >= 0.0
        seg.front = facing
      end
      strip
    end

    # Bent FlexiLink. The print face is the module side, the face that
    # starts on the viewer side of the copied module graphic.
    # A bent print face can drift a fraction off the straight quad. Keep the
    # stored picture on that face instead of dropping the whole strip.
    def bent_print_segment(face, tr)
      return nil unless face && face.valid? && face.loops.size == 1
      points = face.outer_loop.vertices.map(&:position)
      return nil if points.size < 4
      z0 = points.map { |p| p.z.to_f }.min
      z1 = points.map { |p| p.z.to_f }.max
      return nil unless (z1 - z0) > EPS
      bottom = points.select { |p| (p.z.to_f - z0).abs <= 1.mm }
      top = points.select { |p| (p.z.to_f - z1).abs <= 1.mm }
      return nil if bottom.size < 2 || top.size < 2
      a, b = bottom.minmax_by { |p| [p.x.to_f, p.y.to_f] }
      top_a = top.min_by { |p| Math.hypot(p.x - a.x, p.y - a.y) }
      top_b = top.min_by { |p| Math.hypot(p.x - b.x, p.y - b.y) }
      return nil if top_a.equal?(top_b)
      Segment.new(face, a, b, top_a, top_b, tr, true)
    rescue StandardError
      nil
    end

    def link_face_centre(seg)
      Geom::Point3d.new(
        (seg.start_point.x + seg.end_point.x) * 0.5,
        (seg.start_point.y + seg.end_point.y) * 0.5,
        (seg.start_point.z + seg.end_point.z) * 0.5
      )
    end

    # Order the bent print faces along the sheet so one picture runs end to end.
    def order_link_strip(sides)
      return sides if sides.size < 2
      centres = sides.map { |seg| link_face_centre(seg) }
      best = [0, 1]
      best_d = -1.0
      centres.each_index do |i|
        ((i + 1)...centres.size).each do |j|
          d = centres[i].distance(centres[j]).to_f
          if d > best_d
            best_d = d
            best = [i, j]
          end
        end
      end
      origin = centres[best[0]]
      axis = centres[best[1]] - centres[best[0]]
      axis = Geom::Vector3d.new(1, 0, 0) if axis.length < 1.0e-9
      ordered = sides.sort_by do |seg|
        centre = link_face_centre(seg)
        (centre.x - origin.x) * axis.x + (centre.y - origin.y) * axis.y
      end
      ordered.each_with_index.map do |seg, index|
        nxt = ordered[index + 1]
        prev = ordered[index - 1] if index > 0
        target = nxt ? link_face_centre(nxt) : link_face_centre(prev)
        start_d = seg.start_point.distance(target)
        end_d = seg.end_point.distance(target)
        if nxt
          end_d > start_d ? reverse_segment(seg) : seg
        else
          start_d > end_d ? reverse_segment(seg) : seg
        end
      end
    end

    def link_graphic_strip(group, tr)
      faces = group.definition.entities.grep(Sketchup::Face)
      walls = faces.select { |f| f.normal.z.abs < 0.2 }.map { |f| bent_print_segment(f, tr) }.compact
      # Thin caps stay out of the picture. The end flats stay in, so they
      # are painted with the same picture and do not read as blank stripes.
      _caps, sides = walls.partition { |s| (s.a.distance(s.b).to_f * 25.4) <= 4.05 }
      fail_with('No FlexiLink print faces.') if sides.empty?
      viewer = sides.select { |s| s.face.normal.transform(tr).y < 0 }
      # A bend turns some print faces away from local -Y. Keep the longer skin.
      viewer = sides if viewer.size < (sides.size / 2.0)
      strip = order_link_strip(viewer)
      strip.each do |seg|
        outward = seg.face.normal.transform(tr)
        seg.front = outward.y < 0 || (outward.y.abs < 0.2 && seg.face.normal.y < 0)
      end
      fail_with('No FlexiLink print faces.') if strip.empty?
      strip
    end

    def ripple_kit_draw!(inst, mat, lo, hi, path, side = :front, strip = nil, height = nil)
      strip ||= ripple_kit_strip(inst, side)
      hint = ripple_kit_hints(inst, side).first[:hint]
      restore_plain_wall_faces!(hint.definition.entities.grep(Sketchup::Face), inst.model)
      height ||= strip.first.start_point.distance(strip.first.top_a.transform(strip.first.transform)).to_f
      total = strip.sum(&:length)
      total = 1.0 if total <= 1e-9
      offset = 0.0
      strip.each do |seg|
        u = lo + (hi - lo) * offset / total
        offset += seg.length
        r = lo + (hi - lo) * offset / total
        v = seg.start_point.distance(seg.top_a.transform(seg.transform)).to_f / height
        pin_ripple_face!(seg, mat, u, r, v)
      end
      ripple = Products::Ripple
      A.set_many(inst, {
        ripple::KEY_ART => path.to_s,
        PATH => path.to_s,
        MAT => mat.name,
        'artwork_u0' => lo,
        'artwork_u1' => hi,
        'artwork_v0' => 0.0,
        'artwork_v1' => strip.first.a.distance(strip.first.top_a).to_f / height,
        'artwork_panel_h_mm' => height * 25.4,
        'ripple_art_side' => side.to_s
      })
      hide_ripple_seams!(hint)
      strip.size
    end

    # Use the uploaded bridge pin. A bent face can reject those three points,
    # so pin the same slice from the face corners.
    def pin_ripple_face!(seg, mat, u, r, v)
      uv_pin(seg.face, mat, seg.front, [[seg.a, u, 0], [seg.b, r, 0], [seg.top_a, u, v]])
    rescue StandardError
      pin_bent_face!(seg, mat, u, r, v)
    end

    def pin_bent_face!(seg, mat, u, r, v)
      face = seg.face
      pts = face.outer_loop.vertices.map(&:position)
      return if pts.size < 3
      span = seg.a.distance(seg.b).to_f
      span = 1.0e-6 if span < 1.0e-9
      z0 = pts.map { |p| p.z.to_f }.min
      z1 = pts.map { |p| p.z.to_f }.max
      height = z1 - z0
      height = 1.0e-6 if height < 1.0e-9
      samples = pts.map do |point|
        along = point.distance(seg.a).to_f / span
        along = 0.0 if along < 0.0
        along = 1.0 if along > 1.0
        { point: point, u: u + (r - u) * along, v: (point.z.to_f - z0) / height }
      end
      pins = samples.first(3).flat_map { |sample| [sample[:point], Geom::Point3d.new(sample[:u], sample[:v], 0)] }
      face.material = mat if seg.front
      face.back_material = mat unless seg.front
      face.position_material(mat, pins, seg.front)
    rescue StandardError
      nil
    end

    def hide_ripple_seams!(hint)
      return unless hint && hint.valid?
      ents = hint.respond_to?(:definition) && hint.definition ? hint.definition.entities : hint.entities
      return unless ents
      ents.grep(Sketchup::Edge).each do |edge|
        next unless edge && edge.valid?
        edge.soft = true
        edge.hidden = true
        edge.smooth = false
      end
    rescue StandardError
      nil
    end
  end

  Artwork.singleton_class.prepend(RippleUVArtwork) unless Artwork.singleton_class < RippleUVArtwork
end
