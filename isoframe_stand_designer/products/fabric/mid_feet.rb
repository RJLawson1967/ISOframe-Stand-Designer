# frozen_string_literal: true
# Fabric mid base supports. The two SKPs are placed as exported.
# Nothing in the mesh is rebuilt.
#
# Same slot as the side feet before the end nudge: sole on the floor,
# double-sided centred on the rail (forward and back), single-sided
# bracket on the back of the rail and the toe toward the graphic.
# The 15.5 mm end shift and the left-double 180° turn are not applied.
# The foot slides along the bottom rail. It is not limited to the ends.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module MidFeet
          module_function

          SKP_DOUBLE = 'Mid Base Support Double Sided.skp'
          SKP_SINGLE = 'Mid Base Support Single Sided.skp'

          KEY_FLAG = 'fabric_mid_foot'
          KEY_KIND = 'fabric_mid_foot_kind'
          KEY_X = 'fabric_mid_foot_x_mm'
          KEY_FROM_LEFT = 'fabric_mid_foot_from_left_mm'
          KEY_WALL = 'fabric_mid_foot_wall_pid'
          INSTANCE_NAME = 'ISOframe Fabric Mid Foot'

          KINDS = {
            'double' => { skp: SKP_DOUBLE, kind: :double }.freeze,
            'single' => { skp: SKP_SINGLE, kind: :single }.freeze
          }.freeze

          def start!(kind)
            return false unless License.require_active!
            spec = KINDS[kind.to_s]
            unless spec
              UI.messagebox('Unknown mid foot.')
              return false
            end
            walls = FrameSize.accessory_hosts_in_selection
            if walls.empty?
              UI.messagebox('Select a Fabric wall, then slide the mid foot along the bottom rail.')
              return false
            end
            Sketchup.active_model.select_tool(SlideTool.new(walls.first, spec[:kind]))
            true
          rescue StandardError => e
            UI.messagebox("Fabric Mid Foot failed:\n#{e.message}")
            false
          end

          # Keep the whole foot on the rail. A foot wider than the wall
          # sits in the middle.
          def clamp_station(x_mm, width_mm, half_mm)
            width = width_mm.to_f
            half = half_mm.to_f.abs
            return width / 2.0 if width <= 0.0
            return width / 2.0 if half * 2.0 >= width - 0.01
            lo = half
            hi = width - half
            x = x_mm.to_f
            return lo if x < lo
            return hi if x > hi
            x
          end

          def from_left_mm(width_mm, x_mm)
            width_mm.to_f - x_mm.to_f
          end

          # A mid foot whose centre sits on the end post is in the junction.
          # Feet along the rest of the rail stay allowed, including on a
          # fabric wall whose other end is an external corner.
          def at_junction?(x_mm, width_mm, side)
            post = SideFeet.post_center_mm(width_mm, side)
            (x_mm.to_f - post).abs <= Constants::POST_MM.to_f
          end

          def joined_end_for(wall, x_mm, width_mm, run = nil)
            %i[left right].find do |side|
              SideFeet.end_joined?(wall, side, run) && at_junction?(x_mm, width_mm, side)
            end
          end

          def host_run_at(wall, world_point)
            return 'front' unless defined?(LeftReturn) && LeftReturn.return_module?(wall)
            LeftReturn.nearest_run(wall, world_point)
          end

          def host_width_mm(wall, run)
            SideFeet.host_width_mm(wall, run)
          end

          def host_transform(wall, run)
            SideFeet.host_transform(wall, run)
          end

          def remove_at_end!(wall, side)
            return unless wall && wall.valid?
            width = Geometry.wall_local_width_mm(wall)
            pid = SideFeet.pid_of(wall)
            wall.model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent && ent.valid?
              next unless Attributes.get(ent, KEY_FLAG).to_s == '1'
              next unless Attributes.get(ent, KEY_WALL).to_s == pid
              x = Attributes.get(ent, KEY_X, nil)
              next if x.nil?
              ent.erase! if at_junction?(x, width, side)
            end
          rescue StandardError
            nil
          end

          # Viewer-left stays put when the frame grows to the right, so the
          # stored distance is measured from that end.
          def x_after_resize(width_mm, from_left, half_mm)
            clamp_station(width_mm.to_f - from_left.to_f, width_mm, half_mm)
          end

          # Points are SketchUp inches. Returns half the foot's length in mm.
          def half_span_mm(points, kind)
            return 0.0 if points.nil? || points.size < 2
            moved = SideFeet.place_points(points, kind: kind, post_x: 0.0, rail_back: 0.0)
            xs = moved.map { |p| p[0].to_f }
            ((xs.max - xs.min) / 2.0) / 1.mm
          rescue StandardError
            0.0
          end

          def station_mm(wall, world_point, width_mm, half_mm, run = nil)
            local = world_point.transform(host_transform(wall, run).inverse)
            clamp_station(local.x.to_f / 1.mm, width_mm, half_mm)
          end

          def base_component?(label)
            text = label.to_s.downcase
            return false if text =~ /floorspace|wave starter|sree|side fix/
            !!(text =~ /base fix|base support/)
          end

          def load_foot(model, kind)
            spec = KINDS[kind.to_s]
            return nil unless spec
            @loaded ||= {}
            cached = @loaded[spec[:skp]]
            if cached
              defn, = cached
              return cached if defn && (!defn.respond_to?(:valid?) || defn.valid?)
              @loaded.delete(spec[:skp])
            end
            path = MeshImport.model_path!(spec[:skp])
            root = model.definitions.load(path)
            if !root || (root.respond_to?(:valid?) && !root.valid?)
              root = model.definitions.load(MeshImport.fresh_copy_path(path))
            end
            raise "Could not load #{spec[:skp]}" unless root && (!root.respond_to?(:valid?) || root.valid?)
            found = find_base(root.entities, Geom::Transformation.new)
            raise "No mid foot component in #{spec[:skp]}" unless found
            defn, = found
            raise "No mid foot component in #{spec[:skp]}" if defn.respond_to?(:valid?) && !defn.valid?
            @loaded[spec[:skp]] = found
            found
          end

          def find_base(entities, parent_tr, depth = 0)
            return nil if entities.nil? || depth > 12
            entities.each do |ent|
              next unless SideFeet.group_or_instance?(ent)
              label = SideFeet.foot_label(ent)
              child_tr = parent_tr * ent.transformation
              return [ent.definition, child_tr] if base_component?(label)
              inner = if ent.respond_to?(:definition) && ent.definition
                        ent.definition.entities
                      elsif ent.respond_to?(:entities)
                        ent.entities
                      end
              found = find_base(inner, child_tr, depth + 1)
              return found if found
            end
            nil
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
              # A post-mount screen owns the foot under its post. That foot
              # stays on the post when the wall width changes.
              next if Attributes.get(ent, 'fabric_screen_foot').to_s == '1'
              kind = Attributes.get(ent, KEY_KIND).to_s == 'double' ? :double : :single
              run = defined?(LeftReturn) ? LeftReturn.stored_run(ent) : 'front'
              width = host_width_mm(wall, run)
              loaded = load_foot(model, kind)
              next unless loaded
              _defn, src = loaded
              points = SideFeet.points_of(ent.definition, src)
              next if points.size < 2
              half = half_span_mm(points, kind)
              from_left = Attributes.get(ent, KEY_FROM_LEFT).to_f
              x = x_after_resize(width, from_left, half)
              local = SideFeet.slot_transform(points, kind, x)
              ent.transformation = host_transform(wall, run) * local * src
              Attributes.set(ent, KEY_X, x)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] mid foot follow failed: #{e.message}"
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
            puts "[ISOframe][Fabric] mid foot watch failed: #{e.message}"
          end

          def wall_observer_class
            return nil unless defined?(Sketchup::EntityObserver)
            @wall_observer_class ||= Class.new(Sketchup::EntityObserver) do
              def onChangeEntity(entity)
                model = entity.respond_to?(:model) ? entity.model : nil
                if defined?(Constraints) && Constraints.respond_to?(:defer_undoable!) && model
                  wall = entity
                  Constraints.defer_undoable!(model) do
                    MidFeet.sync_wall!(wall) if wall.valid?
                  end
                else
                  MidFeet.sync_wall!(entity)
                end
              rescue StandardError
                nil
              end
            end
          end

          class SlideTool
            def initialize(wall, kind)
              @wall = wall
              @kind = kind.to_sym == :double ? :double : :single
              @committed = false
              @open = false
            end

            def activate
              @ip = Sketchup::InputPoint.new
              model = @wall.model
              loaded = MidFeet.load_foot(model, @kind)
              unless loaded
                UI.messagebox('Could not find that mid foot.')
                @committed = true
                model.select_tool(nil)
                return
              end
              @defn, @src = loaded
              @points = SideFeet.points_of(@defn, @src)
              if @points.size < 2
                UI.messagebox('That mid foot has no geometry to place.')
                @committed = true
                model.select_tool(nil)
                return
              end
              @half = MidFeet.half_span_mm(@points, @kind)
              @run = 'front'
              @width = MidFeet.host_width_mm(@wall, @run)
              @x = MidFeet.clamp_station(@width / 2.0, @width, @half)
              model.start_operation('Fabric Mid Foot', true)
              @open = true
              SideFeet.soften_placed!(@defn)
              SideFeet.paint_support!(@defn)
              @inst = model.active_entities.add_instance(@defn, transform_at(@x))
              @inst.name = INSTANCE_NAME
              mat = SideFeet.support_material(model)
              @inst.material = mat if mat
              Sketchup.status_text =
                'Slide the foot along the bottom rail. Click to place. Esc cancels.'
            rescue StandardError => e
              abort_open!
              @committed = true
              UI.messagebox("Fabric Mid Foot failed:\n#{e.message}")
              model.select_tool(nil) if model
            end

            def deactivate(view)
              abort_open! unless @committed
              view.invalidate if view
            end

            def resume(view)
              Sketchup.status_text =
                'Slide the foot along the bottom rail. Click to place. Esc cancels.'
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
              @run = MidFeet.host_run_at(@wall, @ip.position)
              @width = MidFeet.host_width_mm(@wall, @run)
              @x = MidFeet.station_mm(@wall, @ip.position, @width, @half, @run)
              @inst.transformation = transform_at(@x)
              view.invalidate
            end

            def onLButtonDown(_flags, x, y, view)
              return unless @inst && @inst.valid?
              if @ip
                @ip.pick(view, x, y)
                if @ip.valid?
                  @run = MidFeet.host_run_at(@wall, @ip.position)
                  @width = MidFeet.host_width_mm(@wall, @run)
                  @x = MidFeet.station_mm(@wall, @ip.position, @width, @half, @run)
                end
              end
              finish!
              view.invalidate if view
            end

            def getExtents
              bb = Geom::BoundingBox.new
              if @inst && @inst.valid? && @inst.respond_to?(:bounds)
                bb.add(@inst.bounds)
              end
              bb
            rescue StandardError
              Geom::BoundingBox.new
            end

            private

            def transform_at(x_mm)
              local = SideFeet.slot_transform(@points, @kind, x_mm)
              MidFeet.host_transform(@wall, @run) * local * @src
            end

            def finish!
              return if @committed || !@open
              model = @wall.model
              width = MidFeet.host_width_mm(@wall, @run)
              @x = MidFeet.clamp_station(@x, width, @half)
              if MidFeet.joined_end_for(@wall, @x, width, @run)
                abort_open!
                side = MidFeet.joined_end_for(@wall, @x, width, @run)
                msg = if defined?(LeftReturn) && LeftReturn.return_module?(@wall)
                        LeftReturn::JUNCTION_MSG
                      elsif side && SideFeet.fabric_external_corner?(@wall, side)
                        SideFeet::FABRIC_EXTERNAL_MSG
                      else
                        SideFeet::JOINED_MSG
                      end
                UI.messagebox(msg)
                return
              end
              @inst.transformation = transform_at(@x)
              Attributes.set_many(@inst, {
                KEY_FLAG => '1',
                KEY_KIND => @kind.to_s,
                KEY_X => @x,
                KEY_FROM_LEFT => MidFeet.from_left_mm(width, @x),
                KEY_WALL => SideFeet.pid_of(@wall),
                'fabric_return_run' => @run.to_s
              })
              model.selection.clear
              model.selection.add(@inst)
              MidFeet.watch_wall!(@wall)
              model.commit_operation
              @open = false
              @committed = true
              Sketchup.status_text = 'Mid foot placed.'
              model.select_tool(nil)
            rescue StandardError => e
              abort_open!
              UI.messagebox("Fabric Mid Foot failed:\n#{e.message}")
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
