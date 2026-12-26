# frozen_string_literal: true
# Rotate artwork 90 degrees clockwise on a highlighted graphic.
# Loaded after the UV kit so a later rebuild can put the turn back.
# The kit paint path itself is not changed.
# A highlighted face, table, counter, or wall is enough. Joined Wave and
# Lumen faces turn as one continuous wall.

module ISOframe
  module StandDesigner
    module ArtworkRotate
      module_function

      KEY_TURNS = 'artwork_quarter_turns'

      def rotate_selected!
        return false unless License.require_active!
        model = Sketchup.active_model
        targets = highlighted_graphics(model)
        if targets.empty?
          UI.messagebox('Highlight a graphic, then Rotate artwork.')
          return false
        end
        model.start_operation('Rotate artwork', true)
        begin
          turned = 0
          seen = {}
          targets.each do |inst|
            hosts = expand_joined(inst).select { |host| host && host.valid? && !seen[host.entityID] }
            hosts.each { |host| seen[host.entityID] = true }
            turned += rotate_run!(hosts)
          end
          model.commit_operation
          if turned <= 0
            UI.messagebox('That graphic has no artwork to rotate.')
            return false
          end
          Sketchup.status_text = "Rotate artwork: turned #{turned} #{turned == 1 ? 'graphic' : 'graphics'} 90 degrees clockwise."
          true
        rescue StandardError => e
          model.abort_operation
          UI.messagebox("Rotate artwork failed:\n#{e.message}")
          false
        end
      end

      def highlighted_graphics(model)
        return [] unless model
        found = []
        if model.respond_to?(:selection)
          model.selection.each do |ent|
            found.concat(hosts_for(ent, model))
          end
        end
        path = model.respond_to?(:active_path) ? model.active_path : nil
        if path
          path.reverse_each do |ent|
            hosts = hosts_for(ent, model)
            unless hosts.empty?
              found.concat(hosts)
              break
            end
          end
        end
        found.uniq
      rescue StandardError
        []
      end

      def hosts_for(ent, model)
        return [] unless ent && ent.valid?
        return [ent] if ent.is_a?(Sketchup::ComponentInstance) && artwork_host?(ent)
        parent = parent_host(ent, model)
        parent ? [parent] : []
      end

      def parent_host(ent, model)
        path = model.respond_to?(:active_path) ? model.active_path : nil
        if path
          path.reverse_each do |item|
            return item if item.is_a?(Sketchup::ComponentInstance) && artwork_host?(item)
          end
        end
        node = ent
        16.times do
          break unless node
          if node.is_a?(Sketchup::ComponentInstance) && artwork_host?(node)
            return node
          end
          owner = node.respond_to?(:parent) ? node.parent : nil
          if owner.is_a?(Sketchup::ComponentDefinition)
            hit = instance_holding(owner, model)
            return hit if hit
          end
          node = owner
        end
        nil
      rescue StandardError
        nil
      end

      # Prefer the instance that actually carries the artwork. A shared
      # definition can list an unpainted copy first.
      def instance_holding(defn, model)
        return nil unless defn && defn.respond_to?(:instances)
        hosts = defn.instances.select { |inst| inst && inst.valid? && artwork_host?(inst) }
        painted = hosts.find { |inst| artwork_faces_with_transform(inst).any? }
        painted || hosts.first
      rescue StandardError
        nil
      end

      def artwork_host?(ent)
        return false unless ent.is_a?(Sketchup::ComponentInstance)
        return true if defined?(Tables) && Tables.table_instance?(ent)
        return true if Artwork.counter_artwork_target?(ent)
        return true if Artwork.wave_module?(ent)
        type = Attributes.get(ent, Constants::KEY_TYPE).to_s
        return true if type == Constants::TYPE_FABRIC_WALL
        return true if defined?(Products::Lumen::Geometry) && Products::Lumen::Geometry.lumen_module?(ent)
        kind = Attributes.get(ent, 'ripple_kind').to_s
        %w[panel link double].include?(kind)
      rescue StandardError
        false
      end

      def expand_joined(inst)
        return [] unless inst && inst.valid?
        if Artwork.wave_module?(inst) && defined?(WallGraph)
          wall = Attributes.get(inst, Constants::KEY_WALL).to_s
          mods = wall.empty? ? [] : WallGraph.modules_on_wall(inst.model, wall)
          return mods unless mods.empty?
        end
        if defined?(Products::SheetArtwork) && Products::SheetArtwork.lumen?(inst)
          return Products::SheetArtwork.expand_lumen_run(inst.model, [inst])
        end
        [inst]
      rescue StandardError
        [inst]
      end

      # One click turns the whole joined run. Each face is not turned on its own.
      def rotate_run!(hosts)
        hosts = Array(hosts).select { |host| host && host.valid? }
        return 0 if hosts.empty?
        hosts.each { |host| Artwork.unique_artwork_tree!(host) }
        faces = hosts.flat_map { |host| artwork_faces_with_transform(host) }
        return 0 if faces.empty?
        bounds = run_uv_bounds(faces)
        return 0 unless bounds
        turned = 0
        faces.each do |face, tr|
          turned += 1 if rotate_face_clockwise!(face, tr, bounds)
        end
        return 0 if turned <= 0
        hosts.each do |host|
          turns = Attributes.get(host, KEY_TURNS, '0').to_i
          Attributes.set(host, KEY_TURNS, ((turns + 1) % 4).to_s)
        end
        hosts.size
      end

      def artwork_faces_with_transform(inst, tr = nil, depth = 0)
        return [] if inst.nil? || depth > 16
        tr ||= Geom::Transformation.new
        ents = if inst.is_a?(Sketchup::Group)
                 inst.entities
               elsif inst.respond_to?(:definition) && inst.definition
                 inst.definition.entities
               end
        return [] unless ents
        found = []
        ents.each do |ent|
          next unless ent && ent.valid?
          if ent.is_a?(Sketchup::Face)
            found << [ent, tr] if artwork_face?(ent)
          elsif ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
            found.concat(artwork_faces_with_transform(ent, tr * ent.transformation, depth + 1))
          end
        end
        found
      rescue StandardError
        []
      end

      def rotate_instance!(inst)
        return false unless inst && inst.valid?
        Artwork.unique_artwork_tree!(inst)
        faces = artwork_faces(inst)
        return false if faces.empty?
        turned = 0
        faces.each { |face| turned += 1 if rotate_face_clockwise!(face) }
        return false if turned <= 0
        turns = Attributes.get(inst, KEY_TURNS, '0').to_i
        Attributes.set(inst, KEY_TURNS, ((turns + 1) % 4).to_s)
        true
      end

      # After a rebuild, turn this graphic again. A joined wall uses the
      # whole run's UV bounds, and only this module's faces are turned, so
      # each module in the run puts its own share back once.
      def reapply_turns!(inst)
        return unless inst && inst.valid?
        turns = Attributes.get(inst, KEY_TURNS, '0').to_i % 4
        return if turns <= 0
        hosts = expand_joined(inst).select { |host| host && host.valid? }
        hosts = [inst] if hosts.empty?
        hosts.each { |host| Artwork.unique_artwork_tree!(host) }
        run_faces = hosts.flat_map { |host| artwork_faces_with_transform(host) }
        bounds = run_uv_bounds(run_faces)
        return unless bounds
        artwork_faces_with_transform(inst).each do |face, tr|
          turns.times { rotate_face_clockwise!(face, tr, bounds) }
        end
      rescue StandardError
        nil
      end

      def artwork_faces(inst)
        Artwork.collect_faces_deep(inst.definition, 0).select do |face|
          face && face.valid? && artwork_face?(face)
        end
      rescue StandardError
        []
      end

      def artwork_face?(face)
        return true if Artwork.plugin_artwork_face?(face)
        textured?(side_material(face, true)) || textured?(side_material(face, false))
      rescue StandardError
        false
      end

      # Place artwork writes the picture onto the face. If the face itself is
      # blank, the picture can still be showing from the group or instance.
      def side_material(face, front)
        mat = front ? face.material : face.back_material
        return mat if textured?(mat)
        inherited = inherited_material(face)
        return inherited if textured?(inherited)
        mat
      rescue StandardError
        front ? face.material : face.back_material
      end

      def inherited_material(face)
        owner = face.respond_to?(:parent) ? face.parent : nil
        parent = owner.respond_to?(:parent) ? owner.parent : nil
        return parent.material if parent && parent.respond_to?(:material) && textured?(parent.material)
        nil
      rescue StandardError
        nil
      end

      # Clockwise as seen on the face: the picture's top edge moves to the right.
      def run_uv_bounds(faces)
        us = []
        vs = []
        faces.each do |face, _tr|
          [true, false].each do |front|
            next unless textured?(side_material(face, front))
            samples = uv_samples(face, front)
            samples.each do |sample|
              us << sample[:u]
              vs << sample[:v]
            end
          end
        end
        return nil if us.empty?
        bounds = [us.min, us.max, vs.min, vs.max]
        return nil if (bounds[1] - bounds[0]).abs < 1.0e-9 || (bounds[3] - bounds[2]).abs < 1.0e-9
        bounds
      rescue StandardError
        nil
      end

      def rotate_face_clockwise!(face, tr = nil, bounds = nil)
        rotated = false
        rotated = rotate_side!(face, true, tr, bounds) || rotated if textured?(side_material(face, true))
        rotated = rotate_side!(face, false, tr, bounds) || rotated if textured?(side_material(face, false))
        rotated
      end

      def textured?(mat)
        mat && mat.respond_to?(:texture) && mat.texture
      rescue StandardError
        false
      end

      def rotate_side!(face, front, tr = nil, bounds = nil)
        return false unless face.respond_to?(:position_material)
        mat = side_material(face, front)
        return false unless textured?(mat)
        face.material = mat if front && face.material != mat
        face.back_material = mat if !front && face.back_material != mat
        samples = uv_samples(face, front)
        return false if samples.size < 3
        us = samples.map { |sample| sample[:u] }
        vs = samples.map { |sample| sample[:v] }
        umin, umax, vmin, vmax = bounds || [us.min, us.max, vs.min, vs.max]
        return false if (umax - umin).abs < 1.0e-9 || (vmax - vmin).abs < 1.0e-9
        samples.each do |sample|
          u = sample[:u]
          v = sample[:v]
          # Clockwise: the top of the picture moves to the right.
          sample[:u] = umin + ((vmax - v) / (vmax - vmin)) * (umax - umin)
          sample[:v] = vmin + ((u - umin) / (umax - umin)) * (vmax - vmin)
        end
        corners = pin_corners(samples)
        return false unless corners
        pins = corners.flat_map do |sample|
          [sample[:point], Geom::Point3d.new(sample[:u], sample[:v], 1)]
        end
        soften = harden_edges(face)
        begin
          ok = face.position_material(mat, pins, front)
        ensure
          restore_edges(soften)
        end
        ok != false
      rescue StandardError
        false
      end

      def uv_samples(face, front)
        pts = face_points(face)
        return [] if pts.size < 3
        helper = nil
        if face.respond_to?(:get_UVHelper)
          begin
            helper = face.get_UVHelper(front, !front)
          rescue StandardError
            helper = nil
          end
        end
        samples = pts.map do |point|
          uv = read_uv(helper, point, front)
          { point: point, u: uv[0], v: uv[1] }
        end
        us = samples.map { |sample| sample[:u] }
        vs = samples.map { |sample| sample[:v] }
        if us.any?(&:nil?) || vs.any?(&:nil?) || us.size < 3 ||
           (us.max - us.min).abs < 1.0e-9 || (vs.max - vs.min).abs < 1.0e-9
          samples = geometric_uv_samples(pts)
        end
        samples
      rescue StandardError
        geometric_uv_samples(face_points(face))
      end

      def read_uv(helper, point, front)
        return [nil, nil] unless helper
        uvq = front ? helper.get_front_UVQ(point) : helper.get_back_UVQ(point)
        q = uvq.q.to_f
        q = 1.0 if q.abs < 1.0e-12
        [uvq.u.to_f / q, uvq.v.to_f / q]
      rescue StandardError
        [nil, nil]
      end

      # When the placed UVs cannot be read, turn the picture from the face
      # itself: U across the face, V up it. Place artwork maps that way.
      def geometric_uv_samples(pts)
        return [] if pts.nil? || pts.size < 3
        xs = pts.map { |p| p.x.to_f }
        ys = pts.map { |p| p.y.to_f }
        zs = pts.map { |p| p.z.to_f }
        across = (xs.max - xs.min) >= (ys.max - ys.min) ? xs : ys
        a0, a1 = across.min, across.max
        z0, z1 = zs.min, zs.max
        return [] if (a1 - a0).abs < 1.0e-9 || (z1 - z0).abs < 1.0e-9
        pts.each_with_index.map do |point, i|
          { point: point, u: (across[i] - a0) / (a1 - a0), v: (zs[i] - z0) / (z1 - z0) }
        end
      end

      def pin_corners(samples)
        bl = samples.min_by { |sample| sample[:u].to_f + sample[:v].to_f }
        br = samples.max_by { |sample| sample[:u].to_f - sample[:v].to_f }
        tl = samples.max_by { |sample| sample[:v].to_f - sample[:u].to_f }
        picked = [bl, br, tl].uniq { |sample| sample[:point] }
        return nil if picked.size < 3
        [bl, br, tl]
      end

      def face_points(face)
        if face.respond_to?(:outer_loop) && face.outer_loop
          pts = face.outer_loop.vertices.map(&:position)
          return pts if pts.size >= 3
        end
        return face.vertices.map(&:position) if face.respond_to?(:vertices)
        []
      end

      def harden_edges(face)
        return [] unless face.respond_to?(:edges)
        face.edges.map do |edge|
          next unless edge && edge.valid?
          state = [edge, edge.soft?, edge.smooth?]
          edge.soft = false
          edge.smooth = false
          state
        end.compact
      rescue StandardError
        []
      end

      def restore_edges(states)
        Array(states).each do |edge, soft, smooth|
          next unless edge && edge.valid?
          edge.soft = soft
          edge.smooth = smooth
        rescue StandardError
          nil
        end
      end
    end

    module ArtworkRotateReapply
      def reapply_after_rebuild!(inst)
        result = super
        ArtworkRotate.reapply_turns!(inst)
        result
      end

      def reapply_table_instance!(table_inst)
        result = super
        ArtworkRotate.reapply_turns!(table_inst)
        result
      end

      def reapply_wall!(model, wall_id)
        result = super
        if defined?(WallGraph)
          WallGraph.modules_on_wall(model, wall_id).each { |inst| ArtworkRotate.reapply_turns!(inst) }
        end
        result
      end
    end

    Artwork.singleton_class.prepend(ArtworkRotateReapply) unless Artwork.singleton_class < ArtworkRotateReapply
  end
end
