# frozen_string_literal: true
# Ceiling modules. Each one is a 1000 mm fixed fabric frame at the height of
# the fabric back wall it connects to, with a double left foot and a double
# right foot, and a horizontal fixed frame on top. The ceiling artwork faces
# down. Depth is 2470 mm or 3000 mm. The user chooses only the depth.
#
# The ceiling panel stays. Its top is flush with the top of the front upright
# panel and the top of the back wall. Nothing on the module rises above that
# stand height. This applies to every fabric height and both depths.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module Ceiling
          module_function

          C = Products::Fabric::Constants

          WIDTH_MM = 1000.0
          DEPTHS_MM = [2470.0, 3000.0].freeze
          DEPTH_LABELS = [['2470', '2.47 m'], ['3000', '3 m']].freeze
          KEY_FLAG = 'fabric_ceiling'
          KEY_WALL = 'fabric_ceiling_wall_pid'
          KEY_DEPTH = 'fabric_ceiling_depth_mm'
          KEY_STATION = 'fabric_ceiling_station_mm'
          INSTANCE_NAME = 'ISOframe Ceiling Module'
          UPRIGHT_NAME = 'ISOframe Ceiling Upright'
          FOOT_NAME = 'ISOframe Ceiling Foot'
          GROUP_PANEL = C::GROUP_GRAPHIC
          GROUP_POST = 'CeilingPost'
          GROUP_RAIL = 'CeilingRail'
          GROUP_BRACE = 'CeilingBrace'

          def ceiling?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            Attributes.get(ent, KEY_FLAG).to_s == '1'
          rescue StandardError
            false
          end

          def height_keys
            C::HEIGHT_SNAP_ORDER.dup
          end

          def option_count
            height_keys.size * DEPTHS_MM.size
          end

          def depth_allowed?(depth_mm)
            DEPTHS_MM.any? { |d| (d - depth_mm.to_f).abs < 0.5 }
          end

          # Graphic top of a fabric wall, measured from the floor the wall sits on.
          # The sheet is lifted by the round feet, so the stand top is height + 10 mm.
          def stand_top_mm(height_key)
            C::GRAPHIC_Z_BOT_MM + Geometry.height_mm(height_key)
          end

          def panel_top_mm(height_key)
            stand_top_mm(height_key)
          end

          def panel_bottom_mm(height_key)
            stand_top_mm(height_key) - C::GRAPHIC_THICKNESS_MM
          end

          # Highest Z any ceiling part is allowed to reach.
          def max_allowed_z_mm(height_key)
            stand_top_mm(height_key)
          end

          # Brace stations along the ceiling span. 2470 mm uses the Maxi list.
          # 3000 mm uses the Super-Maxi list. Both lists already fit those lengths.
          def span_brace_ys_mm(depth_mm)
            key = (depth_mm.to_f - 3000.0).abs < 0.5 ? 'super_maxi' : 'maxi'
            Geometry.brace_z_list(key)
          end

          def depth_from_label(raw)
            text = raw.to_s.strip.downcase.tr(',', '.')
            return 2470.0 if text.include?('2.47') || text.include?('2470')
            return 3000.0 if text =~ /\b3(\.0)?\s*m\b/ || text.include?('3000')
            nil
          end

          def prompt_depth!
            labels = DEPTH_LABELS.map { |_, lab| lab }
            input = UI.inputbox(
              ['Depth'],
              [labels.first],
              [labels.join('|')],
              'Ceiling module — depth'
            )
            return nil unless input
            depth = depth_from_label(input[0])
            unless depth && depth_allowed?(depth)
              UI.messagebox('Choose a ceiling depth of 2.47 m or 3 m.')
              return nil
            end
            depth
          end

          def back_wall?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            return false if ceiling?(ent)
            return true if defined?(FixedFrame) && FixedFrame.fixed?(ent)
            type = Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s
            type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL
          rescue StandardError
            false
          end

          def selected_back_wall(model = Sketchup.active_model)
            return nil unless model
            walls = []
            model.selection.each do |ent|
              walls << ent if back_wall?(ent)
            end
            walls.first
          end

          def start!
            return false unless License.require_active!
            wall = selected_back_wall
            unless wall
              UI.messagebox('Select the fabric back wall, then place the ceiling module.')
              return false
            end
            depth = prompt_depth!
            return false unless depth
            Sketchup.active_model.select_tool(PlaceTool.new(wall, depth))
            true
          end

          def definition_name(height_key, depth_mm)
            "ISOframe Ceiling #{height_key} d#{depth_mm.to_f.round}"
          end

          def definition_for!(model, height_key, depth_mm)
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            depth = depth_mm.to_f
            raise 'Ceiling depth must be 2470 mm or 3000 mm.' unless depth_allowed?(depth)
            name = definition_name(hkey, depth)
            defn = model.definitions[name]
            defn = model.definitions.add(name) if defn.nil? || defn.image?
            rebuild!(defn, hkey, depth)
            defn
          end

          def rebuild!(defn, height_key, depth_mm)
            defn.entities.clear! if defn.entities.size > 0
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            depth = depth_mm.to_f
            build_span!(defn, hkey, depth)
            add_upright!(defn, hkey, depth)
            add_double_feet!(defn, depth)
            want = definition_name(hkey, depth)
            defn.name = want if defn.name.to_s != want
            geo = ::ISOframe::StandDesigner::Geometry
            geo.soften_placed!(defn) if geo.respond_to?(:soften_placed!)
            defn
          end

          # Horizontal fixed frame. Posts, rails, and braces hang below the
          # panel. The panel top is the stand top. Nothing is built above it.
          def build_span!(defn, height_key, depth_mm)
            ents = defn.entities
            top = stand_top_mm(height_key)
            panel_bot = panel_bottom_mm(height_key)
            frame_bot = top - C::POST_MM
            half = C::HALF_POST_MM
            width = WIDTH_MM
            depth = depth_mm.to_f

            add_box_mm!(ents, 0.0, C::POST_MM, 0.0, depth, frame_bot, top, C::POST_RGB, "#{GROUP_POST}_right")
            add_box_mm!(
              ents,
              width - C::POST_MM, width,
              0.0, depth,
              frame_bot, top,
              C::POST_RGB,
              "#{GROUP_POST}_left"
            )
            add_box_mm!(ents, 0.0, width, 0.0, C::POST_MM, frame_bot, top, C::POST_RGB, "#{GROUP_RAIL}_wall")
            add_box_mm!(
              ents,
              0.0, width,
              depth - C::POST_MM, depth,
              frame_bot, top,
              C::POST_RGB,
              "#{GROUP_RAIL}_front"
            )

            brace_z = top - C::HALF_POST_MM
            span_brace_ys_mm(depth).each_with_index do |y_mm, i|
              next if y_mm <= half || y_mm >= depth - half
              add_span_brace!(ents, half.mm, (width - half).mm, y_mm, brace_z, "#{GROUP_BRACE}_#{i}")
            end

            # Panel stays. Top flush with the stand. Artwork faces down.
            add_box_mm!(
              ents,
              0.0, width,
              0.0, depth,
              panel_bot, top,
              C::GRAPHIC_RGB,
              GROUP_PANEL
            )
            defn
          end

          def add_upright!(defn, height_key, depth_mm)
            model = defn.model
            upright_defn = Geometry.definition_for_fixed!(model, WIDTH_MM, height_key)
            tr = Geom::Transformation.translation(Geom::Vector3d.new(0, depth_mm.to_f.mm, 0))
            inst = defn.entities.add_instance(upright_defn, tr)
            inst.name = UPRIGHT_NAME
            inst
          end

          def add_double_feet!(defn, depth_mm)
            return unless defined?(SideFeet) && defined?(MeshImport)
            model = defn.model
            return unless model && model.definitions.class.public_method_defined?(:load)
            upright_tr = Geom::Transformation.translation(Geom::Vector3d.new(0, depth_mm.to_f.mm, 0))
            %w[double_left double_right].each do |place_key|
              spec = SideFeet::PLACEMENTS[place_key]
              next unless spec
              loaded = SideFeet.load_foot(model, spec[:skp])
              next unless loaded
              foot_defn, src_tr = loaded
              points = SideFeet.points_of(foot_defn, src_tr)
              next if points.size < 2
              local = SideFeet.local_transform(points, spec[:kind], spec[:end], WIDTH_MM)
              local = SideFeet.nudged_local(local, place_key, WIDTH_MM, spec[:end])
              SideFeet.soften_placed!(foot_defn)
              SideFeet.paint_support!(foot_defn)
              inst = defn.entities.add_instance(foot_defn, upright_tr * local * src_tr)
              inst.name = FOOT_NAME
              mat = SideFeet.support_material(model)
              inst.material = mat if mat && inst.respond_to?(:material=)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] ceiling feet failed: #{e.class}"
          end

          def add_box_mm!(ents, x0, x1, y0, y1, z0, z1, rgb, name)
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x0.to_f.mm, y0.to_f.mm, z0.to_f.mm),
              Geom::Point3d.new(x1.to_f.mm, y1.to_f.mm, z1.to_f.mm),
              Sketchup::Color.new(*rgb),
              name
            )
          end

          # Round brace along local X, at a station along the ceiling depth.
          def add_span_brace!(ents, x0, x1, y_mm, z_mm, name)
            return if x1 <= x0
            r = (C::BRACE_DIAMETER_MM / 2.0).mm
            y = y_mm.to_f.mm
            z = z_mm.to_f.mm
            n = C::BRACE_SEGMENTS
            ring0 = []
            ring1 = []
            n.times do |i|
              ang = (2.0 * Math::PI * i) / n
              dy = r * Math.cos(ang)
              dz = r * Math.sin(ang)
              ring0 << Geom::Point3d.new(x0, y + dy, z + dz)
              ring1 << Geom::Point3d.new(x1, y + dy, z + dz)
            end
            group = ents.add_group
            group.name = name
            color = Sketchup::Color.new(*C::BRACE_RGB)
            group.entities.add_face(ring0)
            group.entities.add_face(ring1.reverse)
            n.times do |i|
              j = (i + 1) % n
              group.entities.add_face(ring0[i], ring0[j], ring1[j], ring1[i])
            end
            group.entities.grep(Sketchup::Face).each do |f|
              f.material = color
              f.back_material = color
            end
            group
          rescue StandardError => e
            puts "[ISOframe][Fabric] ceiling brace failed: #{e.message}"
            nil
          end

          # Viewer-right station of the 1000 mm module, in the wall's local X.
          # A click is centred on the module when the wall is wide enough.
          def station_for_click_mm(wall, point)
            width = Geometry.wall_local_width_mm(wall)
            local = point.transform(wall.transformation.inverse)
            click_x = local.x.to_f * 25.4
            right = click_x - (WIDTH_MM / 2.0)
            clamp_station_mm(right, width)
          rescue StandardError
            clamp_station_mm(0.0, Geometry.wall_local_width_mm(wall))
          end

          def clamp_station_mm(right_mm, wall_width_mm)
            width = wall_width_mm.to_f
            right = right_mm.to_f
            if width >= WIDTH_MM
              max_right = width - WIDTH_MM
              right = 0.0 if right < 0.0
              right = max_right if right > max_right
            else
              right = (width - WIDTH_MM) / 2.0
            end
            right
          end

          def placement_transform(wall, station_mm)
            shift = Geom::Transformation.translation(
              Geom::Vector3d.new(station_mm.to_f.mm, 0, 0)
            )
            wall.transformation * shift
          end

          def place_on_wall!(model, wall, point, depth_mm)
            raise 'Select a fabric back wall.' unless back_wall?(wall)
            depth = depth_mm.to_f
            raise 'Ceiling depth must be 2470 mm or 3000 mm.' unless depth_allowed?(depth)
            height = Geometry.wall_height_key(wall)
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            station = station_for_click_mm(wall, point)
            defn = definition_for!(model, height, depth)
            inst = model.active_entities.add_instance(defn, placement_transform(wall, station))
            inst.name = INSTANCE_NAME
            Attributes.set_many(inst, {
              KEY_FLAG => '1',
              KEY_WALL => pid_of(wall),
              KEY_DEPTH => depth,
              KEY_STATION => station,
              ::ISOframe::StandDesigner::Constants::KEY_HEIGHT => height,
              ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM => WIDTH_MM,
              ::ISOframe::StandDesigner::Constants::KEY_FLOOR_SLIDE => '1'
            })
            Constraints.mark_floor_slide!(inst) if defined?(Constraints)
            Constraints.snap_floor_sitting_to_floor!(inst) if defined?(Constraints)
            watch_wall!(wall)
            inst
          end

          def ceilings_for_wall(wall)
            return [] unless wall && wall.valid?
            want = pid_of(wall)
            wall.model.active_entities.grep(Sketchup::ComponentInstance).select do |ent|
              ceiling?(ent) && Attributes.get(ent, KEY_WALL).to_s == want
            end
          rescue StandardError
            []
          end

          # Height always follows the connected back wall. Depth stays.
          # The module stays on the same station and the same side of the wall.
          def sync_wall!(wall)
            return if @syncing
            return unless wall && wall.valid?
            @syncing = true
            height = Geometry.wall_height_key(wall)
            ceilings_for_wall(wall).each do |inst|
              next unless inst.valid?
              depth = Attributes.get(inst, KEY_DEPTH, DEPTHS_MM.first).to_f
              station = Attributes.get(inst, KEY_STATION, 0).to_f
              station = clamp_station_mm(station, Geometry.wall_local_width_mm(wall))
              inst.make_unique if inst.respond_to?(:make_unique)
              rebuild!(inst.definition, height, depth)
              inst.transformation = placement_transform(wall, station)
              Attributes.set(inst, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, height)
              Attributes.set(inst, KEY_STATION, station)
              Constraints.snap_floor_sitting_to_floor!(inst) if defined?(Constraints)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] ceiling follow failed: #{e.message}"
          ensure
            @syncing = false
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
            puts "[ISOframe][Fabric] ceiling watch failed: #{e.message}"
          end

          def wall_observer_class
            return nil unless defined?(Sketchup::EntityObserver)
            @wall_observer_class ||= Class.new(Sketchup::EntityObserver) do
              def onChangeEntity(entity)
                model = entity.respond_to?(:model) ? entity.model : nil
                if defined?(Constraints) && Constraints.respond_to?(:defer_undoable!) && model
                  wall = entity
                  Constraints.defer_undoable!(model) do
                    Ceiling.sync_wall!(wall) if wall.valid?
                  end
                else
                  Ceiling.sync_wall!(entity)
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

          class PlaceTool
            def initialize(wall, depth_mm)
              @wall = wall
              @depth_mm = depth_mm.to_f
            end

            def activate
              @ip = Sketchup::InputPoint.new
              update_status
            end

            def deactivate(view)
              view.invalidate
            end

            def resume(view)
              update_status
              view.invalidate
            end

            def onCancel(_reason, view)
              view.invalidate
            end

            def onMouseMove(_flags, x, y, view)
              @ip.pick(view, x, y)
              view.tooltip = @ip.tooltip if @ip.valid?
              view.invalidate
            end

            def onLButtonDown(_flags, x, y, view)
              @ip.pick(view, x, y)
              return unless @ip.valid?
              place_at(@ip.position)
              view.invalidate
            end

            def draw(view)
              return unless @ip && @ip.valid?
              view.draw_points([@ip.position], 8, 2, 'blue')
            end

            def getExtents
              bb = Geom::BoundingBox.new
              bb.add(@ip.position) if @ip && @ip.valid?
              bb
            end

            private

            def update_status
              h = Geometry.height_mm(Geometry.wall_height_key(@wall)).to_i
              Sketchup.status_text =
                "Ceiling module: click the back wall to place 1000 × #{h} mm, depth #{@depth_mm.to_i} mm. Esc cancels."
            end

            def place_at(point)
              return unless License.require_active!
              return unless Floorspace.require_defined!
              unless @wall && @wall.valid?
                UI.messagebox('The fabric back wall is no longer there.')
                return
              end
              model = Sketchup.active_model
              model.start_operation('Place ceiling module', true)
              begin
                inst = Ceiling.place_on_wall!(model, @wall, point, @depth_mm)
                model.selection.clear
                model.selection.add(inst)
                h = Geometry.height_mm(Geometry.wall_height_key(@wall)).to_i
                Sketchup.status_text =
                  "Ceiling module placed — 1000 × #{h} mm, depth #{@depth_mm.to_i} mm. Height follows the back wall."
                model.commit_operation
              rescue StandardError => e
                model.abort_operation
                UI.messagebox("Place ceiling module failed:\n#{e.message}")
              end
            end
          end
        end
      end
    end
  end
end
