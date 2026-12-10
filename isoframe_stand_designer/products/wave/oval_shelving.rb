# frozen_string_literal: true
# Wave Oval Shelving extension (v0.1.142).
#
# The bundled SKP is used as-is (Midi). It is placed with the same transform as
# a normal extension: its post is the graphic-front right post, and the open
# end meets the module on the left. Straight only. Height moves the top pelmet
# by the Midi difference (Mini −200 mm, Maxi +200 mm) and leaves the rest.
# Flex, join, and artwork files are not edited.

module ISOframe
  module StandDesigner
    module Products
      module Wave
        module OvalShelving
          module_function

          SD = ::ISOframe::StandDesigner::Constants
          GEO = ::ISOframe::StandDesigner::Geometry
          SKP_FILE = 'Oval_Shelving_Extension_Module.skp'
          DEFN_PREFIX = 'ISOframe Wave Oval Shelving'
          # Midi top cluster sits ~230 mm above the next shelf. Stay inside that gap.
          PELMET_BAND_MM = 180.0
          POST_CELL_MM = 40.0
          POST_SPAN_MM = 1500.0

          class PlaceTool
            def activate
              seed = find_seed
              unless seed
                UI.messagebox(
                  "Select a Wave module,\nthen place Oval Shelving again."
                )
                Sketchup.active_model.select_tool(nil)
                return
              end
              tip = WallGraph.place_continue_tip(seed)
              unless tip && tip[:module] && tip[:module].valid?
                UI.messagebox('Could not find the open end of that wall.')
                Sketchup.active_model.select_tool(nil)
                return
              end
              @anchor = tip[:module]
              @attach_side = tip[:side]
              @ip = Sketchup::InputPoint.new
              Sketchup.status_text = 'ISOframe: click to place Oval Shelving on the open end. Straight only. Esc cancels.'
            end

            def deactivate(view)
              view.invalidate
            end

            def onCancel(_reason, view)
              view.invalidate
            end

            def onMouseMove(_flags, x, y, view)
              @ip.pick(view, x, y)
              view.invalidate
            end

            def onLButtonDown(_flags, _x, _y, view)
              place!
              view.invalidate
            end

            def draw(view)
              return unless @anchor && @anchor.valid?
              pt = GEO.world_continue_end(@anchor, @attach_side)
              view.draw_points([pt], 10, 2, 'green')
            end

            def getExtents
              bb = Geom::BoundingBox.new
              if @anchor && @anchor.valid?
                bb.add(GEO.world_continue_end(@anchor, @attach_side))
              end
              bb
            end

            private

            def find_seed
              Sketchup.active_model.selection.grep(Sketchup::ComponentInstance).find do |inst|
                type = Attributes.get(inst, SD::KEY_TYPE)
                type == SD::TYPE_STARTER || type == SD::TYPE_EXTENSION
              end
            end

            def place!
              return unless License.require_active!
              return unless Floorspace.require_defined!
              return unless @anchor && @anchor.valid?
              model = Sketchup.active_model
              wall_id = Attributes.get(@anchor, SD::KEY_WALL)
              height = Attributes.get(@anchor, SD::KEY_HEIGHT, SD::DEFAULT_HEIGHT).to_s
              side = @attach_side || GEO.module_continue_end_side(@anchor)
              model.start_operation('Place Oval Shelving', true)
              begin
                defn = OvalShelving.definition_for!(model, height)
                tr = GEO.world_extension_placement(@anchor, side)
                inst = model.active_entities.add_instance(defn, tr)
                Attributes.write_module(
                  inst,
                  type: SD::TYPE_EXTENSION,
                  height: height,
                  wall_id: wall_id,
                  flex_angle: 0.0
                )
                Attributes.set(inst, SD::KEY_OVAL_SHELVING, '1')
                WallGraph.write_extension_graph!(inst, @anchor, side: side)
                begin
                  Artwork.reapply_wall!(model, wall_id) if Artwork.wall_has_artwork?(model, wall_id)
                rescue StandardError
                  nil
                end
                Constraints.ensure_module_on_floor!(inst)
                Constraints.ensure_module_on_floor!(@anchor) if @anchor.valid?
                model.selection.clear
                model.selection.add(inst)
                model.commit_operation
                Sketchup.status_text = 'Oval Shelving placed on the open end. Straight only. The left post is the module beside it.'
                tip = WallGraph.place_continue_tip(inst)
                if tip && tip[:module] && tip[:module].valid?
                  @anchor = tip[:module]
                  @attach_side = tip[:side]
                end
              rescue StandardError => e
                model.abort_operation
                UI.messagebox("Oval Shelving failed: #{e.message}")
              end
            end
          end

          def oval?(ent)
            return false unless ent && ent.respond_to?(:valid?) && ent.valid?
            Attributes.get(ent, SD::KEY_OVAL_SHELVING, '').to_s == '1'
          end

          def pelmet_shift_mm(height_key)
            key = height_key.to_s.downcase
            midi = SD::HEIGHTS_MM[SD::DEFAULT_HEIGHT]
            got = SD::HEIGHTS_MM[key] || midi
            got - midi
          end

          # Full-height column. Returns [x_mm, y_mm] or nil.
          def post_center_mm(points)
            bins = {}
            points.each do |x, y, z|
              key = [(x / POST_CELL_MM).floor, (y / POST_CELL_MM).floor]
              (bins[key] ||= []) << z
            end
            best = nil
            bins.each do |(kx, ky), zs|
              next if zs.size < 6
              span = zs.max - zs.min
              next if span < POST_SPAN_MM
              cx = (kx + 0.5) * POST_CELL_MM
              cy = (ky + 0.5) * POST_CELL_MM
              best = [span, cx, cy] if best.nil? || span > best[0]
            end
            best ? [best[1], best[2]] : nil
          end

          def bay_point_mm(points, post)
            far = points.select do |x, y, _z|
              Math.hypot(x - post[0], y - post[1]) > 150.0
            end
            far = points if far.empty?
            n = far.size.to_f
            [far.sum { |p| p[0] } / n, far.sum { |p| p[1] } / n]
          end

          # Maps source millimetres into the extension definition: the post sits
          # on the hinge (graphic-front right) and the bay runs toward local +X
          # (the open end, where the module on the left supplies the post).
          def alignment_transform(post_mm, bay_mm, min_z_mm)
            dx = bay_mm[0] - post_mm[0]
            dy = bay_mm[1] - post_mm[1]
            yaw = -Math.atan2(dy, dx)
            post = Geom::Point3d.new(post_mm[0].mm, post_mm[1].mm, min_z_mm.mm)
            to_origin = Geom::Transformation.translation(
              Geom::Vector3d.new(-post.x, -post.y, -post.z)
            )
            rot = Geom::Transformation.rotation(Geom::Point3d.new(0, 0, 0), Geom::Vector3d.new(0, 0, 1), yaw)
            hinge = Geom::Transformation.translation(
              Geom::Vector3d.new(SD::HALF_POST_MM.mm, 0, 0)
            )
            hinge * rot * to_origin
          end

          # zs are millimetres. Returns the indexes whose vertices are the pelmet.
          def pelmet_indexes(zs_mm, band_mm = PELMET_BAND_MM)
            return [] if zs_mm.empty?
            top = zs_mm.max
            cutoff = top - band_mm.to_f
            zs_mm.each_index.select { |i| zs_mm[i] >= cutoff - 0.5 }
          end

          def definition_for!(model, height_key)
            height_key = height_key.to_s.downcase
            height_key = SD::DEFAULT_HEIGHT unless SD::HEIGHTS_MM.key?(height_key)
            name = "#{DEFN_PREFIX} #{height_key}"
            existing = model.definitions[name]
            return existing if existing && !existing.image? && existing.entities.size > 0

            src = source_definition!(model)
            defn = existing || model.definitions.add(name)
            inst = defn.entities.add_instance(src, alignment_for(src))
            copy = unique_definition!(model, inst)
            shift_pelmet!(copy, pelmet_shift_mm(height_key))
            Attributes.set(defn, SD::KEY_OVAL_SHELVING, '1')
            Attributes.set(defn, SD::KEY_HEIGHT, height_key)
            defn.name = name if defn.respond_to?(:name=)
            defn
          end

          def apply_height!(inst, height_key)
            return false unless oval?(inst) && inst.valid?
            height_key = height_key.to_s.downcase
            return false unless SD::HEIGHTS_MM.key?(height_key)
            inst.definition = definition_for!(inst.model, height_key)
            Attributes.set(inst, SD::KEY_HEIGHT, height_key)
            Attributes.set(inst, SD::KEY_FLEX, 0.0)
            Attributes.set(inst, SD::KEY_OVAL_SHELVING, '1')
            Constraints.ensure_module_on_floor!(inst) if Constraints.respond_to?(:ensure_module_on_floor!)
            true
          end

          def source_definition!(model)
            path = MeshImport.model_path!(SKP_FILE)
            root = model.definitions.load(path)
            raise "Failed to load #{SKP_FILE}" unless root
            found = find_shelf_definition(model) || root
            raise "Oval shelving geometry was not in #{SKP_FILE}" unless found
            found
          end

          def find_shelf_definition(model)
            model.definitions.find do |defn|
              next false if defn.image?
              defn.name.to_s =~ /oval\s*shelf/i
            end
          rescue StandardError
            nil
          end

          def alignment_for(defn)
            pts = points_mm(defn)
            pts = normalize_units(pts)
            post = post_center_mm(pts)
            raise 'Oval shelving has no full-height post to place on the right.' unless post
            bay = bay_point_mm(pts, post)
            min_z = pts.map { |p| p[2] }.min
            alignment_transform(post, bay, min_z)
          end

          def points_mm(defn)
            out = []
            walk_vertices(defn.entities) do |v|
              p = v.position
              out << [p.x * 25.4, p.y * 25.4, p.z * 25.4]
            end
            out
          end

          def normalize_units(points)
            xs = points.map { |p| p[0] }
            span = xs.max - xs.min
            return points if span < 3000.0
            points.map { |x, y, z| [x / 25.4, y / 25.4, z / 25.4] }
          end

          def walk_vertices(entities, depth = 0, &block)
            return if entities.nil? || depth > 8
            entities.each do |e|
              if e.is_a?(Sketchup::Edge)
                e.vertices.each { |v| block.call(v) }
              elsif e.is_a?(Sketchup::Face)
                e.vertices.each { |v| block.call(v) }
              elsif e.is_a?(Sketchup::Group)
                walk_vertices(e.entities, depth + 1, &block)
              elsif e.is_a?(Sketchup::ComponentInstance)
                walk_vertices(e.definition.entities, depth + 1, &block)
              end
            end
          end

          def unique_definition!(model, inst)
            src = inst.definition
            temp = nil
            if src.instances.size <= 1
              temp = model.active_entities.add_instance(src, Geom::Transformation.new)
            end
            inst.make_unique
            inst.definition
          ensure
            temp.erase! if temp && temp.valid?
          end

          def shift_pelmet!(defn, delta_mm)
            return defn if delta_mm.to_f.abs < 0.5
            grouped = vertices_by_parent(defn.entities)
            grouped.each do |entities, verts|
              zs = verts.map { |v| v.position.z * 25.4 }
              keep = pelmet_indexes(zs)
              next if keep.empty?
              moving = keep.map { |i| verts[i] }.uniq
              tr = Geom::Transformation.translation(Geom::Vector3d.new(0, 0, delta_mm.mm))
              entities.transform_entities(tr, moving)
            end
            defn
          end

          def vertices_by_parent(entities, depth = 0, found = nil)
            found ||= {}
            return found if entities.nil? || depth > 8
            verts = []
            entities.each do |e|
              if e.is_a?(Sketchup::Edge) || e.is_a?(Sketchup::Face)
                verts.concat(e.vertices)
              elsif e.is_a?(Sketchup::Group)
                vertices_by_parent(e.entities, depth + 1, found)
              elsif e.is_a?(Sketchup::ComponentInstance)
                vertices_by_parent(e.definition.entities, depth + 1, found)
              end
            end
            found[entities] = verts.uniq unless verts.empty?
            found
          end

          def install!
            return if @installed
            @installed = true
            install_flex_guard!
            install_height_guard!
          end

          def install_flex_guard!
            return if @flex_guarded
            return unless defined?(GEO.apply_flex_to_instance!)
            @flex_guarded = true
            class << GEO
              alias_method :apply_flex_to_instance_without_oval!, :apply_flex_to_instance!
              def apply_flex_to_instance!(inst, flex_angle_deg)
                shelf = Products::Wave::OvalShelving
                if shelf.oval?(inst)
                  Attributes.set(inst, Constants::KEY_FLEX, 0.0)
                  return inst
                end
                apply_flex_to_instance_without_oval!(inst, flex_angle_deg)
              end
            end
            return unless defined?(Tools::FlexTool)
            mod = Module.new do
              def activate
                inst = send(:selected_flexible) if respond_to?(:selected_flexible, true)
                if OvalShelving.oval?(inst)
                  UI.messagebox('Oval shelving is straight only.')
                  Sketchup.active_model.select_tool(nil)
                  return
                end
                super
              end
            end
            Tools::FlexTool.prepend(mod)
          end

          def install_height_guard!
            return if @height_guarded
            return unless defined?(Tools::HeightSwap)
            @height_guarded = true
            class << Tools::HeightSwap
              alias_method :apply_core_without_oval!, :apply_core!
              def apply_core!(inst, height_key)
                shelf = Products::Wave::OvalShelving
                if shelf.oval?(inst)
                  shelf.apply_height!(inst, height_key)
                else
                  apply_core_without_oval!(inst, height_key)
                end
              end
            end
          end
        end
      end
    end
  end
end

ISOframe::StandDesigner::Products::Wave::OvalShelving.install!
