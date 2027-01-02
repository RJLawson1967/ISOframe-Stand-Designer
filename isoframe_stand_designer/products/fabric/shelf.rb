# frozen_string_literal: true
# Fabric floating shelves. The 600 mm white drawing is Richard's file.
# The other widths and the black shelves are made from that drawing.
# Each shelf is 235 mm deep and 50 mm tall. Two 37 mm beams sit behind
# the fabric, on the 37 mm profile, 200 mm apart. The shelf jumps to the
# bay between two posts, the way a post-mount screen jumps, but it sits
# between the posts rather than on a post.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module Shelf
          module_function

          KEY_FLAG = 'fabric_shelf'
          KEY_WALL = 'fabric_shelf_wall_pid'
          KEY_WIDTH = 'fabric_shelf_width_mm'
          KEY_COLOUR = 'fabric_shelf_colour'
          KEY_HEIGHT = 'fabric_shelf_height_mm'
          KEY_X = 'fabric_shelf_x_mm'
          INSTANCE_NAME = 'ISOframe Fabric Shelf'
          DEFN_VERSION = 'v238'

          DEPTH_MM = 235.0
          THICK_MM = 50.0
          BEAM_GAP_MM = 200.0
          # The shelf stays on the chosen height. Both beams sit 110 mm higher.
          BEAM_LIFT_MM = 110.0
          WIDTHS_MM = [240, 300, 400, 600, 800, 1100].freeze
          COLOURS = {
            'white' => { label: 'White', rgb: [245, 245, 245] }.freeze,
            'black' => { label: 'Black', rgb: [20, 20, 20] }.freeze
          }.freeze
          COLOUR_ORDER = %w[white black].freeze

          def start!
            return false unless License.require_active!
            walls = FrameSize.accessory_hosts_in_selection
            if walls.empty?
              UI.messagebox('Select a Fabric wall, then place the shelf.')
              return false
            end
            choice = ask_shelf!
            return false unless choice
            wall = walls.first
            height = choice[:height_mm]
            wall_h = Geometry.height_mm(Geometry.wall_height_key(wall))
            min_h = BEAM_GAP_MM + Constants::POST_MM - BEAM_LIFT_MM
            max_h = wall_h - BEAM_LIFT_MM
            max_h = wall_h - THICK_MM if wall_h - THICK_MM < max_h
            if height < min_h || height > max_h
              UI.messagebox("Shelf height must leave room for the two beams and stay on the wall.\nUse #{min_h.to_i} mm to #{max_h.to_i} mm.")
              return false
            end
            Sketchup.active_model.select_tool(PlaceTool.new(wall, choice[:width_mm], choice[:colour], height))
            true
          rescue StandardError => e
            UI.messagebox("Fabric shelf failed:\n#{e.message}")
            false
          end

          def ask_shelf!
            widths = WIDTHS_MM.map { |w| "#{w} mm" }.join('|')
            colours = COLOUR_ORDER.map { |key| COLOURS[key][:label] }.join('|')
            input = UI.inputbox(
              ['Width', 'Colour', 'Height mm'],
              ['600 mm', 'White', '1200'],
              [widths, colours, ''],
              'Fabric shelf'
            )
            return nil unless input
            width = input[0].to_s.to_f
            colour = input[1].to_s.downcase
            height = input[2].to_s.to_f
            return nil unless WIDTHS_MM.include?(width.to_i) && COLOURS.key?(colour) && height > 0
            { width_mm: width.to_i, colour: colour, height_mm: height }
          end

          def skp_name(width_mm, colour)
            label = COLOURS[colour.to_s][:label]
            "Fabric Shelf #{label} #{width_mm.to_i} x 235 x 50mm.skp"
          end

          def defn_name(width_mm, colour, beam_mm = nil, beam_shift_mm = 0.0)
            beam = beam_mm.nil? ? width_mm.to_i : beam_mm.to_f.round(1)
            shift = beam_shift_mm.to_f.round(1)
            "ISOframe Fabric Shelf #{colour} #{width_mm.to_i} beam #{beam} shift #{shift} #{DEFN_VERSION}"
          end

          def post_centres_mm(wall, run)
            width = SideFeet.host_width_mm(wall, run)
            if defined?(LeftReturn) && LeftReturn.return_module?(wall)
              LeftReturn.run_post_centres_mm(wall, run)
            else
              Geometry.post_centres_mm(width)
            end
          end

          # Midpoints between neighbouring posts. The shelf sits in the bay,
          # not on a post.
          def bay_centres_mm(wall, run)
            posts = post_centres_mm(wall, run)
            return [] if posts.nil? || posts.size < 2
            posts.each_cons(2).map { |a, b| (a.to_f + b.to_f) * 0.5 }
          end

          def nearest_bay_mm(x_mm, wall, run)
            bays = bay_centres_mm(wall, run)
            return nil if bays.empty?
            bays.min_by { |c| (c - x_mm.to_f).abs }
          end

          # Bay edges sit on the wall ends and on the internal post centres.
          # A 900 mm starter bay is 900 mm. A 1000 mm extension bay is 1000 mm.
          def bay_edges_mm(wall, run)
            posts = post_centres_mm(wall, run)
            return [] if posts.nil? || posts.size < 2
            width = host_width_mm(wall, run)
            edges = [0.0]
            posts[1..-2].each { |centre| edges << centre.to_f }
            edges << width.to_f
            edges
          end

          def host_width_mm(wall, run)
            if defined?(LeftReturn) && LeftReturn.return_module?(wall)
              LeftReturn.run_width_mm(wall, run)
            else
              SideFeet.host_width_mm(wall, run)
            end
          end

          def bay_index_for(wall, run, x_mm)
            bays = bay_centres_mm(wall, run)
            return nil if bays.empty?
            bays.each_index.min_by { |i| (bays[i] - x_mm.to_f).abs }
          end

          def bay_width_mm(wall, run, x_mm)
            edges = bay_edges_mm(wall, run)
            index = bay_index_for(wall, run, x_mm)
            return nil if index.nil? || edges.size < index + 2
            edges[index + 1] - edges[index]
          end

          # Beam length is the bay width minus one 37 mm post, so the beam
          # reaches into the posts on either side of that bay.
          def beam_length_mm(wall, run, x_mm)
            width = bay_width_mm(wall, run, x_mm)
            return nil unless width
            width.to_f - Constants::POST_MM
          end

          def beam_shift_mm(wall, run, x_mm)
            edges = bay_edges_mm(wall, run)
            index = bay_index_for(wall, run, x_mm)
            snap = nearest_bay_mm(x_mm, wall, run)
            return 0.0 if index.nil? || snap.nil? || edges.size < index + 2
            bay_centre = (edges[index] + edges[index + 1]) * 0.5
            bay_centre - snap.to_f
          end

          def definition_for!(model, width_mm, colour, beam_mm, beam_shift_mm = 0.0)
            name = defn_name(width_mm, colour, beam_mm, beam_shift_mm)
            existing = model.definitions[name]
            if existing && existing.valid? && existing.entities.size > 0
              return existing
            end
            path = MeshImport.model_path!(skp_name(width_mm, colour))
            root = model.definitions.load(path)
            raise "Could not load #{skp_name(width_mm, colour)}" unless root
            defn = existing || model.definitions.add(name)
            defn.entities.clear! if defn.entities.size > 0
            shelf = shelf_source(root)
            raise 'That shelf drawing has no Shelf component.' unless shelf
            src, tr = shelf
            defn.entities.add_instance(src, centred_shelf_transform(src, tr))
            paint_shelf!(defn, colour)
            add_beams!(defn, beam_mm, beam_shift_mm)
            Geometry.soften_definition_edges!(defn) if Geometry.respond_to?(:soften_definition_edges!)
            defn
          end

          def shelf_source(root)
            root.entities.to_a.each do |ent|
              next unless ent && ent.valid?
              next unless ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
              label = "#{ent.name} #{ent.definition.name}"
              next if label =~ /floorspace|group1/i
              next unless label =~ /shelf/i
              return [ent.definition, ent.transformation]
            end
            nil
          end

          # Centre the shelf on X, sit its back on the fabric front, and put
          # its underside at Z 0 so the chosen height is the shelf height.
          def centred_shelf_transform(src, tr)
            bb = src.bounds
            corners = (0..7).map { |i| bb.corner(i).transform(tr) }
            xs = corners.map(&:x)
            ys = corners.map(&:y)
            zs = corners.map(&:z)
            cx = (xs.min + xs.max) * 0.5
            back = ys.min
            sole = zs.min
            front = Constants::HALF_POST_MM.mm + Constants::GRAPHIC_FRONT_CLEARANCE_MM.mm + Constants::GRAPHIC_THICKNESS_MM.mm
            Geom::Transformation.translation(Geom::Vector3d.new(-cx, front - back, -sole)) * tr
          end

          def paint_shelf!(defn, colour)
            rgb = COLOURS[colour.to_s][:rgb]
            mat = defn.model.materials["ISOframe Fabric Shelf #{colour}"]
            mat ||= defn.model.materials.add("ISOframe Fabric Shelf #{colour}")
            mat.color = Sketchup::Color.new(*rgb)
            paint_faces!(defn.entities, mat)
          end

          def paint_faces!(entities, mat)
            entities.each do |ent|
              next unless ent && ent.valid?
              if ent.is_a?(Sketchup::Face)
                ent.material = mat
                ent.back_material = mat
              elsif ent.respond_to?(:definition) && ent.definition
                paint_faces!(ent.definition.entities, mat)
              elsif ent.respond_to?(:entities)
                paint_faces!(ent.entities, mat)
              end
            end
          end

          # Two horizontal 37 mm beams behind the fabric, on the post profile,
          # 200 mm apart. Both beams sit 110 mm above the shelf underside.
          # The shelf itself stays on the chosen height.
          def add_beams!(defn, beam_mm, beam_shift_mm = 0.0)
            half_w = beam_mm.to_f.mm / 2.0
            shift = beam_shift_mm.to_f.mm
            half = Constants::HALF_POST_MM.mm
            post = Constants::POST_MM.mm
            colour = Sketchup::Color.new(*Constants::POST_RGB)
            upper_top = BEAM_LIFT_MM.mm
            upper_bot = upper_top - post
            lower_top = upper_top - BEAM_GAP_MM.mm
            lower_bot = lower_top - post
            add_beam_box!(defn.entities, shift - half_w, shift + half_w, -half, half, upper_bot, upper_top, colour, 'Shelf beam upper')
            add_beam_box!(defn.entities, shift - half_w, shift + half_w, -half, half, lower_bot, lower_top, colour, 'Shelf beam lower')
          end

          def add_beam_box!(ents, x0, x1, y0, y1, z0, z1, colour, name)
            group = ents.add_group
            group.name = name
            pts = [
              [x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0],
              [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]
            ].map { |x, y, z| Geom::Point3d.new(x, y, z) }
            faces = [
              [0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1],
              [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]
            ]
            faces.each do |idx|
              face = group.entities.add_face(idx.map { |i| pts[i] })
              next unless face
              face.material = colour
              face.back_material = colour
            end
            group
          end

          def world_transform(wall, run, x_mm, height_mm)
            host = SideFeet.host_transform(wall, run)
            local = Geom::Transformation.translation(
              Geom::Vector3d.new(x_mm.to_f.mm, 0, height_mm.to_f.mm)
            )
            host * local
          end

          def pid_of(ent)
            return '' unless ent
            ent.respond_to?(:persistent_id) ? ent.persistent_id.to_s : ent.entityID.to_s
          rescue StandardError
            ''
          end

          def sync_wall!(wall)
            return if @syncing
            return unless wall && wall.valid?
            @syncing = true
            want = pid_of(wall)
            wall.model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent.valid?
              next unless Attributes.get(ent, KEY_FLAG).to_s == '1'
              next unless Attributes.get(ent, KEY_WALL).to_s == want
              run = defined?(LeftReturn) ? LeftReturn.stored_run(ent) : 'front'
              x = Attributes.get(ent, KEY_X).to_f
              height = Attributes.get(ent, KEY_HEIGHT).to_f
              ent.transformation = world_transform(wall, run, x, height)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] shelf follow failed: #{e.message}"
          ensure
            @syncing = false
          end

          class PlaceTool
            def initialize(wall, width_mm, colour, height_mm)
              @wall = wall
              @width_mm = width_mm
              @colour = colour
              @height_mm = height_mm
              @run = 'front'
              @placed = 0
            end

            def activate
              @ip = Sketchup::InputPoint.new
              @x = Shelf.nearest_bay_mm(Shelf.bay_centres_mm(@wall, @run).first || 0, @wall, @run)
              refresh_definition!
              start_preview!
              update_status
            rescue StandardError => e
              UI.messagebox("Fabric shelf failed:\n#{e.message}")
              @wall.model.select_tool(nil)
            end

            def deactivate(view)
              abort_preview!
              view.invalidate if view
            end

            def onCancel(_reason, view)
              abort_preview!
              @wall.model.select_tool(nil) if @wall && @wall.valid?
              view.invalidate if view
            end

            def onMouseMove(_flags, x, y, view)
              return unless @inst && @inst.valid? && @ip
              @ip.pick(view, x, y)
              return unless @ip.valid?
              snap_to_click!
              view.invalidate
            end

            def onLButtonDown(_flags, x, y, view)
              return unless @inst && @inst.valid?
              if @ip
                @ip.pick(view, x, y)
                snap_to_click! if @ip.valid?
              end
              finish_one!
              view.invalidate if view
            end

            def getExtents
              bb = Geom::BoundingBox.new
              bb.add(@inst.bounds) if @inst && @inst.valid?
              bb
            rescue StandardError
              Geom::BoundingBox.new
            end

            private

            def start_preview!
              model = @wall.model
              model.start_operation('Fabric shelf', true)
              @open = true
              @x = Shelf.nearest_bay_mm(Shelf.bay_centres_mm(@wall, @run).first || 0, @wall, @run)
              @inst = model.active_entities.add_instance(@defn, Shelf.world_transform(@wall, @run, @x, @height_mm))
              @inst.name = Shelf::INSTANCE_NAME
            end

            def snap_to_click!
              @run = MidFeet.host_run_at(@wall, @ip.position)
              local = @ip.position.transform(SideFeet.host_transform(@wall, @run).inverse)
              snapped = Shelf.nearest_bay_mm(local.x.to_f / 1.mm, @wall, @run)
              return unless snapped
              @x = snapped
              refresh_definition!
              @inst.transformation = Shelf.world_transform(@wall, @run, @x, @height_mm) if @inst && @inst.valid?
            end

            def refresh_definition!
              beam = Shelf.beam_length_mm(@wall, @run, @x)
              shift = Shelf.beam_shift_mm(@wall, @run, @x)
              return unless beam && beam > 0
              defn = Shelf.definition_for!(@wall.model, @width_mm, @colour, beam, shift)
              return if @defn && @defn == defn
              @defn = defn
              return unless @inst && @inst.valid?
              @inst.definition = defn if @inst.respond_to?(:definition=)
            end

            def finish_one!
              return unless @open && @inst && @inst.valid?
              model = @wall.model
              Attributes.set_many(@inst, {
                Shelf::KEY_FLAG => '1',
                Shelf::KEY_WALL => pid_of(@wall),
                Shelf::KEY_WIDTH => @width_mm.to_s,
                Shelf::KEY_COLOUR => @colour.to_s,
                Shelf::KEY_HEIGHT => @height_mm.to_s,
                Shelf::KEY_X => @x.to_s,
                'fabric_return_run' => @run.to_s,
                ::ISOframe::StandDesigner::Constants::KEY_RANGE => Fabric::PRODUCT_ID
              })
              model.commit_operation
              @open = false
              @placed += 1
              @inst = nil
              start_preview!
              update_status
            rescue StandardError => e
              abort_preview!
              UI.messagebox("Fabric shelf failed:\n#{e.message}")
            end

            def abort_preview!
              return unless @open
              @wall.model.abort_operation if @wall && @wall.valid?
              @open = false
              @inst = nil
            rescue StandardError
              @open = false
            end

            def update_status
              Sketchup.status_text = 'Move between the posts. Click to place a shelf. Esc finishes.'
            end

            def pid_of(ent)
              return '' unless ent
              ent.respond_to?(:persistent_id) ? ent.persistent_id.to_s : ent.entityID.to_s
            end
          end
        end
      end
    end
  end
end
