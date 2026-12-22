# frozen_string_literal: true
# Lumen ceiling module. Midi or Maxi only, always 1000 mm wide, no TV.
# The upright is a Lumen module, so the four feet fold the same way as a
# normal Lumen module. The horizontal Lumen ceiling stays flush with the
# upright top. Depth is 2470 mm or 3000 mm. The module slides along the
# fabric back wall the same way a fabric ceiling module slides. The ceiling
# frame is 37 mm square all around. The module sits 18.5 mm away from the
# fabric wall. The ceiling panel stays where it is. The vertical Lumen at
# the front sits 37 mm further forward.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module LumenCeiling
          module_function

          LC = Products::Lumen::Constants
          FC = Products::Fabric::Constants
          WIDTH_MM = 1000.0
          DEPTHS_MM = Ceiling::DEPTHS_MM
          HEIGHT_KEYS = %w[midi maxi].freeze
          TOO_TALL_PLACE = 'A Lumen ceiling module only works at Midi and Maxi heights and cannot go any higher. You cannot place it on this wall.'
          TOO_TALL_HEIGHT = 'A Lumen ceiling module only works at Midi and Maxi heights and cannot go any higher. You cannot raise this wall above Maxi.'
          KEY_FLAG = 'lumen_ceiling'
          KEY_WALL = 'lumen_ceiling_wall_pid'
          KEY_DEPTH = 'lumen_ceiling_depth_mm'
          KEY_STATION = 'lumen_ceiling_station_mm'
          INSTANCE_NAME = 'ISOframe Lumen Ceiling Module'
          UPRIGHT_NAME = 'ISOframe Lumen Ceiling Upright'
          GROUP_PANEL = 'LumenCeilingPanel'
          GROUP_FRAME = 'LumenCeilingFrame'
          # 37 mm square members all around the Lumen ceiling.
          FRAME_MM = 37.0
          WALL_CLEAR_MM = 18.5
          # The vertical Lumen moves this far forward. The ceiling panel stays.
          UPRIGHT_FORWARD_MM = 37.0

          def ceiling?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            Attributes.get(ent, KEY_FLAG).to_s == '1'
          rescue StandardError
            false
          end

          def height_keys
            HEIGHT_KEYS.dup
          end

          def depth_allowed?(depth_mm)
            Ceiling.depth_allowed?(depth_mm)
          end

          def stand_top_mm(height_key)
            Products::Lumen::Geometry.top_z_mm(height_key)
          end

          def selected_ceiling(model = Sketchup.active_model)
            return nil unless model
            model.selection.each { |ent| return ent if ceiling?(ent) }
            nil
          end

          def selected_ceilings(model = Sketchup.active_model)
            return [] unless model
            found = []
            model.selection.each { |ent| found << ent if ceiling?(ent) }
            found
          end

          def wall_for_ceiling(inst)
            return nil unless inst && inst.valid?
            want = Attributes.get(inst, KEY_WALL).to_s
            return nil if want.empty?
            inst.model.active_entities.grep(Sketchup::ComponentInstance).find do |ent|
              ent.valid? && Ceiling.pid_of(ent) == want
            end
          rescue StandardError
            nil
          end

          def lumen_height_for(wall)
            hk = Geometry.wall_height_key(wall).to_s
            return hk if HEIGHT_KEYS.include?(hk)
            nil
          end

          def wall_taller_than_maxi?(wall)
            return false unless wall && wall.valid?
            lumen_height_for(wall).nil?
          end

          def height_above_maxi?(height_key)
            !HEIGHT_KEYS.include?(height_key.to_s)
          end

          def attached_to?(wall)
            ceilings_for_wall(wall).any?
          end

          # True when this wall may take the new height. A Lumen ceiling
          # cannot follow a wall above Maxi, so the height stays as it is.
          def allow_wall_height?(wall, height_key)
            return true unless height_above_maxi?(height_key)
            return true unless attached_to?(wall)
            UI.messagebox(TOO_TALL_HEIGHT)
            false
          end

          def prompt_height!
            input = UI.inputbox(
              ['Height'],
              ['Midi'],
              ['Midi|Maxi'],
              'Lumen ceiling module — height'
            )
            return nil unless input
            text = input[0].to_s.strip.downcase
            return 'midi' if text.include?('midi')
            return 'maxi' if text.include?('maxi')
            UI.messagebox('Lumen ceiling modules are Midi or Maxi only.')
            nil
          end

          def start!
            return false unless License.require_active!
            model = Sketchup.active_model
            existing = selected_ceiling(model)
            if existing
              wall = wall_for_ceiling(existing)
              unless wall
                UI.messagebox('That Lumen ceiling module is not connected to a fabric back wall.')
                return false
              end
              model.select_tool(SlideTool.new(wall, existing))
              return true
            end
            wall = Ceiling.selected_back_wall(model)
            unless wall
              UI.messagebox('Select the fabric back wall, then place the Lumen ceiling module.')
              return false
            end
            if wall_taller_than_maxi?(wall)
              UI.messagebox(TOO_TALL_PLACE)
              return false
            end
            depth = Ceiling.prompt_depth!
            return false unless depth
            height = lumen_height_for(wall)
            return false unless height
            model.select_tool(SlideTool.new(wall, nil, depth, height))
            true
          end

          def definition_name(height_key, depth_mm, feet)
            code = Products::Lumen::Feet.normalize_code(feet)
            "ISOframe Lumen Ceiling #{height_key} d#{depth_mm.to_f.round} ft#{code}"
          end

          def definition_for!(model, height_key, depth_mm, feet = Products::Lumen::Feet::DEPLOYED)
            hkey = height_key.to_s
            hkey = 'midi' unless HEIGHT_KEYS.include?(hkey)
            depth = depth_mm.to_f
            raise 'Ceiling depth must be 2470 mm or 3000 mm.' unless depth_allowed?(depth)
            code = Products::Lumen::Feet.normalize_code(feet)
            name = definition_name(hkey, depth, code)
            defn = model.definitions[name]
            defn = model.definitions.add(name) if defn.nil? || defn.image?
            rebuild!(defn, hkey, depth, code)
            defn
          end

          def rebuild!(defn, height_key, depth_mm, feet)
            defn.entities.clear! if defn.entities.size > 0
            hkey = height_key.to_s
            hkey = 'midi' unless HEIGHT_KEYS.include?(hkey)
            depth = depth_mm.to_f
            code = Products::Lumen::Feet.normalize_code(feet)
            build_span!(defn, hkey, depth)
            add_upright!(defn, hkey, depth, code)
            want = definition_name(hkey, depth, code)
            defn.name = want if defn.name.to_s != want
            defn
          end

          # Horizontal Lumen frame. Every member is 37 mm square. The top stays
          # flush with the upright. Artwork faces down. Nothing is built above
          # the stand top. No TV.
          def build_span!(defn, height_key, depth_mm)
            ents = defn.entities
            top = stand_top_mm(height_key)
            thick = FRAME_MM
            frame_bot = top - thick
            t = FRAME_MM
            width = WIDTH_MM
            depth = depth_mm.to_f
            rgb = LC::FRAME_RGB

            add_box_mm!(ents, 0.0, t, 0.0, depth, frame_bot, top, rgb, "#{GROUP_FRAME}_right")
            add_box_mm!(ents, width - t, width, 0.0, depth, frame_bot, top, rgb, "#{GROUP_FRAME}_left")
            add_box_mm!(ents, 0.0, width, 0.0, t, frame_bot, top, rgb, "#{GROUP_FRAME}_wall")
            add_box_mm!(ents, 0.0, width, depth - t, depth, frame_bot, top, rgb, "#{GROUP_FRAME}_front")

            g0 = frame_bot - LC::GRAPHIC_CLEARANCE_MM - LC::GRAPHIC_THICKNESS_MM
            g1 = frame_bot - LC::GRAPHIC_CLEARANCE_MM
            add_box_mm!(
              ents,
              0.0, width,
              0.0, depth,
              g0, g1,
              LC::GRAPHIC_RGB,
              GROUP_PANEL
            )
            defn
          end

          def add_upright!(defn, height_key, depth_mm, feet)
            model = defn.model
            upright_defn = Products::Lumen::Geometry.definition_for!(
              model, WIDTH_MM, height_key,
              front: true, rear: true, feet: feet
            )
            tr = Geom::Transformation.translation(
              Geom::Vector3d.new(0, (depth_mm.to_f + UPRIGHT_FORWARD_MM).mm, 0)
            )
            inst = defn.entities.add_instance(upright_defn, tr)
            inst.name = UPRIGHT_NAME
            inst
          end

          def add_box_mm!(ents, x0, x1, y0, y1, z0, z1, rgb, name)
            Ceiling.add_box_mm!(ents, x0, x1, y0, y1, z0, z1, rgb, name)
          end

          # 18.5 mm away from the fabric wall, the same clearance as the fabric ceiling.
          def placement_transform(wall, station_mm, run = nil)
            shift = Geom::Transformation.translation(
              Geom::Vector3d.new(station_mm.to_f.mm, WALL_CLEAR_MM.mm, 0)
            )
            Ceiling.host_transform(wall, run) * shift
          end

          def place_on_wall!(model, wall, point, depth_mm, height_key = nil)
            run = Ceiling.host_run_at(wall, point)
            place_on_wall_at!(
              model, wall,
              Ceiling.station_for_click_mm(wall, point, run),
              depth_mm, height_key, run
            )
          end

          def place_on_wall_at!(model, wall, station_mm, depth_mm, height_key = nil, run = nil)
            raise 'Select a fabric back wall.' unless Ceiling.back_wall?(wall)
            raise TOO_TALL_PLACE if wall_taller_than_maxi?(wall)
            depth = depth_mm.to_f
            raise 'Ceiling depth must be 2470 mm or 3000 mm.' unless depth_allowed?(depth)
            height = height_key.to_s
            height = lumen_height_for(wall) unless HEIGHT_KEYS.include?(height)
            raise 'Lumen ceiling modules are Midi or Maxi only.' unless HEIGHT_KEYS.include?(height)
            run = run.to_s.empty? ? 'front' : run.to_s
            station = Ceiling.clamp_station_mm(station_mm, Ceiling.host_width_mm(wall, run))
            feet = Products::Lumen::Feet::DEPLOYED
            defn = definition_for!(model, height, depth, feet)
            inst = model.active_entities.add_instance(defn, placement_transform(wall, station, run))
            inst.name = INSTANCE_NAME
            Attributes.set_many(inst, {
              KEY_FLAG => '1',
              KEY_WALL => Ceiling.pid_of(wall),
              KEY_DEPTH => depth,
              KEY_STATION => station,
              'fabric_return_run' => run,
              LC::KEY_FEET => feet,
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
            want = Ceiling.pid_of(wall)
            wall.model.active_entities.grep(Sketchup::ComponentInstance).select do |ent|
              ceiling?(ent) && Attributes.get(ent, KEY_WALL).to_s == want
            end
          rescue StandardError
            []
          end

          def followed_height(wall, stored)
            hk = lumen_height_for(wall)
            return hk if hk
            stored_key = stored.to_s
            HEIGHT_KEYS.include?(stored_key) ? stored_key : 'midi'
          end

          def sync_wall!(wall)
            return if @syncing
            return unless wall && wall.valid?
            @syncing = true
            ceilings_for_wall(wall).each do |inst|
              next unless inst.valid?
              depth = Attributes.get(inst, KEY_DEPTH, DEPTHS_MM.first).to_f
              station = Attributes.get(inst, KEY_STATION, 0).to_f
              run = defined?(LeftReturn) ? LeftReturn.stored_run(inst) : 'front'
              station = Ceiling.clamp_station_mm(station, Ceiling.host_width_mm(wall, run))
              stored = Attributes.get(inst, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, 'midi').to_s
              height = followed_height(wall, stored)
              feet = Products::Lumen::Feet.normalize_code(
                Attributes.get(inst, LC::KEY_FEET, Products::Lumen::Feet::DEPLOYED)
              )
              inst.make_unique if inst.respond_to?(:make_unique)
              rebuild!(inst.definition, height, depth, feet)
              inst.transformation = placement_transform(wall, station, run)
              Attributes.set(inst, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, height)
              Attributes.set(inst, KEY_STATION, station)
              Constraints.snap_floor_sitting_to_floor!(inst) if defined?(Constraints)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] Lumen ceiling follow failed: #{e.message}"
          ensure
            @syncing = false
          end

          def watch_wall!(wall)
            obs_class = wall_observer_class
            return unless obs_class
            @watched ||= {}
            id = Ceiling.pid_of(wall)
            return if id.empty? || @watched[id]
            wall.add_observer(obs_class.new)
            @watched[id] = true
          rescue StandardError => e
            puts "[ISOframe][Fabric] Lumen ceiling watch failed: #{e.message}"
          end

          def wall_observer_class
            return nil unless defined?(Sketchup::EntityObserver)
            @wall_observer_class ||= Class.new(Sketchup::EntityObserver) do
              def onChangeEntity(entity)
                model = entity.respond_to?(:model) ? entity.model : nil
                if defined?(Constraints) && Constraints.respond_to?(:defer_undoable!) && model
                  wall = entity
                  Constraints.defer_undoable!(model) do
                    LumenCeiling.sync_wall!(wall) if wall.valid?
                  end
                else
                  LumenCeiling.sync_wall!(entity)
                end
              rescue StandardError
                nil
              end
            end
          end

          # Same fold choices as a normal Lumen module. Does not edit feet.rb.
          def prompt_feet_selected!
            return false unless License.require_active!
            model = Sketchup.active_model
            insts = selected_ceilings(model)
            return false if insts.empty?
            feet = Products::Lumen::Feet
            cur = feet.states_from_code(
              Attributes.get(insts.first, LC::KEY_FEET, feet::DEPLOYED)
            )
            prompts = ['Preset'] + feet::FOOT_ROWS.map { |lab, _| lab }
            defaults = [feet::PRESET_CUSTOM] + cur
            lists = [([feet::PRESET_CUSTOM] + feet::PRESETS.map(&:first)).join('|')] +
                    feet::FOOT_ROWS.map { feet::STATE_LABELS.join('|') }
            title = insts.size == 1 ? 'Lumen Feet' : "Lumen Feet (#{insts.size} modules)"
            input = UI.inputbox(prompts, defaults, lists, title)
            return true unless input
            preset = feet::PRESETS.find { |lab, _| lab == input[0].to_s }
            code = preset ? preset[1] : feet.code_from_states(input[1..4])
            apply_feet!(insts, code)
          end

          def apply_feet!(insts, code)
            feet = Products::Lumen::Feet
            norm = feet.normalize_code(code).tr('4', '0')
            model = insts.first.model
            model.start_operation('Lumen Feet', true)
            begin
              insts.each do |inst|
                next unless inst && inst.valid? && ceiling?(inst)
                height = Attributes.get(inst, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, 'midi').to_s
                depth = Attributes.get(inst, KEY_DEPTH, DEPTHS_MM.first).to_f
                inst.make_unique if inst.respond_to?(:make_unique)
                rebuild!(inst.definition, height, depth, norm)
                Attributes.set(inst, LC::KEY_FEET, norm)
              end
              model.commit_operation
              Sketchup.status_text = "Lumen Feet → #{feet.choice_for_code(norm)[1]}"
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Lumen Feet failed:\n#{e.message}")
              false
            end
          end

          class SlideTool
            def initialize(wall, existing = nil, depth_mm = nil, height_key = nil)
              @wall = wall
              @existing = existing
              @depth_mm = depth_mm
              @height_key = height_key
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
              model.start_operation(@existing ? 'Slide Lumen ceiling module' : 'Place Lumen ceiling module', true)
              @open = true
              if @existing && @existing.valid?
                @inst = @existing
                @depth_mm = Attributes.get(@inst, KEY_DEPTH, DEPTHS_MM.first).to_f
                @station = Attributes.get(@inst, KEY_STATION, 0).to_f
                @run = defined?(LeftReturn) ? LeftReturn.stored_run(@inst) : 'front'
              else
                @run = 'front'
                @station = Ceiling.clamp_station_mm(0.0, Ceiling.host_width_mm(@wall, @run))
                @inst = LumenCeiling.place_on_wall_at!(model, @wall, @station, @depth_mm, @height_key, @run)
              end
              update_status
            rescue StandardError => e
              abort_open!
              @committed = true
              UI.messagebox("Lumen ceiling module failed:\n#{e.message}")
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
              @inst.transformation = LumenCeiling.placement_transform(@wall, @station, @run)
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
                'Slide the Lumen ceiling module left or right along the fabric wall. Click to set the position. Esc cancels.'
            end

            def finish!
              return if @committed || !@open
              model = @wall.model
              @run = @run.to_s.empty? ? 'front' : @run.to_s
              @station = Ceiling.clamp_station_mm(@station, Ceiling.host_width_mm(@wall, @run))
              @inst.transformation = LumenCeiling.placement_transform(@wall, @station, @run)
              Attributes.set(@inst, KEY_STATION, @station)
              Attributes.set(@inst, 'fabric_return_run', @run)
              Constraints.snap_floor_sitting_to_floor!(@inst) if defined?(Constraints)
              model.selection.clear
              model.selection.add(@inst)
              LumenCeiling.watch_wall!(@wall)
              model.commit_operation
              @open = false
              @committed = true
              Sketchup.status_text = 'Lumen ceiling module position set.'
              model.select_tool(nil)
            rescue StandardError => e
              abort_open!
              UI.messagebox("Lumen ceiling module failed:\n#{e.message}")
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
        end
      end
    end
  end
end
