# frozen_string_literal: true
# Fabric floodlight. The light is the same LED_Flood_Light.skp as Wave,
# with the Wave plan yaw already baked into that definition.
# Fabric removes the 50 mm post under the lamp and sits 65.9 mm lower.
# Select the wall, a storage room, or a ceiling module, slide the light
# along the top, then click to place. A storage room turns the light 90
# degrees when it slides across the bend from the front onto the return.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module Floodlight
          module_function

          C = Products::Fabric::Constants

          KEY_FLAG = 'fabric_floodlight'
          KEY_X = 'fabric_floodlight_x_mm'
          KEY_FROM_LEFT = 'fabric_floodlight_from_left_mm'
          KEY_WALL = 'fabric_floodlight_wall_pid'
          INSTANCE_NAME = 'ISOframe Fabric Floodlight'
          DEFN_FABRIC = 'ISOframe Fabric LED Flood Light v213'
          # The Wave light has a 50 mm post under the lamp. Fabric removes it.
          STEM_MM = 50.0
          DROP_MM = 65.9

          def start!
            return false unless License.require_active!
            walls = hosts_in_selection
            if walls.empty?
              UI.messagebox('Select a Fabric wall, a storage room, or a ceiling module, then slide the floodlight along the top.')
              return false
            end
            Sketchup.active_model.select_tool(SlideTool.new(walls.first))
            true
          rescue StandardError => e
            UI.messagebox("Fabric floodlight failed:\n#{e.message}")
            false
          end

          def hosts_in_selection(model = Sketchup.active_model)
            walls = FrameSize.accessory_hosts_in_selection(model)
            return walls unless walls.empty?
            rooms = defined?(StorageRoom) ? StorageRoom.rooms_in_selection(model) : []
            return rooms unless rooms.empty?
            found = []
            return found unless model
            model.selection.each do |ent|
              host = ceiling_host(ent)
              found << host if host && host.valid? && !found.include?(host)
            end
            found
          end

          def ceiling_host(ent)
            return ent if ceiling_module?(ent)
            return nil unless ent && ent.valid? && ent.model
            ent.model.active_entities.grep(Sketchup::ComponentInstance).find do |host|
              next false unless ceiling_module?(host)
              ceiling_upright(host) == ent
            end
          rescue StandardError
            nil
          end

          def storage_room?(wall)
            defined?(StorageRoom) && StorageRoom.room?(wall)
          rescue StandardError
            false
          end

          def ceiling_module?(wall)
            (defined?(Ceiling) && Ceiling.ceiling?(wall)) ||
              (defined?(LumenCeiling) && LumenCeiling.ceiling?(wall))
          rescue StandardError
            false
          end

          def ceiling_upright(ceiling)
            return nil unless ceiling && ceiling.definition
            name = if defined?(LumenCeiling) && LumenCeiling.ceiling?(ceiling)
                     LumenCeiling::UPRIGHT_NAME
                   else
                     Ceiling::UPRIGHT_NAME
                   end
            ceiling.definition.entities.grep(Sketchup::ComponentInstance).find do |ent|
              ent.valid? && ent.name.to_s == name
            end
          rescue StandardError
            nil
          end

          def host_run_at(wall, world_point)
            return StorageRoom.flood_run_at(wall, world_point) if storage_room?(wall)
            return 'front' if ceiling_module?(wall)
            MidFeet.host_run_at(wall, world_point)
          end

          def host_width_mm(wall, run)
            return StorageRoom.flood_width_mm(wall, run) if storage_room?(wall)
            return Ceiling::WIDTH_MM if ceiling_module?(wall)
            MidFeet.host_width_mm(wall, run)
          end

          def host_transform(wall, run)
            return StorageRoom.flood_transform(wall, run) if storage_room?(wall)
            if ceiling_module?(wall)
              upright = ceiling_upright(wall)
              return wall.transformation * upright.transformation if upright && upright.valid?
              return wall.transformation
            end
            MidFeet.host_transform(wall, run)
          end

          def stored_host_run(accessory)
            run = Attributes.get(accessory, 'fabric_return_run', 'front').to_s
            return StorageRoom::RUN_DOOR if defined?(StorageRoom) && run == StorageRoom::RUN_DOOR
            return LeftReturn.stored_run(accessory) if defined?(LeftReturn)
            'front'
          rescue StandardError
            'front'
          end

          def clamp_station(x_mm, width_mm, half_mm)
            MidFeet.clamp_station(x_mm, width_mm, half_mm)
          end

          def from_left_mm(width_mm, x_mm)
            MidFeet.from_left_mm(width_mm, x_mm)
          end

          def x_after_resize(width_mm, from_left, half_mm)
            MidFeet.x_after_resize(width_mm, from_left, half_mm)
          end

          def station_mm(wall, world_point, width_mm, half_mm, run = nil)
            MidFeet.station_mm(wall, world_point, width_mm, half_mm, run)
          end

          # Top of the aluminium frame. The fabric sits 5 mm above that.
          def top_mm(wall)
            if ceiling_module?(wall)
              key = Geometry.wall_height_key(wall)
              if defined?(LumenCeiling) && LumenCeiling.ceiling?(wall)
                return LumenCeiling.stand_top_mm(key)
              end
              return Ceiling.stand_top_mm(key)
            end
            if storage_room?(wall)
              ret = StorageRoom.nested_return(wall)
              key = ret ? Geometry.wall_height_key(ret) : Geometry.wall_height_key(wall)
              return C::GRAPHIC_Z_BOT_MM + Geometry.post_tip_mm(key)
            end
            key = Geometry.wall_height_key(wall)
            C::GRAPHIC_Z_BOT_MM + Geometry.post_tip_mm(key)
          end

          def half_span_mm(defn)
            return 40.0 unless defn && defn.respond_to?(:bounds) && defn.bounds
            bb = defn.bounds
            span = [(bb.max.x - bb.min.x).to_f, (bb.max.y - bb.min.y).to_f].max * 25.4
            [span / 2.0, 20.0].max
          rescue StandardError
            40.0
          end

          # Fabric copy of the baked Wave light, without the 50 mm bottom post.
          # Wave yaw stays in the Wave definition. Local +Y is the graphic side.
          def light_definition!(model)
            fabric_flood_definition!(model)
          end

          def fabric_flood_definition!(model)
            existing = model.definitions[DEFN_FABRIC]
            if existing && (!existing.respond_to?(:image?) || !existing.image?) &&
               existing.entities.size > 0
              return existing
            end

            base = Lights.flood_definition!(model)
            return base unless base

            defn = model.definitions[DEFN_FABRIC] || model.definitions.add(DEFN_FABRIC)
            defn.entities.clear! if defn.entities.size > 0
            inst = defn.entities.add_instance(base, Geom::Transformation.new)
            inst.explode if inst.respond_to?(:explode)
            explode_nested!(defn)
            remove_bottom_stem!(defn)
            if defined?(::ISOframe::StandDesigner::Geometry) &&
               ::ISOframe::StandDesigner::Geometry.respond_to?(:soften_definition_edges!)
              ::ISOframe::StandDesigner::Geometry.soften_definition_edges!(defn)
            end
            defn
          rescue StandardError => e
            puts "[ISOframe][Fabric] fabric flood definition failed: #{e.message}"
            Lights.flood_definition!(model)
          end

          def explode_nested!(defn)
            8.times do
              nested = defn.entities.grep(Sketchup::ComponentInstance) +
                       defn.entities.grep(Sketchup::Group)
              break if nested.empty?
              nested.each do |ent|
                ent.explode if ent.respond_to?(:explode) && ent.valid?
              end
            end
          rescue StandardError
            nil
          end

          def remove_bottom_stem!(defn)
            faces = defn.entities.grep(Sketchup::Face)
            return if faces.empty?
            zs = []
            faces.each do |face|
              next unless face.respond_to?(:bounds) && face.bounds
              zs << face.bounds.min.z
              zs << face.bounds.max.z
            end
            return if zs.empty?
            cut = zs.min + STEM_MM.mm + 0.4.mm
            faces.each do |face|
              next unless face.valid? && face.bounds
              face.erase! if face.bounds.max.z <= cut
            end
            defn.entities.grep(Sketchup::Edge).each do |edge|
              next unless edge.valid?
              edge.erase! if edge.faces.empty?
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] flood stem removal failed: #{e.message}"
          end

          def local_transform(x_mm, top_z_mm)
            Geom::Transformation.translation(
              Geom::Vector3d.new(x_mm.to_f.mm, 0, (top_z_mm.to_f - DROP_MM).mm)
            )
          end

          def world_transform(wall, run, x_mm)
            host_transform(wall, run) * local_transform(x_mm, top_mm(wall))
          end

          def sync_wall!(wall)
            return if @syncing
            return unless wall && wall.valid?
            @syncing = true
            model = wall.model
            want = SideFeet.pid_of(wall)
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent.valid?
              next unless Attributes.get(ent, KEY_FLAG).to_s == '1'
              next unless Attributes.get(ent, KEY_WALL).to_s == want
              run = stored_host_run(ent)
              width = host_width_mm(wall, run)
              defn = light_definition!(model)
              ent.definition = defn if defn && ent.definition != defn
              half = half_span_mm(defn)
              from_left = Attributes.get(ent, KEY_FROM_LEFT).to_f
              x = x_after_resize(width, from_left, half)
              ent.transformation = world_transform(wall, run, x)
              Attributes.set(ent, KEY_X, x)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] floodlight follow failed: #{e.message}"
          ensure
            @syncing = false
          end

          def watch_wall!(wall)
            obs_class = wall_observer_class
            return unless obs_class
            @watched ||= {}
            id = SideFeet.pid_of(wall)
            return if id.empty? || @watched[id]
            wall.add_observer(obs_class.new)
            @watched[id] = true
          rescue StandardError => e
            puts "[ISOframe][Fabric] floodlight watch failed: #{e.message}"
          end

          def wall_observer_class
            return nil unless defined?(Sketchup::EntityObserver)
            @wall_observer_class ||= Class.new(Sketchup::EntityObserver) do
              def onChangeEntity(entity)
                model = entity.respond_to?(:model) ? entity.model : nil
                if defined?(Constraints) && Constraints.respond_to?(:defer_undoable!) && model
                  wall = entity
                  Constraints.defer_undoable!(model) do
                    Floodlight.sync_wall!(wall) if wall.valid?
                  end
                else
                  Floodlight.sync_wall!(entity)
                end
              rescue StandardError
                nil
              end
            end
          end

          class SlideTool
            def initialize(wall)
              @wall = wall
              @committed = false
              @open = false
            end

            def activate
              @ip = Sketchup::InputPoint.new
              model = @wall.model
              @defn = Floodlight.light_definition!(model)
              unless @defn && (!@defn.respond_to?(:valid?) || @defn.valid?)
                UI.messagebox('Could not find the floodlight.')
                @committed = true
                model.select_tool(nil)
                return
              end
              @half = Floodlight.half_span_mm(@defn)
              @run = 'front'
              @width = Floodlight.host_width_mm(@wall, @run)
              @x = Floodlight.clamp_station(@width / 2.0, @width, @half)
              model.start_operation('Fabric Floodlight', true)
              @open = true
              @inst = model.active_entities.add_instance(@defn, transform_at(@x))
              @inst.name = INSTANCE_NAME
              Sketchup.status_text =
                'Slide the floodlight along the top. Click to place. Esc cancels.'
            rescue StandardError => e
              abort_open!
              @committed = true
              UI.messagebox("Fabric floodlight failed:\n#{e.message}")
              model.select_tool(nil) if model
            end

            def deactivate(view)
              abort_open! unless @committed
              view.invalidate if view
            end

            def resume(view)
              Sketchup.status_text =
                'Slide the floodlight along the top. Click to place. Esc cancels.'
              view.invalidate if view
            end

            def onCancel(_reason, view)
              model = @wall && @wall.valid? ? @wall.model : nil
              abort_open!
              model.select_tool(nil) if model
              view.invalidate if view
            end

            def onMouseMove(_flags, x, y, view)
              return unless @inst && @inst.valid? && @ip
              @ip.pick(view, x, y)
              return unless @ip.valid?
              @run = Floodlight.host_run_at(@wall, @ip.position)
              @width = Floodlight.host_width_mm(@wall, @run)
              @x = Floodlight.station_mm(@wall, @ip.position, @width, @half, @run)
              @inst.transformation = transform_at(@x)
              view.invalidate
            end

            def onLButtonDown(_flags, x, y, view)
              return unless @inst && @inst.valid?
              if @ip
                @ip.pick(view, x, y)
                if @ip.valid?
                  @run = Floodlight.host_run_at(@wall, @ip.position)
                  @width = Floodlight.host_width_mm(@wall, @run)
                  @x = Floodlight.station_mm(@wall, @ip.position, @width, @half, @run)
                end
              end
              finish!
              view.invalidate if view
            end

            def getExtents
              bb = Geom::BoundingBox.new
              bb.add(@inst.bounds) if @inst && @inst.valid? && @inst.respond_to?(:bounds)
              bb
            rescue StandardError
              Geom::BoundingBox.new
            end

            private

            def transform_at(x_mm)
              Floodlight.world_transform(@wall, @run, x_mm)
            end

            def finish!
              return if @committed || !@open
              model = @wall.model
              width = Floodlight.host_width_mm(@wall, @run)
              @x = Floodlight.clamp_station(@x, width, @half)
              @inst.transformation = transform_at(@x)
              Attributes.set_many(@inst, {
                KEY_FLAG => '1',
                KEY_X => @x,
                KEY_FROM_LEFT => Floodlight.from_left_mm(width, @x),
                KEY_WALL => SideFeet.pid_of(@wall),
                'fabric_return_run' => @run.to_s
              })
              model.selection.clear
              model.selection.add(@inst)
              Floodlight.watch_wall!(@wall)
              model.commit_operation
              @open = false
              @committed = true
              Sketchup.status_text = 'Floodlight placed.'
              model.select_tool(nil)
            rescue StandardError => e
              abort_open!
              UI.messagebox("Fabric floodlight failed:\n#{e.message}")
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
