# frozen_string_literal: true
# Fabric media screen holders. The three SKPs are placed as exported.
# The screen stays at the drawn height. It is not scaled to the wall.
# Double and single slide along the wall, the same way a mid foot does.
# Postmount snaps to a mid post only, never the far left or far right post.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module ScreenHolders
          module_function

          SKP_DOUBLE = 'FABRIC-MEDIA-SCREEN-HOLDER-DOUBLE.skp'
          SKP_SINGLE = 'FABRIC-MEDIA-SCREEN-HOLDER-SINGLE.skp'
          SKP_POST = 'FABRIC-MEDIA-SCREEN-HOLDER-POSTMOUNT.skp'

          KEY_FLAG = 'fabric_screen_holder'
          KEY_KIND = 'fabric_screen_holder_kind'
          KEY_X = 'fabric_screen_holder_x_mm'
          KEY_FROM_LEFT = 'fabric_screen_holder_from_left_mm'
          KEY_WALL = 'fabric_screen_holder_wall_pid'
          KEY_HEIGHT = 'fabric_screen_holder_height'
          INSTANCE_NAME = 'ISOframe Fabric Screen Holder'

          # The drawings sit on the 10 mm floorspace. The wall's local Z 0 is
          # that same floor, so the holder drops by the floor thickness.
          DRAWING_FLOOR_MM = 10.0

          KINDS = {
            'double' => { skp: SKP_DOUBLE, slide: true }.freeze,
            'single' => { skp: SKP_SINGLE, slide: true }.freeze,
            'postmount' => { skp: SKP_POST, slide: false }.freeze
          }.freeze

          def start!(kind)
            return false unless License.require_active!
            spec = KINDS[kind.to_s]
            unless spec
              UI.messagebox('Unknown screen holder.')
              return false
            end
            walls = FrameSize.fabric_walls_in_selection
            if walls.empty?
              UI.messagebox('Select a Fabric wall, then place the screen holder.')
              return false
            end
            wall = walls.first
            if spec[:slide]
              Sketchup.active_model.select_tool(SlideTool.new(wall, kind.to_s))
            else
              Sketchup.active_model.select_tool(PostTool.new(wall))
            end
            true
          rescue StandardError => e
            UI.messagebox("Fabric screen holder failed:\n#{e.message}")
            false
          end

          # Posts that are not the far left or far right post.
          def mid_post_centres_mm(width_mm)
            centres = Geometry.post_centres_mm(width_mm)
            return [] if centres.size < 3
            centres[1..-2]
          end

          def nearest_mid_post_mm(x_mm, width_mm)
            mids = mid_post_centres_mm(width_mm)
            return nil if mids.empty?
            mids.min_by { |c| (c - x_mm.to_f).abs }
          end

          def clamp_station(x_mm, width_mm, half_mm)
            MidFeet.clamp_station(x_mm, width_mm, half_mm)
          end

          def from_left_mm(width_mm, x_mm)
            width_mm.to_f - x_mm.to_f
          end

          def x_after_resize(width_mm, from_left, half_mm)
            clamp_station(width_mm.to_f - from_left.to_f, width_mm, half_mm)
          end

          # Drawn height is kept. Wall height is recorded, never applied as a scale.
          def height_scale(_wall_height_mm)
            1.0
          end

          def holder_label?(label)
            text = label.to_s.downcase
            return false if text =~ /floorspace|sree/
            !!(text =~ /media post|media screen|screen holder/)
          end

          def load_holder(model, kind)
            spec = KINDS[kind.to_s]
            return nil unless spec
            @loaded ||= {}
            return @loaded[spec[:skp]] if @loaded[spec[:skp]]
            path = MeshImport.model_path!(spec[:skp])
            root = model.definitions.load(path)
            raise "Could not load #{spec[:skp]}" unless root
            found = find_holder(root.entities, Geom::Transformation.new)
            raise "No screen holder in #{spec[:skp]}" unless found
            @loaded[spec[:skp]] = found
            found
          end

          def find_holder(entities, parent_tr, depth = 0)
            return nil if entities.nil? || depth > 12
            entities.each do |ent|
              next unless SideFeet.group_or_instance?(ent)
              label = SideFeet.foot_label(ent)
              child_tr = parent_tr * ent.transformation
              return [ent.definition, child_tr] if holder_label?(label)
              inner = if ent.respond_to?(:definition) && ent.definition
                        ent.definition.entities
                      elsif ent.respond_to?(:entities)
                        ent.entities
                      end
              found = find_holder(inner, child_tr, depth + 1)
              return found if found
            end
            nil
          end

          def upright_points(defn, src)
            SideFeet.points_of(defn, src)
          end

          def span_mm(points)
            return [0.0, 0.0, 0.0, 0.0] if points.nil? || points.size < 2
            xs = points.map { |p| p[0].to_f }
            ys = points.map { |p| p[1].to_f }
            [xs.min / 1.mm, xs.max / 1.mm, ys.min / 1.mm, ys.max / 1.mm]
          end

          def half_span_mm(points)
            xmin, xmax, = span_mm(points)
            (xmax - xmin) / 2.0
          end

          def centre_x_mm(points)
            xmin, xmax, = span_mm(points)
            (xmin + xmax) / 2.0
          end

          # Front face of the fabric sheet, in wall millimetres.
          def graphic_front_mm
            Constants::HALF_POST_MM + Constants::GRAPHIC_FRONT_CLEARANCE_MM + Constants::GRAPHIC_THICKNESS_MM
          end

          def local_transform(points, kind, x_mm)
            cx = centre_x_mm(points)
            dx = (x_mm.to_f - cx).mm
            dy = 0.0
            if kind.to_s == 'postmount'
              _xmin, _xmax, ymin, = span_mm(points)
              dy = (graphic_front_mm - ymin).mm
            end
            dz = -DRAWING_FLOOR_MM.mm
            Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, dz))
          end

          def world_transform(wall, points, kind, x_mm, src)
            wall.transformation * local_transform(points, kind, x_mm) * src
          end

          def station_mm(wall, world_point, width_mm, half_mm)
            local = world_point.transform(wall.transformation.inverse)
            clamp_station(local.x.to_f / 1.mm, width_mm, half_mm)
          end

          def sync_wall!(wall)
            return if @syncing
            return unless wall && wall.valid?
            @syncing = true
            model = wall.model
            width = Geometry.wall_local_width_mm(wall)
            want = SideFeet.pid_of(wall)
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent.valid?
              next unless Attributes.get(ent, KEY_FLAG).to_s == '1'
              next unless Attributes.get(ent, KEY_WALL).to_s == want
              kind = Attributes.get(ent, KEY_KIND).to_s
              loaded = load_holder(model, kind)
              next unless loaded
              _defn, src = loaded
              points = upright_points(ent.definition, src)
              next if points.size < 2
              if kind == 'postmount'
                x = nearest_mid_post_mm(Attributes.get(ent, KEY_X).to_f, width)
                if x.nil?
                  ent.erase!
                  next
                end
              else
                half = half_span_mm(points)
                from_left = Attributes.get(ent, KEY_FROM_LEFT).to_f
                x = x_after_resize(width, from_left, half)
              end
              ent.transformation = world_transform(wall, points, kind, x, src)
              Attributes.set(ent, KEY_X, x)
              Attributes.set(ent, KEY_HEIGHT, Geometry.wall_height_key(wall))
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] screen holder follow failed: #{e.message}"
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
            puts "[ISOframe][Fabric] screen holder watch failed: #{e.message}"
          end

          def wall_observer_class
            return nil unless defined?(Sketchup::EntityObserver)
            @wall_observer_class ||= Class.new(Sketchup::EntityObserver) do
              def onChangeEntity(entity)
                model = entity.respond_to?(:model) ? entity.model : nil
                if defined?(Constraints) && Constraints.respond_to?(:defer_undoable!) && model
                  wall = entity
                  Constraints.defer_undoable!(model) do
                    ScreenHolders.sync_wall!(wall) if wall.valid?
                  end
                else
                  ScreenHolders.sync_wall!(entity)
                end
              rescue StandardError
                nil
              end
            end
          end

          def commit_holder!(model, wall, inst, kind, x_mm)
            width = Geometry.wall_local_width_mm(wall)
            Attributes.set_many(inst, {
              KEY_FLAG => '1',
              KEY_KIND => kind.to_s,
              KEY_X => x_mm,
              KEY_FROM_LEFT => from_left_mm(width, x_mm),
              KEY_WALL => SideFeet.pid_of(wall),
              KEY_HEIGHT => Geometry.wall_height_key(wall)
            })
            model.selection.clear
            model.selection.add(inst)
            watch_wall!(wall)
          end

          class SlideTool
            def initialize(wall, kind)
              @wall = wall
              @kind = kind.to_s
              @committed = false
              @open = false
            end

            def activate
              @ip = Sketchup::InputPoint.new
              model = @wall.model
              loaded = ScreenHolders.load_holder(model, @kind)
              unless loaded
                UI.messagebox('Could not find that screen holder.')
                @committed = true
                model.select_tool(nil)
                return
              end
              @defn, @src = loaded
              @points = ScreenHolders.upright_points(@defn, @src)
              if @points.size < 2
                UI.messagebox('That screen holder has no geometry to place.')
                @committed = true
                model.select_tool(nil)
                return
              end
              @half = ScreenHolders.half_span_mm(@points)
              @width = Geometry.wall_local_width_mm(@wall)
              @x = ScreenHolders.clamp_station(@width / 2.0, @width, @half)
              model.start_operation('Fabric Screen Holder', true)
              @open = true
              @inst = model.active_entities.add_instance(@defn, transform_at(@x))
              @inst.name = INSTANCE_NAME
              Sketchup.status_text =
                'Slide the screen holder along the wall. Click to place. Esc cancels.'
            rescue StandardError => e
              abort_open!
              @committed = true
              UI.messagebox("Fabric screen holder failed:\n#{e.message}")
              model.select_tool(nil) if model
            end

            def deactivate(view)
              abort_open! unless @committed
              view.invalidate if view
            end

            def resume(view)
              Sketchup.status_text =
                'Slide the screen holder along the wall. Click to place. Esc cancels.'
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
              @x = ScreenHolders.station_mm(@wall, @ip.position, @width, @half)
              @inst.transformation = transform_at(@x)
              view.invalidate
            end

            def onLButtonDown(_flags, x, y, view)
              return unless @inst && @inst.valid?
              if @ip
                @ip.pick(view, x, y)
                if @ip.valid?
                  @x = ScreenHolders.station_mm(@wall, @ip.position, @width, @half)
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
              ScreenHolders.world_transform(@wall, @points, @kind, x_mm, @src)
            end

            def finish!
              return if @committed || !@open
              model = @wall.model
              width = Geometry.wall_local_width_mm(@wall)
              @x = ScreenHolders.clamp_station(@x, width, @half)
              @inst.transformation = transform_at(@x)
              ScreenHolders.commit_holder!(model, @wall, @inst, @kind, @x)
              model.commit_operation
              @open = false
              @committed = true
              Sketchup.status_text = 'Screen holder placed.'
              model.select_tool(nil)
            rescue StandardError => e
              abort_open!
              UI.messagebox("Fabric screen holder failed:\n#{e.message}")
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

          class PostTool
            def initialize(wall)
              @wall = wall
              @committed = false
              @open = false
            end

            def activate
              @ip = Sketchup::InputPoint.new
              model = @wall.model
              @width = Geometry.wall_local_width_mm(@wall)
              @mids = ScreenHolders.mid_post_centres_mm(@width)
              if @mids.empty?
                UI.messagebox('A post mount needs a mid post. It does not go on the far left or far right post.')
                @committed = true
                model.select_tool(nil)
                return
              end
              loaded = ScreenHolders.load_holder(model, 'postmount')
              unless loaded
                UI.messagebox('Could not find the post-mount screen holder.')
                @committed = true
                model.select_tool(nil)
                return
              end
              @defn, @src = loaded
              @points = ScreenHolders.upright_points(@defn, @src)
              if @points.size < 2
                UI.messagebox('That screen holder has no geometry to place.')
                @committed = true
                model.select_tool(nil)
                return
              end
              @x = @mids.first
              model.start_operation('Fabric Screen Holder', true)
              @open = true
              @inst = model.active_entities.add_instance(@defn, transform_at(@x))
              @inst.name = INSTANCE_NAME
              Sketchup.status_text =
                'Move to a mid post. Click to place. Esc cancels.'
            rescue StandardError => e
              abort_open!
              @committed = true
              UI.messagebox("Fabric screen holder failed:\n#{e.message}")
              model.select_tool(nil) if model
            end

            def deactivate(view)
              abort_open! unless @committed
              view.invalidate if view
            end

            def resume(view)
              Sketchup.status_text =
                'Move to a mid post. Click to place. Esc cancels.'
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
              local = @ip.position.transform(@wall.transformation.inverse)
              snapped = ScreenHolders.nearest_mid_post_mm(local.x.to_f / 1.mm, @width)
              return unless snapped
              @x = snapped
              @inst.transformation = transform_at(@x)
              view.invalidate
            end

            def onLButtonDown(_flags, x, y, view)
              return unless @inst && @inst.valid?
              if @ip
                @ip.pick(view, x, y)
                if @ip.valid?
                  local = @ip.position.transform(@wall.transformation.inverse)
                  snapped = ScreenHolders.nearest_mid_post_mm(local.x.to_f / 1.mm, @width)
                  @x = snapped if snapped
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
              ScreenHolders.world_transform(@wall, @points, 'postmount', x_mm, @src)
            end

            def finish!
              return if @committed || !@open
              model = @wall.model
              width = Geometry.wall_local_width_mm(@wall)
              snapped = ScreenHolders.nearest_mid_post_mm(@x, width)
              unless snapped
                abort_open!
                UI.messagebox('A post mount needs a mid post. It does not go on the far left or far right post.')
                return
              end
              @x = snapped
              @inst.transformation = transform_at(@x)
              ScreenHolders.commit_holder!(model, @wall, @inst, 'postmount', @x)
              model.commit_operation
              @open = false
              @committed = true
              Sketchup.status_text = 'Post-mount screen holder placed.'
              model.select_tool(nil)
            rescue StandardError => e
              abort_open!
              UI.messagebox("Fabric screen holder failed:\n#{e.message}")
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
