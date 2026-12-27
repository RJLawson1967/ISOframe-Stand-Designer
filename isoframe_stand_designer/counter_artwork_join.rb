# frozen_string_literal: true
# Counter artwork join at the rear centre.
# Loaded after the UV kit. The kit files stay unchanged.
# Closed Wave counter wraps start at the rear centre so the picture
# centres on the front. Shelf counters have an open wrap at the rear
# opening; those start at the centre of that opening, including the
# large circular shelf counter whose opening is not on the +Y axis.

module ISOframe
  module StandDesigner
    module CounterArtworkJoin
      module_function

      EPS = 0.01 / 25.4

      def wave_counter?(counter)
        return false unless counter && counter.valid?
        defined?(Counters) && Counters.counter_instance?(counter)
      rescue StandardError
        false
      end

      # Every Wave freestanding counter, with or without a shelf.
      def without_shelf?(counter)
        wave_counter?(counter)
      end

      def rectangular?(counter)
        return false unless wave_counter?(counter)
        kind = Counters.counter_kind(counter).to_s
        return true if kind.include?('rectangular')
        name = "#{counter.name} #{counter.definition.name}"
        name =~ /rectangular/i
      rescue StandardError
        false
      end

      def centre_rear_join!(counter)
        return 0 unless rectangular?(counter)
        rows = wrap_rows(counter)
        return 0 if rows.empty?
        rail = longest_rail(rows)
        return 0 unless rail && rail_length(rail) > 400.mm
        rail, closed = prepare_rail(rail)
        return 0 unless rail && rail.size >= 3
        # Shelf copies already open at the rear centre. Leave that kit paint.
        return 0 unless closed
        rear = rear_centre_point(rail)
        return 0 unless rear
        rail = start_at_rear_centre(rail, rear)
        return 0 unless rail && rail.size >= 3
        area = (rail + [rail.first]).each_cons(2).sum { |a, b| a.x.to_f * b.y.to_f - b.x.to_f * a.y.to_f }
        rail = rail.reverse if area < 0
        rail = rail + [rail.first]
        total = rail_length(rail)
        return 0 if total <= 0.0
        mat = wrap_material(counter, rows)
        return 0 unless mat && mat.texture
        mirror = mirrored?(counter)
        painted = 0
        rows.each do |face, pts, ps, tr, z, h|
          next unless face && face.valid?
          next if (z - rail.first.z).abs > 0.1.mm
          us = ps.map { |p| u_along(rail, total, p) }
          next if us.any?(&:nil?)
          us = us.map { |u| u < 0.5 ? u + 1.0 : u } if us.max - us.min > 0.5
          a, b = us.each_index.minmax_by { |i| us[i] }
          next if us[a] == us[b]
          tangent = ps[b] - ps[a]
          right = tangent.cross(Geom::Vector3d.new(0, 0, 1))
          normal = (ps[1] - ps[0]).cross(ps[2] - ps[0])
          front = normal.dot(right) > 0
          front = !front if (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(face.normal) < 0
          front = !front if tr.xaxis.cross(tr.yaxis).dot(tr.zaxis) < 0
          span = h - z
          next if span.abs < EPS
          triples = pts.each_index.map do |i|
            u = mirror ? 1.0 - us[i] : us[i]
            v = (ps[i].z.to_f - z) / span
            [pts[i], u, v]
          end
          painted += 1 if pin_face(face, mat, true, triples.first(3))
          painted += 1 if pin_face(face, mat, false, triples.first(3))
        end
        puts "[ISOframe] Rectangular counter rear join painted=#{painted}"
        painted
      rescue StandardError => e
        puts "[ISOframe] Counter rear join left as painted: #{e.class}: #{e.message}"
        0
      end

      def wrap_rows(counter)
        rows = []
        collect_wrap_faces(counter, Geom::Transformation.new, rows, 0)
        rows
      end

      def collect_wrap_faces(node, tr, rows, depth)
        return if node.nil? || depth > 16
        ents = if node.is_a?(Sketchup::Group)
                 node.entities
               elsif node.respond_to?(:definition) && node.definition
                 node.definition.entities
               end
        return unless ents
        ents.each do |e|
          next unless e && e.valid?
          if e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance)
            label = e.name.to_s
            label = "#{label} #{e.definition.name}" if e.respond_to?(:definition) && e.definition
            next if label =~ /bracket|beam|support|shelf panel|table ?top/i
            collect_wrap_faces(e, tr * e.transformation, rows, depth + 1)
          elsif e.is_a?(Sketchup::Face)
            pts = e.outer_loop.vertices.map(&:position)
            next if pts.size < 3
            world = pts.map { |p| p.transform(tr) }
            z, h = world.map { |p| p.z.to_f }.minmax
            next unless ((h - z) - 843.mm).abs < 0.8.mm
            next unless world.all? { |p| [h - p.z, p.z - z].min < EPS }
            rows << [e, pts, world, tr, z, h]
          end
        end
      end

      def longest_rail(rows)
        if defined?(Artwork) && Artwork.respond_to?(:uv_rails)
          bands = rows.group_by { |r| [r[4], r[5]].map { |x| (x * 254).round } }
          rails = bands.values.flat_map { |band| Artwork.uv_rails(band) }
          return rails.max_by { |r| rail_length(r) }
        end
        edges = {}
        rows.each do |_, _, ps, _, z, _|
          bot = ps.select { |p| (p.z - z).abs < EPS }
          uniq = []
          bot.each do |p|
            uniq << p unless uniq.any? { |q| point_key(q) == point_key(p) }
          end
          next unless uniq.size >= 2
          a, b = uniq[0], uniq[1]
          next if a.distance(b).to_f <= 4.mm
          edges[[point_key(a), point_key(b)].sort] = [a, b]
        end
        rails = []
        until edges.empty?
          rail = edges.delete(edges.keys.first)
          2.times do
            loop do
              k = point_key(rail.last)
              hits = edges.keys.select { |pair| pair.include?(k) }
              break unless hits.size == 1
              rail << edges.delete(hits.first).find { |p| point_key(p) != k }
            end
            rail.reverse!
          end
          rails << rail
        end
        rails.max_by { |r| rail_length(r) }
      end

      def prepare_rail(rail)
        closed = close_rail(rail)
        return [closed, true] if closed
        body = rail.dup
        body.pop if body.size > 1 && point_key(body.first) == point_key(body.last)
        return [nil, false] if body.size < 3
        return [nil, false] if body.first.distance(body.last).to_f <= 1.mm
        [body, false]
      end

      def rear_centre_point(rail)
        xs = rail.map { |p| p.x.to_f }
        cx = (xs.min + xs.max) * 0.5
        hits = []
        rail.each_index do |i|
          a = rail[i]
          b = rail[(i + 1) % rail.size]
          ax = a.x.to_f
          bx = b.x.to_f
          next if (ax - cx) * (bx - cx) > 0.0
          if (bx - ax).abs < 1.0e-9
            hits << a if (ax - cx).abs <= 0.05.mm
            next
          end
          t = (cx - ax) / (bx - ax)
          next if t < -1.0e-6 || t > 1.0 + 1.0e-6
          y = a.y.to_f + t * (b.y.to_f - a.y.to_f)
          z = a.z.to_f + t * (b.z.to_f - a.z.to_f)
          hits << Geom::Point3d.new(cx, y, z)
        end
        return nil if hits.empty?
        hits.max_by { |p| p.y.to_f }
      end

      def start_at_rear_centre(rail, rear)
        idx = rail.each_index.min_by { |i| rail[i].distance(rear).to_f }
        if idx && rail[idx].distance(rear).to_f <= 0.2.mm
          return rail.rotate(idx)
        end
        insert_at = nil
        rail.each_index do |i|
          a = rail[i]
          b = rail[(i + 1) % rail.size]
          next unless point_on_segment?(rear, a, b)
          insert_at = i
          break
        end
        return nil unless insert_at
        # Continue past the rear centre along the rail. Starting back on the
        # previous vertex walks the rear edge twice and leaves the picture off centre.
        nxt = (insert_at + 1) % rail.size
        opened = rail.rotate(nxt)
        [rear] + opened
      end

      # Shelf wraps stop at the two sides of the rear opening. The picture
      # starts at the centre of that opening so the front stays centred.
      def start_open_at_rear_centre(rail)
        a = rail.first
        b = rail.last
        rear = Geom::Point3d.new(
          (a.x.to_f + b.x.to_f) * 0.5,
          (a.y.to_f + b.y.to_f) * 0.5,
          (a.z.to_f + b.z.to_f) * 0.5
        )
        [rear] + rail
      end

      def point_on_segment?(point, a, b)
        ab = a.distance(b).to_f
        return false if ab <= EPS
        (a.distance(point).to_f + point.distance(b).to_f - ab).abs <= 0.2.mm
      end

      def wrap_material(counter, rows)
        name = Attributes.get(counter, 'uv_wrap_material', '').to_s
        mat = counter.model.materials[name] if counter.model && !name.empty?
        return mat if mat && mat.texture
        rows.each do |face, _pts, _ps, _tr, _z, _h|
          next unless face && face.valid?
          [face.material, face.back_material].each do |candidate|
            return candidate if candidate && candidate.texture
          end
        end
        nil
      rescue StandardError
        nil
      end

      def close_rail(rail)
        return nil unless rail && rail.size >= 3
        return rail[0...-1] if point_key(rail.first) == point_key(rail.last)
        return rail if rail.first.distance(rail.last).to_f <= 1.mm
        nil
      end

      def u_along(rail, total, point)
        return nil if total.to_f <= 0.0
        best = nil
        covered = 0.0
        rail.each_cons(2) do |a, b|
          ab = a.distance(b).to_f
          if ab > EPS
            t = ((point.x - a.x) * (b.x - a.x) + (point.y - a.y) * (b.y - a.y)) / (ab * ab)
            t = 0.0 if t < 0.0
            t = 1.0 if t > 1.0
            px = a.x + (b.x - a.x) * t
            py = a.y + (b.y - a.y) * t
            dist = Math.hypot(point.x - px, point.y - py)
            if best.nil? || dist < best[0]
              best = [dist, (covered + ab * t) / total]
            end
          end
          covered += ab
        end
        return nil unless best && best[0] <= 8.mm
        best[1]
      end

      def closed_rail?(rail)
        rail && rail.size >= 3 && point_key(rail.first) == point_key(rail.last)
      end

      def rail_length(rail)
        rail.each_cons(2).sum { |a, b| a.distance(b).to_f }
      end

      def point_key(p)
        [(p.x.to_f * 10000).round, (p.y.to_f * 10000).round]
      end

      def mirrored?(counter)
        tr = counter.model.edit_transform * counter.transformation
        tr.xaxis.cross(tr.yaxis).dot(tr.zaxis) < 0
      rescue StandardError
        false
      end

      def pin_face(face, mat, front, triples)
        return false unless face.respond_to?(:position_material)
        states = []
        face.edges.each do |edge|
          next unless edge && edge.valid?
          states << [edge, edge.soft?, edge.smooth?]
          edge.soft = false
          edge.smooth = false
        end
        pins = triples.flat_map { |p, u, v| [p, Geom::Point3d.new(u, v, 0)] }
        face.clear_texture_projection(front) if face.respond_to?(:texture_projected?) && face.texture_projected?(front)
        front ? face.material = mat : face.back_material = mat
        ok = face.position_material(mat, pins, front)
        ok != false
      ensure
        Array(states).each do |edge, soft, smooth|
          next unless edge && edge.valid?
          edge.soft = soft
          edge.smooth = smooth
        rescue StandardError
          nil
        end
      end
    end

    module CounterArtworkJoinWrap
      def map_counter_instance!(counter_inst, image_path)
        painted = super
        if painted.to_i > 0 && CounterArtworkJoin.rectangular?(counter_inst)
          CounterArtworkJoin.centre_rear_join!(counter_inst)
        end
        painted
      end
    end

    Artwork.singleton_class.prepend(CounterArtworkJoinWrap) unless Artwork.singleton_class < CounterArtworkJoinWrap
  end
end
