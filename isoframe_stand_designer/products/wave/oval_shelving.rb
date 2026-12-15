# frozen_string_literal: true
# Wave Oval Shelving extension.
#
# The bundled SKP is used as-is (Midi). The export lies on its back: the height
# runs along Y and only the depth is vertical. Placement gives it a quarter
# turn about the bay axis so the foot stays on the floor and the post stands
# upright, then the same extension yaw as before: post on the graphic-front
# right, open end against the module on the left. Looking from above it then
# turns clockwise 4.7° about the inner rear corner of that post, and the
# edges are softened. Straight only. Height moves the top pelmet by the Midi
# difference (Mini −200 mm, Maxi +200 mm).
# Flex, join, and artwork files are not edited. The SKP file is not rewritten.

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
          UPRIGHT_KEY = 'oval_upright'
          # Clockwise when looking down. Negative about +Z.
          PLAN_SPIN_DEG = -4.7
          SHELF_RGB = [179, 179, 179].freeze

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

          # The right-hand post, in source millimetres. A full-height column is
          # preferred. A shorter post and foot still count: the open left end
          # has neither, so the end that reaches the floor wins. Never raises
          # when the mesh has points.
          def post_anchor_mm(points)
            return nil if points.nil? || points.empty?
            post_column_mm(points) || post_from_end_cap(points)
          end

          def post_column_mm(points)
            floor_z = points.map { |p| p[2] }.min
            best = nil
            [POST_CELL_MM, POST_CELL_MM * 2.0].each do |cell|
              bins = {}
              points.each do |x, y, z|
                key = [(x / cell).floor, (y / cell).floor]
                (bins[key] ||= []) << [x, y, z]
              end
              bins.each do |(kx, ky), pts|
                next if pts.size < 4
                zs = pts.map { |p| p[2] }
                span = zs.max - zs.min
                next if span < 400.0
                next if zs.min > floor_z + 250.0
                cx = pts.sum { |p| p[0] } / pts.size.to_f
                cy = pts.sum { |p| p[1] } / pts.size.to_f
                score = span + (zs.min <= floor_z + 40.0 ? 500.0 : 0.0)
                best = [score, cx, cy] if best.nil? || score > best[0]
              end
              break if best
            end
            best ? [best[1], best[2]] : nil
          end

          # Looking along the long axis, the post end is the cap that reaches
          # the floor. The other cap is the open end (no post, no foot).
          def post_from_end_cap(points)
            xs = points.map { |p| p[0] }
            ys = points.map { |p| p[1] }
            axis = (xs.max - xs.min) >= (ys.max - ys.min) ? 0 : 1
            vals = points.map { |p| p[axis] }
            lo = vals.min
            hi = vals.max
            span = hi - lo
            return centroid_xy(points) if span < 50.0
            band = [span * 0.18, 60.0].max
            left = points.select { |p| p[axis] <= lo + band }
            right = points.select { |p| p[axis] >= hi - band }
            pick = end_cap_score(left) >= end_cap_score(right) ? left : right
            pick = points if pick.empty?
            centroid_xy(pick)
          end

          def end_cap_score(pts)
            return -1.0 if pts.nil? || pts.size < 2
            zs = pts.map { |p| p[2] }
            zs.max - zs.min + (zs.min < (zs.max - 200.0) ? 400.0 : 0.0)
          end

          def centroid_xy(pts)
            n = pts.size.to_f
            [pts.sum { |p| p[0] } / n, pts.sum { |p| p[1] } / n]
          end

          def bay_point_mm(points, post)
            far = points.select do |x, y, _z|
              Math.hypot(x - post[0], y - post[1]) > 150.0
            end
            far = points if far.empty?
            n = far.size.to_f
            [far.sum { |p| p[0] } / n, far.sum { |p| p[1] } / n]
          end

          # The export's long axis is Y (the height) and Z is only the depth, so a
          # plan yaw leaves the module on its back. +90° about X lifts +Y onto +Z.
          # The low end of Y is the foot, so it stays on the floor. Nil when Z is
          # already the long axis.
          def upright_rotation(points)
            return nil if points.nil? || points.size < 2
            spans = (0..2).map do |axis|
              vals = points.map { |p| p[axis] }
              vals.max - vals.min
            end
            return nil unless spans[1] > spans[0] && spans[1] > spans[2]
            Geom::Transformation.axes(
              Geom::Point3d.new(0, 0, 0),
              Geom::Vector3d.new(1, 0, 0),
              Geom::Vector3d.new(0, 0, 1),
              Geom::Vector3d.new(0, -1, 0)
            )
          end

          # After the quarter turn, the post is the densest column that runs
          # nearly the full height and reaches the floor. The open end is thinner.
          def upright_post_mm(points)
            return nil if points.nil? || points.size < 4
            zs = points.map { |p| p[2] }
            zmin = zs.min
            height = zs.max - zmin
            return nil if height < 400.0
            bins = {}
            points.each do |x, y, z|
              key = [(x / POST_CELL_MM).floor, (y / POST_CELL_MM).floor]
              (bins[key] ||= []) << [x, y, z]
            end
            best = nil
            bins.each_value do |pts|
              next if pts.size < 8
              pzs = pts.map { |p| p[2] }
              span = pzs.max - pzs.min
              next if span < height * 0.7
              next if pzs.min > zmin + 80.0
              next if best && pts.size <= best[0]
              n = pts.size.to_f
              best = [pts.size, pts.sum { |p| p[0] } / n, pts.sum { |p| p[1] } / n]
            end
            best ? [best[1], best[2]] : nil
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
            name = "#{DEFN_PREFIX} #{height_key} v167"
            existing = model.definitions[name]
            return existing if existing && !existing.image? && existing.entities.size > 0

            src = source_definition!(model)
            ensure_upright!(src)
            defn = existing || model.definitions.add(name)
            inst = defn.entities.add_instance(src, alignment_for(src))
            copy = unique_definition!(model, inst)
            shift_pelmet!(copy, pelmet_shift_mm(height_key))
            paint_shelves!(copy)
            soften_placed!(defn)
            Attributes.set(defn, SD::KEY_OVAL_SHELVING, '1')
            Attributes.set(defn, SD::KEY_HEIGHT, height_key)
            defn.name = name if defn.respond_to?(:name=)
            defn
          end

          def soften_placed!(defn)
            return unless GEO.respond_to?(:soften_definition_edges!)
            GEO.soften_definition_edges!(defn)
          rescue StandardError
            nil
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

          # Bakes the quarter turn into the loaded definition (not the SKP file)
          # so the pelmet, which is the top of Z, is the real top of the module.
          def ensure_upright!(defn)
            return defn if %w[1 turned].include?(Attributes.get(defn, UPRIGHT_KEY, '').to_s)
            pts = normalize_units(points_mm(defn))
            tr = upright_rotation(pts)
            if tr
              bake_rotation!(defn, tr)
              Attributes.set(defn, UPRIGHT_KEY, 'turned')
            else
              Attributes.set(defn, UPRIGHT_KEY, '1')
            end
            defn
          end

          def bake_rotation!(defn, tr)
            ents = defn.entities
            groups = []
            verts = []
            ents.each do |e|
              if e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance)
                groups << e
              elsif e.respond_to?(:vertices)
                e.vertices.each { |v| verts << v }
              end
            end
            ents.transform_entities(tr, groups) unless groups.empty?
            ents.transform_entities(tr, verts.uniq) unless verts.empty?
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
            raise 'Oval shelving geometry was empty.' if pts.empty?
            turned = Attributes.get(defn, UPRIGHT_KEY, '').to_s == 'turned'
            post = (turned ? upright_post_mm(pts) : nil) || post_anchor_mm(pts)
            raise 'Oval shelving geometry has no points to place.' unless post
            bay = bay_point_mm(pts, post)
            min_z = pts.map { |p| p[2] }.min
            plan_spin * alignment_transform(post, bay, min_z)
          end

          # Inner face of the right-hand post is toward the bay (+X). Rear face
          # is away from the viewer (−Y). The post centre sits on the hinge.
          def plan_spin
            corner = Geom::Point3d.new(SD::POST_MM.mm, -SD::HALF_POST_MM.mm, 0)
            Geom::Transformation.rotation(
              corner,
              Geom::Vector3d.new(0, 0, 1),
              PLAN_SPIN_DEG.degrees
            )
          end

          def points_mm(defn)
            out = []
            walk_points(defn.entities) do |p|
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

          # Nested groups are included in the parent definition's space, so a
          # post that lives inside the imported mesh is still found.
          def walk_points(entities, tr = nil, depth = 0, &block)
            return if entities.nil? || depth > 8
            entities.each do |e|
              if e.is_a?(Sketchup::Edge) || e.is_a?(Sketchup::Face)
                e.vertices.each do |v|
                  p = v.position
                  p = p.transform(tr) if tr
                  block.call(p)
                end
              elsif e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance)
                child = e.is_a?(Sketchup::Group) ? e.entities : e.definition.entities
                local = e.transformation
                walk_points(child, tr ? (tr * local) : local, depth + 1, &block)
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

          # Colour only. The mesh, the quarter turn, and the 4.7° spin stay as they are.
          def paint_shelves!(defn)
            return unless defn
            mat = shelf_material(defn.model)
            return unless mat
            shelf_faces(defn).each do |face|
              face.material = mat
              face.back_material = mat
            end
          rescue StandardError
            nil
          end

          def shelf_material(model)
            return nil unless model && model.respond_to?(:materials)
            mat = model.materials['ISOframe Oval Shelf'] || model.materials.add('ISOframe Oval Shelf')
            mat.color = Sketchup::Color.new(*SHELF_RGB)
            mat.alpha = 1.0 if mat.respond_to?(:alpha=)
            mat
          rescue StandardError
            nil
          end

          def shelf_faces(defn)
            samples = []
            collect_shelf_faces(defn.entities, Geom::Transformation.new, false, samples, 0)
            horizontals = samples.select { |sample| shelf_top?(sample) }
            bands = shelf_bands(horizontals)
            chosen = bands.flatten
            zs = chosen.map { |sample| sample[:center].z }
            rims = samples.select { |sample| shelf_rim?(sample, zs) }
            (chosen + rims).map { |sample| sample[:face] }.uniq
          end

          def shelf_top?(sample)
            return false unless sample[:nz].abs > 0.7
            return false if sample[:center].z <= 40.mm
            sample[:area] > 0.02
          end

          # One band per shelf. A post cap is too small to qualify.
          def shelf_bands(samples)
            return [] if samples.empty?
            groups = {}
            samples.each do |sample|
              key = (sample[:center].z / 12.mm).round
              (groups[key] ||= []) << sample
            end
            groups.values.select { |band| band.sum { |sample| sample[:area] } > 15.0 }
          end

          def shelf_rim?(sample, shelf_zs)
            return false if shelf_zs.empty?
            return false if sample[:nz].abs > 0.45
            return false if (sample[:z1] - sample[:z0]) > 40.mm
            shelf_zs.any? { |z| z >= sample[:z0] - 2.mm && z <= sample[:z1] + 2.mm }
          end

          def collect_shelf_faces(entities, tr, skip, out, depth)
            return if entities.nil? || depth > 8
            entities.each do |ent|
              next unless ent && ent.valid?
              if ent.is_a?(Sketchup::Face)
                next if skip
                sample = shelf_sample(ent, tr)
                out << sample if sample
              elsif ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
                name = ent.respond_to?(:name) ? ent.name.to_s : ''
                if ent.respond_to?(:definition) && ent.definition
                  name = "#{name} #{ent.definition.name}"
                end
                child = ent.is_a?(Sketchup::Group) ? ent.entities : ent.definition.entities
                collect_shelf_faces(child, tr * ent.transformation, skip || skip_shelf_group?(name), out, depth + 1)
              end
            end
          end

          def skip_shelf_group?(name)
            text = name.to_s
            !text.match(/floorspace/i).nil? || !text.match(/BaseSupport_Post/i).nil?
          end

          def shelf_sample(face, tr)
            normal = face.normal
            normal = normal.transform(tr) if tr && normal.respond_to?(:transform)
            points = face.vertices.map do |vertex|
              point = vertex.position
              tr && point.respond_to?(:transform) ? point.transform(tr) : point
            end
            return nil if points.empty?
            zs = points.map(&:z)
            n = points.size.to_f
            {
              face: face,
              nz: normal.z.to_f,
              area: face.respond_to?(:area) ? face.area.to_f : 0.0,
              z0: zs.min,
              z1: zs.max,
              center: Geom::Point3d.new(
                points.sum { |point| point.x } / n,
                points.sum { |point| point.y } / n,
                zs.sum / n
              )
            }
          rescue StandardError
            nil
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
