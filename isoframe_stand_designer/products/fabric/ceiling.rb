# frozen_string_literal: true
# Ceiling modules. Each one is a 1000 mm fixed fabric frame at the height of
# the fabric back wall it connects to, with a double left foot and a double
# right foot, and a horizontal fixed frame on top. The ceiling artwork faces
# down. Depth is 2470 mm or 3000 mm. The user chooses only the depth.
#
# The ceiling panel sits on the underside of the ceiling frame. It is
# turned 180° around the green Y axis so the fabric faces down. The frame
# top stays flush with the top of the front upright panel and the top of
# the back wall. Nothing on the module rises above that stand height.
# The module sits 18.5 mm away from the fabric wall. The vertical front
# panel sits 18.5 mm further forward and carries a front and a rear
# graphic.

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
          KEY_SCREEN = 'fabric_ceiling_screen'
          INSTANCE_NAME = 'ISOframe Ceiling Module'
          SCREEN_NAME = 'ISOframe Ceiling Media Screen'
          BEAM_NAME = 'CeilingScreenBeam'
          SCREEN_WIDTH_MM = 950.0
          # Half the 37 mm wall post. Both ceiling modules sit this far off the wall.
          WALL_CLEAR_MM = 18.5
          # The vertical front panel moves this far forward. The ceiling panel stays.
          UPRIGHT_FORWARD_MM = 18.5
          BEAM_SHIFT_MM = 200.0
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

          # Underside of the 37 mm ceiling frame. The panel hangs below that.
          def panel_top_mm(height_key)
            stand_top_mm(height_key) - C::POST_MM
          end

          def panel_bottom_mm(height_key)
            panel_top_mm(height_key) - C::GRAPHIC_THICKNESS_MM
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
            return false if defined?(LumenCeiling) && LumenCeiling.ceiling?(ent)
            return false if defined?(UniversalDoor) && UniversalDoor.door?(ent)
            return true if defined?(FixedFrame) && FixedFrame.fixed?(ent)
            return true if defined?(LeftReturn) && LeftReturn.return_module?(ent)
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

          def selected_ceiling(model = Sketchup.active_model)
            return nil unless model
            model.selection.each { |ent| return ent if ceiling?(ent) }
            nil
          end

          def wall_for_ceiling(inst)
            return nil unless inst && inst.valid?
            want = Attributes.get(inst, KEY_WALL).to_s
            return nil if want.empty?
            inst.model.active_entities.grep(Sketchup::ComponentInstance).find do |ent|
              ent.valid? && pid_of(ent) == want
            end
          rescue StandardError
            nil
          end

          def start!
            return false unless License.require_active!
            model = Sketchup.active_model
            existing = selected_ceiling(model)
            if existing
              wall = wall_for_ceiling(existing)
              unless wall
                UI.messagebox('That ceiling module is not connected to a fabric back wall.')
                return false
              end
              model.select_tool(SlideTool.new(wall, existing))
              return true
            end
            wall = selected_back_wall(model)
            unless wall
              UI.messagebox('Select the fabric back wall, then place the ceiling module.')
              return false
            end
            depth = prompt_depth!
            return false unless depth
            model.select_tool(SlideTool.new(wall, nil, depth))
            true
          end

          def screen?(ent)
            ceiling?(ent) && Attributes.get(ent, KEY_SCREEN).to_s == '1'
          rescue StandardError
            false
          end

          # Select a fabric ceiling, then place the existing post-mount screen
          # on the centre of the upright's outside face. Priced on its own.
          def start_screen!
            return false unless License.require_active!
            inst = selected_ceiling
            unless inst
              UI.messagebox('Select a ceiling module, then place the ceiling media screen.')
              return false
            end
            model = inst.model
            model.start_operation('Ceiling media screen', true)
            begin
              inst.make_unique if inst.respond_to?(:make_unique)
              add_screen!(inst)
              Attributes.set(inst, KEY_SCREEN, '1')
              model.selection.clear
              model.selection.add(inst)
              model.commit_operation
              Sketchup.status_text = 'Ceiling media screen placed on the upright.'
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Ceiling media screen failed:\n#{e.message}")
              false
            end
          end

          def add_screen!(inst)
            return unless inst && inst.valid?
            depth = Attributes.get(inst, KEY_DEPTH, DEPTHS_MM.first).to_f
            height = Attributes.get(inst, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, C::DEFAULT_HEIGHT).to_s
            remove_screen_bits!(inst.definition)
            add_post_screen!(inst.definition, depth)
            add_screen_beams!(inst.definition, height, depth)
          end

          def remove_screen_bits!(defn)
            return unless defn && defn.valid?
            defn.entities.to_a.each do |ent|
              next unless ent && ent.valid?
              name = ent.respond_to?(:name) ? ent.name.to_s : ''
              ent.erase! if name == SCREEN_NAME || name.start_with?(BEAM_NAME)
            end
          rescue StandardError
            nil
          end

          # Two horizontal 37 mm beams behind the screen, flush with the
          # upright's 37 mm frame. The top beam sits 200 mm lower and the
          # bottom beam sits 200 mm higher than the screen edges.
          def add_screen_beams!(defn, height_key, depth_mm)
            top = stand_top_mm(height_key)
            uy = upright_y_mm(depth_mm)
            y0 = uy - C::HALF_POST_MM
            y1 = uy + C::HALF_POST_MM
            zs = screen_beam_zs_mm(defn, height_key)
            zs.each_with_index do |z_mm, i|
              z1 = [z_mm + C::POST_MM, top].min
              z0 = z1 - C::POST_MM
              next if z0 < C::GRAPHIC_Z_BOT_MM
              add_box_mm!(
                defn.entities,
                C::POST_MM, WIDTH_MM - C::POST_MM,
                y0, y1,
                z0, z1,
                C::POST_RGB,
                "#{BEAM_NAME}_#{i}"
              )
            end
          end

          def screen_beam_zs_mm(defn, height_key)
            measured = screen_span_z_mm(defn)
            if measured
              low, high = measured
              top_beam = [high - C::POST_MM, low + C::POST_MM].max
            else
              h = Geometry.height_mm(height_key)
              low = [900.0, h - 400.0].min
              high = [1500.0, h - 200.0].min
              high = low + 200.0 if high <= low
              top_beam = high
            end
            [low + BEAM_SHIFT_MM, top_beam - BEAM_SHIFT_MM]
          end

          def screen_span_z_mm(defn)
            return nil unless defn && defn.valid?
            inst = defn.entities.find { |ent| ent.respond_to?(:name) && ent.name.to_s == SCREEN_NAME }
            return nil unless inst && inst.respond_to?(:bounds) && inst.bounds
            b = inst.bounds
            z0 = b.min.z.to_f * 25.4
            z1 = b.max.z.to_f * 25.4
            return nil if z1 <= z0
            [z0, z1]
          rescue StandardError
            nil
          end

          def add_post_screen!(defn, depth_mm)
            return unless defined?(ScreenHolders)
            model = defn.model
            loaded = ScreenHolders.load_holder(model, 'postmount')
            return unless loaded
            screen_defn, src = loaded
            points = ScreenHolders.upright_points(screen_defn, src)
            return if points.size < 2
            # Centre of the 1000 mm upright, on its outside face.
            local = ScreenHolders.local_transform(points, 'postmount', WIDTH_MM / 2.0)
            upright = Geom::Transformation.translation(Geom::Vector3d.new(0, upright_y_mm(depth_mm).mm, 0))
            inst = defn.entities.add_instance(screen_defn, upright * local * src)
            inst.name = SCREEN_NAME
            ScreenHolders.paint_post_screen!(screen_defn)
            fit_screen_width!(inst)
            inst
          rescue StandardError => e
            puts "[ISOframe][Fabric] ceiling screen failed: #{e.class}"
            nil
          end

          # Scale the post-mount screen so it is 950 mm wide, in proportion.
          def fit_screen_width!(inst)
            return unless inst && inst.valid? && inst.respond_to?(:bounds) && inst.bounds
            box = inst.bounds
            width_mm = (box.max.x - box.min.x).to_f * 25.4
            return if width_mm <= 1.0
            scale = SCREEN_WIDTH_MM / width_mm
            return if (scale - 1.0).abs < 0.001
            centre = Geom::Point3d.new(
              (box.min.x + box.max.x) / 2.0,
              (box.min.y + box.max.y) / 2.0,
              (box.min.z + box.max.z) / 2.0
            )
            inst.transform!(Geom::Transformation.scaling(centre, scale))
            recentre_screen!(inst)
          rescue StandardError => e
            puts "[ISOframe][Fabric] ceiling screen scale failed: #{e.class}"
          end

          def recentre_screen!(inst)
            return unless inst && inst.respond_to?(:bounds) && inst.bounds
            box = inst.bounds
            cx_mm = ((box.min.x + box.max.x) / 2.0) * 25.4
            dx = (WIDTH_MM / 2.0) - cx_mm
            return if dx.abs < 0.05
            inst.transform!(Geom::Transformation.translation(Geom::Vector3d.new(dx.mm, 0, 0)))
          rescue StandardError
            nil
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

          # Horizontal fixed frame. The panel sits on the underside of the
          # frame and is turned so the fabric faces down. The frame top is
          # the stand top. Nothing is built above it.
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

            # Turn the ceiling panel 180° around the green Y axis. The fabric
            # faces down. The panel sits on the underside of the frame.
            add_turned_panel!(ents, width, depth, panel_bot, panel_top_mm(height_key))
            defn
          end

          # Build the ceiling sheet, then turn it 180° around local green Y
          # through the panel centre. The box stays in place on the underside.
          def add_turned_panel!(ents, width_mm, depth_mm, z0_mm, z1_mm)
            group = add_box_mm!(ents, 0.0, width_mm, 0.0, depth_mm, z0_mm, z1_mm, C::GRAPHIC_RGB, GROUP_PANEL)
            turn_panel_180_about_y!(group, width_mm, depth_mm, z0_mm, z1_mm)
            face_panel_down!(group)
            group
          end

          # SketchUp green is Y. Rotate about the module's local Y, not red X
          # or blue Z. A 180° turn about Y swaps top and bottom and keeps the
          # panel in the same place.
          def turn_panel_180_about_y!(group, width_mm, depth_mm, z0_mm, z1_mm)
            return unless group && group.respond_to?(:entities)
            cx = (width_mm.to_f / 2.0).mm
            cy = (depth_mm.to_f / 2.0).mm
            cz = ((z0_mm.to_f + z1_mm.to_f) / 2.0).mm
            origin = Geom::Point3d.new(cx, cy, cz)
            axis = Geom::Vector3d.new(0, 1, 0)
            if group.respond_to?(:transform!)
              group.transform!(Geom::Transformation.rotation(origin, axis, Math::PI))
              return
            end
            group.entities.grep(Sketchup::Face).each do |face|
              next unless face && face.respond_to?(:pts)
              turned = face.pts.map do |pt|
                Geom::Point3d.new((2.0 * cx) - pt.x, pt.y, (2.0 * cz) - pt.z)
              end
              face.instance_variable_set(:@pts, turned) if face.instance_variable_defined?(:@pts)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] ceiling panel turn failed: #{e.message}"
          end

          def face_panel_down!(group)
            return unless group && group.respond_to?(:entities)
            group.entities.grep(Sketchup::Face).each do |face|
              next unless face && face.respond_to?(:normal) && face.normal
              face.reverse! if face.normal.z.to_f > 0.5
            end
          rescue StandardError
            nil
          end

          def upright_y_mm(depth_mm)
            depth_mm.to_f + UPRIGHT_FORWARD_MM
          end

          def add_upright!(defn, height_key, depth_mm)
            model = defn.model
            upright_defn = ceiling_upright_definition!(model, height_key)
            tr = Geom::Transformation.translation(Geom::Vector3d.new(0, upright_y_mm(depth_mm).mm, 0))
            inst = defn.entities.add_instance(upright_defn, tr)
            inst.name = UPRIGHT_NAME
            inst
          end

          # Own definition so the shared fixed-frame module stays front-only.
          # The ceiling upright carries the standard front and rear graphics.
          def ceiling_upright_definition!(model, height_key)
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            name = "ISOframe Ceiling Upright #{hkey}"
            defn = model.definitions[name]
            defn = model.definitions.add(name) if defn.nil? || defn.image?
            Geometry.rebuild_fixed!(defn, WIDTH_MM, hkey)
            defn.name = name if defn.name.to_s != name
            Geometry.ensure_rear_graphic_on_definition!(defn, WIDTH_MM, hkey)
            defn
          end

          def add_double_feet!(defn, depth_mm)
            return unless defined?(SideFeet) && defined?(MeshImport)
            model = defn.model
            return unless model && model.definitions.class.public_method_defined?(:load)
            upright_tr = Geom::Transformation.translation(Geom::Vector3d.new(0, upright_y_mm(depth_mm).mm, 0))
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
          def host_run_at(wall, point)
            return 'front' unless defined?(LeftReturn) && LeftReturn.return_module?(wall)
            LeftReturn.nearest_run(wall, point)
          end

          def host_width_mm(wall, run = nil)
            if defined?(LeftReturn) && LeftReturn.return_module?(wall)
              LeftReturn.host_width_mm(wall, run || 'front')
            else
              Geometry.wall_local_width_mm(wall)
            end
          end

          def host_transform(wall, run = nil)
            if defined?(LeftReturn) && LeftReturn.return_module?(wall)
              LeftReturn.host_transform(wall, run || 'front')
            else
              wall.transformation
            end
          end

          def station_for_click_mm(wall, point, run = nil)
            run = run || host_run_at(wall, point)
            width = host_width_mm(wall, run)
            local = point.transform(host_transform(wall, run).inverse)
            click_x = local.x.to_f * 25.4
            right = click_x - (WIDTH_MM / 2.0)
            clamp_station_mm(right, width)
          rescue StandardError
            clamp_station_mm(0.0, host_width_mm(wall, run))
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

          # 18.5 mm away from the fabric wall, toward the floorspace.
          def placement_transform(wall, station_mm, run = nil)
            shift = Geom::Transformation.translation(
              Geom::Vector3d.new(station_mm.to_f.mm, WALL_CLEAR_MM.mm, 0)
            )
            host_transform(wall, run) * shift
          end

          def place_on_wall!(model, wall, point, depth_mm)
            run = host_run_at(wall, point)
            place_on_wall_at!(model, wall, station_for_click_mm(wall, point, run), depth_mm, run)
          end

          def place_on_wall_at!(model, wall, station_mm, depth_mm, run = nil)
            raise 'Select a fabric back wall.' unless back_wall?(wall)
            depth = depth_mm.to_f
            raise 'Ceiling depth must be 2470 mm or 3000 mm.' unless depth_allowed?(depth)
            height = Geometry.wall_height_key(wall)
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            run = run.to_s.empty? ? 'front' : run.to_s
            station = clamp_station_mm(station_mm, host_width_mm(wall, run))
            defn = definition_for!(model, height, depth)
            inst = model.active_entities.add_instance(defn, placement_transform(wall, station, run))
            inst.name = INSTANCE_NAME
            Attributes.set_many(inst, {
              KEY_FLAG => '1',
              KEY_WALL => pid_of(wall),
              KEY_DEPTH => depth,
              KEY_STATION => station,
              'fabric_return_run' => run,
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
              run = defined?(LeftReturn) ? LeftReturn.stored_run(inst) : 'front'
              station = clamp_station_mm(station, host_width_mm(wall, run))
              inst.make_unique if inst.respond_to?(:make_unique)
              rebuild!(inst.definition, height, depth)
              add_screen!(inst) if Attributes.get(inst, KEY_SCREEN).to_s == '1'
              inst.transformation = placement_transform(wall, station, run)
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

          # Slide the ceiling left and right along the fabric wall, the same
          # way a mid foot and a single or double media screen slide. Click
          # sets the position. The connection, feet, flush top, depth, and
          # height follow stay as they were.
          class SlideTool
            def initialize(wall, existing = nil, depth_mm = nil)
              @wall = wall
              @existing = existing
              @depth_mm = depth_mm
              @committed = false
              @open = false
            end

            def activate
              @ip = Sketchup::InputPoint.new
              model = @wall.model
              unless Floorspace.require_defined!
                @committed = true
                model.select_tool(nil)
                return
              end
              model.start_operation(@existing ? 'Slide ceiling module' : 'Place ceiling module', true)
              @open = true
              if @existing && @existing.valid?
                @inst = @existing
                @depth_mm = Attributes.get(@inst, KEY_DEPTH, DEPTHS_MM.first).to_f
                @station = Attributes.get(@inst, KEY_STATION, 0).to_f
                @run = defined?(LeftReturn) ? LeftReturn.stored_run(@inst) : 'front'
              else
                @run = 'front'
                @station = Ceiling.clamp_station_mm(0.0, Ceiling.host_width_mm(@wall, @run))
                @inst = Ceiling.place_on_wall_at!(model, @wall, @station, @depth_mm, @run)
              end
              update_status
            rescue StandardError => e
              abort_open!
              @committed = true
              UI.messagebox("Ceiling module failed:\n#{e.message}")
              model.select_tool(nil) if model
            end

            def deactivate(view)
              abort_open! unless @committed
              view.invalidate if view
            end

            def resume(view)
              update_status
              view.invalidate if view
            end

            def onCancel(_reason, view)
              model = @wall && @wall.valid? ? @wall.model : nil
              abort_open!
              model.select_tool(nil) if model
              view.invalidate if view
            end

            def onMouseMove(_flags, x, y, view)
              return unless @inst && @inst.valid? && @ip && @wall && @wall.valid?
              @ip.pick(view, x, y)
              return unless @ip.valid?
              @run = Ceiling.host_run_at(@wall, @ip.position)
              @station = Ceiling.station_for_click_mm(@wall, @ip.position, @run)
              @inst.transformation = Ceiling.placement_transform(@wall, @station, @run)
              view.invalidate
            end

            def onLButtonDown(_flags, x, y, view)
              return unless @inst && @inst.valid?
              if @ip
                @ip.pick(view, x, y)
                if @ip.valid?
                  @run = Ceiling.host_run_at(@wall, @ip.position)
                  @station = Ceiling.station_for_click_mm(@wall, @ip.position, @run)
                end
              end
              finish!
              view.invalidate if view
            end

            def draw(view)
              return unless @ip && @ip.valid?
              view.draw_points([@ip.position], 8, 2, 'blue')
            end

            def getExtents
              bb = Geom::BoundingBox.new
              bb.add(@inst.bounds) if @inst && @inst.valid? && @inst.respond_to?(:bounds)
              bb
            rescue StandardError
              Geom::BoundingBox.new
            end

            private

            def update_status
              Sketchup.status_text =
                'Slide the ceiling module left or right along the fabric wall. Click to set the position. Esc cancels.'
            end

            def finish!
              return if @committed || !@open
              model = @wall.model
              @run = @run.to_s.empty? ? 'front' : @run.to_s
              @station = Ceiling.clamp_station_mm(@station, Ceiling.host_width_mm(@wall, @run))
              @inst.transformation = Ceiling.placement_transform(@wall, @station, @run)
              Attributes.set(@inst, KEY_STATION, @station)
              Attributes.set(@inst, 'fabric_return_run', @run)
              Constraints.snap_floor_sitting_to_floor!(@inst) if defined?(Constraints)
              model.selection.clear
              model.selection.add(@inst)
              Ceiling.watch_wall!(@wall)
              model.commit_operation
              @open = false
              @committed = true
              Sketchup.status_text = 'Ceiling module position set.'
              model.select_tool(nil)
            rescue StandardError => e
              abort_open!
              UI.messagebox("Ceiling module failed:\n#{e.message}")
            end

            def abort_open!
              return if @committed
              @committed = true
              return unless @open && @wall && @wall.valid?
              @wall.model.abort_operation
              @open = false
            rescue StandardError
              @open = false
            end
          end

          # Kept so an older click still places with the same connection.
          class PlaceTool < SlideTool
            def initialize(wall, depth_mm)
              super(wall, nil, depth_mm)
            end
          end
        end
      end
    end
  end
end
