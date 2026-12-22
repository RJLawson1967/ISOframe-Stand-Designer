# frozen_string_literal: true
# Fabric floodlight. The light is the same LED_Flood_Light.skp as Wave,
# with the Wave plan yaw already baked into that definition.
# It sits on the top of the fabric wall. Select the wall, slide the light
# along the top, then click to place. It is not limited to a post.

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

          def start!
            return false unless License.require_active!
            walls = FrameSize.accessory_hosts_in_selection
            if walls.empty?
              UI.messagebox('Select a Fabric wall, then slide the floodlight along the top.')
              return false
            end
            Sketchup.active_model.select_tool(SlideTool.new(walls.first))
            true
          rescue StandardError => e
            UI.messagebox("Fabric floodlight failed:\n#{e.message}")
            false
          end

          def host_run_at(wall, world_point)
            MidFeet.host_run_at(wall, world_point)
          end

          def host_width_mm(wall, run)
            MidFeet.host_width_mm(wall, run)
          end

          def host_transform(wall, run)
            MidFeet.host_transform(wall, run)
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

          # Same baked Wave light. Local +Y is the graphic side of the wall.
          def light_definition!(model)
            Lights.flood_definition!(model)
          end

          def local_transform(x_mm, top_z_mm)
            Geom::Transformation.translation(
              Geom::Vector3d.new(x_mm.to_f.mm, 0, top_z_mm.to_f.mm)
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
              run = defined?(LeftReturn) ? LeftReturn.stored_run(ent) : 'front'
              width = host_width_mm(wall, run)
              defn = light_definition!(model)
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
                'Slide the floodlight along the top of the wall. Click to place. Esc cancels.'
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
                'Slide the floodlight along the top of the wall. Click to place. Esc cancels.'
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
