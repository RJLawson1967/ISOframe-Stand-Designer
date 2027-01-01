# frozen_string_literal: true
# Oval shelving artwork. One picture covers the five graphic sections of one
# oval module. Wave wall artwork stays on the UV kit path.

module ISOframe
  module StandDesigner
    module OvalArtwork
      module_function

      MAT = 'artwork_mat_name'
      PATH = Constants::KEY_ARTWORK_PATH

      def oval?(inst)
        Products::Wave::OvalShelving.oval?(inst)
      rescue StandardError
        false
      end

      def selected_ovals(model)
        SelectionUtil.wave_modules_in_selection(model).select { |inst| oval?(inst) }
      end

      def wall_ovals(model, wall_id)
        WallGraph.modules_on_wall(model, wall_id).select { |inst| oval?(inst) }
      end

      def wall_waves(model, wall_id)
        WallGraph.modules_on_wall(model, wall_id).reject { |inst| oval?(inst) }
      end

      # One oval module is one picture across its five sections.
      def apply_modules!(model, mods, image_path)
        path = Artwork.normalize_image_path(image_path)
        raise 'File not found.' unless path && File.file?(path)
        mat = model.materials.add('ISOframe Artwork UV')
        mat.texture = path
        raise 'Texture load failed.' unless mat.texture
        mods.each { |inst| paint_module!(inst, mat, path) }
        true
      end

      def paint_module!(inst, mat, path)
        raise 'Unlock the module first.' if inst.locked?
        Geometry.force_unique_definition!(inst) if Geometry.respond_to?(:force_unique_definition!)
        defn = inst.definition
        Products::Wave::OvalShelving.ensure_graphics!(defn)
        groups = Products::Wave::OvalShelving.graphic_groups(defn)
        names = Products::Wave::OvalShelving::GRAPHIC_NAMES
        missing = names.reject { |name| groups.any? { |group| group.name.to_s == name } }
        raise "Oval shelving is missing #{missing.join(', ')}." unless missing.empty?
        z0 = nil
        z1 = nil
        groups.each do |group|
          group.entities.grep(Sketchup::Face).each do |face|
            face.vertices.each do |vertex|
              z = vertex.position.z.to_f
              z0 = z if z0.nil? || z < z0
              z1 = z if z1.nil? || z > z1
            end
          end
        end
        raise 'Oval shelving graphic faces have no height.' if z0.nil? || z1.nil? || (z1 - z0).abs < 1e-6
        names.each do |name|
          group = groups.find { |item| item.name.to_s == name }
          paint_group!(group, mat, z0, z1)
        end
        Attributes.set_many(inst, {
          MAT => mat.name,
          PATH => path.to_s,
          'artwork_u0' => 0.0,
          'artwork_u1' => 1.0,
          'artwork_v0' => 0.0,
          'artwork_v1' => 1.0
        })
        true
      end

      def paint_group!(group, mat, z0, z1)
        faces = group.entities.grep(Sketchup::Face)
        raise "#{group.name} has no paintable face." if faces.empty?
        xs = []
        faces.each do |face|
          face.vertices.each { |vertex| xs << vertex.position.x.to_f }
        end
        x0 = xs.min
        x1 = xs.max
        raise "#{group.name} has no width." if (x1 - x0).abs < 1e-6
        faces.each { |face| paint_face!(face, mat, x0, x1, z0, z1) }
      end

      def paint_face!(face, mat, x0, x1, z0, z1)
        pts = face.outer_loop.vertices.map(&:position)
        return if pts.size < 3
        samples = pts.map do |point|
          {
            point: point,
            u: (point.x.to_f - x0) / (x1 - x0),
            v: (point.z.to_f - z0) / (z1 - z0)
          }
        end
        bl = samples.min_by { |sample| sample[:point].x.to_f + sample[:point].z.to_f }
        br = samples.max_by { |sample| sample[:point].x.to_f - sample[:point].z.to_f }
        tl = samples.max_by { |sample| sample[:point].z.to_f - sample[:point].x.to_f }
        pins = [bl, br, tl].flat_map do |sample|
          [sample[:point], Geom::Point3d.new(sample[:u], sample[:v], 0)]
        end
        face.material = mat
        face.back_material = mat
        face.position_material(mat, pins, true) if face.respond_to?(:position_material)
        face.position_material(mat, pins, false) if face.respond_to?(:position_material)
      end

      def clear_module!(inst)
        return false unless inst && inst.valid?
        Geometry.force_unique_definition!(inst) if Geometry.respond_to?(:force_unique_definition!)
        plain = Products::Wave::OvalShelving.graphic_plain_material(inst.model)
        Products::Wave::OvalShelving.graphic_groups(inst.definition).each do |group|
          group.entities.grep(Sketchup::Face).each do |face|
            face.material = plain
            face.back_material = plain
          end
        end
        [MAT, PATH, 'artwork_u0', 'artwork_u1', 'artwork_v0', 'artwork_v1'].each do |key|
          inst.delete_attribute(Constants::DICT, key)
        end
        true
      end

      def reapply_module!(inst)
        path = Attributes.get(inst, PATH).to_s
        return false if path.empty? || !File.file?(path)
        name = Attributes.get(inst, MAT).to_s
        mat = inst.model.materials[name] if !name.empty?
        unless mat && mat.texture
          mat = inst.model.materials.add('ISOframe Artwork UV')
          mat.texture = path
        end
        paint_module!(inst, mat, path)
      end
    end

    module OvalArtworkBridge
      def apply_to_wall!(model, wall_id, image_path)
        ovals = OvalArtwork.selected_ovals(model)
        waves = SelectionUtil.wave_modules_in_selection(model).reject { |inst| OvalArtwork.oval?(inst) }
        if !ovals.empty? && waves.empty?
          return oval_apply!(model, ovals, image_path)
        end
        if OvalArtwork.wall_ovals(model, wall_id).any? && waves.empty? && ovals.empty?
          seed_ovals = OvalArtwork.wall_ovals(model, wall_id)
          wall = WallGraph.modules_on_wall(model, wall_id)
          return oval_apply!(model, seed_ovals, image_path) if seed_ovals.size == wall.size
        end
        if OvalArtwork.wall_ovals(model, wall_id).any?
          return mixed_apply!(model, wall_id, image_path)
        end
        super
      end

      def clear_selected!
        model = Sketchup.active_model
        mods = model.selection.grep(Sketchup::ComponentInstance).select { |inst| SelectionUtil.wave_module?(inst) }
        ovals = mods.select { |inst| OvalArtwork.oval?(inst) }
        waves = mods.reject { |inst| OvalArtwork.oval?(inst) }
        if !ovals.empty? && waves.empty?
          return false unless License.require_active!
          ok = true
          model.start_operation('Clear Artwork', true)
          begin
            ovals.each { |inst| OvalArtwork.clear_module!(inst) }
            model.commit_operation
          rescue StandardError => e
            model.abort_operation
            UI.messagebox(e.message)
            ok = false
          end
          Sketchup.status_text = "Artwork cleared from #{ovals.size} oval shelving #{ovals.size == 1 ? 'module' : 'modules'}." if ok
          return ok
        end
        if !ovals.empty?
          model.start_operation('Clear Artwork', true)
          begin
            ovals.each { |inst| OvalArtwork.clear_module!(inst) }
            model.commit_operation
          rescue StandardError => e
            model.abort_operation
            UI.messagebox(e.message)
            return false
          end
        end
        return true if waves.empty?
        selection = model.selection
        saved = selection.to_a
        selection.clear
        waves.each { |inst| selection.add(inst) if inst.valid? }
        ok = super
        selection.clear
        saved.each { |ent| selection.add(ent) if ent.respond_to?(:valid?) && ent.valid? }
        ok
      end

      def reapply_wall!(model, wall_id)
        ovals = OvalArtwork.wall_ovals(model, wall_id)
        return super if ovals.empty?
        waves = OvalArtwork.wall_waves(model, wall_id)
        painted_waves = waves.select { |inst| !Attributes.get(inst, OvalArtwork::MAT).to_s.empty? }
        painted_ovals = ovals.select { |inst| !Attributes.get(inst, OvalArtwork::PATH).to_s.empty? }
        ok = true
        if !painted_waves.empty? && waves.size == WallGraph.modules_on_wall(model, wall_id).size
          ok = super
        elsif !painted_waves.empty?
          path = Attributes.get(painted_waves.first, OvalArtwork::PATH).to_s
          ok = super_wave_only!(model, waves, path) if path && File.file?(path)
        end
        source = painted_ovals.first || painted_waves.first
        if source
          path = Attributes.get(source, OvalArtwork::PATH).to_s
          path = Artwork.artwork_path_for_wall(model, wall_id).to_s if path.empty?
          if path && File.file?(path)
            ovals.each { |inst| OvalArtwork.apply_modules!(model, [inst], path) }
          end
        end
        ok
      rescue StandardError
        false
      end

      def reapply_after_rebuild!(inst)
        return OvalArtwork.reapply_module!(inst) if OvalArtwork.oval?(inst)
        super
      end

      def oval_apply!(model, mods, image_path)
        return false unless License.require_active!
        model.start_operation('ISOframe Apply Artwork', true)
        begin
          OvalArtwork.apply_modules!(model, mods, image_path)
          model.commit_operation
          Sketchup.status_text = 'Artwork applied across the oval shelving sections.'
          true
        rescue StandardError => e
          model.abort_operation
          UI.messagebox(e.message)
          false
        end
      end

      def mixed_apply!(model, wall_id, image_path)
        wall = WallGraph.modules_on_wall(model, wall_id)
        waves = wall.reject { |inst| OvalArtwork.oval?(inst) }
        ovals = wall.select { |inst| OvalArtwork.oval?(inst) }
        ok = true
        if waves.any?
          ok = super_wave_only!(model, waves, image_path)
        end
        return false unless ok
        oval_apply!(model, ovals, image_path)
      end

      # Paint only the Wave bays. The oval modules are painted on their own path.
      def super_wave_only!(model, waves, image_path)
        return true if waves.empty?
        model.start_operation('ISOframe Apply Artwork', true)
        begin
          path = Artwork.normalize_image_path(image_path)
          mat = uv_material(model, path)
          uv_span(waves, mat, path, false)
          model.commit_operation
          true
        rescue StandardError => e
          model.abort_operation
          UI.messagebox(e.message)
          false
        end
      end
    end

    Artwork.singleton_class.prepend(OvalArtworkBridge) unless Artwork.singleton_class < OvalArtworkBridge
  end
end
