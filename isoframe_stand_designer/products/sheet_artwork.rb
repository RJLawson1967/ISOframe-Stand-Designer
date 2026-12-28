# frozen_string_literal: true
# One JPEG across the selected Lumen modules or Fabric walls.
# Front and rear are separate. The picture runs left to right once.
# Wave Apply Artwork is a different path and is not used here.

module ISOframe
  module StandDesigner
    module Products
      module SheetArtwork
        module_function

        IMAGE_FILTER = 'JPEG Image|*.jpg;*.jpeg;*.JPG;*.JPEG|Image Files|*.jpg;*.jpeg;*.png;*.tif;*.tiff||'
        MATERIAL_PREFIX = 'ISOframe Sheet'
        KEY_U0 = 'sheet_u0'
        KEY_U1 = 'sheet_u1'
        KEY_PLAIN = 'sheet_plain'
        KEY_SIDE = 'sheet_side'
        KEY_MAT = 'sheet_mat_name'

        # Fabric Artwork: choose the picture, then click each fabric module.
        # The picture stays one continuous graphic across the panels clicked.
        # A storage room takes one picture across the door, the header, the
        # 400 mm side, and the 900 mm return. The module is one face bent
        # through 90 degrees.
        def start_fabric!(side = :front)
          return false unless License.require_active!
          side = side.to_sym == :rear ? :rear : :front
          path = UI.openpanel(panel_title(side), '', IMAGE_FILTER)
          return false if path.nil? || path.to_s.strip.empty?
          Sketchup.active_model.select_tool(FabricClickTool.new(path, side))
          true
        end

        def start_fabric_front!
          start_fabric!(:front)
        end

        def prompt!(product, side)
          return false unless License.require_active!
          model = Sketchup.active_model
          walls = selected(model, product)
          walls = expand_lumen_run(model, walls) if product.to_sym == :lumen
          if walls.empty?
            UI.messagebox(empty_message(product, side))
            return false
          end
          path = UI.openpanel(panel_title(side), '', IMAGE_FILTER)
          return false if path.nil? || path.to_s.strip.empty?
          # Lumen uses the Wave continuous UV method. Fabric keeps this sheet path.
          if product.to_sym == :lumen
            return Artwork.apply_lumen_artwork!(model, walls, side, path)
          end
          name = side.to_sym == :rear ? 'Artwork Rear' : 'Artwork Front'
          with_operation(model, name) { apply!(model, walls, side, path) }
        end

        # Fractions of one picture, in the same order as the widths.
        # Two bays never both receive 0..1.
        def u_windows(widths)
          parts = widths.map { |w| w.to_f.abs }
          total = parts.sum
          total = 1.0 if total <= 1e-6
          acc = 0.0
          parts.map do |w|
            a = acc / total
            acc += w
            [a, acc / total]
          end
        end

        def plan(walls, side)
          ordered = order_walls(Array(walls).select { |w| alive?(w) && sheet_wall?(w, side) })
          wins = u_windows(ordered.map { |w| width_mm(w) })
          ordered.zip(wins).map do |wall, span|
            {
              wall: wall,
              u0: span[0],
              u1: span[1],
              viewer_right_is_positive_x: viewer_right_is_positive_x?(wall)
            }
          end
        end

        def paint!(walls, side, material, path = nil)
          walls = expand_lumen_run(walls.first.model, walls) if walls.respond_to?(:first) && walls.first && Array(walls).any? { |w| lumen?(w) }
          rows = plan(walls, side)
          # Unique every module before any face is painted. Painting a shared
          # definition first leaves the first placed module on the full image.
          rows.each { |row| unique_sheet!(row[:wall], side) }
          # Unique can rebuild the graphic groups. Plan the slices again on
          # the unique modules so the first placement is one picture, the same
          # continuous span a clear and reapply already produced.
          rows = plan(rows.map { |row| row[:wall] }, side)
          rows.each do |row|
            wall = row[:wall]
            use = effective_side(wall, side)
            next unless ensure_sheet!(wall, use)
            remember_lumen_artwork!(wall, use, material, path, row) if lumen?(wall)
            Attributes.set(wall, KEY_U0, format('%.6f', row[:u0]))
            Attributes.set(wall, KEY_U1, format('%.6f', row[:u1]))
            faces = outer_faces(wall, use)
            # Several faces on one module still share that module's slice.
            # Each face must not receive the whole slice on its own.
            span = lumen?(wall) ? lumen_face_span(faces) : nil
            faces.each do |face|
              remember_plain!(face, wall)
              paint_outward!(face, material, use, span ? row.merge(span) : row)
            end
          end
          !rows.empty?
        end

        def unique_sheet!(wall, side)
          unique!(wall)
          return unless lumen?(wall)
          group = graphic_group(wall, effective_side(wall, side))
          group.make_unique if group && group.respond_to?(:make_unique)
        rescue StandardError
          nil
        end

        def remember_lumen_artwork!(wall, side, material, path, row)
          Attributes.set(wall, KEY_SIDE, side.to_s)
          Attributes.set(wall, KEY_MAT, material.respond_to?(:name) ? material.name.to_s : '')
          Attributes.set(wall, Constants::KEY_ARTWORK_PATH, path.to_s) unless path.to_s.empty?
          Attributes.set(wall, KEY_U0, format('%.6f', row[:u0]))
          Attributes.set(wall, KEY_U1, format('%.6f', row[:u1]))
        rescue StandardError
          nil
        end

        # The kit keeps the picture on the module by storing the slice and
        # drawing it again after a rebuild. A move keeps the faces, so the
        # picture stays. A width change swaps the definition, so the stored
        # slice is drawn onto the new graphic.
        def reapply_lumen!(inst)
          return false unless lumen?(inst)
          path = Attributes.get(inst, Constants::KEY_ARTWORK_PATH).to_s
          u0 = Attributes.get(inst, KEY_U0).to_s
          u1 = Attributes.get(inst, KEY_U1).to_s
          return false if path.empty? || u0.empty? || u1.empty?
          side = Attributes.get(inst, KEY_SIDE, 'front').to_s
          side = 'front' if side.empty?
          model = inst.model
          name = Attributes.get(inst, KEY_MAT).to_s
          mat = model.materials[name] if !name.empty? && model.materials[name]
          unless mat && mat.texture
            load_path = safe_image_path(normalize_image_path(path))
            return false unless load_path && File.file?(load_path)
            mat = model.materials.add(name.empty? ? material_name([inst], side) : name)
            return false unless attach_texture!(mat, load_path)
          end
          unique_sheet!(inst, side)
          row = {
            wall: inst,
            u0: u0.to_f,
            u1: u1.to_f,
            viewer_right_is_positive_x: viewer_right_is_positive_x?(inst)
          }
          use = effective_side(inst, side)
          return false unless ensure_sheet!(inst, use)
          faces = outer_faces(inst, use)
          span = lumen_face_span(faces)
          faces.each do |face|
            remember_plain!(face, inst)
            paint_outward!(face, mat, use, span ? row.merge(span) : row)
          end
          !faces.empty?
        rescue StandardError
          false
        end

        def reapply_lumen_run!(inst)
          return unless lumen?(inst)
          # Live redraw uses the Wave continuous UV method. The older slice
          # redraw stays only when that kit is not loaded.
          if defined?(Artwork) && Artwork.respond_to?(:reapply_lumen_run!)
            return Artwork.reapply_lumen_run!(inst)
          end
          run = expand_lumen_run(inst.model, [inst])
          run.each { |mod| reapply_lumen!(mod) if lumen_artwork_stored?(mod) }
        rescue StandardError
          nil
        end

        def lumen_artwork_stored?(inst)
          return false unless lumen?(inst)
          !Attributes.get(inst, Constants::KEY_ARTWORK_PATH).to_s.empty? &&
            !Attributes.get(inst, KEY_U0).to_s.empty?
        rescue StandardError
          false
        end

        # Fabric rear artwork needs the rear sheet switched on. Otherwise the
        # picture goes on the front face and no sheet is created.
        def effective_side(wall, side)
          return :front if side.to_sym == :rear && fabric?(wall) && !rear_sheet_on?(wall)
          side.to_sym == :rear ? :rear : :front
        end

        def rear_sheet_on?(wall)
          fabric?(wall) &&
            Products::Fabric::Geometry.rear_graphic_enabled?(wall) &&
            graphic_group(wall, :rear)
        rescue StandardError
          false
        end

        # The outer side of that one face. The inside of the sheet stays plain.
        def paint_outward!(face, material, side, row)
          ny = face.respond_to?(:normal) ? face.normal.y.to_f : 0.0
          outward_is_positive_y = side.to_sym != :rear
          front_of_face = ny.abs < 1.0e-6 || ((ny > 0.0) == outward_is_positive_y)
          if front_of_face
            face.material = material
          else
            face.back_material = material
          end
          map_face!(face, material, row, front_of_face)
        end

        def outer_faces(inst, side)
          group = graphic_group(inst, side)
          return [] unless group
          faces = group.entities.grep(Sketchup::Face).select { |f| f.valid? }
          return [] if faces.empty?
          ys = faces.map { |f| face_y(f) }
          target = side.to_sym == :rear ? ys.min : ys.max
          faces.select { |f| (face_y(f) - target).abs < 0.05.mm }
        end

        def apply!(model, walls, side, path)
          load_path = safe_image_path(normalize_image_path(path))
          unless load_path && File.file?(load_path)
            UI.messagebox("Image file not found:\n#{path}")
            return false
          end
          walls = expand_lumen_run(model, walls) if Array(walls).any? { |w| lumen?(w) }
          mat = model.materials.add(material_name(walls, side))
          unless attach_texture!(mat, load_path)
            UI.messagebox("SketchUp could not load that image:\n#{path}")
            return false
          end
          size_texture!(mat, walls, side)
          ok = paint!(walls, side, mat, load_path)
          label = side.to_sym == :rear ? 'rear' : 'front'
          if side.to_sym == :rear && walls.all? { |w| fabric?(w) && !rear_sheet_on?(w) }
            label = 'front'
          end
          Sketchup.status_text = "Artwork #{label}: one picture across #{walls.size} #{walls.size == 1 ? 'module' : 'modules'}"
          ok
        end

        # One action for every selected Lumen module and Fabric wall.
        # Front and rear are both cleared. Faces that were never painted stay.
        def clear_selected!(model = nil)
          return false unless License.require_active!
          model ||= Sketchup.active_model
          walls = selected_sheets(model)
          if walls.empty?
            UI.messagebox('Select the Lumen modules or Fabric walls, then choose Clear Artwork.')
            return false
          end
          lumens = walls.select { |w| lumen?(w) }
          fabrics = walls.reject { |w| lumen?(w) }
          walls = expand_lumen_run(model, lumens) + fabrics
          with_operation(model, 'Clear Artwork') do
            n = clear!(walls)
            if n.zero?
              UI.messagebox('Those modules have no artwork to clear.')
              false
            else
              Sketchup.status_text = "Clear Artwork: plain sheet restored on #{walls.size} #{walls.size == 1 ? 'module' : 'modules'}"
              true
            end
          end
        end

        def clear!(walls)
          n = 0
          Array(walls).each do |wall|
            next unless alive?(wall) && (lumen?(wall) || fabric?(wall))
            artwork_faces(wall).each do |face|
              restore_face!(face, wall)
              n += 1
            end
            Attributes.set(wall, KEY_U0, '')
            Attributes.set(wall, KEY_U1, '')
            Attributes.set(wall, KEY_SIDE, '')
            Attributes.set(wall, KEY_MAT, '')
            Attributes.set(wall, Constants::KEY_ARTWORK_PATH, '') if lumen?(wall)
          end
          n
        end

        def selected(model, product)
          return [] unless model && model.respond_to?(:selection)
          found = model.selection.grep(Sketchup::ComponentInstance).select do |ent|
            product.to_sym == :lumen ? lumen?(ent) : fabric?(ent)
          end
          path = model.respond_to?(:active_path) ? model.active_path : nil
          if path
            path.each do |ent|
              next unless ent.is_a?(Sketchup::ComponentInstance)
              found << ent if product.to_sym == :lumen ? lumen?(ent) : fabric?(ent)
            end
          end
          found.uniq
        end

        def order_walls(walls)
          return walls if walls.size < 2
          chained = order_lumen_chain(walls)
          return chained if chained
          right = ::ISOframe::StandDesigner::Geometry.graphic_front_right_vector(walls.first)
          walls.sort_by { |w| plan_dot(w.transformation.origin, right) }
        end

        # A joined Lumen run is one wall. Selecting any module of that run
        # paints the whole run once.
        def expand_lumen_run(model, walls)
          return walls if walls.nil? || walls.empty?
          pool = lumen_modules_in_model(model)
          out = []
          seen = {}
          walls.each do |wall|
            next unless lumen?(wall)
            component = lumen_component(model, wall, pool)
            component.each do |mod|
              next if seen[mod.entityID]
              seen[mod.entityID] = true
              out << mod
            end
          end
          out.empty? ? walls : out
        rescue StandardError
          walls
        end

        def lumen_modules_in_model(model)
          found = []
          lists = []
          lists << model.entities if model.respond_to?(:entities)
          lists << model.active_entities if model.respond_to?(:active_entities)
          lists.compact.uniq.each do |ents|
            ents.grep(Sketchup::ComponentInstance).each do |ent|
              found << ent if lumen?(ent)
            end
          end
          if defined?(Products::Lumen::Geometry)
            Products::Lumen::Geometry.lumen_instances(model).each do |ent|
              found << ent if lumen?(ent)
            end
          end
          found.uniq
        rescue StandardError
          []
        end

        # The join graph can miss the first placed module on the first paint.
        # Grow the run across touching tips and recorded Internal 90 posts too.
        def lumen_component(model, start, pool)
          graph = defined?(Products::Lumen::Chains) ? Products::Lumen::Chains.build_graph(model) : nil
          seen = { start.entityID => start }
          queue = [start]
          until queue.empty?
            cur = queue.shift
            neighbors = []
            if graph
              Array(graph[:adj][cur.entityID]).each do |edge|
                neighbors << Products::Lumen::Chains.other_wall(edge, cur)
              end
            end
            pool.each do |other|
              next if seen[other.entityID]
              neighbors << other if lumen_linked?(model, cur, other)
            end
            neighbors.each do |other|
              next unless other && other.valid? && !seen[other.entityID]
              seen[other.entityID] = other
              queue << other
            end
          end
          seen.values
        end

        def lumen_linked?(model, a, b)
          return false unless a && b && a.entityID != b.entityID
          return true if lumen_tips_touch?(a, b)
          lumen_join_record?(model, a, b)
        rescue StandardError
          false
        end

        def lumen_tips_touch?(a, b)
          geo = Products::Lumen::Geometry
          tol = Products::Lumen::Constants::SNAP_OCCUPIED_TOL_MM.mm
          %i[left right].each do |ea|
            ta = geo.tip_world_for_end(a, ea)
            %i[left right].each do |eb|
              return true if geo.plan_distance(ta, geo.tip_world_for_end(b, eb)) <= tol
            end
          end
          false
        end

        def lumen_join_record?(model, a, b)
          geo = Products::Lumen::Geometry
          pa = geo.persistent_id_str(a)
          pb = geo.persistent_id_str(b)
          return false if pa.empty? || pb.empty?
          geo.lumen_instances(model).any? do |ent|
            next false unless geo.lumen_join?(ent)
            ids = [
              Attributes.get(ent, Products::Lumen::Constants::KEY_JOIN_WALL_A_PID, '').to_s,
              Attributes.get(ent, Products::Lumen::Constants::KEY_JOIN_WALL_B_PID, '').to_s
            ]
            ids.include?(pa) && ids.include?(pb)
          end
        end

        # Walk the joined run from one free end so the picture continues
        # across a straight join or an Internal 90. Unjoined modules keep
        # the viewer-left to viewer-right order.
        def order_lumen_chain(walls)
          return nil unless walls.all? { |w| lumen?(w) }
          return nil unless defined?(Products::Lumen::Chains)
          model = walls.first.model
          graph = Products::Lumen::Chains.build_graph(model)
          group = Products::Lumen::Chains.component(graph, walls.first)
          ids = walls.map(&:entityID)
          return nil unless walls.all? { |w| group.any? { |g| g.entityID == w.entityID } }
          return nil unless group.size == walls.size && walls.size > 1
          start = walls.find { |w| Products::Lumen::Chains.free_ends(graph, [w]).any? } || walls.first
          ordered = [start]
          seen = { start.entityID => true }
          cur = start
          loop do
            edge = graph[:adj][cur.entityID].find do |e|
              other = Products::Lumen::Chains.other_wall(e, cur)
              ids.include?(other.entityID) && !seen[other.entityID]
            end
            break unless edge
            cur = Products::Lumen::Chains.other_wall(edge, cur)
            seen[cur.entityID] = true
            ordered << cur
          end
          ordered.size == walls.size ? ordered : nil
        rescue StandardError
          nil
        end

        def viewer_right_is_positive_x?(inst)
          right = ::ISOframe::StandDesigner::Geometry.graphic_front_right_vector(inst)
          x = inst.transformation.xaxis
          (x.x * right.x) + (x.y * right.y) >= 0.0
        end

        def u_at(x, x0, x1, u0, u1, positive_x_is_right)
          span = x1 - x0
          t = span.abs < 1e-9 ? 0.0 : (x - x0) / span
          t = 0.0 if t < 0.0
          t = 1.0 if t > 1.0
          t = 1.0 - t unless positive_x_is_right
          u0 + (t * (u1 - u0))
        end

        def selected_sheets(model)
          return [] unless model && model.respond_to?(:selection)
          model.selection.grep(Sketchup::ComponentInstance).select { |ent| lumen?(ent) || fabric?(ent) }
        end

        def artwork_faces(wall)
          return [] unless wall && wall.definition
          seen = {}
          collect_faces(wall.definition, seen).select do |face|
            plugin_artwork?(face.material) || plugin_artwork?(face.back_material)
          end
        end

        def collect_faces(ent, seen, out = [])
          defn = ent.is_a?(Sketchup::ComponentDefinition) ? ent : (ent.respond_to?(:definition) ? ent.definition : nil)
          if defn
            return out if seen[defn.object_id]
            seen[defn.object_id] = true
          end
          ents = ent.respond_to?(:entities) ? ent.entities : (defn && defn.entities)
          return out unless ents
          ents.each do |e|
            next unless e && e.valid?
            if e.is_a?(Sketchup::Face)
              out << e
            elsif e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance)
              collect_faces(e, seen, out)
            end
          end
          out
        end

        def plugin_artwork?(mat)
          label = material_label(mat)
          label.start_with?(MATERIAL_PREFIX) || label.start_with?('ISOframe Artwork UV')
        end

        def material_label(mat)
          return '' if mat.nil?
          mat.respond_to?(:name) ? mat.name.to_s : ''
        end

        def remember_plain!(face, wall)
          return if Attributes.get(face, KEY_PLAIN).to_s.include?(',')
          front = rgb_of(face.material) || plain_rgb(wall)
          back = rgb_of(face.back_material) || front
          Attributes.set(face, KEY_PLAIN, "#{front.join(',')}|#{back.join(',')}")
        end

        def restore_face!(face, wall)
          front, back = decode_plain(Attributes.get(face, KEY_PLAIN))
          front ||= plain_rgb(wall)
          back ||= front
          face.material = Sketchup::Color.new(*front)
          face.back_material = Sketchup::Color.new(*back)
          Attributes.set(face, KEY_PLAIN, '')
        end

        def decode_plain(raw)
          a, b = raw.to_s.split('|', 2)
          [parse_rgb(a), parse_rgb(b)]
        end

        def parse_rgb(text)
          parts = text.to_s.split(',').map { |n| Integer(n) }
          return nil unless parts.size == 3
          parts
        rescue StandardError
          nil
        end

        def rgb_of(mat)
          return nil if mat.nil? || plugin_artwork?(mat)
          c = mat.respond_to?(:color) && mat.color ? mat.color : mat
          if c.respond_to?(:red)
            [c.red.to_i, c.green.to_i, c.blue.to_i]
          elsif c.respond_to?(:rgb) && c.rgb
            c.rgb.flatten[0, 3].map(&:to_i)
          end
        end

        def plain_rgb(wall)
          if lumen?(wall)
            Products::Lumen::Constants::GRAPHIC_RGB.to_a[0, 3]
          else
            Products::Fabric::Constants::GRAPHIC_RGB.to_a[0, 3]
          end
        end

        def sheet_wall?(wall, _side)
          lumen?(wall) || fabric?(wall)
        end

        def lumen?(ent)
          Products::Lumen::Geometry.lumen_module?(ent)
        rescue StandardError
          false
        end

        def fabric?(ent)
          return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
          Attributes.get(ent, Constants::KEY_TYPE).to_s == Constants::TYPE_FABRIC_WALL
        rescue StandardError
          false
        end

        def alive?(ent)
          ent && ent.valid?
        rescue StandardError
          false
        end

        def width_mm(inst)
          if lumen?(inst)
            Products::Lumen::Geometry.wall_width_mm(inst)
          else
            Products::Fabric::Geometry.wall_local_width_mm(inst)
          end
        end

        def height_mm(inst)
          if lumen?(inst)
            key = Products::Lumen::Geometry.wall_height_key(inst)
            Products::Lumen::Constants::HEIGHTS_MM[key] || Products::Lumen::Constants::HEIGHTS_MM[Products::Lumen::Constants::DEFAULT_HEIGHT]
          else
            key = Products::Fabric::Geometry.wall_height_key(inst)
            Products::Fabric::Constants::HEIGHTS_MM[key] || 2270.0
          end
        end

        def graphic_group(inst, side)
          return nil unless inst && inst.definition
          name = group_name(inst, side)
          inst.definition.entities.grep(Sketchup::Group).find { |g| g.valid? && g.name.to_s == name }
        rescue StandardError
          nil
        end

        def group_name(inst, side)
          rear = side.to_sym == :rear
          if lumen?(inst)
            rear ? Products::Lumen::Constants::GROUP_GRAPHIC_REAR : Products::Lumen::Constants::GROUP_GRAPHIC_FRONT
          else
            rear ? Products::Fabric::Constants::GROUP_GRAPHIC_REAR : Products::Fabric::Constants::GROUP_GRAPHIC
          end
        end

        def ensure_sheet!(inst, side)
          !graphic_group(inst, side).nil?
        rescue StandardError
          false
        end

        def unique!(inst)
          return unless inst.respond_to?(:make_unique)
          defn = inst.definition
          count = if defn.respond_to?(:count_instances)
                    defn.count_instances
                  elsif defn.respond_to?(:instances)
                    defn.instances.size
                  else
                    1
                  end
          inst.make_unique if count.to_i > 1
        rescue StandardError
          nil
        end

        def face_points(face)
          # SketchUp faces have no pts. Read the real outline so the picture
          # can be mapped. The stub still supplies pts.
          if face.respond_to?(:outer_loop) && face.outer_loop
            pts = face.outer_loop.vertices.map(&:position)
            return pts if pts.size >= 3
          end
          if face.respond_to?(:vertices)
            pts = face.vertices.map(&:position)
            return pts if pts.size >= 3
          end
          raw = face.respond_to?(:pts) ? face.pts : []
          list = raw.respond_to?(:flatten) ? raw.flatten : Array(raw)
          list.filter_map do |p|
            if p.respond_to?(:y)
              p
            elsif p.is_a?(Array) && p.size >= 3
              Geom::Point3d.new(p[0], p[1], p[2])
            end
          end
        end

        def lumen_face_span(faces)
          pts = Array(faces).flat_map { |face| face_points(face) }
          return nil if pts.size < 3
          xs = pts.map { |p| p.x.to_f }
          zs = pts.map { |p| p.z.to_f }
          { span_x0: xs.min, span_x1: xs.max, span_z0: zs.min, span_z1: zs.max }
        rescue StandardError
          nil
        end

        def face_y(face)
          pts = face_points(face)
          return 0.0 if pts.empty?
          pts.sum { |p| p.y.to_f } / pts.size
        end

        # horiz: 0 at the left of the picture, 1 at the right.
        # up: 0 at the bottom of the wall, 1 at the top.
        # The picture keeps its own orientation. A portrait image is not
        # turned 90 degrees to fit a landscape wall. It is stretched to the wall.
        def fabric_picture_uv(horiz, up)
          h = horiz.to_f
          z = up.to_f
          h = 0.0 if h < 0.0
          h = 1.0 if h > 1.0
          z = 0.0 if z < 0.0
          z = 1.0 if z > 1.0
          [h, z]
        end

        def map_face!(face, material, row, front_of_face = true)
          return unless face.respond_to?(:position_material)
          if row[:wall] && fabric?(row[:wall])
            map_fabric_upright!(face, material, row, front_of_face)
            return
          end
          # Lumen uses the same 0..1 pins as the Wave wall. Texture-size UVs
          # are rejected, and SketchUp then fits the whole picture on each face.
          map_lumen_upright!(face, material, row, front_of_face)
        rescue StandardError
          nil
        end

        def map_lumen_upright!(face, material, row, front_of_face)
          tex = material.respond_to?(:texture) ? material.texture : nil
          return unless tex
          pts = face_points(face)
          return if pts.size < 3
          xs = pts.map { |p| p.x.to_f }
          zs = pts.map { |p| p.z.to_f }
          x0, x1 = xs.min, xs.max
          z0, z1 = zs.min, zs.max
          return if (x1 - x0).abs < 1e-6 || (z1 - z0).abs < 1e-6
          positive = row[:viewer_right_is_positive_x]
          x0 = row[:span_x0] if row[:span_x0]
          x1 = row[:span_x1] if row[:span_x1]
          z0 = row[:span_z0] if row[:span_z0]
          z1 = row[:span_z1] if row[:span_z1]
          samples = pts.map do |point|
            {
              point: point,
              u: u_at(point.x, x0, x1, row[:u0], row[:u1], positive),
              v: z_frac(point.z, z0, z1)
            }
          end
          bl = samples.min_by { |sample| sample[:point].x.to_f + sample[:point].z.to_f }
          br = samples.max_by { |sample| sample[:point].x.to_f - sample[:point].z.to_f }
          tl = samples.max_by { |sample| sample[:point].z.to_f - sample[:point].x.to_f }
          picked = [bl, br, tl].uniq { |sample| sample[:point] }
          return if picked.size < 3
          pins = [bl, br, tl].flat_map do |sample|
            [sample[:point], Geom::Point3d.new(sample[:u], sample[:v], 0)]
          end
          pin_lumen_face!(face, material, pins, front_of_face)
        rescue StandardError
          nil
        end

        def pin_lumen_face!(face, material, pins, front_of_face)
          states = []
          if face.respond_to?(:edges)
            face.edges.each do |edge|
              next unless edge && edge.valid?
              states << [edge, edge.soft?, edge.smooth?, edge.hidden?]
              edge.soft = false
              edge.smooth = false
              edge.hidden = false
            end
          end
          if face.respond_to?(:clear_texture_projection) && face.respond_to?(:texture_projected?)
            face.clear_texture_projection(front_of_face) if face.texture_projected?(front_of_face)
          end
          # Same pin form as the artwork kit: definition points, 0..1 UVs.
          ok = face.position_material(material, pins, front_of_face)
          ok = face.position_material(material, pins, front_of_face) if ok == false
          ok
        ensure
          Array(states).each do |edge, soft, smooth, hidden|
            next unless edge && edge.valid?
            edge.soft = soft
            edge.smooth = smooth
            edge.hidden = hidden
          rescue StandardError
            nil
          end
        end

        # One outward face. The reverse stays plain, so the graphic does not show through.
        def map_fabric_upright!(face, material, row, front_of_face)
          tex = material.respond_to?(:texture) ? material.texture : nil
          return unless tex
          pts = face_points(face)
          return if pts.size < 3
          xs = pts.map { |p| p.x.to_f }
          zs = pts.map { |p| p.z.to_f }
          x0, x1 = xs.min, xs.max
          z0, z1 = zs.min, zs.max
          return if (x1 - x0).abs < 1e-6 || (z1 - z0).abs < 1e-6
          tw, th = texture_wh(tex)
          positive = row[:viewer_right_is_positive_x]
          samples = pts.map do |point|
            horiz = u_at(point.x, x0, x1, row[:u0], row[:u1], positive)
            up = z_frac(point.z, z0, z1)
            u, v = fabric_picture_uv(horiz, up)
            { point: point, u: u, v: v, horiz: horiz, up: up }
          end
          bl = samples.min_by { |sample| sample[:horiz] + sample[:up] }
          br = samples.max_by { |sample| sample[:horiz] - sample[:up] }
          tl = samples.max_by { |sample| sample[:up] - sample[:horiz] }
          return if [bl, br, tl].uniq { |sample| sample[:point] }.size < 3
          uv = lambda do |sample|
            Geom::Point3d.new(sample[:u] * tw, sample[:v] * th, 1)
          end
          face.position_material(
            material,
            [bl[:point], uv.call(bl), br[:point], uv.call(br), tl[:point], uv.call(tl)],
            front_of_face
          )
        rescue StandardError
          nil
        end

        def z_frac(z, z0, z1)
          span = z1 - z0
          return 0.0 if span.abs < 1e-9
          t = (z - z0) / span
          t = 0.0 if t < 0.0
          t = 1.0 if t > 1.0
          t
        end

        def texture_wh(tex)
          size = tex.size
          w = size.respond_to?(:x) ? size.x.to_f : size[0].to_f
          h = size.respond_to?(:y) ? size.y.to_f : size[1].to_f
          w = 1.0 if w <= 1e-9
          h = 1.0 if h <= 1e-9
          [w, h]
        rescue StandardError
          [1.0, 1.0]
        end

        def size_texture!(mat, walls, side)
          return unless mat.respond_to?(:texture) && mat.texture
          widths = plan(walls, side).map { |row| width_mm(row[:wall]) }
          total = widths.sum
          total = 1.0 if total <= 1e-6
          tall = walls.map { |w| height_mm(w) }.max || 2270.0
          mat.texture.size = [total.mm, tall.to_f.mm]
        rescue StandardError
          nil
        end

        def attach_texture!(mat, path)
          if mat.respond_to?(:texture=)
            begin
              mat.texture = path
              return true if mat.respond_to?(:texture) && mat.texture
            rescue StandardError
              nil
            end
          end
          return false unless defined?(Sketchup::ImageRep)
          rep = Sketchup::ImageRep.new
          return false unless load_rep(rep, path)
          mat.texture = rep
          mat.respond_to?(:texture) && mat.texture
        rescue StandardError
          false
        end

        def load_rep(rep, path)
          return false unless rep && path && File.file?(path)
          result = rep.load_file(path)
          result != false && rep.width.to_i > 0
        rescue StandardError
          false
        end

        def material_name(walls, side)
          ids = walls.map { |w| w.respond_to?(:persistent_id) ? w.persistent_id : w.object_id }.join('-')
          "ISOframe Sheet #{side} #{ids} #{Time.now.to_i}"
        end

        def panel_title(side)
          side.to_sym == :rear ? 'Rear graphic artwork' : 'Artwork'
        end

        def empty_message(product, side = nil)
          name = product.to_sym == :lumen ? 'Lumen modules' : 'Fabric walls'
          # Rear graphic artwork keeps the pre-v0.1.217 prompt.
          action = side.to_s == 'rear' ? 'Artwork' : 'Place artwork'
          "Select the #{name}, then choose #{action}."
        end

        def plan_dot(point, vec)
          (point.x.to_f * vec.x.to_f) + (point.y.to_f * vec.y.to_f)
        end

        def normalize_image_path(path)
          return nil if path.nil?
          s = path.to_s.strip
          return nil if s.empty?
          s = s[1..-2] if (s.start_with?('"') && s.end_with?('"')) || (s.start_with?("'") && s.end_with?("'"))
          s = s.tr('\\', '/')
          begin
            s = File.expand_path(s)
          rescue StandardError
            nil
          end
          s
        end

        def safe_image_path(path)
          return nil unless path && File.file?(path)
          ext = File.extname(path).downcase
          return path unless ext == '.jpeg' || path.include?(' ')
          require 'fileutils'
          require 'tmpdir'
          dir = File.join(Dir.tmpdir, 'isoframe_sheet_artwork')
          FileUtils.mkdir_p(dir)
          dest = File.join(dir, "sheet_#{Process.pid}_#{Time.now.to_i}_#{rand(100_000)}.jpg")
          FileUtils.cp(path, dest)
          dest
        rescue StandardError
          path
        end

        def with_operation(model, name)
          if model.respond_to?(:start_operation)
            model.start_operation(name, true)
            begin
              result = yield
              if result == false
                model.abort_operation if model.respond_to?(:abort_operation)
              elsif model.respond_to?(:commit_operation)
                model.commit_operation
              end
              result
            rescue StandardError => e
              model.abort_operation if model.respond_to?(:abort_operation)
              UI.messagebox("#{name} failed:\n#{e.message}")
              false
            end
          else
            yield
          end
        end

        def artwork_host(path)
          ents = path_entities(path)
          ents.reverse_each do |ent|
            next unless ent.is_a?(Sketchup::ComponentInstance)
            room = storage_room_of(ent)
            return room if room
          end
          ents.reverse_each do |ent|
            next unless ent.is_a?(Sketchup::ComponentInstance)
            return ent if ceiling_module?(ent) || lumen_ceiling?(ent)
          end
          ents.reverse_each do |ent|
            next unless ent.is_a?(Sketchup::ComponentInstance)
            return ent if return_module?(ent)
            return ent if fabric?(ent)
          end
          nil
        rescue StandardError
          nil
        end

        def path_entities(path)
          return [] if path.nil?
          return path.to_a if path.respond_to?(:to_a) && !path.is_a?(Array)
          Array(path)
        rescue StandardError
          Array(path)
        end

        def storage_room_of(ent)
          return nil unless defined?(Products::Fabric::StorageRoom)
          return ent if Products::Fabric::StorageRoom.room?(ent)
          Products::Fabric::StorageRoom.parent_of(ent)
        rescue StandardError
          nil
        end

        def ceiling_module?(ent)
          defined?(Products::Fabric::Ceiling) && Products::Fabric::Ceiling.ceiling?(ent)
        rescue StandardError
          false
        end

        def lumen_ceiling?(ent)
          defined?(Products::Fabric::LumenCeiling) && Products::Fabric::LumenCeiling.ceiling?(ent)
        rescue StandardError
          false
        end

        def return_module?(ent)
          defined?(Products::Fabric::LeftReturn) && Products::Fabric::LeftReturn.return_module?(ent)
        rescue StandardError
          false
        end

        def special_artwork?(ent)
          return false unless ent && ent.valid?
          storage_room_of(ent) || ceiling_module?(ent) || lumen_ceiling?(ent) || return_module?(ent)
        rescue StandardError
          false
        end

        def apply_special!(wall, face, path, side, image_path)
          load_path = safe_image_path(normalize_image_path(image_path))
          unless load_path && File.file?(load_path)
            UI.messagebox("Image file not found:\n#{image_path}")
            return false
          end
          room = storage_room_of(wall)
          if room
            if side.to_sym == :rear
              UI.messagebox('A storage room takes Place artwork. The picture runs across the door, the return, and the side.')
              return false
            end
            return paint_storage_room!(room, load_path)
          end
          if ceiling_module?(wall) || lumen_ceiling?(wall)
            return paint_ceiling!(wall, face, path, side, load_path)
          end
          if return_module?(wall)
            if side.to_sym == :rear
              UI.messagebox('A return module cannot take a fabric graphic on the rear.')
              return false
            end
            return paint_return!(wall, load_path)
          end
          false
        end

        def paint_storage_room!(room, path)
          ret = Products::Fabric::StorageRoom.nested_return(room)
          door = Products::Fabric::StorageRoom.nested_door(room)
          unless ret && ret.valid? && door && door.valid?
            UI.messagebox('Artwork: the storage room door or return could not be found.')
            return false
          end
          unique!(room)
          ret = Products::Fabric::StorageRoom.nested_return(room)
          door = Products::Fabric::StorageRoom.nested_door(room)
          unique!(ret)
          unique!(door)
          run, upper = storage_pieces(room, ret, door)
          if run.empty?
            UI.messagebox('Artwork: the storage room graphics could not be painted.')
            return false
          end
          mat = room.model.materials.add(material_name([room], :front))
          return false unless attach_texture!(mat, path)
          total = run.sum { |piece| piece[:width] }
          total = 1.0 if total <= 1e-6
          z0, z1 = storage_height_span(run, upper)
          tall = ((z1 - z0) * 25.4).abs
          tall = 2270.0 if tall < 10.0
          mat.texture.size = [total.mm, tall.to_f.mm] if mat.texture.respond_to?(:size=)
          acc = 0.0
          door_piece = run.find { |piece| piece[:role] == :door }
          door_u = [0.0, 1.0]
          run.each do |piece|
            u0 = acc / total
            acc += piece[:width]
            u1 = acc / total
            door_u = [u0, u1] if piece[:role] == :door
            piece[:faces].each do |face|
              remember_plain!(face, room)
              paint_storage_face!(face, mat, u0, u1, z0, z1, piece[:flip], piece[:tr])
            end
          end
          if upper && door_piece
            upper[:faces].each do |face|
              remember_plain!(face, room)
              paint_storage_header!(face, mat, door_u[0], door_u[1], z0, z1, door_piece, upper)
            end
          end
          Sketchup.status_text = 'Artwork: one picture across the storage room door, header, 400 mm side, and 900 mm return'
          true
        rescue StandardError => e
          UI.messagebox("Artwork failed:\n#{e.message}")
          false
        end

        # One picture across the door, the 400 mm side, and the 900 mm return.
        # Left-hand and right-hand rooms use that same walk. The header sits
        # above the door and keeps the door's slice of the picture.
        def storage_pieces(room, ret, door)
          kind = Products::Fabric::LeftReturn.kind_of(ret)
          return_name = kind == Products::Fabric::LeftReturn::KIND_RIGHT ? Products::Fabric::LeftReturn::GROUP_GRAPHIC_RETURN_RIGHT : Products::Fabric::LeftReturn::GROUP_GRAPHIC_RETURN
          room_tr = room.transformation
          front = piece_from_group(ret, room_tr * ret.transformation, Products::Fabric::Constants::GROUP_GRAPHIC)
          side = piece_from_group(ret, room_tr * ret.transformation, return_name)
          leaf = piece_from_group(door, room_tr * door.transformation, Products::Fabric::Constants::GROUP_GRAPHIC)
          upper = piece_from_door_upper(door, room_tr * door.transformation)
          front[:role] = :return if front
          side[:role] = :side if side
          leaf[:role] = :door if leaf
          upper[:role] = :upper if upper
          ordered = [leaf, side, front].compact
          ordered.each_with_index { |piece, i| piece[:flip] = storage_flip?(piece, ordered, i) }
          upper[:flip] = leaf ? leaf[:flip] : false if upper
          [ordered, upper]
        end

        def storage_height_span(run, upper)
          zs = []
          (Array(run) + [upper]).compact.each do |piece|
            Array(piece[:world]).each { |pt| zs << pt.z.to_f }
          end
          return [0.0, 2270.0 / 25.4] if zs.empty?
          [zs.min, zs.max]
        end

        def storage_flip?(piece, ordered, index)
          pts = Array(piece && piece[:world])
          return false if pts.size < 2
          use_y = span_of(pts, :y) > span_of(pts, :x)
          lo = pts.min_by { |pt| use_y ? pt.y : pt.x }
          hi = pts.max_by { |pt| use_y ? pt.y : pt.x }
          return false unless lo && hi
          nxt = ordered[index + 1] || ordered[index - 1]
          npts = Array(nxt && nxt[:world])
          return false if npts.empty?
          # The end nearer the neighbouring sheet is the corner. U increases
          # toward that corner when this sheet comes first, and away from it
          # when this sheet comes second.
          d_lo = npts.map { |pt| Math.hypot(lo.x - pt.x, lo.y - pt.y) }.min
          d_hi = npts.map { |pt| Math.hypot(hi.x - pt.x, hi.y - pt.y) }.min
          if index < ordered.size - 1
            d_lo < d_hi
          else
            d_hi < d_lo
          end
        rescue StandardError
          false
        end

        def paint_storage_face!(face, material, u0, u1, z0, z1, flip, tr = nil)
          pts = face_points(face)
          return if pts.size < 3
          use_y = span_of(pts, :y) > span_of(pts, :x)
          h0 = use_y ? pts.map(&:y).min : pts.map(&:x).min
          h1 = use_y ? pts.map(&:y).max : pts.map(&:x).max
          return if (h1 - h0).abs < 1e-6 || (z1 - z0).abs < 1e-6
          samples = pts.map do |point|
            horiz = use_y ? point.y : point.x
            frac = (horiz - h0) / (h1 - h0)
            frac = 1.0 - frac if flip
            world = tr ? point.transform(tr) : point
            v = (world.z.to_f - z0) / (z1 - z0)
            v = 0.0 if v < 0.0
            v = 1.0 if v > 1.0
            { point: point, u: u0 + frac * (u1 - u0), v: v, horiz: frac }
          end
          pin_storage_samples!(face, material, samples)
        rescue StandardError
          nil
        end

        # The header is the top of the door. Its U follows the door span, and
        # its V is the upper band of the same picture.
        def paint_storage_header!(face, material, u0, u1, z0, z1, door_piece, upper)
          pts = face_points(face)
          return if pts.size < 3
          door_pts = Array(door_piece && door_piece[:world])
          return if door_pts.size < 2
          use_y = span_of(door_pts, :y) > span_of(door_pts, :x)
          d0 = door_pts.map { |pt| use_y ? pt.y.to_f : pt.x.to_f }.min
          d1 = door_pts.map { |pt| use_y ? pt.y.to_f : pt.x.to_f }.max
          return if (d1 - d0).abs < 1e-6 || (z1 - z0).abs < 1e-6
          tr = upper && upper[:tr]
          samples = pts.map do |point|
            world = tr ? point.transform(tr) : point
            horiz = use_y ? world.y.to_f : world.x.to_f
            frac = (horiz - d0) / (d1 - d0)
            frac = 0.0 if frac < 0.0
            frac = 1.0 if frac > 1.0
            frac = 1.0 - frac if door_piece[:flip]
            v = (world.z.to_f - z0) / (z1 - z0)
            v = 0.0 if v < 0.0
            v = 1.0 if v > 1.0
            { point: point, u: u0 + frac * (u1 - u0), v: v, horiz: frac }
          end
          pin_storage_samples!(face, material, samples)
        rescue StandardError
          nil
        end

        # Texture-size pins are rejected on these faces, and SketchUp then
        # fits the whole picture on each panel. 0..1 pins keep one picture.
        def pin_storage_samples!(face, material, samples)
          bl = samples.min_by { |sample| sample[:horiz] + sample[:v] }
          br = samples.max_by { |sample| sample[:horiz] - sample[:v] }
          tl = samples.max_by { |sample| sample[:v] - sample[:horiz] }
          return if [bl, br, tl].uniq { |sample| sample[:point] }.size < 3
          pins = [bl, br, tl].flat_map do |sample|
            [sample[:point], Geom::Point3d.new(sample[:u], sample[:v], 0)]
          end
          face.material = material
          face.back_material = material
          pin_lumen_face!(face, material, pins, true)
          pin_lumen_face!(face, material, pins, false)
        rescue StandardError
          nil
        end

        def paint_return!(ret, path)
          unique!(ret)
          kind = Products::Fabric::LeftReturn.kind_of(ret)
          names = [Products::Fabric::Constants::GROUP_GRAPHIC]
          names << Products::Fabric::LeftReturn::GROUP_GRAPHIC_RETURN if kind != Products::Fabric::LeftReturn::KIND_RIGHT
          names << Products::Fabric::LeftReturn::GROUP_GRAPHIC_RETURN_RIGHT if kind != Products::Fabric::LeftReturn::KIND_LEFT
          pieces = names.map { |name| piece_from_group(ret, ret.transformation, name) }.compact
          return false if pieces.empty?
          mat = ret.model.materials.add(material_name([ret], :front))
          return false unless attach_texture!(mat, path)
          total = pieces.sum { |piece| piece[:width] }
          total = 1.0 if total <= 1e-6
          tall = pieces.map { |piece| piece[:height] }.max || 2270.0
          mat.texture.size = [total.mm, tall.to_f.mm] if mat.texture.respond_to?(:size=)
          acc = 0.0
          pieces.each do |piece|
            u0 = acc / total
            acc += piece[:width]
            u1 = acc / total
            piece[:faces].each { |face| remember_plain!(face, ret); paint_span_face!(face, mat, u0, u1) }
          end
          true
        rescue StandardError
          false
        end

        # The panel above the 2000 mm door sits in UniversalDoorUpperFrame.
        def piece_from_door_upper(door, tr)
          return nil unless door && door.definition
          upper = door.definition.entities.grep(Sketchup::Group).find do |group|
            group && group.valid? && group.name.to_s == Products::Fabric::UniversalDoor::GROUP_UPPER
          end
          return nil unless upper
          group = upper.entities.grep(Sketchup::Group).find do |item|
            item && item.valid? && item.name.to_s == Products::Fabric::Constants::GROUP_GRAPHIC
          end
          return nil unless group
          faces = group.entities.grep(Sketchup::Face).select { |f| f.valid? && upright_face?(f) }
          faces = group.entities.grep(Sketchup::Face).select(&:valid?) if faces.empty?
          faces = outer_group_faces(faces)
          return nil if faces.empty?
          nested = tr * upper.transformation * group.transformation
          pts = faces.flat_map { |face| face_points(face).map { |pt| pt.transform(nested) } }
          return nil if pts.empty?
          width = [span_of(pts, :x), span_of(pts, :y)].max * 25.4
          height = span_of(pts, :z) * 25.4
          width = 1.0 if width < 1.0
          { faces: faces, width: width, height: height, tr: nested, world: pts }
        rescue StandardError
          nil
        end

        def piece_from_group(inst, tr, name)
          return nil unless inst && inst.definition
          group = inst.definition.entities.grep(Sketchup::Group).find { |g| g.valid? && g.name.to_s == name }
          return nil unless group
          faces = group.entities.grep(Sketchup::Face).select { |f| f.valid? && upright_face?(f) }
          faces = group.entities.grep(Sketchup::Face).select(&:valid?) if faces.empty?
          faces = outer_group_faces(faces)
          faces = group.entities.grep(Sketchup::Face).select { |f| f.valid? && upright_face?(f) } if faces.empty?
          return nil if faces.empty?
          nested = tr * group.transformation
          pts = faces.flat_map { |face| face_points(face).map { |pt| pt.transform(nested) } }
          return nil if pts.empty?
          width = [span_of(pts, :x), span_of(pts, :y)].max * 25.4
          height = span_of(pts, :z) * 25.4
          width = 1.0 if width < 1.0
          { faces: faces, width: width, height: height, tr: nested, world: pts }
        rescue StandardError
          nil
        end

        def outer_group_faces(faces)
          return faces if faces.nil? || faces.size < 2
          pts = faces.flat_map { |face| face_points(face) }
          return faces if pts.empty?
          axis = span_of(pts, :x) <= span_of(pts, :y) ? :x : :y
          centres = faces.map { |face| [face, face_centre_axis(face, axis)] }
          lo = centres.map { |item| item[1] }.min
          hi = centres.map { |item| item[1] }.max
          mid = (lo + hi) / 2.0
          outer = centres.select do |face, centre|
            normal = face.normal
            along = axis == :x ? normal.x.to_f : normal.y.to_f
            centre >= mid ? along > 0.2 : along < -0.2
          end.map(&:first)
          outer.empty? ? faces : outer
        rescue StandardError
          faces
        end

        def face_centre_axis(face, axis)
          pts = face_points(face)
          return 0.0 if pts.empty?
          pts.map { |pt| pt.send(axis).to_f }.sum / pts.size
        end

        def upright_face?(face)
          return false unless face.respond_to?(:normal) && face.normal
          face.normal.z.to_f.abs < 0.45
        rescue StandardError
          false
        end

        def span_of(pts, axis)
          vals = pts.map { |pt| pt.send(axis).to_f }
          vals.max - vals.min
        end

        def paint_ceiling!(ceiling, face, path, side, image_path)
          # Read the clicked graphic before make_unique. The ceiling panel and
          # the upright front sheet share the name FabricGraphic, so the pick
          # path decides which face was clicked.
          target = ceiling_clicked_graphic(ceiling, face, path, side)
          unless target
            UI.messagebox('Artwork: click the face of the ceiling graphic.')
            return false
          end
          unique!(ceiling)
          if target == :panel
            return paint_ceiling_panel!(ceiling, image_path, side)
          end
          upright = ceiling_upright(ceiling)
          unless upright && upright.valid?
            UI.messagebox('Artwork: click the face of the ceiling graphic.')
            return false
          end
          unique!(upright)
          use = target == :upright_rear ? :rear : :front
          group = upright_graphic_group(upright, use, lumen_ceiling?(ceiling))
          unless group
            UI.messagebox('Artwork: the ceiling vertical graphic could not be painted.')
            return false
          end
          faces = outer_group_faces(group.entities.grep(Sketchup::Face).select { |item| item.valid? && upright_face?(item) })
          if faces.empty?
            faces = group.entities.grep(Sketchup::Face).select { |item| item.valid? && upright_face?(item) }
          end
          if faces.empty?
            UI.messagebox('Artwork: the ceiling vertical graphic could not be painted.')
            return false
          end
          mat = ceiling.model.materials.add(material_name([ceiling], use))
          unless attach_texture!(mat, image_path)
            UI.messagebox("SketchUp could not load that image:\n#{image_path}")
            return false
          end
          faces.each do |item|
            remember_plain!(item, ceiling)
            paint_span_face!(item, mat, 0.0, 1.0)
          end
          Sketchup.status_text = 'Artwork: painted the clicked ceiling graphic.'
          true
        end

        # Place artwork paints the graphic face that was clicked: the ceiling
        # panel, the upright front, or the upright rear.
        def ceiling_clicked_graphic(ceiling, face, path, _side = :front)
          ents = path_entities(path)
          names = ents.select { |ent| ent.respond_to?(:name) }.map { |ent| ent.name.to_s }
          lumen = lumen_ceiling?(ceiling)
          upright_name = lumen ? Products::Fabric::LumenCeiling::UPRIGHT_NAME : Products::Fabric::Ceiling::UPRIGHT_NAME
          rear_name = lumen ? Products::Lumen::Constants::GROUP_GRAPHIC_REAR : Products::Fabric::Constants::GROUP_GRAPHIC_REAR
          panel_name = lumen ? Products::Fabric::LumenCeiling::GROUP_PANEL : Products::Fabric::Ceiling::GROUP_PANEL
          in_upright = ents.any? do |ent|
            next false unless ent.respond_to?(:name)
            ent.name.to_s == upright_name ||
              (ent.respond_to?(:definition) && ent.definition && ent.definition.name.to_s.include?('Ceiling Upright'))
          end
          return :upright_rear if names.include?(rear_name)
          return :upright_front if in_upright
          return :panel if names.include?(panel_name)
          return nil unless face && face.respond_to?(:normal) && face.normal
          return :panel if face.normal.z.to_f.abs > 0.55
          :upright_front
        rescue StandardError
          nil
        end

        def paint_ceiling_panel!(ceiling, image_path, side)
          group_name = lumen_ceiling?(ceiling) ? Products::Fabric::LumenCeiling::GROUP_PANEL : Products::Fabric::Ceiling::GROUP_PANEL
          group = ceiling.definition.entities.grep(Sketchup::Group).find { |g| g.valid? && g.name.to_s == group_name }
          unless group
            UI.messagebox('Artwork: the ceiling graphic could not be painted.')
            return false
          end
          faces = group.entities.grep(Sketchup::Face).select { |item| item.valid? && item.normal.z.to_f.abs > 0.45 }
          faces = group.entities.grep(Sketchup::Face).select(&:valid?) if faces.empty?
          if faces.empty?
            UI.messagebox('Artwork: the ceiling graphic could not be painted.')
            return false
          end
          mat = ceiling.model.materials.add(material_name([ceiling], side.to_sym == :rear ? :rear : :front))
          unless attach_texture!(mat, image_path)
            UI.messagebox("SketchUp could not load that image:\n#{image_path}")
            return false
          end
          faces.each do |item|
            remember_plain!(item, ceiling)
            paint_flat_face!(item, mat)
          end
          Sketchup.status_text = 'Artwork: painted the clicked ceiling graphic.'
          true
        end

        def upright_graphic_group(upright, side, lumen_upright)
          return nil unless upright && upright.definition
          name = if lumen_upright
                   side.to_sym == :rear ? Products::Lumen::Constants::GROUP_GRAPHIC_REAR : Products::Lumen::Constants::GROUP_GRAPHIC_FRONT
                 else
                   side.to_sym == :rear ? Products::Fabric::Constants::GROUP_GRAPHIC_REAR : Products::Fabric::Constants::GROUP_GRAPHIC
                 end
          upright.definition.entities.grep(Sketchup::Group).find { |group| group.valid? && group.name.to_s == name }
        rescue StandardError
          nil
        end

        def ceiling_upright(ceiling)
          return nil unless ceiling && ceiling.definition
          name = lumen_ceiling?(ceiling) ? Products::Fabric::LumenCeiling::UPRIGHT_NAME : Products::Fabric::Ceiling::UPRIGHT_NAME
          ceiling.definition.entities.grep(Sketchup::ComponentInstance).find { |ent| ent.valid? && ent.name.to_s == name }
        rescue StandardError
          nil
        end

        def ceiling_inside_face?(ceiling, face, path)
          return false unless face
          names = path_entities(path).select { |ent| ent.respond_to?(:name) }.map { |ent| ent.name.to_s }
          panel = lumen_ceiling?(ceiling) ? Products::Fabric::LumenCeiling::GROUP_PANEL : Products::Fabric::Ceiling::GROUP_PANEL
          return true if names.include?(panel)
          face.normal.z.to_f.abs > 0.55
        rescue StandardError
          false
        end

        def ceiling_upright_side(upright, face, path, lumen_upright = false)
          names = path_entities(path).select { |ent| ent.respond_to?(:name) }.map { |ent| ent.name.to_s }
          rear_name = lumen_upright ? Products::Lumen::Constants::GROUP_GRAPHIC_REAR : Products::Fabric::Constants::GROUP_GRAPHIC_REAR
          return :rear if names.include?(rear_name)
          return :front unless face && upright
          # The upright rear sheet sits on the lower local Y of that module.
          ys = face_points(face).map(&:y)
          return :front if ys.empty?
          mid = (ys.min + ys.max) / 2.0
          rear = upright_graphic_group(upright, :rear, lumen_upright)
          front = upright_graphic_group(upright, :front, lumen_upright)
          return :rear if rear && front && mid < face_group_y(front)
          :front
        rescue StandardError
          :front
        end

        def face_group_y(group)
          return 0.0 unless group
          ys = group.entities.grep(Sketchup::Face).flat_map { |face| face_points(face).map(&:y) }
          return 0.0 if ys.empty?
          (ys.min + ys.max) / 2.0
        end

        def paint_ceiling_inside!(ceiling, path)
          group_name = lumen_ceiling?(ceiling) ? Products::Fabric::LumenCeiling::GROUP_PANEL : Products::Fabric::Ceiling::GROUP_PANEL
          group = ceiling.definition.entities.grep(Sketchup::Group).find { |g| g.valid? && g.name.to_s == group_name }
          unless group
            UI.messagebox('Artwork: the inside of the ceiling module could not be painted.')
            return false
          end
          faces = group.entities.grep(Sketchup::Face).select { |face| face.valid? && face.normal.z.to_f < -0.45 }
          if faces.empty?
            faces = group.entities.grep(Sketchup::Face).select { |face| face.valid? && face.normal.z.to_f.abs > 0.45 }
            faces = [faces.min_by { |face| face_points(face).map(&:z).min }] if faces.any?
          end
          if faces.empty?
            UI.messagebox('Artwork: the inside of the ceiling module could not be painted.')
            return false
          end
          mat = ceiling.model.materials.add(material_name([ceiling], :rear))
          unless attach_texture!(mat, path)
            UI.messagebox("SketchUp could not load that image:\n#{path}")
            return false
          end
          faces.each do |face|
            remember_plain!(face, ceiling)
            paint_flat_face!(face, mat)
          end
          Sketchup.status_text = 'Rear graphic artwork: inside of the ceiling module'
          true
        rescue StandardError
          false
        end

        def paint_span_face!(face, material, u0, u1)
          pts = face_points(face)
          return if pts.size < 3
          use_y = span_of(pts, :y) > span_of(pts, :x)
          z0 = pts.map(&:z).min
          z1 = pts.map(&:z).max
          h0 = use_y ? pts.map(&:y).min : pts.map(&:x).min
          h1 = use_y ? pts.map(&:y).max : pts.map(&:x).max
          return if (h1 - h0).abs < 1e-6 || (z1 - z0).abs < 1e-6
          samples = pts.map do |point|
            horiz = use_y ? point.y : point.x
            frac = (horiz - h0) / (h1 - h0)
            { point: point, u: u0 + frac * (u1 - u0), v: z_frac(point.z, z0, z1), horiz: frac }
          end
          pin_samples!(face, material, samples)
        rescue StandardError
          nil
        end

        def paint_flat_face!(face, material)
          pts = face_points(face)
          return if pts.size < 3
          x0 = pts.map(&:x).min
          x1 = pts.map(&:x).max
          y0 = pts.map(&:y).min
          y1 = pts.map(&:y).max
          return if (x1 - x0).abs < 1e-6 || (y1 - y0).abs < 1e-6
          samples = pts.map do |point|
            { point: point, u: (point.x - x0) / (x1 - x0), v: (point.y - y0) / (y1 - y0), horiz: (point.x - x0) / (x1 - x0) }
          end
          pin_samples!(face, material, samples)
        rescue StandardError
          nil
        end

        def pin_samples!(face, material, samples)
          tex = material.respond_to?(:texture) ? material.texture : nil
          return unless tex
          tw, th = texture_wh(tex)
          bl = samples.min_by { |sample| sample[:horiz] + sample[:v] }
          br = samples.max_by { |sample| sample[:horiz] - sample[:v] }
          tl = samples.max_by { |sample| sample[:v] - sample[:horiz] }
          return if [bl, br, tl].uniq { |sample| sample[:point] }.size < 3
          uv = lambda { |sample| Geom::Point3d.new(sample[:u] * tw, sample[:v] * th, 1) }
          face.material = material
          face.back_material = material
          face.position_material(
            material,
            [bl[:point], uv.call(bl), br[:point], uv.call(br), tl[:point], uv.call(tl)],
            true
          )
          if face.respond_to?(:position_material)
            face.position_material(
              material,
              [bl[:point], uv.call(bl), br[:point], uv.call(br), tl[:point], uv.call(tl)],
              false
            )
          end
        rescue StandardError
          nil
        end

        class FabricClickTool
          def initialize(path, side = :front)
            @path = path
            @side = side.to_sym == :rear ? :rear : :front
            @walls = []
          end

          def activate
            @ip = Sketchup::InputPoint.new
            Sketchup.status_text = click_status
          end

          def deactivate(view)
            view.invalidate if view
          end

          def resume(view)
            Sketchup.status_text = click_status
            view.invalidate if view
          end

          def onCancel(_reason, view)
            Sketchup.active_model.select_tool(nil)
            view.invalidate if view
          end

          def onMouseMove(_flags, x, y, view)
            @ip.pick(view, x, y) if @ip
            view.invalidate
          end

          def onLButtonDown(_flags, x, y, view)
            @ip.pick(view, x, y) if @ip
            hit = pick_fabric(view, x, y)
            unless hit && hit[:wall] && hit[:wall].valid?
              UI.messagebox('Artwork: click a fabric module.')
              return
            end
            wall = hit[:wall]
            model = wall.model
            if SheetArtwork.special_artwork?(wall)
              SheetArtwork.with_operation(model, @side == :rear ? 'Artwork Rear' : 'Artwork') do
                SheetArtwork.apply_special!(wall, hit[:face], hit[:path], @side, @path)
              end
            else
              @walls << wall unless @walls.any? { |w| w.entityID == wall.entityID }
              SheetArtwork.with_operation(model, @side == :rear ? 'Artwork Rear' : 'Artwork') do
                SheetArtwork.apply!(model, @walls, @side, @path)
              end
            end
            view.invalidate if view
          end

          def draw(view)
            return unless @ip && @ip.valid?
            view.draw_points([@ip.position], 8, 2, 'red')
          end

          def getExtents
            bb = Geom::BoundingBox.new
            bb.add(@ip.position) if @ip && @ip.valid?
            bb
          rescue StandardError
            Geom::BoundingBox.new
          end

          private

          def click_status
            if @side == :rear
              'Rear graphic artwork: click a fabric wall, or the inside of a ceiling module. Esc finishes.'
            else
              'Artwork: click a fabric module. Click more panels to keep one picture. Esc finishes.'
            end
          end

          def pick_fabric(view, x, y)
            ph = view.pick_helper
            ph.do_pick(x, y)
            ph.count.times do |i|
              path = ph.path_at(i)
              next unless path
              ents = SheetArtwork.path_entities(path)
              face = ents.reverse.find { |ent| ent.is_a?(Sketchup::Face) }
              wall = SheetArtwork.artwork_host(ents)
              return { wall: wall, face: face, path: path } if wall
            end
            nil
          rescue StandardError
            nil
          end
        end
      end
    end
  end
end
