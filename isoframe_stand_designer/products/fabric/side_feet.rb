# frozen_string_literal: true
# Fabric side base supports. The three SKPs are placed as exported.
# Nothing in the mesh is rebuilt. Edges are softened on place.
#
# Left and right are from the front (viewer left = local +X, the graphic
# faces local +Y, backwards is local −Y). Each foot is centred on that end
# post, then nudged: double right 15.5 mm left; double left turned 180°
# from above then 15.5 mm right; close-to-wall left 15.5 mm right and 5 mm
# back; close-to-wall right 15.5 mm left and 5 mm back.
# A joined end (internal 90, external 90, straight, or fabric external)
# does not take a foot. On a fabric external wall only the corner end is
# joined. The free end of that wall still takes a side foot.
# The two feet that can sit anywhere along the rail are not built here.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module SideFeet
          module_function

          C = Products::Fabric::Constants

          SKP_DOUBLE = 'Side Base Support Double Sided.skp'
          SKP_LEFT = 'Side Base Support Single Sided Left.skp'
          SKP_RIGHT = 'Side Base Support Single Sided Right.skp'

          KEY_FLAG = 'fabric_side_foot'
          KEY_END = 'fabric_side_foot_end'
          KEY_KIND = 'fabric_side_foot_kind'
          KEY_PLACE = 'fabric_side_foot_place'
          KEY_WALL = 'fabric_side_foot_wall_pid'
          INSTANCE_NAME = 'ISOframe Fabric Side Foot'
          MAT_NAME = 'ISOframe Base Support'
          SUPPORT_RGB = [178, 178, 178].freeze
          # Richard's corrections after v0.1.151, in the wall's own axes.
          NUDGE_ALONG_MM = 15.5
          NUDGE_BACK_MM = 5.0
          # Straight joins leave no post. Tips this close are already butted.
          STRAIGHT_BUTT_MM = 2.0
          JOINED_MSG = 'That end is already joined. A side foot only goes on a free end.'
          FABRIC_EXTERNAL_MSG = 'A base support cannot be placed on a fabric external corner.'

          PLACEMENTS = {
            'double_left' => { skp: SKP_DOUBLE, end: :left, kind: :double }.freeze,
            'double_right' => { skp: SKP_DOUBLE, end: :right, kind: :double }.freeze,
            'wall_left' => { skp: SKP_LEFT, end: :left, kind: :single }.freeze,
            'wall_right' => { skp: SKP_RIGHT, end: :right, kind: :single }.freeze
          }.freeze

          def place_selected!(placement)
            return false unless License.require_active!
            spec = PLACEMENTS[placement.to_s]
            unless spec
              UI.messagebox('Unknown side foot.')
              return false
            end
            walls = FrameSize.accessory_hosts_in_selection
            if walls.empty?
              UI.messagebox('Select a Fabric wall, then place the side foot.')
              return false
            end
            place!(walls.first, spec, placement.to_s)
          end

          def host_run_for_side(wall, side)
            return 'front' unless defined?(LeftReturn) && LeftReturn.return_module?(wall)
            LeftReturn.run_for_free_side(wall, side)
          end

          def host_width_mm(wall, run)
            if defined?(LeftReturn) && LeftReturn.return_module?(wall)
              LeftReturn.host_width_mm(wall, run)
            else
              Geometry.wall_local_width_mm(wall)
            end
          end

          def host_transform(wall, run)
            if defined?(LeftReturn) && LeftReturn.return_module?(wall)
              LeftReturn.host_transform(wall, run)
            else
              wall.transformation
            end
          end

          def place!(wall, spec, place_key)
            return false unless wall && wall.valid?
            model = wall.model
            loaded = load_foot(model, spec[:skp])
            unless loaded
              UI.messagebox("Could not find the side foot in:\n#{spec[:skp]}")
              return false
            end
            defn, src_tr = loaded
            run = host_run_for_side(wall, spec[:end])
            unless run
              UI.messagebox(LeftReturn::JUNCTION_MSG)
              return false
            end
            if defined?(LeftReturn) && LeftReturn.return_module?(wall) && end_joined?(wall, spec[:end], run)
              UI.messagebox(LeftReturn::JUNCTION_MSG)
              return false
            end
            if fabric_external_corner?(wall, spec[:end])
              UI.messagebox(FABRIC_EXTERNAL_MSG)
              return false
            end
            if end_joined?(wall, spec[:end], run)
              UI.messagebox(JOINED_MSG)
              return false
            end
            points = points_of(defn, src_tr)
            if points.size < 2
              UI.messagebox('That side foot has no geometry to place.')
              return false
            end
            width = host_width_mm(wall, run)
            local = local_transform(points, spec[:kind], spec[:end], width)
            local = nudged_local(local, place_key, width, spec[:end])
            world = host_transform(wall, run) * local * src_tr
            model.start_operation('Fabric Side Foot', true)
            begin
              remove_existing!(model, wall, spec[:end])
              soften_placed!(defn)
              paint_support!(defn)
              inst = model.active_entities.add_instance(defn, world)
              mat = support_material(model)
              inst.material = mat if mat
              inst.name = INSTANCE_NAME
              Attributes.set_many(inst, {
                KEY_FLAG => '1',
                KEY_END => spec[:end].to_s,
                KEY_KIND => spec[:kind].to_s,
                KEY_PLACE => place_key.to_s,
                KEY_WALL => pid_of(wall),
                'fabric_return_run' => run.to_s
              })
              model.selection.clear
              model.selection.add(inst)
              watch_wall!(wall)
              model.commit_operation
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Fabric Side Foot failed:\n#{e.message}")
              false
            end
          end

          # Centre of the end post, in millimetres along the wall.
          # Viewer right is local x = 0. Viewer left is local x = width.
          def post_center_mm(width_mm, side)
            half = C::HALF_POST_MM.to_f
            side.to_sym == :left ? width_mm.to_f - half : half
          end

          # Move authored points (any one unit) onto the wall's local frame.
          # kind :double centres the long axis. kind :single puts the bracket
          # end on the back of the rail and the rest forward (+Y). A 180°
          # turn is used when the bracket is at the far end, so the mesh is
          # not mirrored.
          def place_points(points, kind:, post_x:, rail_back:)
            return [] if points.nil? || points.size < 2
            proj = projection_axis(points)
            sign = kind.to_sym == :double || plate_at_min?(points, proj) ? 1.0 : -1.0
            moved = points.map { |p| apply_linear(p, proj, sign) }
            xs = moved.map { |p| p[0] }
            ys = moved.map { |p| p[1] }
            zs = moved.map { |p| p[2] }
            x_shift = post_x.to_f - ((xs.min + xs.max) / 2.0)
            y_shift = if kind.to_sym == :double
                        -((ys.min + ys.max) / 2.0)
                      else
                        rail_back.to_f - ys.min
                      end
            z_shift = -zs.min
            moved.map { |p| [p[0] + x_shift, p[1] + y_shift, p[2] + z_shift] }
          end

          def projection_axis(points)
            xs = points.map { |p| p[0] }
            ys = points.map { |p| p[1] }
            dx = xs.max - xs.min
            dy = ys.max - ys.min
            dx > dy ? :x : :y
          end

          # The bracket end is the end of the long axis with more vertices.
          def plate_at_min?(points, axis)
            idx = axis == :x ? 0 : 1
            coords = points.map { |p| p[idx].to_f }
            min_c = coords.min
            max_c = coords.max
            span = max_c - min_c
            return true if span.abs < 1e-9
            band = span * 0.25
            near_min = coords.count { |c| (c - min_c) <= band }
            near_max = coords.count { |c| (max_c - c) <= band }
            near_min >= near_max
          end

          def apply_linear(point, proj, sign)
            x = point[0].to_f
            y = point[1].to_f
            z = point[2].to_f
            s = sign.to_f < 0.0 ? -1.0 : 1.0
            if proj == :y
              [s * x, s * y, z]
            elsif s > 0.0
              [-y, x, z]
            else
              [y, -x, z]
            end
          end

          def local_transform(points, kind, side, width_mm)
            slot_transform(points, kind, post_center_mm(width_mm, side))
          end

          # The v0.1.152 end slot, without the 15.5 mm / 5 mm nudge.
          # x_mm is the foot centre along the wall. Double centres on the
          # rail. Single keeps the bracket on the back of the rail.
          def slot_transform(points, kind, x_mm)
            proj = projection_axis(points)
            sign = kind.to_sym == :double || plate_at_min?(points, proj) ? 1.0 : -1.0
            moved = points.map { |p| apply_linear(p, proj, sign) }
            xs = moved.map { |p| p[0] }
            ys = moved.map { |p| p[1] }
            zs = moved.map { |p| p[2] }
            post_x = x_mm.to_f.mm
            rail_back = -C::HALF_POST_MM.to_f.mm
            x_shift = post_x - ((xs.min + xs.max) / 2.0)
            y_shift = if kind.to_sym == :double
                        -((ys.min + ys.max) / 2.0)
                      else
                        rail_back - ys.min
                      end
            z_shift = -zs.min
            ximg = apply_linear([1.0, 0.0, 0.0], proj, sign)
            yimg = apply_linear([0.0, 1.0, 0.0], proj, sign)
            zimg = apply_linear([0.0, 0.0, 1.0], proj, sign)
            linear = Geom::Transformation.new(
              [
                ximg[0], ximg[1], ximg[2], 0.0,
                yimg[0], yimg[1], yimg[2], 0.0,
                zimg[0], zimg[1], zimg[2], 0.0,
                0.0, 0.0, 0.0, 1.0
              ]
            )
            Geom::Transformation.translation(Geom::Vector3d.new(x_shift, y_shift, z_shift)) * linear
          end

          # [dx_mm, dy_mm, spin_180]
          # +X is viewer left, +Y is toward the graphic, −Y is backwards.
          # The spin is only the double-sided left foot, about vertical,
          # before the shift. The shift stays in the wall's axes.
          def viewer_nudge(place_key)
            case place_key.to_s
            when 'double_right' then [NUDGE_ALONG_MM, 0.0, false]
            when 'double_left' then [-NUDGE_ALONG_MM, 0.0, true]
            when 'wall_left' then [-NUDGE_ALONG_MM, -NUDGE_BACK_MM, false]
            when 'wall_right' then [NUDGE_ALONG_MM, -NUDGE_BACK_MM, false]
            else [0.0, 0.0, false]
            end
          end

          def nudged_local(local, place_key, width_mm, side)
            dx, dy, spin = viewer_nudge(place_key)
            tr = local
            if spin
              px = post_center_mm(width_mm, side).mm
              pivot = Geom::Point3d.new(px, 0.0, 0.0)
              turn = Geom::Transformation.rotation(
                pivot, Geom::Vector3d.new(0, 0, 1), Math::PI
              )
              tr = turn * tr
            end
            shift = Geom::Transformation.translation(
              Geom::Vector3d.new(dx.to_f.mm, dy.to_f.mm, 0.0)
            )
            shift * tr
          end

          # Soft, smooth, and hidden edges. The SKP file is not rewritten.
          def soften_placed!(defn)
            geo = ::ISOframe::StandDesigner::Geometry
            return unless defn && geo.respond_to?(:soften_definition_edges!)
            geo.soften_definition_edges!(defn)
          rescue StandardError
            nil
          end

          def support_material(model)
            return nil unless model && model.respond_to?(:materials)
            mat = model.materials[MAT_NAME]
            mat = model.materials.add(MAT_NAME) unless mat
            mat.color = Sketchup::Color.new(*SUPPORT_RGB)
            mat.alpha = 1.0 if mat.respond_to?(:alpha=)
            mat
          rescue StandardError
            nil
          end

          # Grey on the placed mesh. The SKP file is not rewritten.
          def paint_support!(defn)
            return unless defn
            model = defn.respond_to?(:model) ? defn.model : nil
            mat = support_material(model)
            return unless mat
            paint_entities!(defn.entities, mat, {})
          rescue StandardError
            nil
          end

          def paint_entities!(ents, mat, seen)
            return unless ents
            ents.each do |ent|
              next unless ent
              if ent.is_a?(Sketchup::Face)
                ent.material = mat
                ent.back_material = mat
              elsif ent.is_a?(Sketchup::ComponentInstance) && ent.definition
                next if seen[ent.definition.object_id]
                seen[ent.definition.object_id] = true
                paint_entities!(ent.definition.entities, mat, seen)
              elsif ent.is_a?(Sketchup::Group)
                paint_entities!(ent.entities, mat, seen)
              end
            end
          rescue StandardError
            nil
          end

          # Internal 90 and external 90 leave a join component. Straight
          # leaves the two frame tips butted, with no post.
          # True only for the end that is the fabric external corner.
          # The other end of the same wall stays a free end.
          def fabric_external_corner?(wall, side)
            return false unless wall && wall.valid?
            return false if defined?(LeftReturn) && LeftReturn.return_module?(wall)
            defined?(Geometry) && Geometry.fabric_external_end?(wall, side)
          rescue StandardError
            false
          end

          def end_joined?(wall, side, run = nil)
            return false unless wall && wall.valid?
            side = side.to_sym == :left ? :left : :right
            if defined?(LeftReturn) && LeftReturn.return_module?(wall)
              return LeftReturn.junction_end?(wall, run || 'front', side)
            end
            return true if join_component_on_end?(wall, side)
            return true if defined?(Geometry) && Geometry.fabric_external_end?(wall, side)
            straight_butt?(wall, side)
          rescue StandardError
            false
          end

          def join_component_on_end?(wall, side)
            Geometry.fabric_joins_for_wall(wall).any? do |join|
              next false unless join && join.valid?
              origin = join.transformation.origin
              Geometry.nearest_end_at_point(wall, origin) == side
            end
          rescue StandardError
            false
          end

          def straight_butt?(wall, side)
            tip = Geometry.tip_world_for_end(wall, side)
            limit = STRAIGHT_BUTT_MM.to_f.mm
            wall.model.active_entities.grep(Sketchup::ComponentInstance).any? do |ent|
              next false unless ent && ent.valid?
              next false if ent.entityID == wall.entityID
              type = Attributes.get(
                ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE
              ).to_s
              next false unless type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL
              %i[left right].any? do |other|
                Geometry.plan_distance(tip, Geometry.tip_world_for_end(ent, other)) <= limit
              end
            end
          rescue StandardError
            false
          end

          def load_foot(model, filename)
            @loaded ||= {}
            return @loaded[filename] if @loaded[filename]
            path = MeshImport.model_path!(filename)
            root = model.definitions.load(path)
            raise "Could not load #{filename}" unless root
            found = find_foot(root.entities, Geom::Transformation.new)
            raise "No side foot component in #{filename}" unless found
            @loaded[filename] = found
            found
          end

          def find_foot(entities, parent_tr, depth = 0)
            return nil if entities.nil? || depth > 12
            entities.each do |ent|
              next unless group_or_instance?(ent)
              label = foot_label(ent)
              child_tr = parent_tr * ent.transformation
              return [ent.definition, child_tr] if foot_component?(label)
              inner = ent.definition.entities
              found = find_foot(inner, child_tr, depth + 1)
              return found if found
            end
            nil
          end

          def group_or_instance?(ent)
            ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
          end

          def foot_label(ent)
            bits = []
            bits << ent.name.to_s if ent.respond_to?(:name)
            bits << ent.definition.name.to_s if ent.respond_to?(:definition) && ent.definition
            bits.join(' ')
          end

          def foot_component?(label)
            text = label.to_s.downcase
            return false if text =~ /floorspace|wave starter|sree/
            text =~ /foot|side fix|base support|stl/
          end

          def points_of(defn, src_tr)
            out = []
            collect_points(defn.entities, src_tr, out, 0)
            out
          end

          def collect_points(entities, tr, out, depth)
            return if entities.nil? || depth > 12
            entities.each do |ent|
              if ent.is_a?(Sketchup::Face)
                ent.vertices.each do |vertex|
                  p = vertex.position.transform(tr)
                  out << [p.x.to_f, p.y.to_f, p.z.to_f]
                end
              elsif group_or_instance?(ent)
                collect_points(ent.definition.entities, tr * ent.transformation, out, depth + 1)
              end
            end
          end

          def remove_existing!(model, wall, side)
            want = pid_of(wall)
            end_name = side.to_s
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless Attributes.get(ent, KEY_FLAG).to_s == '1'
              next unless Attributes.get(ent, KEY_WALL).to_s == want
              next unless Attributes.get(ent, KEY_END).to_s == end_name
              ent.erase! if ent.valid?
            end
          end

          def sync_wall!(wall)
            return if @syncing
            return unless wall && wall.valid?
            @syncing = true
            model = wall.model
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent.valid?
              next unless Attributes.get(ent, KEY_FLAG).to_s == '1'
              next unless Attributes.get(ent, KEY_WALL).to_s == pid_of(wall)
              kind = Attributes.get(ent, KEY_KIND).to_s == 'double' ? :double : :single
              side = Attributes.get(ent, KEY_END).to_s == 'left' ? :left : :right
              run = defined?(LeftReturn) ? LeftReturn.stored_run(ent) : 'front'
              width = host_width_mm(wall, run)
              loaded = source_for(model, Attributes.get(ent, KEY_PLACE))
              next unless loaded
              _defn, src = loaded
              points = points_of(ent.definition, src)
              next if points.size < 2
              local = local_transform(points, kind, side, width)
              place_key = Attributes.get(ent, KEY_PLACE).to_s
              place_key = inferred_place_key(kind, side) if place_key.empty?
              local = nudged_local(local, place_key, width, side)
              ent.transformation = host_transform(wall, run) * local * src
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] side foot follow failed: #{e.message}"
          ensure
            @syncing = false
          end

          def inferred_place_key(kind, side)
            if kind.to_sym == :double
              side.to_sym == :left ? 'double_left' : 'double_right'
            else
              side.to_sym == :left ? 'wall_left' : 'wall_right'
            end
          end

          def source_for(model, place_key)
            spec = PLACEMENTS[place_key.to_s]
            return nil unless spec
            load_foot(model, spec[:skp])
          rescue StandardError
            nil
          end

          def watch_wall!(wall)
            obs_class = wall_observer_class
            return unless obs_class
            @watched ||= {}
            id = pid_of(wall)
            return if id.empty? || @watched[id]
            wall.add_observer(obs_class.new)
            @watched[id] = true
          rescue StandardError => e
            puts "[ISOframe][Fabric] side foot watch failed: #{e.message}"
          end

          def wall_observer_class
            return nil unless defined?(Sketchup::EntityObserver)
            @wall_observer_class ||= Class.new(Sketchup::EntityObserver) do
              def onChangeEntity(entity)
                model = entity.respond_to?(:model) ? entity.model : nil
                if defined?(Constraints) && Constraints.respond_to?(:defer_undoable!) && model
                  wall = entity
                  Constraints.defer_undoable!(model) do
                    SideFeet.sync_wall!(wall) if wall.valid?
                  end
                else
                  SideFeet.sync_wall!(entity)
                end
              rescue StandardError
                nil
              end
            end
          end

          def pid_of(ent)
            return '' unless ent
            if ent.respond_to?(:persistent_id)
              ent.persistent_id.to_s
            else
              ent.entityID.to_s
            end
          rescue StandardError
            ''
          end
        end
      end
    end
  end
end
