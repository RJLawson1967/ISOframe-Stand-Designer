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
          KEY_FOOT = 'fabric_screen_foot'
          KEY_FOOT_WALL = 'fabric_screen_foot_wall_pid'
          KEY_FOOT_X = 'fabric_screen_foot_x_mm'
          KEY_FOOT_SCREEN = 'fabric_screen_foot_screen_pid'
          INSTANCE_NAME = 'ISOframe Fabric Screen Holder'
          FOOT_NAME = 'ISOframe Fabric Screen Foot'

          # The drawings sit on the 10 mm floorspace. The wall's local Z 0 is
          # that same floor, so the holder drops by the floor thickness.
          DRAWING_FLOOR_MM = 10.0
          # The holder drawings are the 2270 mm media post. Midi is that height.
          DRAWING_HEIGHT_MM = 2270.0
          # Single and double already show this screen colour. Post mount and
          # the ceiling screen use the same colour. The frame stays black.
          SCREEN_RGB = [77, 78, 77].freeze
          FRAME_RGB = [20, 19, 19].freeze
          DRAWN_FOOT_RGB = [179, 179, 179].freeze
          SCREEN_MAT = 'ISOframe Media Screen'
          FRAME_MAT = 'ISOframe Media Screen Frame'
          KEY_SCREEN_FACE = 'fabric_screen_face'

          KINDS = {
            'double' => { skp: SKP_DOUBLE, slide: true }.freeze,
            'single' => { skp: SKP_SINGLE, slide: true }.freeze,
            'postmount' => { skp: SKP_POST, slide: false }.freeze
          }.freeze

          def start!(kind)
            return false unless License.require_active!
            watch_screens!(Sketchup.active_model)
            spec = KINDS[kind.to_s]
            unless spec
              UI.messagebox('Unknown screen holder.')
              return false
            end
            walls = FrameSize.accessory_hosts_in_selection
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
          def mid_post_centres_mm(width_mm, wall = nil, run = nil)
            centres = if wall && defined?(LeftReturn) && LeftReturn.return_module?(wall)
                        LeftReturn.run_post_centres_mm(wall, run || 'front')
                      else
                        Geometry.post_centres_mm(width_mm)
                      end
            return [] if centres.size < 3
            centres[1..-2]
          end

          def nearest_mid_post_mm(x_mm, width_mm, wall = nil, run = nil)
            mids = mid_post_centres_mm(width_mm, wall, run)
            return nil if mids.empty?
            mids.min_by { |c| (c - x_mm.to_f).abs }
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
            width_mm.to_f - x_mm.to_f
          end

          def x_after_resize(width_mm, from_left, half_mm)
            clamp_station(width_mm.to_f - from_left.to_f, width_mm, half_mm)
          end

          # Drawn height is kept. Wall height is recorded, never applied as a scale.
          def height_scale(_wall_height_mm)
            1.0
          end

          # How far the mount posts move when the wall leaves the drawn 2270 mm.
          # Midi stays at the drawing. The screen itself is not moved.
          def post_rise_mm(wall_height_mm)
            wall_height_mm.to_f - DRAWING_HEIGHT_MM
          end

          def fit_posts_to_wall!(inst, src, kind, wall)
            return unless inst && inst.valid? && slide_kind?(kind)
            return unless wall && wall.valid? && src
            rise = post_rise_mm(Geometry.height_mm(Geometry.wall_height_key(wall)))
            inst.make_unique if inst.respond_to?(:make_unique)
            stretch_post_tops!(inst.definition, src, rise, kind)
          rescue StandardError => e
            puts "[ISOframe][Fabric] screen post height failed: #{e.message}"
          end

          # Move only the post tops. Screen vertices stay where they were drawn.
          # Upright Z is the drawing's vertical after src, not the raw SKP axis.
          def stretch_post_tops!(defn, src, rise_mm, kind)
            return unless defn && definition_live?(defn) && src
            inv = src.inverse
            verts = holder_vertices(defn)
            return if verts.empty?
            upright = verts.map { |v| [v, v.position.transform(src)] }
            zmax = upright.map { |_, p| p.z.to_f }.max
            tops = upright.select { |_, p| p.z.to_f >= zmax - 1.0.mm }
            return if tops.size < 2
            boxes = post_boxes(tops.map { |_, p| p })
            return if boxes.empty?
            drawn_top = @drawn_top && @drawn_top[kind.to_s]
            return unless drawn_top
            target = drawn_top + rise_mm.to_f.mm
            delta = target - zmax
            return if delta.abs < 0.05.mm
            move_v = []
            move_d = []
            upright.each do |v, p|
              next unless p.z.to_f >= zmax - 1.0.mm
              next unless in_post_box?(p, boxes)
              dest = Geom::Point3d.new(p.x, p.y, p.z + delta)
              move_v << v
              move_d << (dest.transform(inv) - v.position)
            end
            return if move_v.empty?
            defn.entities.transform_by_vectors(move_v, move_d)
          end

          def holder_vertices(defn)
            seen = {}
            out = []
            defn.entities.grep(Sketchup::Edge).each do |edge|
              edge.vertices.each do |v|
                next if seen[v]
                seen[v] = true
                out << v
              end
            end
            out
          rescue StandardError
            []
          end

          def post_boxes(top_points)
            boxes = []
            top_points.each do |p|
              hit = boxes.find { |b| (p.x.to_f - b[:cx]).abs <= 40.0.mm && (p.y.to_f - b[:cy]).abs <= 40.0.mm }
              if hit
                hit[:xs] << p.x.to_f
                hit[:ys] << p.y.to_f
                hit[:cx] = (hit[:xs].min + hit[:xs].max) / 2.0
                hit[:cy] = (hit[:ys].min + hit[:ys].max) / 2.0
              else
                boxes << { xs: [p.x.to_f], ys: [p.y.to_f], cx: p.x.to_f, cy: p.y.to_f }
              end
            end
            boxes
          end

          def in_post_box?(point, boxes)
            boxes.any? do |b|
              point.x.to_f >= b[:xs].min - 1.0.mm && point.x.to_f <= b[:xs].max + 1.0.mm &&
                point.y.to_f >= b[:ys].min - 1.0.mm && point.y.to_f <= b[:ys].max + 1.0.mm
            end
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
            cached = @loaded[spec[:skp]]
            if cached
              defn, = cached
              # Deleting the last holder, or purging unused drawings after a
              # wall is turned, can delete the definition. Do not reuse it.
              if definition_live?(defn)
                paint_post_screen!(defn) if kind.to_s == 'postmount'
                return cached
              end
              @loaded.delete(spec[:skp])
            end
            found = read_holder!(model, spec[:skp], false)
            unless found && definition_live?(found[0])
              found = read_holder!(model, spec[:skp], true)
            end
            raise "No screen holder in #{spec[:skp]}" unless found && definition_live?(found[0])
            @loaded[spec[:skp]] = found
            remember_drawn_top!(kind, found[0], found[1])
            paint_post_screen!(found[0]) if kind.to_s == 'postmount'
            found
          end

          # fresh true loads a new copy so SketchUp cannot hand back a
          # definition that was deleted after the wall was turned.
          def read_holder!(model, filename, fresh)
            path = MeshImport.model_path!(filename)
            path = fresh_holder_copy(path) if fresh
            root = model.definitions.load(fresh ? path : MeshImport.fresh_copy_path(path))
            return nil unless definition_live?(root)
            find_holder(root.entities, Geom::Transformation.new)
          rescue StandardError => e
            puts "[ISOframe][Fabric] screen holder load failed: #{e.message}"
            nil
          end

          def fresh_holder_copy(path)
            require 'fileutils'
            require 'tmpdir'
            dir = File.join(Dir.tmpdir, 'isoframe-skp', 'holders')
            FileUtils.mkdir_p(dir)
            dest = File.join(dir, "#{File.basename(path, '.skp')}-#{Time.now.to_i}-#{rand(100000)}.skp")
            FileUtils.cp(path, dest)
            dest
          end

          def remember_drawn_top!(kind, defn, src)
            return unless slide_kind?(kind) && defn && src
            pts = upright_points(defn, src)
            return if pts.size < 2
            @drawn_top ||= {}
            @drawn_top[kind.to_s] = pts.map { |p| p[2].to_f }.max
          end

          def definition_live?(defn)
            return false unless defn
            return true unless defn.respond_to?(:valid?)
            defn.valid?
          rescue StandardError
            false
          end

          def find_holder(entities, parent_tr, depth = 0)
            return nil if entities.nil? || depth > 12
            entities.each do |ent|
              next unless SideFeet.group_or_instance?(ent)
              next unless definition_live?(ent.definition)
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

          def slide_kind?(kind)
            kind.to_s == 'double' || kind.to_s == 'single'
          end

          # 180° about the upright holder's own centre. Double and single
          # were facing the wrong way. Post mount is not turned.
          def spun_points(points)
            return points if points.nil? || points.size < 2
            xs = points.map { |p| p[0].to_f }
            ys = points.map { |p| p[1].to_f }
            cx = (xs.min + xs.max) / 2.0
            cy = (ys.min + ys.max) / 2.0
            points.map { |p| [(2.0 * cx) - p[0].to_f, (2.0 * cy) - p[1].to_f, p[2].to_f] }
          end

          def spin_transform(points)
            xs = points.map { |p| p[0].to_f }
            ys = points.map { |p| p[1].to_f }
            cx = (xs.min + xs.max) / 2.0
            cy = (ys.min + ys.max) / 2.0
            Geom::Transformation.rotation(
              Geom::Point3d.new(cx, cy, 0),
              Geom::Vector3d.new(0, 0, 1),
              Math::PI
            )
          end

          # The 37 mm post is the highest part of the holder. Its Y centre
          # is the plane that must match the wall posts.
          def post_centre_y_mm(points)
            return 0.0 if points.nil? || points.size < 2
            zmax = points.map { |p| p[2].to_f }.max
            tol = 1.0.mm
            top = points.select { |p| p[2].to_f >= zmax - tol }
            top = points if top.size < 2
            ys = top.map { |p| p[1].to_f }
            ((ys.min + ys.max) / 2.0) / 1.mm
          end

          def local_transform(points, kind, x_mm)
            posed = slide_kind?(kind) ? spun_points(points) : points
            cx = centre_x_mm(posed)
            dx = (x_mm.to_f - cx).mm
            dy = 0.0
            if kind.to_s == 'postmount'
              _xmin, _xmax, ymin, = span_mm(posed)
              dy = (graphic_front_mm - ymin).mm
            elsif slide_kind?(kind)
              # After the turn the post is still forward of the wall.
              # Move it back until it shares the wall-post plane, Y = 0.
              dy = (0.0 - post_centre_y_mm(posed)).mm
            end
            dz = -DRAWING_FLOOR_MM.mm
            shift = Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, dz))
            return shift unless slide_kind?(kind)
            shift * spin_transform(points)
          end

          def world_transform(wall, points, kind, x_mm, src, run = nil)
            # The wall may face any way in plan. The screen uses that same turn.
            host_transform(wall, run) * local_transform(points, kind, x_mm) * src
          end

          # Load again if the cached drawing was deleted, then place it on
          # the wall's current orientation.
          def add_holder_instance!(model, wall, kind, x_mm, run = nil)
            loaded = load_holder(model, kind)
            raise 'Could not find that screen holder.' unless loaded
            defn, src = loaded
            points = upright_points(defn, src)
            raise 'That screen holder has no geometry to place.' if points.size < 2
            tr = world_transform(wall, points, kind, x_mm, src, run)
            begin
              model.active_entities.add_instance(defn, tr)
            rescue StandardError
              @loaded.delete(KINDS[kind.to_s][:skp]) if @loaded && KINDS[kind.to_s]
              loaded = load_holder(model, kind)
              raise 'Could not find that screen holder.' unless loaded
              defn, src = loaded
              points = upright_points(defn, src)
              tr = world_transform(wall, points, kind, x_mm, src, run)
              model.active_entities.add_instance(defn, tr)
            end
          end

          def station_mm(wall, world_point, width_mm, half_mm, run = nil)
            local = world_point.transform(host_transform(wall, run).inverse)
            clamp_station(local.x.to_f / 1.mm, width_mm, half_mm)
          end

          def sync_wall!(wall)
            return if @syncing
            return unless wall && wall.valid?
            @syncing = true
            model = wall.model
            watch_model!(model)
            watch_screens!(model)
            sweep_orphan_feet!(model)
            want = SideFeet.pid_of(wall)
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent.valid?
              next unless Attributes.get(ent, KEY_FLAG).to_s == '1'
              next unless Attributes.get(ent, KEY_WALL).to_s == want
              watch_screen!(ent)
              kind = Attributes.get(ent, KEY_KIND).to_s
              run = defined?(LeftReturn) ? LeftReturn.stored_run(ent) : 'front'
              width = host_width_mm(wall, run)
              loaded = load_holder(model, kind)
              next unless loaded
              _defn, src = loaded
              points = upright_points(ent.definition, src)
              next if points.size < 2
              if kind == 'postmount'
                x = nearest_mid_post_mm(Attributes.get(ent, KEY_X).to_f, width, wall, run)
                if x.nil?
                  erase_post_foot!(model, ent)
                  ent.erase!
                  next
                end
              else
                half = half_span_mm(points)
                from_left = Attributes.get(ent, KEY_FROM_LEFT).to_f
                x = x_after_resize(width, from_left, half)
              end
              ent.transformation = world_transform(wall, points, kind, x, src, run)
              Attributes.set(ent, KEY_X, x)
              Attributes.set(ent, KEY_HEIGHT, Geometry.wall_height_key(wall))
              fit_posts_to_wall!(ent, src, kind, wall)
              if kind == 'postmount'
                sync_post_foot!(model, wall, ent, x, run)
              else
                prepare_slide_holder!(ent)
                sync_slide_feet!(model, wall, ent, run)
              end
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

          def commit_holder!(model, wall, inst, kind, x_mm, run = nil)
            run = run.to_s.empty? ? 'front' : run.to_s
            width = host_width_mm(wall, run)
            Attributes.set_many(inst, {
              KEY_FLAG => '1',
              KEY_KIND => kind.to_s,
              KEY_X => x_mm,
              KEY_FROM_LEFT => from_left_mm(width, x_mm),
              KEY_WALL => SideFeet.pid_of(wall),
              KEY_HEIGHT => Geometry.wall_height_key(wall),
              'fabric_return_run' => run
            })
            model.selection.clear
            model.selection.add(inst)
            watch_wall!(wall)
            watch_screen!(inst)
            watch_model!(model)
          end

          def foot_on_wall?(ent, wall)
            return false unless ent && ent.valid?
            return false unless Attributes.get(ent, KEY_FOOT).to_s == '1'
            Attributes.get(ent, KEY_FOOT_WALL).to_s == SideFeet.pid_of(wall)
          end

          def find_post_foot(model, screen)
            find_screen_feet(model, screen).first
          end

          def find_screen_feet(model, screen)
            want = SideFeet.pid_of(screen)
            return [] if want.empty? || model.nil?
            model.active_entities.grep(Sketchup::ComponentInstance).select do |ent|
              ent.valid? && Attributes.get(ent, KEY_FOOT).to_s == '1' &&
                Attributes.get(ent, KEY_FOOT_SCREEN).to_s == want
            end.sort_by { |ent| Attributes.get(ent, KEY_FOOT_X).to_f }
          rescue StandardError
            []
          end

          def link_post_foot!(foot, screen)
            return unless foot && foot.valid? && screen && screen.valid?
            Attributes.set(foot, KEY_FOOT_SCREEN, SideFeet.pid_of(screen))
          end

          def erase_post_foot!(model, screen)
            find_screen_feet(model, screen).each do |foot|
              foot.erase! if foot && foot.valid?
            end
          rescue StandardError
            nil
          end

          # Deleting the screen also deletes the mid single supports that
          # belong to it. The screen pid is stored before the erase, because
          # the screen itself may already be gone when this runs.
          def erase_feet_for_pid!(model, pid)
            return if model.nil? || pid.to_s.empty?
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent && ent.valid?
              next unless Attributes.get(ent, KEY_FOOT).to_s == '1'
              next unless Attributes.get(ent, KEY_FOOT_SCREEN).to_s == pid.to_s
              ent.erase! if ent.valid?
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] screen foot delete failed: #{e.message}"
          end

          def watch_screen!(screen)
            return unless screen && screen.valid?
            obs_class = screen_observer_class
            return unless obs_class
            @watched_screens ||= {}
            pid = SideFeet.pid_of(screen)
            return if pid.empty? || @watched_screens[pid]
            screen.add_observer(obs_class.new(pid))
            @watched_screens[pid] = true
          rescue StandardError => e
            puts "[ISOframe][Fabric] screen watch failed: #{e.message}"
          end

          def watch_model!(model)
            return unless model && defined?(Sketchup::EntitiesObserver)
            @watched_models ||= {}
            key = model.object_id
            return if @watched_models[key]
            model.active_entities.add_observer(model_observer_class.new)
            @watched_models[key] = true
          rescue StandardError => e
            puts "[ISOframe][Fabric] screen model watch failed: #{e.message}"
          end

          def model_observer_class
            @model_observer_class ||= Class.new(Sketchup::EntitiesObserver) do
              def onElementRemoved(entities, _entity_id)
                model = entities.respond_to?(:model) ? entities.model : nil
                ScreenHolders.sweep_orphan_feet!(model) if model
              rescue StandardError
                nil
              end
            end
          end

          # A screen that has been deleted leaves its supports behind unless
          # those supports are removed with it.
          def sweep_orphan_feet!(model)
            return unless model
            return if @sweeping
            @sweeping = true
            live = {}
            feet = []
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent && ent.valid?
              if Attributes.get(ent, KEY_FLAG).to_s == '1'
                live[SideFeet.pid_of(ent)] = true
              elsif Attributes.get(ent, KEY_FOOT).to_s == '1'
                feet << ent
              end
            end
            feet.each do |foot|
              pid = Attributes.get(foot, KEY_FOOT_SCREEN).to_s
              next if pid.empty? || live[pid]
              foot.erase! if foot.valid?
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] orphan screen foot failed: #{e.message}"
          ensure
            @sweeping = false
          end

          def screen_observer_class
            return nil unless defined?(Sketchup::EntityObserver)
            @screen_observer_class ||= Class.new(Sketchup::EntityObserver) do
              def initialize(pid)
                @pid = pid.to_s
              end

              def onEraseEntity(entity)
                model = entity.respond_to?(:model) ? entity.model : nil
                ScreenHolders.erase_feet_for_pid!(model, @pid) if model
              rescue StandardError
                nil
              end

              # A moved single or double screen takes its base supports with it.
              def onChangeEntity(entity)
                ScreenHolders.follow_moved_screen!(entity)
              rescue StandardError
                nil
              end
            end
          end

          def watch_screens!(model)
            return unless model && model.respond_to?(:active_entities)
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent.valid? && Attributes.get(ent, KEY_FLAG).to_s == '1'
              watch_screen!(ent)
            end
          rescue StandardError
            nil
          end

          # The screen has moved. Put each base support back under its post.
          def follow_moved_screen!(screen)
            return if @syncing || @following
            return unless screen && screen.valid?
            return unless Attributes.get(screen, KEY_FLAG).to_s == '1'
            kind = Attributes.get(screen, KEY_KIND).to_s
            return unless kind == 'single' || kind == 'double' || kind == 'postmount'
            wall = wall_of_screen(screen)
            return unless wall && wall.valid?
            @following = true
            run = defined?(LeftReturn) ? LeftReturn.stored_run(screen) : 'front'
            run = 'front' if run.to_s.empty?
            stations = slide_post_stations_mm(screen, wall, run)
            return if stations.empty?
            if kind == 'postmount'
              sync_post_foot!(screen.model, wall, screen, stations.first, run)
            else
              sync_slide_feet!(screen.model, wall, screen, run)
            end
            x = stations.sum / stations.size.to_f
            width = host_width_mm(wall, run)
            Attributes.set(screen, KEY_X, x)
            Attributes.set(screen, KEY_FROM_LEFT, from_left_mm(width, x))
          rescue StandardError => e
            puts "[ISOframe][Fabric] screen support follow failed: #{e.message}"
          ensure
            @following = false
          end

          def wall_of_screen(screen)
            want = Attributes.get(screen, KEY_WALL).to_s
            return nil if want.empty? || screen.nil? || screen.model.nil?
            screen.model.active_entities.grep(Sketchup::ComponentInstance).find do |ent|
              ent.valid? && SideFeet.pid_of(ent) == want
            end
          rescue StandardError
            nil
          end

          def pose_post_foot!(foot, wall, x_mm, run = nil)
            loaded = MidFeet.load_foot(wall.model, 'single')
            return unless loaded && foot && foot.valid?
            _defn, src = loaded
            points = SideFeet.points_of(foot.definition, src)
            return if points.size < 2
            run = run.to_s.empty? ? 'front' : run.to_s
            local = SideFeet.slot_transform(points, :single, x_mm)
            foot.transformation = host_transform(wall, run) * local * src
            Attributes.set(foot, KEY_FOOT_X, x_mm)
            width = host_width_mm(wall, run)
            Attributes.set(foot, MidFeet::KEY_X, x_mm)
            Attributes.set(foot, MidFeet::KEY_FROM_LEFT, MidFeet.from_left_mm(width, x_mm))
            Attributes.set(foot, 'fabric_return_run', run)
          end

          # Single-sided mid foot under the post-mount screen. Same drawing
          # and the same slot as Mid Single. Wall height does not change it.
          def add_post_foot!(model, wall, x_mm, run = nil)
            loaded = MidFeet.load_foot(model, 'single')
            raise 'Could not find the single-sided foot.' unless loaded
            defn, src = loaded
            points = SideFeet.points_of(defn, src)
            raise 'The single-sided foot has no geometry to place.' if points.size < 2
            run = run.to_s.empty? ? 'front' : run.to_s
            SideFeet.soften_placed!(defn)
            SideFeet.paint_support!(defn)
            local = SideFeet.slot_transform(points, :single, x_mm)
            foot = model.active_entities.add_instance(defn, host_transform(wall, run) * local * src)
            foot.name = FOOT_NAME
            mat = SideFeet.support_material(model)
            foot.material = mat if mat
            width = host_width_mm(wall, run)
            Attributes.set_many(foot, {
              MidFeet::KEY_FLAG => '1',
              MidFeet::KEY_KIND => 'single',
              MidFeet::KEY_X => x_mm,
              MidFeet::KEY_FROM_LEFT => MidFeet.from_left_mm(width, x_mm),
              MidFeet::KEY_WALL => SideFeet.pid_of(wall),
              KEY_FOOT => '1',
              KEY_FOOT_WALL => SideFeet.pid_of(wall),
              KEY_FOOT_X => x_mm,
              'fabric_return_run' => run
            })
            foot
          end

          def sync_post_foot!(model, wall, screen, x_mm, run = nil)
            foot = find_post_foot(model, screen)
            if foot && foot.valid?
              pose_post_foot!(foot, wall, x_mm, run)
            else
              foot = add_post_foot!(model, wall, x_mm, run)
            end
            link_post_foot!(foot, screen)
          end

          # Single and double drawings include their own feet. Those feet are
          # removed from this placed copy, and a mid single support is put
          # under each screen post. The cached drawing stays as exported.
          def prepare_slide_holder!(inst)
            return unless inst && inst.valid?
            inst.make_unique if inst.respond_to?(:make_unique)
            strip_drawn_feet!(inst.definition)
          rescue StandardError => e
            puts "[ISOframe][Fabric] screen foot replace failed: #{e.message}"
          end

          def strip_drawn_feet!(defn)
            return unless defn && definition_live?(defn)
            faces = defn.entities.grep(Sketchup::Face).select { |face| drawn_foot_face?(face) }
            return if faces.empty?
            edges = faces.flat_map { |face| face.respond_to?(:edges) ? face.edges.to_a : [] }.uniq
            faces.each { |face| face.erase! if face.valid? }
            edges.each do |edge|
              next unless edge && edge.valid?
              edge.erase! if edge.respond_to?(:faces) && edge.faces.empty?
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] drawn screen foot failed: #{e.message}"
          end

          def drawn_foot_face?(face)
            rgb = material_rgb(face.material) || material_rgb(face.back_material)
            return false unless rgb
            rgb.zip(DRAWN_FOOT_RGB).all? { |a, b| (a - b).abs <= 2 }
          rescue StandardError
            false
          end

          def slide_post_stations_mm(inst, wall, run)
            return [] unless inst && inst.valid? && inst.definition
            tr = inst.transformation
            pts = []
            inst.definition.entities.grep(Sketchup::Face).each do |face|
              face.vertices.each { |vertex| pts << vertex.position.transform(tr) }
            end
            return [] if pts.size < 2
            zmax = pts.map { |p| p.z.to_f }.max
            tops = pts.select { |p| p.z.to_f >= zmax - 1.0.mm }
            boxes = post_boxes(tops)
            boxes.map do |box|
              world = Geom::Point3d.new(box[:cx], box[:cy], zmax)
              local = world.transform(host_transform(wall, run).inverse)
              local.x.to_f / 1.mm
            end.sort
          rescue StandardError
            []
          end

          # Only a screen foot that sits on the fabric external corner
          # post is refused. Feet elsewhere on that wall stay allowed.
          def foot_on_fabric_external?(wall, screen, run = nil)
            return false unless wall && wall.valid? && screen && screen.valid?
            return false if defined?(LeftReturn) && LeftReturn.return_module?(wall)
            width = host_width_mm(wall, run)
            slide_post_stations_mm(screen, wall, run).any? do |x_mm|
              %i[left right].any? do |side|
                SideFeet.fabric_external_corner?(wall, side) &&
                  MidFeet.at_junction?(x_mm, width, side)
              end
            end
          rescue StandardError
            false
          end

          def sync_slide_feet!(model, wall, screen, run = nil)
            return unless model && wall && screen && screen.valid?
            stations = slide_post_stations_mm(screen, wall, run)
            return if stations.empty?
            feet = find_screen_feet(model, screen)
            stations.each_with_index do |x_mm, i|
              foot = feet[i]
              if foot && foot.valid?
                pose_post_foot!(foot, wall, x_mm, run)
              else
                foot = add_post_foot!(model, wall, x_mm, run)
                feet[i] = foot
              end
              link_post_foot!(foot, screen)
            end
            feet.drop(stations.size).each { |foot| foot.erase! if foot && foot.valid? }
          rescue StandardError => e
            puts "[ISOframe][Fabric] screen mid foot failed: #{e.message}"
          end

          def material_rgb(mat)
            return nil unless mat
            colour = mat.respond_to?(:color) ? mat.color : mat
            return nil unless colour && colour.respond_to?(:red)
            [colour.red.to_i, colour.green.to_i, colour.blue.to_i]
          rescue StandardError
            nil
          end

          def named_material(model, name, rgb)
            return nil unless model && model.respond_to?(:materials)
            mat = model.materials[name]
            mat = model.materials.add(name) unless mat
            mat.color = Sketchup::Color.new(*rgb)
            mat.alpha = 1.0 if mat.respond_to?(:alpha=)
            mat
          rescue StandardError
            nil
          end

          def paint_face!(face, mat)
            return unless face && mat
            face.material = mat
            face.back_material = mat if face.respond_to?(:back_material=)
          end

          # Post mount faces the aisle with the back of the drawing. Single
          # and double face the aisle with the grey screen and the black frame.
          # Paint that outward screen 77, 78, 77 and leave the frame black.
          # Placement and size stay as they are.
          def paint_post_screen!(defn)
            return unless defn && definition_live?(defn)
            model = defn.respond_to?(:model) ? defn.model : nil
            screen_mat = named_material(model, SCREEN_MAT, SCREEN_RGB)
            frame_mat = named_material(model, FRAME_MAT, FRAME_RGB)
            return unless screen_mat && frame_mat
            faces = defn.entities.grep(Sketchup::Face)
            screen_face = faces.find { |face| screen_panel_face?(face) }
            faces.each do |face|
              if screen_panel_face?(face) || Attributes.get(face, KEY_SCREEN_FACE).to_s == '1'
                paint_face!(face, screen_mat)
              elsif frame_face?(face)
                paint_face!(face, frame_mat)
              end
            end
            add_outward_screen!(defn, screen_face, screen_mat) if screen_face
          rescue StandardError => e
            puts "[ISOframe][Fabric] screen colour failed: #{e.message}"
          end

          def screen_panel_face?(face)
            name = face.material.respond_to?(:name) ? face.material.name.to_s : ''
            return true if name == 'Material2' || name == SCREEN_MAT
            rgb = material_rgb(face.material)
            rgb && rgb.zip(SCREEN_RGB).all? { |a, b| (a - b).abs <= 1 }
          rescue StandardError
            false
          end

          def frame_face?(face)
            name = face.material.respond_to?(:name) ? face.material.name.to_s : ''
            return true if name == 'Material1' || name == FRAME_MAT
            rgb = material_rgb(face.material)
            rgb && rgb.zip(FRAME_RGB).all? { |a, b| (a - b).abs <= 2 }
          rescue StandardError
            false
          end

          def add_outward_screen!(defn, screen_face, screen_mat)
            return if defn.entities.grep(Sketchup::Face).any? { |face| Attributes.get(face, KEY_SCREEN_FACE).to_s == '1' }
            return unless screen_face && screen_face.respond_to?(:vertices)
            normal = screen_face.normal
            return unless normal
            backs = defn.entities.grep(Sketchup::Face).select do |face|
              next false if face == screen_face
              next false unless frame_face?(face)
              face.normal && face.normal.dot(normal) < -0.9
            end
            back = backs.max_by { |face| face.vertices.size }
            return unless back
            shift = normal.reverse
            origin = back.vertices.first.position
            pts = screen_face.vertices.map do |vertex|
              pos = vertex.position
              # Drop the screen outline onto the back face, then step 0.2 mm out.
              along = (origin - pos).dot(normal)
              pos.offset(normal, along).offset(shift, 0.2.mm)
            end
            return if pts.size < 3
            face = defn.entities.add_face(pts)
            return unless face
            paint_face!(face, screen_mat)
            Attributes.set(face, KEY_SCREEN_FACE, '1')
            face.edges.each { |edge| edge.soft = true if edge.respond_to?(:soft=) } if face.respond_to?(:edges)
          rescue StandardError => e
            puts "[ISOframe][Fabric] outward screen failed: #{e.message}"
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
              begin
                @points = ScreenHolders.upright_points(@defn, @src)
              rescue StandardError
                @loaded_retry = ScreenHolders.load_holder(model, @kind)
                raise unless @loaded_retry
                @defn, @src = @loaded_retry
                @points = ScreenHolders.upright_points(@defn, @src)
              end
              if @points.size < 2
                UI.messagebox('That screen holder has no geometry to place.')
                @committed = true
                model.select_tool(nil)
                return
              end
              @half = ScreenHolders.half_span_mm(@points)
              @run = 'front'
              @width = ScreenHolders.host_width_mm(@wall, @run)
              @x = ScreenHolders.clamp_station(@width / 2.0, @width, @half)
              model.start_operation('Fabric Screen Holder', true)
              @open = true
              @inst = ScreenHolders.add_holder_instance!(model, @wall, @kind, @x, @run)
              @inst.name = INSTANCE_NAME
              ScreenHolders.prepare_slide_holder!(@inst)
              ScreenHolders.sync_slide_feet!(model, @wall, @inst, @run)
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
              @run = ScreenHolders.host_run_at(@wall, @ip.position)
              @width = ScreenHolders.host_width_mm(@wall, @run)
              @x = ScreenHolders.station_mm(@wall, @ip.position, @width, @half, @run)
              @inst.transformation = transform_at(@x)
              ScreenHolders.sync_slide_feet!(@wall.model, @wall, @inst, @run)
              view.invalidate
            end

            def onLButtonDown(_flags, x, y, view)
              return unless @inst && @inst.valid?
              if @ip
                @ip.pick(view, x, y)
                if @ip.valid?
                  @run = ScreenHolders.host_run_at(@wall, @ip.position)
                  @width = ScreenHolders.host_width_mm(@wall, @run)
                  @x = ScreenHolders.station_mm(@wall, @ip.position, @width, @half, @run)
                end
              end
              ScreenHolders.sync_slide_feet!(@wall.model, @wall, @inst, @run)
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
              ScreenHolders.world_transform(@wall, @points, @kind, x_mm, @src, @run)
            end

            def finish!
              return if @committed || !@open
              model = @wall.model
              width = ScreenHolders.host_width_mm(@wall, @run)
              @x = ScreenHolders.clamp_station(@x, width, @half)
              @inst.transformation = transform_at(@x)
              ScreenHolders.fit_posts_to_wall!(@inst, @src, @kind, @wall)
              if ScreenHolders.foot_on_fabric_external?(@wall, @inst, @run)
                abort_open!
                UI.messagebox(SideFeet::FABRIC_EXTERNAL_MSG)
                model.select_tool(nil)
                return
              end
              ScreenHolders.sync_slide_feet!(model, @wall, @inst, @run)
              ScreenHolders.commit_holder!(model, @wall, @inst, @kind, @x, @run)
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
              @run = 'front'
              @width = ScreenHolders.host_width_mm(@wall, @run)
              @mids = ScreenHolders.mid_post_centres_mm(@width, @wall, @run)
              if @mids.empty? && !(defined?(LeftReturn) && LeftReturn.return_module?(@wall))
                UI.messagebox('A post mount needs a mid post. It does not go on the far left or far right post.')
                @committed = true
                model.select_tool(nil)
                return
              end
              if @mids.empty?
                # A return can have a mid post on another run. Start on the front
                # and snap when the pointer reaches a run that has one.
                @mids = []
              end
              loaded = ScreenHolders.load_holder(model, 'postmount')
              unless loaded
                UI.messagebox('Could not find the post-mount screen holder.')
                @committed = true
                model.select_tool(nil)
                return
              end
              @defn, @src = loaded
              begin
                @points = ScreenHolders.upright_points(@defn, @src)
              rescue StandardError
                retried = ScreenHolders.load_holder(model, 'postmount')
                raise unless retried
                @defn, @src = retried
                @points = ScreenHolders.upright_points(@defn, @src)
              end
              if @points.size < 2
                UI.messagebox('That screen holder has no geometry to place.')
                @committed = true
                model.select_tool(nil)
                return
              end
              @x = @mids.first || (@width / 2.0)
              model.start_operation('Fabric Screen Holder', true)
              @open = true
              @inst = ScreenHolders.add_holder_instance!(model, @wall, 'postmount', @x, @run)
              @inst.name = INSTANCE_NAME
              @foot = ScreenHolders.add_post_foot!(model, @wall, @x, @run)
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
              @run = ScreenHolders.host_run_at(@wall, @ip.position)
              @width = ScreenHolders.host_width_mm(@wall, @run)
              local = @ip.position.transform(ScreenHolders.host_transform(@wall, @run).inverse)
              snapped = ScreenHolders.nearest_mid_post_mm(local.x.to_f / 1.mm, @width, @wall, @run)
              return unless snapped
              @x = snapped
              @inst.transformation = transform_at(@x)
              ScreenHolders.pose_post_foot!(@foot, @wall, @x, @run) if @foot && @foot.valid?
              view.invalidate
            end

            def onLButtonDown(_flags, x, y, view)
              return unless @inst && @inst.valid?
              if @ip
                @ip.pick(view, x, y)
                if @ip.valid?
                  @run = ScreenHolders.host_run_at(@wall, @ip.position)
                  @width = ScreenHolders.host_width_mm(@wall, @run)
                  local = @ip.position.transform(ScreenHolders.host_transform(@wall, @run).inverse)
                  snapped = ScreenHolders.nearest_mid_post_mm(local.x.to_f / 1.mm, @width, @wall, @run)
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
              ScreenHolders.world_transform(@wall, @points, 'postmount', x_mm, @src, @run)
            end

            def finish!
              return if @committed || !@open
              model = @wall.model
              width = ScreenHolders.host_width_mm(@wall, @run)
              snapped = ScreenHolders.nearest_mid_post_mm(@x, width, @wall, @run)
              unless snapped
                abort_open!
                UI.messagebox('A post mount needs a mid post. It does not go on the far left or far right post.')
                return
              end
              @x = snapped
              @inst.transformation = transform_at(@x)
              ScreenHolders.pose_post_foot!(@foot, @wall, @x, @run) if @foot && @foot.valid?
              ScreenHolders.commit_holder!(model, @wall, @inst, 'postmount', @x, @run)
              ScreenHolders.link_post_foot!(@foot, @inst)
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
