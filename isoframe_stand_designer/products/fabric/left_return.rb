# frozen_string_literal: true
# Fabric return modules (v0.1.210).
# LH return, RH return, and L and R return. Starting size is a 900 mm front
# and 400 mm returns going backwards. Height is a standard fabric height.
# Width entry matches fabric Midi: type any length, snap to the nearest
# standard, unless he keeps a special size. Fabric sheets are 2 mm and sit
# 1 mm off the framework. Base supports, media screens, and ceiling modules
# can sit on each run. No base support sits where two graphics meet.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module LeftReturn
          module_function

          C = Products::Fabric::Constants

          FRONT_START_MM = 900.0
          RETURN_START_MM = 400.0
          MIN_WIDTH_MM = 50.0
          KIND_LEFT = 'left'
          KIND_RIGHT = 'right'
          KIND_BOTH = 'both'
          KEY_FLAG = 'fabric_left_return'
          KEY_KIND = 'fabric_return_kind'
          KEY_RETURN_MM = 'fabric_return_width_mm'
          KEY_RETURN_RIGHT_MM = 'fabric_return_right_width_mm'
          TYPE = 'fabric_left_return'
          GROUP_GRAPHIC_RETURN = 'FabricGraphicReturn'
          GROUP_GRAPHIC_RETURN_RIGHT = 'FabricGraphicReturnRight'
          DEFN_PREFIX = 'ISOframe Return v210'
          RUN_FRONT = 'front'
          RUN_LEFT = 'left'
          RUN_RIGHT = 'right'
          KEY_RUN = 'fabric_return_run'
          JUNCTION_MSG = 'No base support can be placed where the two fabric graphics meet.'

          def left_return?(ent)
            return_module?(ent)
          end

          def return_module?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            Attributes.get(ent, KEY_FLAG).to_s == '1'
          rescue StandardError
            false
          end

          def kind_of(ent)
            k = Attributes.get(ent, KEY_KIND, KIND_LEFT).to_s
            return KIND_RIGHT if k == KIND_RIGHT
            return KIND_BOTH if k == KIND_BOTH
            KIND_LEFT
          rescue StandardError
            KIND_LEFT
          end

          def instance_name(kind)
            case kind.to_s
            when KIND_RIGHT then 'ISOframe Right-hand Return'
            when KIND_BOTH then 'ISOframe Left and Right Return'
            else 'ISOframe Left-hand Return'
            end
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

          # Same nearest-standard rule as fabric Midi, with a 400 mm return start.
          # 4000 mm snaps to 3900 mm: 400 plus the packed 250 mm steps.
          def snap_return_width_mm(raw_mm)
            w = raw_mm.to_f
            base = RETURN_START_MM
            step = C::WIDTH_STEP_MM
            w = base if w < base
            rem = w - base
            steps = (rem / step).round
            steps = 0 if steps < 0
            snapped = base + (steps * step)
            snapped = 50_000.0 if snapped > 50_000.0
            snapped.to_f
          end

          def resolve_width!(typed, snapped, label)
            typed = typed.to_f
            snapped = snapped.to_f
            return snapped if (typed - snapped).abs < 0.5
            unless width_allowed?(typed)
              UI.messagebox("Width must be at least #{MIN_WIDTH_MM.to_i} mm.")
              return nil
            end
            snap_lab = "#{snapped.to_i} mm"
            keep_lab = "Keep #{label_mm(typed)} mm special"
            input = UI.inputbox(
              [label],
              [snap_lab],
              ["#{snap_lab}|#{keep_lab}"],
              "#{label} — nearest standard"
            )
            return nil unless input
            input[0].to_s.start_with?('Keep') ? typed : snapped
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

          def right_return_width_mm(inst)
            Attributes.get(inst, KEY_RETURN_RIGHT_MM, RETURN_START_MM).to_f
          end

          def height_key(inst)
            Geometry.wall_height_key(inst)
          end

          def definition_name(kind, front_mm, left_mm, right_mm, height_key)
            "#{DEFN_PREFIX} #{kind} #{height_key} f#{label_mm(front_mm)} l#{label_mm(left_mm)} r#{label_mm(right_mm)}"
          end

          def label_mm(width_mm)
            w = width_mm.to_f
            ((w - w.round).abs < 0.05) ? w.round.to_s : format('%.1f', w)
          end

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

          def definition_for!(model, kind, front_mm, left_mm, right_mm, height_key)
            kind = normalize_kind(kind)
            front = front_mm.to_f
            left = left_mm.to_f
            right = right_mm.to_f
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            name = definition_name(kind, front, left, right, hkey)
            defn = model.definitions[name]
            defn = model.definitions.add(name) if defn.nil? || defn.image?
            rebuild!(defn, kind, front, left, right, hkey)
            defn
          end

          def rebuild!(defn, kind, front_mm, left_mm, right_mm, height_key)
            defn.entities.clear! if defn.entities.size > 0
            kind = normalize_kind(kind)
            front = front_mm.to_f
            left = left_mm.to_f
            right = right_mm.to_f
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            build!(defn, kind, front, left, right, hkey)
            want = definition_name(kind, front, left, right, hkey)
            defn.name = want if defn.name.to_s != want
            soften!(defn)
            defn
          end

          def normalize_kind(kind)
            k = kind.to_s
            return KIND_RIGHT if k == KIND_RIGHT
            return KIND_BOTH if k == KIND_BOTH
            KIND_LEFT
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

          def return_far_outer_y_mm(return_mm)
            C::HALF_POST_MM - return_mm.to_f
          end

          def has_left?(kind)
            k = normalize_kind(kind)
            k == KIND_LEFT || k == KIND_BOTH
          end

          def has_right?(kind)
            k = normalize_kind(kind)
            k == KIND_RIGHT || k == KIND_BOTH
          end

          def build!(defn, kind, front, left, right, hkey)
            sole = C::GRAPHIC_Z_BOT_MM
            tip = Geometry.post_tip_mm(hkey) + sole
            g_h = Geometry.height_mm(hkey)
            z_bot = sole.mm
            z_top = tip.mm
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

            add_return_leg!(defn, front - half, left, tip, hkey, 'L') if has_left?(kind)
            add_return_leg!(defn, half, right, tip, hkey, 'R') if has_right?(kind)

            g_in = graphic_inner_mm
            g_out = graphic_outer_mm
            # Return sheets sit 1 mm off the outside post face, the same gap
            # as the front sheet. The front sheet runs on to that outer corner.
            sheet = C::GRAPHIC_FRONT_CLEARANCE_MM + C::GRAPHIC_THICKNESS_MM
            x0 = has_right?(kind) ? -sheet : 0.0
            x1 = has_left?(kind) ? front + sheet : front
            add_front_graphic!(defn.entities, x0, x1, g_in, g_out, z_bot, z_top)
            if has_left?(kind)
              add_return_graphic!(
                defn.entities,
                front + C::GRAPHIC_FRONT_CLEARANCE_MM,
                front + sheet,
                return_far_outer_y_mm(left),
                g_out,
                z_bot,
                z_top,
                GROUP_GRAPHIC_RETURN
              )
            end
            if has_right?(kind)
              add_return_graphic!(
                defn.entities,
                -sheet,
                -C::GRAPHIC_FRONT_CLEARANCE_MM,
                return_far_outer_y_mm(right),
                g_out,
                z_bot,
                z_top,
                GROUP_GRAPHIC_RETURN_RIGHT
              )
            end
            defn
          end

          def add_return_leg!(defn, ret_x, ret_mm, tip, hkey, tag)
            ret_centres = return_post_ys_mm(ret_mm)
            far_y = ret_centres.min
            ret_centres.each_with_index do |y_mm, i|
              next if y_mm.abs < 0.05
              add_post_xy!(defn.entities, ret_x, y_mm, tip, "#{C::GROUP_POST}_#{tag}#{i}")
            end
            add_return_rails!(defn.entities, ret_x, far_y, 0.0, tip, tag)
            return_foot_ys_mm(ret_mm).each_with_index do |y_mm, i|
              add_foot_xy!(defn.entities, ret_x, y_mm, "#{C::GROUP_FOOT}_#{tag}#{i}")
            end
            add_braces_y!(defn.entities, ret_x, ret_centres, hkey, tip, tag)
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

          def add_braces_y!(ents, x_mm, ys, hkey, tip, tag)
            ordered = ys.sort
            zs = Geometry.brace_z_list(hkey)
            (0...(ordered.size - 1)).each do |i|
              zs.each_with_index do |z_mm, zi|
                next if z_mm >= tip
                add_brace_y!(
                  ents, x_mm, ordered[i], ordered[i + 1], z_mm,
                  "#{C::GROUP_BRACE}_#{tag}#{i}_#{zi}"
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

          def add_return_rails!(ents, x_mm, y_far_centre, y_corner_centre, tip_mm, tag)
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
              "#{C::GROUP_RAIL_TOP}_#{tag}"
            )
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x - half, y0, sole),
              Geom::Point3d.new(x + half, y1, sole + rail),
              Sketchup::Color.new(*C::POST_RGB),
              "#{C::GROUP_RAIL_BOT}_#{tag}"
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
            puts "[ISOframe][Fabric] return brace failed: #{e.message}"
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
            puts "[ISOframe][Fabric] return foot failed: #{e.message}"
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

          def add_return_graphic!(ents, x0_mm, x1_mm, y0_mm, y1_mm, z_bot, z_top, name)
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x0_mm.to_f.mm, y0_mm.to_f.mm, z_bot),
              Geom::Point3d.new(x1_mm.to_f.mm, y1_mm.to_f.mm, z_top),
              Sketchup::Color.new(*C::GRAPHIC_RGB),
              name
            )
          end

          # Same entry as fabric Midi: height dropdown, then typed widths.
          def prompt_size!(kind, height_key, front_mm, left_mm, right_mm)
            kind = normalize_kind(kind)
            labels = FrameSize::HEIGHT_CHOICES.map { |_, lab| lab }
            cur_label = FrameSize.label_for_height(height_key)
            prompts = ['Height', 'Front width (mm)']
            defaults = [cur_label, front_mm.to_i]
            lists = [labels.join('|'), '']
            if has_left?(kind)
              prompts << (kind == KIND_BOTH ? 'Left return (mm)' : 'Return width (mm)')
              defaults << left_mm.to_i
              lists << ''
            end
            if has_right?(kind)
              prompts << (kind == KIND_BOTH ? 'Right return (mm)' : 'Return width (mm)')
              defaults << right_mm.to_i
              lists << ''
            end
            input = UI.inputbox(prompts, defaults, lists, instance_name(kind))
            return nil unless input
            hkey = FrameSize.height_key_from_label(input[0])
            unless hkey
              UI.messagebox("Unknown height: #{input[0]}")
              return nil
            end
            front_typed = parse_width(input[1])
            return nil unless front_typed
            front = resolve_width!(front_typed, Geometry.snap_width_mm(front_typed), 'Front width')
            return nil unless front
            idx = 2
            left = left_mm.to_f
            right = right_mm.to_f
            if has_left?(kind)
              typed = parse_width(input[idx])
              return nil unless typed
              left = resolve_width!(typed, snap_return_width_mm(typed), 'Return width')
              return nil unless left
              idx += 1
            end
            if has_right?(kind)
              typed = parse_width(input[idx])
              return nil unless typed
              right = resolve_width!(typed, snap_return_width_mm(typed), 'Return width')
              return nil unless right
            end
            left = RETURN_START_MM unless has_left?(kind)
            right = RETURN_START_MM unless has_right?(kind)
            [hkey, front, left, right]
          end

          def start!(kind = KIND_LEFT)
            return false unless License.require_active!
            Sketchup.active_model.select_tool(PlaceTool.new(kind))
            true
          end

          def place!(model, point, kind, height_key, front_mm, left_mm, right_mm)
            kind = normalize_kind(kind)
            front = front_mm.to_f
            left = left_mm.to_f
            right = right_mm.to_f
            raise "Width must be at least #{MIN_WIDTH_MM.to_i} mm." unless width_allowed?(front)
            raise "Width must be at least #{MIN_WIDTH_MM.to_i} mm." if has_left?(kind) && !width_allowed?(left)
            raise "Width must be at least #{MIN_WIDTH_MM.to_i} mm." if has_right?(kind) && !width_allowed?(right)
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            defn = definition_for!(model, kind, front, left, right, height)
            origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
            tr = Geometry.placement_transform(origin)
            inst = model.active_entities.add_instance(defn, tr)
            inst.name = instance_name(kind)
            write_attrs!(inst, kind, height, front, left, right)
            Constraints.mark_floor_slide!(inst)
            Constraints.snap_floor_sitting_to_floor!(inst)
            inst
          end

          def write_attrs!(inst, kind, height, front, left, right)
            Attributes.set_many(inst, {
              ::ISOframe::StandDesigner::Constants::KEY_RANGE =>
                ::ISOframe::StandDesigner::Constants::RANGE_FABRIC,
              ::ISOframe::StandDesigner::Constants::KEY_TYPE => TYPE,
              ::ISOframe::StandDesigner::Constants::KEY_HEIGHT => height.to_s,
              ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM => front.to_f,
              ::ISOframe::StandDesigner::Constants::KEY_FLOOR_SLIDE => '1',
              ::ISOframe::StandDesigner::Constants::KEY_FLEX => 0.0,
              KEY_FLAG => '1',
              KEY_KIND => normalize_kind(kind),
              KEY_RETURN_MM => left.to_f,
              KEY_RETURN_RIGHT_MM => right.to_f
            })
          end

          def apply_size!(inst, height_key, front_mm, left_mm, right_mm)
            return false unless inst && inst.valid? && return_module?(inst)
            host = defined?(StorageRoom) ? StorageRoom.parent_of(inst) : nil
            if host && defined?(StorageDrawing) && StorageDrawing.drawing?(host)
              return StorageDrawing.apply_room_size!(host, height_key, front_mm, right_mm)
            end
            kind = kind_of(inst)
            front = front_mm.to_f
            left = left_mm.to_f
            right = right_mm.to_f
            return false unless width_allowed?(front)
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            old_front = front_width_mm(inst)
            model = inst.model
            model.start_operation("#{instance_name(kind)} size", true)
            begin
              inst.make_unique if inst.respond_to?(:make_unique)
              rebuild!(inst.definition, kind, front, left, right, height)
              write_attrs!(inst, kind, height, front, left, right)
              # Left-anchored like a starter, except a right-hand return keeps
              # its right-hand return still and grows the front to the left.
              if kind == KIND_RIGHT
                shift_for_widen_left!(inst, old_front, front)
              else
                Geometry.shift_for_widen_right!(inst, old_front, front)
              end
              Constraints.mark_floor_slide!(inst)
              Constraints.snap_floor_sitting_to_floor!(inst)
              sync_accessories!(inst)
              StorageRoom.follow_return!(inst) if defined?(StorageRoom) && StorageRoom.respond_to?(:follow_return!)
              model.selection.clear
              model.selection.add(inst)
              Sketchup.status_text =
                "#{instance_name(kind)} → #{FrameSize.label_for_height(height)} × " \
                "front #{front.to_i} mm"
              model.commit_operation
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("#{instance_name(kind)} size failed:\n#{e.message}")
              false
            end
          end

          # Keep the viewer-right return fixed; extra front length appears left.
          def shift_for_widen_left!(wall, old_width_mm, new_width_mm)
            return unless wall && wall.valid?
            delta = new_width_mm.to_f - old_width_mm.to_f
            return if delta.abs < 0.5
            Constraints.snap_floor_sitting_to_floor!(wall)
          end

          def prompt_selected!(inst)
            return false unless inst && inst.valid? && return_module?(inst)
            host = defined?(StorageRoom) ? StorageRoom.parent_of(inst) : nil
            if host && defined?(StorageDrawing) && StorageDrawing.drawing?(host)
              return StorageRoom.prompt_selected!(host)
            end
            kind = kind_of(inst)
            size = prompt_size!(
              kind,
              height_key(inst),
              front_width_mm(inst),
              return_width_mm(inst),
              right_return_width_mm(inst)
            )
            return false unless size
            apply_size!(inst, size[0], size[1], size[2], size[3])
          end

          def sync_accessories!(inst)
            return unless inst && inst.valid?
            SideFeet.sync_wall!(inst) if defined?(SideFeet) && SideFeet.respond_to?(:sync_wall!)
            MidFeet.sync_wall!(inst) if defined?(MidFeet) && MidFeet.respond_to?(:sync_wall!)
            ScreenHolders.sync_wall!(inst) if defined?(ScreenHolders) && ScreenHolders.respond_to?(:sync_wall!)
            Floodlight.sync_wall!(inst) if defined?(Floodlight) && Floodlight.respond_to?(:sync_wall!)
            Shelf.sync_wall!(inst) if defined?(Shelf) && Shelf.respond_to?(:sync_wall!)
            Ceiling.sync_wall!(inst) if defined?(Ceiling) && Ceiling.respond_to?(:sync_wall!)
            LumenCeiling.sync_wall!(inst) if defined?(LumenCeiling) && LumenCeiling.respond_to?(:sync_wall!)
          rescue StandardError => e
            puts "[ISOframe][Fabric] return accessory follow failed: #{e.message}"
          end

          def run_ids(inst)
            return [RUN_FRONT] unless return_module?(inst)
            kind = kind_of(inst)
            ids = [RUN_FRONT]
            ids << RUN_LEFT if has_left?(kind)
            ids << RUN_RIGHT if has_right?(kind)
            ids
          end

          def run_width_mm(inst, run)
            case run.to_s
            when RUN_LEFT then return_width_mm(inst)
            when RUN_RIGHT then right_return_width_mm(inst)
            else front_width_mm(inst)
            end
          end

          def host_width_mm(wall, run = nil)
            return Geometry.wall_local_width_mm(wall) unless return_module?(wall)
            run_width_mm(wall, run || RUN_FRONT)
          end

          # Viewer-right of the left return is the corner. Viewer-right of the
          # right return is the free far end. Left and right stay as seen from
          # outside that run.
          def junction_end_for?(kind, run, side)
            side = side.to_sym == :left ? :left : :right
            case run.to_s
            when RUN_LEFT
              side == :right
            when RUN_RIGHT
              side == :left
            else
              side == :left ? has_left?(kind) : has_right?(kind)
            end
          end

          def junction_end?(inst, run, side)
            return false unless return_module?(inst)
            junction_end_for?(kind_of(inst), run, side)
          end

          def run_for_free_side(inst, side)
            run_ids(inst).find { |run| !junction_end?(inst, run, side) }
          end

          def run_local_transform(inst, run)
            run = run.to_s
            return Geom::Transformation.new if !return_module?(inst) || run == RUN_FRONT
            half = C::HALF_POST_MM
            if run == RUN_LEFT
              origin = Geom::Point3d.new((front_width_mm(inst) - half).mm, half.mm, 0)
              Geom::Transformation.new(
                Geom::Vector3d.new(0, -1, 0),
                Geom::Vector3d.new(1, 0, 0),
                Geom::Vector3d.new(0, 0, 1),
                origin
              )
            else
              origin = Geom::Point3d.new(half.mm, (half - right_return_width_mm(inst)).mm, 0)
              Geom::Transformation.new(
                Geom::Vector3d.new(0, 1, 0),
                Geom::Vector3d.new(-1, 0, 0),
                Geom::Vector3d.new(0, 0, 1),
                origin
              )
            end
          end

          def run_transform(inst, run)
            inst.transformation * run_local_transform(inst, run)
          end

          def host_transform(wall, run = nil)
            return wall.transformation unless return_module?(wall)
            run_transform(wall, run || RUN_FRONT)
          end

          def stored_run(accessory)
            run = Attributes.get(accessory, KEY_RUN, RUN_FRONT).to_s
            return RUN_LEFT if run == RUN_LEFT
            return RUN_RIGHT if run == RUN_RIGHT
            RUN_FRONT
          rescue StandardError
            RUN_FRONT
          end

          def nearest_run(inst, world_point)
            return RUN_FRONT unless return_module?(inst) && world_point
            local = world_point.transform(inst.transformation.inverse)
            x = local.x.to_f * 25.4
            y = local.y.to_f * 25.4
            half = C::HALF_POST_MM
            best = RUN_FRONT
            best_d = dist_to_rail(x, y, 0.0, 0.0, front_width_mm(inst), 0.0)
            if has_left?(kind_of(inst))
              d = dist_to_rail(
                x, y,
                front_width_mm(inst) - half, 0.0,
                front_width_mm(inst) - half, half - return_width_mm(inst)
              )
              if d < best_d
                best = RUN_LEFT
                best_d = d
              end
            end
            if has_right?(kind_of(inst))
              d = dist_to_rail(
                x, y,
                half, 0.0,
                half, half - right_return_width_mm(inst)
              )
              best = RUN_RIGHT if d < best_d
            end
            best
          rescue StandardError
            RUN_FRONT
          end

          def dist_to_rail(px, py, x0, y0, x1, y1)
            dx = x1 - x0
            dy = y1 - y0
            len2 = (dx * dx) + (dy * dy)
            t = len2 <= 1e-9 ? 0.0 : (((px - x0) * dx) + ((py - y0) * dy)) / len2
            t = 0.0 if t < 0.0
            t = 1.0 if t > 1.0
            qx = x0 + (t * dx)
            qy = y0 + (t * dy)
            Math.hypot(px - qx, py - qy)
          end

          def run_post_centres_mm(inst, run)
            width = run_width_mm(inst, run)
            first = run.to_s == RUN_FRONT ? FRONT_START_MM : RETURN_START_MM
            post_centres_mm(width, first)
          end

          def returns_in_selection(model = Sketchup.active_model)
            out = []
            return out unless model
            model.selection.each do |ent|
              out << ent if return_module?(ent)
            end
            out
          rescue StandardError
            []
          end

          class PlaceTool
            def initialize(kind = KIND_LEFT)
              @kind = LeftReturn.normalize_kind(kind)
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
              view.draw_points([@ip.position], 8, 2, 'red')
            end

            def getExtents
              bb = Geom::BoundingBox.new
              bb.add(@ip.position) if @ip && @ip.valid?
              bb
            end

            private

            def update_status
              Sketchup.status_text =
                "#{LeftReturn.instance_name(@kind)}: click floorspace to place. Esc cancels."
            end

            def place_at(point)
              return unless License.require_active!
              return unless Floorspace.require_defined!
              model = Sketchup.active_model
              model.start_operation("Place #{LeftReturn.instance_name(@kind)}", true)
              begin
                inst = LeftReturn.place!(
                  model, point, @kind, C::DEFAULT_HEIGHT,
                  FRONT_START_MM, RETURN_START_MM, RETURN_START_MM
                )
                model.selection.clear
                model.selection.add(inst)
                Sketchup.status_text =
                  "#{LeftReturn.instance_name(@kind)} placed — set height and widths. Cancel keeps the starting size."
                model.commit_operation
                schedule_size(inst)
              rescue StandardError => e
                model.abort_operation
                UI.messagebox("Place #{LeftReturn.instance_name(@kind)} failed:\n#{e.message}")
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
