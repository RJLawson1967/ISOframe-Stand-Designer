# frozen_string_literal: true
# Rotate artwork 90 degrees clockwise on a highlighted graphic.
# Loaded after the UV kit so a later rebuild can put the turn back.
# The kit paint path itself is not changed.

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
          targets.each do |inst|
            turned += 1 if rotate_instance!(inst)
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
            inst = graphic_instance(ent)
            found << inst if inst
          end
        end
        path = model.respond_to?(:active_path) ? model.active_path : nil
        if path
          path.reverse_each do |ent|
            inst = graphic_instance(ent)
            if inst
              found << inst
              break
            end
          end
        end
        found.uniq
      rescue StandardError
        []
      end

      def graphic_instance(ent)
        return nil unless ent && ent.valid?
        return ent if ent.is_a?(Sketchup::ComponentInstance) && artwork_host?(ent)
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

      def rotate_instance!(inst)
        return false unless inst && inst.valid?
        Artwork.unique_artwork_tree!(inst)
        faces = artwork_faces(inst)
        return false if faces.empty?
        faces.each { |face| rotate_face_clockwise!(face) }
        turns = Attributes.get(inst, KEY_TURNS, '0').to_i
        Attributes.set(inst, KEY_TURNS, ((turns + 1) % 4).to_s)
        true
      end

      def reapply_turns!(inst)
        return unless inst && inst.valid?
        turns = Attributes.get(inst, KEY_TURNS, '0').to_i % 4
        return if turns <= 0
        Artwork.unique_artwork_tree!(inst)
        artwork_faces(inst).each do |face|
          turns.times { rotate_face_clockwise!(face) }
        end
      rescue StandardError
        nil
      end

      def artwork_faces(inst)
        Artwork.collect_faces_deep(inst.definition, 0).select do |face|
          face && face.valid? && Artwork.plugin_artwork_face?(face)
        end
      rescue StandardError
        []
      end

      # Clockwise as seen on the face: the picture's top edge moves to the right.
      def rotate_face_clockwise!(face)
        rotated = false
        rotated = rotate_side!(face, true) || rotated if textured?(face.material)
        rotated = rotate_side!(face, false) || rotated if textured?(face.back_material)
        rotated
      end

      def textured?(mat)
        mat && mat.respond_to?(:texture) && mat.texture
      rescue StandardError
        false
      end

      def rotate_side!(face, front)
        return false unless face.respond_to?(:get_UVHelper) && face.respond_to?(:position_material)
        mat = front ? face.material : face.back_material
        return false unless textured?(mat)
        pts = face_points(face)
        return false if pts.size < 3
        helper = face.get_UVHelper(front, !front)
        samples = pts.map do |point|
          uvq = front ? helper.get_front_UVQ(point) : helper.get_back_UVQ(point)
          q = uvq.q.to_f
          q = 1.0 if q.abs < 1.0e-12
          { point: point, u: uvq.u.to_f / q, v: uvq.v.to_f / q }
        end
        us = samples.map { |sample| sample[:u] }
        vs = samples.map { |sample| sample[:v] }
        umin, umax = us.min, us.max
        vmin, vmax = vs.min, vs.max
        return false if (umax - umin).abs < 1.0e-9 || (vmax - vmin).abs < 1.0e-9
        samples.each do |sample|
          u = sample[:u]
          v = sample[:v]
          sample[:u] = umin + ((v - vmin) / (vmax - vmin)) * (umax - umin)
          sample[:v] = vmax - ((u - umin) / (umax - umin)) * (vmax - vmin)
        end
        bl = samples.min_by { |sample| sample[:point].x.to_f + sample[:point].y.to_f + sample[:point].z.to_f }
        br = samples.max_by { |sample| sample[:point].x.to_f - sample[:point].z.to_f }
        tl = samples.max_by { |sample| sample[:point].z.to_f - sample[:point].x.to_f }
        picked = [bl, br, tl].uniq { |sample| sample[:point] }
        return false if picked.size < 3
        pins = [bl, br, tl].flat_map do |sample|
          [sample[:point], Geom::Point3d.new(sample[:u], sample[:v], 0)]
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
