# frozen_string_literal: true
# Left-hand return panel (v0.1.208). One L-shaped fabric module.
# Starting size: front 900 mm, left return 400 mm. Height is a standard
# fabric height. Either width can be any length he types. The 250 / 500 /
# 750 / 1000 mm choices add that much, the same way a starter grows.
# The two outside fabric sheets meet close to the corner.
# Right-hand return and both-sides return are not in this build.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module LeftReturn
          module_function

          C = Products::Fabric::Constants

          FRONT_START_MM = 900.0
          RETURN_START_MM = 400.0
          EXT_CHOICES_MM = [250.0, 500.0, 750.0, 1000.0].freeze
          MIN_WIDTH_MM = 50.0
          SPECIAL = 'Special'
          KEY_FLAG = 'fabric_left_return'
          KEY_RETURN_MM = 'fabric_return_width_mm'
          TYPE = 'fabric_left_return'
          INSTANCE_NAME = 'ISOframe Left-hand Return'
          GROUP_GRAPHIC_RETURN = 'FabricGraphicReturn'
          DEFN_PREFIX = 'ISOframe Left Return v208'

          def left_return?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            Attributes.get(ent, KEY_FLAG).to_s == '1'
          rescue StandardError
            false
          end

          def width_allowed?(width_mm)
            width_mm.to_f >= MIN_WIDTH_MM
          end

          def parse_width(raw)
            text = raw.to_s.strip.tr(',', '.')
            return nil if text.empty?
            match = text.match(/\A(-?\d+(?:\.\d+)?)/)
            return nil unless match
            Float(match[1])
          rescue StandardError
            nil
          end

          def front_width_mm(inst)
            Attributes.get(
              inst,
              ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM,
              FRONT_START_MM
            ).to_f
          end

          def return_width_mm(inst)
            Attributes.get(inst, KEY_RETURN_MM, RETURN_START_MM).to_f
          end

          def height_key(inst)
            Geometry.wall_height_key(inst)
          end

          def definition_name(front_mm, return_mm, height_key)
            "#{DEFN_PREFIX} #{height_key} f#{label_mm(front_mm)} r#{label_mm(return_mm)}"
          end

          def label_mm(width_mm)
            w = width_mm.to_f
            ((w - w.round).abs < 0.05) ? w.round.to_s : format('%.1f', w)
          end

          # End posts, a starter-style first bay, then packed extensions.
          # A typed leftover stays as its own last bay.
          def post_centres_mm(width_mm, first_bay_mm)
            width = width_mm.to_f
            half = C::HALF_POST_MM
            return [half, width - half] if width <= first_bay_mm + 0.5

            segs = [first_bay_mm.to_f]
            rem = width - first_bay_mm.to_f
            C::EXTENSION_WIDTHS_MM.each do |piece|
              while rem + 0.05 >= piece
                segs << piece
                rem -= piece
              end
            end
            segs << rem if rem > 1.0

            edges = [width]
            segs.each { |s| edges << (edges.last - s.to_f) }
            centres = []
            edges.each_with_index do |e, i|
              if i.zero?
                centres << (width - half)
              elsif i == edges.size - 1
                centres << half
              else
                centres << e
              end
            end
            centres.sort
          end

          def definition_for!(model, front_mm, return_mm, height_key)
            front = front_mm.to_f
            ret = return_mm.to_f
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            name = definition_name(front, ret, hkey)
            defn = model.definitions[name]
            defn = model.definitions.add(name) if defn.nil? || defn.image?
            rebuild!(defn, front, ret, hkey)
            defn
          end

          def rebuild!(defn, front_mm, return_mm, height_key)
            defn.entities.clear! if defn.entities.size > 0
            front = front_mm.to_f
            ret = return_mm.to_f
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            build_l!(defn, front, ret, hkey)
            want = definition_name(front, ret, hkey)
            defn.name = want if defn.name.to_s != want
            soften!(defn)
            defn
          end

          def soften!(defn)
            geom = ::ISOframe::StandDesigner::Geometry
            geom.soften_placed!(defn) if geom.respond_to?(:soften_placed!)
          rescue StandardError
            nil
          end

          def graphic_inner_mm
            C::HALF_POST_MM + C::GRAPHIC_FRONT_CLEARANCE_MM
          end

          def graphic_outer_mm
            graphic_inner_mm + C::GRAPHIC_THICKNESS_MM
          end

          # Return outer-to-outer is the typed return width, the same way a
          # fabric wall width is outer-to-outer. The near outer face is the
          # aisle face of the shared corner post.
          def return_far_outer_y_mm(return_mm)
            C::HALF_POST_MM - return_mm.to_f
          end

          def build_l!(defn, front, ret, hkey)
            sole = C::GRAPHIC_Z_BOT_MM
            tip = Geometry.post_tip_mm(hkey) + sole
            g_h = Geometry.height_mm(hkey)
            z_bot = sole.mm
            z_top = (g_h + sole).mm
            half = C::HALF_POST_MM

            front_centres = post_centres_mm(front, FRONT_START_MM)
            front_centres.each_with_index do |x_mm, i|
              add_post_xy!(defn.entities, x_mm, 0.0, tip, "#{C::GROUP_POST}_f#{i}")
            end
            Geometry.add_top_rail!(
              defn.entities, front_centres.first.mm, front_centres.last.mm, tip, C::GROUP_RAIL_TOP
            )
            Geometry.add_bottom_rail!(
              defn.entities, front_centres.first.mm, front_centres.last.mm, "#{C::GROUP_RAIL_BOT}_front"
            )
            Geometry.foot_centres_mm(front).each_with_index do |x_mm, i|
              Geometry.add_foot!(defn.entities, x_mm, "#{C::GROUP_FOOT}_f#{i}")
            end
            add_braces_x!(defn.entities, front_centres, hkey, tip, 'f')

            # Shared corner post is the left-hand front post. Return posts
            # run back from that corner. Local −Y is behind the front face.
            ret_x = front - half
            ret_centres = return_post_ys_mm(ret)
            far_y = ret_centres.min
            ret_centres.each_with_index do |y_mm, i|
              next if y_mm.abs < 0.05
              add_post_xy!(defn.entities, ret_x, y_mm, tip, "#{C::GROUP_POST}_r#{i}")
            end
            add_return_rails!(defn.entities, ret_x, far_y, 0.0, tip)
            return_foot_ys_mm(ret).each_with_index do |y_mm, i|
              add_foot_xy!(defn.entities, ret_x, y_mm, "#{C::GROUP_FOOT}_r#{i}")
            end
            add_braces_y!(defn.entities, ret_x, ret_centres, hkey, tip)

            # Outside sheets. Front graphic faces local +Y. Return graphic
            # faces local +X. Both run past the corner so they meet close.
            g_in = graphic_inner_mm
            g_out = graphic_outer_mm
            add_front_graphic!(defn.entities, 0.0, front + g_out, g_in, g_out, z_bot, z_top)
            add_return_graphic!(
              defn.entities,
              front + C::GRAPHIC_FRONT_CLEARANCE_MM,
              front + g_out,
              return_far_outer_y_mm(ret),
              g_out,
              z_bot,
              z_top
            )
            defn
          end

          def return_post_ys_mm(return_mm)
            half = C::HALF_POST_MM
            post_centres_mm(return_mm, RETURN_START_MM).map { |c| -(c - half) }
          end

          def return_foot_ys_mm(return_mm)
            far = return_far_outer_y_mm(return_mm)
            radius = C::FOOT_DIAMETER_MM / 2.0
            y = -(C::FOOT_START_MM.to_f)
            pitch = C::FOOT_PITCH_MM.to_f
            ys = []
            while y >= far + radius - 0.5
              ys << y if y <= -radius + 0.5
              y -= pitch
            end
            ys
          end

          def add_braces_x!(ents, centres, hkey, tip, tag)
            zs = Geometry.brace_z_list(hkey)
            (0...(centres.size - 1)).each do |i|
              zs.each_with_index do |z_mm, zi|
                next if z_mm >= tip
                Geometry.add_brace!(
                  ents, centres[i].mm, centres[i + 1].mm, z_mm,
                  "#{C::GROUP_BRACE}_#{tag}#{i}_#{zi}"
                )
              end
            end
          end

          def add_braces_y!(ents, x_mm, ys, hkey, tip)
            ordered = ys.sort
            zs = Geometry.brace_z_list(hkey)
            (0...(ordered.size - 1)).each do |i|
              zs.each_with_index do |z_mm, zi|
                next if z_mm >= tip
                add_brace_y!(
                  ents, x_mm, ordered[i], ordered[i + 1], z_mm,
                  "#{C::GROUP_BRACE}_r#{i}_#{zi}"
                )
              end
            end
          end

          def add_post_xy!(ents, x_mm, y_mm, tip_mm, name)
            half = C::HALF_POST_MM.mm
            sole = C::GRAPHIC_Z_BOT_MM.mm
            x = x_mm.to_f.mm
            y = y_mm.to_f.mm
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x - half, y - half, sole),
              Geom::Point3d.new(x + half, y + half, tip_mm.mm),
              Sketchup::Color.new(*C::POST_RGB),
              name
            )
          end

          def add_return_rails!(ents, x_mm, y_far_centre, y_corner_centre, tip_mm)
            half = C::HALF_POST_MM.mm
            rail = C::POST_MM.mm
            sole = C::GRAPHIC_Z_BOT_MM.mm
            tip = tip_mm.mm
            x = x_mm.to_f.mm
            y0 = y_far_centre.to_f.mm - half
            y1 = y_corner_centre.to_f.mm + half
            z0 = tip - rail
            z0 = 0 if z0 < 0
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x - half, y0, z0),
              Geom::Point3d.new(x + half, y1, tip),
              Sketchup::Color.new(*C::POST_RGB),
              "#{C::GROUP_RAIL_TOP}_return"
            )
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x - half, y0, sole),
              Geom::Point3d.new(x + half, y1, sole + rail),
              Sketchup::Color.new(*C::POST_RGB),
              "#{C::GROUP_RAIL_BOT}_return"
            )
          end

          def add_brace_y!(ents, x_mm, y0_mm, y1_mm, z_mm, name)
            return if y1_mm <= y0_mm
            r = (C::BRACE_DIAMETER_MM / 2.0).mm
            z = z_mm.to_f.mm
            x = x_mm.to_f.mm
            y0 = y0_mm.to_f.mm
            y1 = y1_mm.to_f.mm
            n = C::BRACE_SEGMENTS
            ring0 = []
            ring1 = []
            n.times do |i|
              ang = (2.0 * Math::PI * i) / n
              dx = r * Math.cos(ang)
              dz = r * Math.sin(ang)
              ring0 << Geom::Point3d.new(x + dx, y0, z + dz)
              ring1 << Geom::Point3d.new(x + dx, y1, z + dz)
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
            puts "[ISOframe][Fabric] left return brace failed: #{e.message}"
            nil
          end

          def add_foot_xy!(ents, x_mm, y_mm, name)
            r = (C::FOOT_DIAMETER_MM / 2.0).mm
            z1 = C::FOOT_HEIGHT_MM.mm
            x = x_mm.to_f.mm
            y = y_mm.to_f.mm
            n = C::FOOT_SEGMENTS
            ring0 = []
            ring1 = []
            n.times do |i|
              ang = (2.0 * Math::PI * i) / n
              dx = r * Math.cos(ang)
              dy = r * Math.sin(ang)
              ring0 << Geom::Point3d.new(x + dx, y + dy, 0.0)
              ring1 << Geom::Point3d.new(x + dx, y + dy, z1)
            end
            group = ents.add_group
            group.name = name
            color = Sketchup::Color.new(*C::POST_RGB)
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
            puts "[ISOframe][Fabric] left return foot failed: #{e.message}"
            nil
          end

          def add_front_graphic!(ents, x0_mm, x1_mm, y0_mm, y1_mm, z_bot, z_top)
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x0_mm.to_f.mm, y0_mm.to_f.mm, z_bot),
              Geom::Point3d.new(x1_mm.to_f.mm, y1_mm.to_f.mm, z_top),
              Sketchup::Color.new(*C::GRAPHIC_RGB),
              C::GROUP_GRAPHIC
            )
          end

          def add_return_graphic!(ents, x0_mm, x1_mm, y0_mm, y1_mm, z_bot, z_top)
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x0_mm.to_f.mm, y0_mm.to_f.mm, z_bot),
              Geom::Point3d.new(x1_mm.to_f.mm, y1_mm.to_f.mm, z_top),
              Sketchup::Color.new(*C::GRAPHIC_RGB),
              GROUP_GRAPHIC_RETURN
            )
          end

          def choice_labels(start_mm, current_mm)
            totals = [start_mm.to_f] + EXT_CHOICES_MM.map { |e| start_mm.to_f + e }
            labels = totals.map { |w| "#{label_mm(w)} mm" }
            cur = current_mm.to_f
            unless totals.any? { |w| (w - cur).abs < 0.05 }
              labels.unshift("#{label_mm(cur)} mm")
            end
            labels << SPECIAL
            labels
          end

          def prompt_extension_or_width!(title, start_mm, current_mm)
            labels = choice_labels(start_mm, current_mm)
            default = "#{label_mm(current_mm)} mm"
            default = labels.first unless labels.include?(default)
            input = UI.inputbox(['Width'], [default], [labels.join('|')], title)
            return nil unless input
            choice = input[0].to_s.strip
            width = if choice == SPECIAL
                      special = UI.inputbox(
                        ['Width (mm)'],
                        [label_mm(current_mm)],
                        [''],
                        "#{title} — special length"
                      )
                      return nil unless special
                      parse_width(special[0])
                    else
                      parse_width(choice)
                    end
            unless width && width_allowed?(width)
              UI.messagebox("Width must be at least #{MIN_WIDTH_MM.to_i} mm.")
              return nil
            end
            width.to_f
          end

          # Height, then front width, then return width. Cancel keeps the size.
          def prompt_size!(height_key, front_mm, return_mm)
            labels = FrameSize::HEIGHT_CHOICES.map { |_, lab| lab }
            cur_label = FrameSize.label_for_height(height_key)
            height_in = UI.inputbox(
              ['Height'],
              [cur_label],
              [labels.join('|')],
              'Left-hand return — height'
            )
            return nil unless height_in
            hkey = FrameSize.height_key_from_label(height_in[0])
            unless hkey
              UI.messagebox("Unknown height: #{height_in[0]}")
              return nil
            end
            front = prompt_extension_or_width!(
              'Left-hand return — front width', FRONT_START_MM, front_mm
            )
            return nil unless front
            ret = prompt_extension_or_width!(
              'Left-hand return — return width', RETURN_START_MM, return_mm
            )
            return nil unless ret
            [hkey, front, ret]
          end

          def start!
            return false unless License.require_active!
            Sketchup.active_model.select_tool(PlaceTool.new)
            true
          end

          def place!(model, point, height_key, front_mm, return_mm)
            front = front_mm.to_f
            ret = return_mm.to_f
            raise "Width must be at least #{MIN_WIDTH_MM.to_i} mm." unless width_allowed?(front) && width_allowed?(ret)
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            defn = definition_for!(model, front, ret, height)
            origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
            tr = Geometry.placement_transform(origin)
            inst = model.active_entities.add_instance(defn, tr)
            inst.name = INSTANCE_NAME
            write_attrs!(inst, height, front, ret)
            Constraints.mark_floor_slide!(inst)
            Constraints.snap_floor_sitting_to_floor!(inst)
            inst
          end

          def write_attrs!(inst, height, front, ret)
            Attributes.set_many(inst, {
              ::ISOframe::StandDesigner::Constants::KEY_RANGE =>
                ::ISOframe::StandDesigner::Constants::RANGE_FABRIC,
              ::ISOframe::StandDesigner::Constants::KEY_TYPE => TYPE,
              ::ISOframe::StandDesigner::Constants::KEY_HEIGHT => height.to_s,
              ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM => front.to_f,
              ::ISOframe::StandDesigner::Constants::KEY_FLOOR_SLIDE => '1',
              ::ISOframe::StandDesigner::Constants::KEY_FLEX => 0.0,
              KEY_FLAG => '1',
              KEY_RETURN_MM => ret.to_f
            })
          end

          def apply_size!(inst, height_key, front_mm, return_mm)
            return false unless inst && inst.valid? && left_return?(inst)
            front = front_mm.to_f
            ret = return_mm.to_f
            return false unless width_allowed?(front) && width_allowed?(ret)
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            old_front = front_width_mm(inst)
            model = inst.model
            model.start_operation('Left-hand return size', true)
            begin
              inst.make_unique if inst.respond_to?(:make_unique)
              rebuild!(inst.definition, front, ret, height)
              write_attrs!(inst, height, front, ret)
              # Front grows to the right, same as a starter. The left return stays.
              Geometry.shift_for_widen_right!(inst, old_front, front)
              Constraints.mark_floor_slide!(inst)
              Constraints.snap_floor_sitting_to_floor!(inst)
              model.selection.clear
              model.selection.add(inst)
              Sketchup.status_text =
                "Left-hand return → #{FrameSize.label_for_height(height)} × " \
                "front #{front.to_i} mm × return #{ret.to_i} mm"
              model.commit_operation
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Left-hand return size failed:\n#{e.message}")
              false
            end
          end

          def prompt_selected!(inst)
            return false unless inst && inst.valid? && left_return?(inst)
            size = prompt_size!(height_key(inst), front_width_mm(inst), return_width_mm(inst))
            return false unless size
            apply_size!(inst, size[0], size[1], size[2])
          end

          def returns_in_selection(model = Sketchup.active_model)
            out = []
            return out unless model
            model.selection.each do |ent|
              out << ent if left_return?(ent)
            end
            out
          rescue StandardError
            []
          end

          class PlaceTool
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
              Sketchup.status_text =
                'Left-hand return: click floorspace to place 900 mm front × 400 mm return. Esc cancels.'
            end

            def place_at(point)
              return unless License.require_active!
              return unless Floorspace.require_defined!
              model = Sketchup.active_model
              model.start_operation('Place left-hand return', true)
              begin
                inst = LeftReturn.place!(
                  model, point, C::DEFAULT_HEIGHT, FRONT_START_MM, RETURN_START_MM
                )
                model.selection.clear
                model.selection.add(inst)
                Sketchup.status_text =
                  'Left-hand return placed — set height, front width, and return width. Cancel keeps 900 × 400 Midi.'
                model.commit_operation
                schedule_size(inst)
              rescue StandardError => e
                model.abort_operation
                UI.messagebox("Place left-hand return failed:\n#{e.message}")
              end
            end

            def schedule_size(inst)
              opener = proc do
                LeftReturn.prompt_selected!(inst) if inst && inst.valid?
              end
              if defined?(UI) && UI.respond_to?(:start_timer)
                UI.start_timer(0.0, false, &opener)
              else
                opener.call
              end
            rescue StandardError
              nil
            end
          end
        end
      end
    end
  end
end
