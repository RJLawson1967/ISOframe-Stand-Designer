# frozen_string_literal: true
# Universal door module. Width stays 1000 mm.
# It joins a fabric wall the same way another fabric framework does:
# Internal 90, External 90, and Straight. Fabric External is refused.
# Lower part is a 1000 × 2000 mm fabric frame with the normal fabric covering,
# a counter-door handle, and two counter-door hinges.
# Optional porthole is a 250 mm hole in that graphic, not a solid window.
# Above the door is a 1000 mm fixed frame whose height follows Midi, Maxi,
# Super-Maxi, or Ultra-Maxi. Place asks hinge left or hinge right.
# Universal Door has no hole. Universal Door with Window cuts the 250 mm hole.
# The window is not asked before placement. After the door is on the floor,
# Height / Width offers Window or No window so the hole can be added or left.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module UniversalDoor
          module_function

          C = Products::Fabric::Constants

          KEY_DOOR = 'fabric_universal_door'
          KEY_HINGE = 'fabric_universal_door_hinge'
          KEY_PORTHOLE = 'fabric_universal_door_porthole'
          WIDTH_MM = 1000.0
          DOOR_HEIGHT_MM = 2000.0
          PORTHOLE_DIAMETER_MM = 250.0
          PORTHOLE_CENTRE_Z_MM = 1600.0
          HANDLE_CENTRE_Z_MM = 1000.0
          HINGE_EDGE_SHIFT_MM = 26.0
          HINGE_BACK_MM = 19.0
          # 37 mm square profile at the rear of the door. The round fabric braces
          # are not used on the door.
          DOOR_BEAM_MM = 37.0
          DOOR_BEAM_ABOVE_BASE_MM = 300.0
          INSTANCE_NAME = 'ISOframe Universal Door Module'
          HANDLE_OBJ = 'universal_door_handle.obj'
          HINGE_OBJ = 'universal_door_hinge.obj'
          HARDWARE_RGB = [67, 69, 69].freeze
          GROUP_HANDLE = 'UniversalDoorHandle'
          GROUP_HINGE = 'UniversalDoorHinge'
          GROUP_UPPER = 'UniversalDoorUpperFrame'

          def door?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            Attributes.get(ent, KEY_DOOR).to_s == '1'
          rescue StandardError
            false
          end

          def hinge_side(ent)
            side = Attributes.get(ent, KEY_HINGE, 'left').to_s
            side == 'right' ? 'right' : 'left'
          rescue StandardError
            'left'
          end

          def porthole?(ent)
            Attributes.get(ent, KEY_PORTHOLE, '').to_s == '1'
          rescue StandardError
            false
          end

          def prompt_place!(porthole)
            labels = FrameSize::HEIGHT_CHOICES.map { |_, lab| lab }
            title = porthole ? 'Universal Door with Window — height' : 'Universal Door — height'
            height_in = UI.inputbox(
              ['Height'],
              [labels.first],
              [labels.join('|')],
              title
            )
            return nil unless height_in
            height_key = FrameSize.height_key_from_label(height_in[0])
            unless height_key
              UI.messagebox("Unknown height: #{height_in[0]}")
              return nil
            end

            hinge_in = UI.inputbox(
              ['Hinge'],
              ['Hinge left'],
              ['Hinge left|Hinge right'],
              porthole ? 'Universal Door with Window — hinge' : 'Universal Door — hinge'
            )
            return nil unless hinge_in
            hinge = hinge_in[0].to_s.downcase.include?('right') ? 'right' : 'left'
            window = porthole ? true : false
            unless porthole
              window_in = UI.inputbox(
                ['Door window'],
                ['No window'],
                ['No window|Window'],
                'Universal Door — door window'
              )
              return nil unless window_in
              window = window_in[0].to_s.strip.casecmp('Window').zero?
            end
            [height_key, hinge, window]
          end

          def start!(porthole = false)
            return false unless License.require_active!
            choice = prompt_place!(porthole)
            return false unless choice
            Sketchup.active_model.select_tool(PlaceTool.new(choice[0], choice[1], choice[2]))
            true
          end

          def definition_name(height_key, hinge, porthole)
            hole = porthole ? 'porthole' : 'plain'
            "ISOframe Universal Door v222 #{height_key} #{hinge} #{hole}"
          end

          def definition_for!(model, height_key, hinge, porthole)
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            hinge = hinge.to_s == 'right' ? 'right' : 'left'
            name = definition_name(hkey, hinge, porthole)
            defn = model.definitions[name]
            defn = model.definitions.add(name) if defn.nil? || defn.image?
            rebuild!(defn, model, hkey, hinge, porthole)
            defn
          end

          def rebuild!(defn, model, height_key, hinge, porthole)
            defn.entities.clear! if defn.entities.size > 0
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            hinge = hinge.to_s == 'right' ? 'right' : 'left'
            add_lower_door_frame!(defn, hkey, porthole)
            add_upper_fixed_frame!(defn, hkey)
            add_hardware!(defn.entities, model, hinge)
            want = definition_name(hkey, hinge, porthole)
            defn.name = want if defn.name.to_s != want
            ::ISOframe::StandDesigner::Geometry.soften_placed!(defn)
            flatten_door_graphics!(defn)
            defn
          end

          def flatten_door_graphics!(defn, ents = nil)
            return unless defn || ents
            list = ents || defn.entities
            list.grep(Sketchup::Group).each do |group|
              next unless group && group.valid?
              flatten_sheet!(group.entities) if group.name.to_s == C::GROUP_GRAPHIC
              flatten_door_graphics!(nil, group.entities)
            end
          rescue StandardError
            nil
          end

          def rebuild_instance!(wall, height_key)
            return false unless door?(wall)
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            wall.make_unique if wall.respond_to?(:make_unique)
            rebuild!(wall.definition, wall.model, height, hinge_side(wall), porthole?(wall))
            true
          end

          # Lower door: normal fabric wall rules, 1000 mm wide and 2000 mm tall.
          def add_lower_door_frame!(defn, _height_key, porthole)
            centres = Geometry.fixed_post_centres_mm(WIDTH_MM)
            tip = DOOR_HEIGHT_MM
            centres.each_with_index do |x_mm, i|
              Geometry.add_post!(defn.entities, x_mm.mm, tip, "#{C::GROUP_POST}_door_#{i}")
            end
            Geometry.add_top_rail!(defn.entities, centres.first.mm, centres.last.mm, tip, 'UniversalDoorLowerTop')
            Geometry.add_bottom_rail!(defn.entities, centres.first.mm, centres.last.mm, C::GROUP_RAIL_BOT)
            Geometry.foot_centres_mm(WIDTH_MM).each_with_index do |x_mm, i|
              Geometry.add_foot!(defn.entities, x_mm, "#{C::GROUP_FOOT}_#{i}")
            end
            add_door_beams!(defn.entities)
            add_lower_graphic!(defn.entities, porthole)
          end

          # Three 37 mm square beams at the rear of the door: just below the
          # window, just above the window, and about 300 mm above the base beam.
          def add_door_beams!(ents)
            hole_r = PORTHOLE_DIAMETER_MM / 2.0
            below_top = PORTHOLE_CENTRE_Z_MM - hole_r
            above_bot = PORTHOLE_CENTRE_Z_MM + hole_r
            base_top = C::GRAPHIC_Z_BOT_MM + C::POST_MM
            low_bot = base_top + DOOR_BEAM_ABOVE_BASE_MM
            add_door_beam!(ents, low_bot, low_bot + DOOR_BEAM_MM, 'UniversalDoorBeamLow')
            add_door_beam!(ents, below_top - DOOR_BEAM_MM, below_top, 'UniversalDoorBeamBelow')
            add_door_beam!(ents, above_bot, above_bot + DOOR_BEAM_MM, 'UniversalDoorBeamAbove')
          end

          def add_door_beam!(ents, z0_mm, z1_mm, name)
            half = C::HALF_POST_MM
            x0 = C::POST_MM
            x1 = WIDTH_MM - C::POST_MM
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x0.mm, -half.mm, z0_mm.mm),
              Geom::Point3d.new(x1.mm, half.mm, z1_mm.mm),
              Sketchup::Color.new(*C::POST_RGB),
              name
            )
          end

          # Upper fixed frame, 1000 mm wide. Its top follows the chosen fabric height.
          def add_upper_fixed_frame!(defn, height_key)
            sole = C::GRAPHIC_Z_BOT_MM
            tip = Geometry.post_tip_mm(height_key) + sole
            return if tip <= DOOR_HEIGHT_MM + 1.0
            centres = Geometry.fixed_post_centres_mm(WIDTH_MM)
            group = defn.entities.add_group
            group.name = GROUP_UPPER
            ents = group.entities
            centres.each_with_index do |x_mm, i|
              add_post_between!(ents, x_mm, DOOR_HEIGHT_MM, tip, "#{C::GROUP_POST}_upper_#{i}")
            end
            add_rail_at!(ents, centres.first, centres.last, DOOR_HEIGHT_MM, DOOR_HEIGHT_MM + C::POST_MM, 'UniversalDoorUpperBot')
            Geometry.add_top_rail!(ents, centres.first.mm, centres.last.mm, tip, C::GROUP_RAIL_TOP)
            Geometry.brace_z_list(height_key).each_with_index do |z_mm, zi|
              next if z_mm <= DOOR_HEIGHT_MM + C::POST_MM
              next if z_mm >= tip - C::POST_MM
              Geometry.add_brace!(ents, centres.first.mm, centres.last.mm, z_mm, "#{C::GROUP_BRACE}_upper_#{zi}")
            end
            z_bot = DOOR_HEIGHT_MM.mm
            z_top = tip.mm
            Geometry.add_graphic_panel!(ents, 0.0, WIDTH_MM.mm, z_bot, z_top, C::GROUP_GRAPHIC)
          end

          def add_post_between!(ents, x_mm, z0_mm, z1_mm, name)
            half = C::HALF_POST_MM
            Geometry.add_box!(
              ents,
              Geom::Point3d.new((x_mm - half).mm, -half.mm, z0_mm.mm),
              Geom::Point3d.new((x_mm + half).mm, half.mm, z1_mm.mm),
              Sketchup::Color.new(*C::POST_RGB),
              name
            )
          end

          def add_rail_at!(ents, x_c0, x_c1, z0_mm, z1_mm, name)
            half = C::HALF_POST_MM
            Geometry.add_box!(
              ents,
              Geom::Point3d.new((x_c0 - half).mm, -half.mm, z0_mm.mm),
              Geom::Point3d.new((x_c1 + half).mm, half.mm, z1_mm.mm),
              Sketchup::Color.new(*C::POST_RGB),
              name
            )
          end

          # Normal fabric sheet on the lower frame. A porthole is a hole in that sheet.
          # The sheet is built from simple faces around the hole, so the door face
          # stays even. One face with a hole shades as a starburst.
          def add_lower_graphic!(ents, porthole)
            y0 = C::HALF_POST_MM.mm + C::GRAPHIC_FRONT_CLEARANCE_MM.mm
            thick = C::GRAPHIC_THICKNESS_MM.mm
            z0 = C::GRAPHIC_Z_BOT_MM.mm
            z1 = DOOR_HEIGHT_MM.mm
            unless porthole
              Geometry.add_graphic_panel!(ents, 0.0, WIDTH_MM.mm, z0, z1, C::GROUP_GRAPHIC)
              return
            end
            group = ents.add_group
            group.name = C::GROUP_GRAPHIC
            add_even_holed_sheet!(group.entities, y0, y0 + thick, z0, z1)
            color = Sketchup::Color.new(*C::GRAPHIC_RGB)
            group.entities.grep(Sketchup::Face).each do |f|
              f.material = color
              f.back_material = color
            end
            group
          rescue StandardError => e
            puts "[ISOframe][Fabric] door graphic failed: #{e.message}"
            Geometry.add_graphic_panel!(
              ents, 0.0, WIDTH_MM.mm, C::GRAPHIC_Z_BOT_MM.mm, DOOR_HEIGHT_MM.mm, C::GROUP_GRAPHIC
            )
          end

          def add_even_holed_sheet!(gents, y0, y1, z0, z1)
            x0 = 0.0
            x1 = WIDTH_MM.mm
            cx = (WIDTH_MM / 2.0).mm
            cz = PORTHOLE_CENTRE_Z_MM.mm
            r = (PORTHOLE_DIAMETER_MM / 2.0).mm
            n = 32
            # Simple rectangles around the hole. Each face shades evenly.
            add_sheet_rect!(gents, x0, x1, y0, y1, z0, cz - r)
            add_sheet_rect!(gents, x0, x1, y0, y1, cz + r, z1)
            add_sheet_rect!(gents, x0, cx - r, y0, y1, cz - r, cz + r)
            add_sheet_rect!(gents, cx + r, x1, y0, y1, cz - r, cz + r)
            # Outer rim of the 2 mm sheet. Internal rectangle sides are left out.
            add_sheet_quad!(gents, [x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0])
            add_sheet_quad!(gents, [x0, y0, z1], [x0, y1, z1], [x1, y1, z1], [x1, y0, z1])
            add_sheet_quad!(gents, [x0, y0, z0], [x0, y0, z1], [x0, y1, z1], [x0, y1, z0])
            add_sheet_quad!(gents, [x1, y0, z0], [x1, y1, z0], [x1, y1, z1], [x1, y0, z1])
            circle = []
            n.times do |i|
              ang = (2.0 * Math::PI * i) / n
              circle << [cx + r * Math.cos(ang), cz + r * Math.sin(ang)]
            end
            add_corner_fan!(gents, circle, 0, 8, cx + r, cz + r, y0, y1)
            add_corner_fan!(gents, circle, 8, 16, cx - r, cz + r, y0, y1)
            add_corner_fan!(gents, circle, 16, 24, cx - r, cz - r, y0, y1)
            add_corner_fan!(gents, circle, 24, 32, cx + r, cz - r, y0, y1)
            n.times do |i|
              a = circle[i]
              b = circle[(i + 1) % n]
              add_sheet_quad!(
                gents,
                [a[0], y0, a[1]],
                [a[0], y1, a[1]],
                [b[0], y1, b[1]],
                [b[0], y0, b[1]]
              )
            end
            hide_sheet_seams!(gents, y0, y1, cx, cz, r)
            flatten_sheet!(gents)
          end

          # soften_placed! smooths every edge, including the hole rim. That
          # averages the front normal with the hole wall and shades a starburst.
          # Keep coplanar sheet edges soft, and leave the hole and the rim hard.
          def flatten_sheet!(gents)
            gents.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              faces = edge.faces
              next unless faces && faces.size == 2
              n0 = faces[0].normal
              n1 = faces[1].normal
              same = n0 && n1 && n0.dot(n1).abs > 0.999
              if same
                edge.soft = true
                edge.smooth = true
                edge.hidden = true
              else
                edge.soft = false
                edge.smooth = false
              end
            end
            gents.grep(Sketchup::Face).each do |face|
              next unless face && face.valid?
              face.casts_shadows = false if face.respond_to?(:casts_shadows=)
              face.receives_shadows = false if face.respond_to?(:receives_shadows=)
            end
          rescue StandardError
            nil
          end

          def add_sheet_rect!(gents, xa, xb, y0, y1, za, zb)
            return if xb <= xa || zb <= za
            add_sheet_quad!(gents, [xa, y0, za], [xb, y0, za], [xb, y0, zb], [xa, y0, zb])
            add_sheet_quad!(gents, [xa, y1, za], [xa, y1, zb], [xb, y1, zb], [xb, y1, za])
          end

          def add_corner_fan!(gents, circle, i0, i1, corner_x, corner_z, y0, y1)
            (i0...i1).each do |i|
              a = circle[i % circle.size]
              b = circle[(i + 1) % circle.size]
              gents.add_face(
                Geom::Point3d.new(corner_x, y0, corner_z),
                Geom::Point3d.new(a[0], y0, a[1]),
                Geom::Point3d.new(b[0], y0, b[1])
              )
              gents.add_face(
                Geom::Point3d.new(corner_x, y1, corner_z),
                Geom::Point3d.new(b[0], y1, b[1]),
                Geom::Point3d.new(a[0], y1, a[1])
              )
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] door hole corner failed: #{e.message}"
          end

          def add_sheet_quad!(gents, a, b, c, d)
            pts = [a, b, c, d].map { |p| Geom::Point3d.new(p[0], p[1], p[2]) }
            gents.add_face(pts)
          rescue StandardError
            nil
          end

          def hide_sheet_seams!(gents, y0, y1, cx, cz, r)
            gents.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              pts = edge.vertices.map(&:position)
              next if pts.size != 2
              next unless pts.all? { |p| (p.y - y0).abs < 0.05.mm || (p.y - y1).abs < 0.05.mm }
              next unless (pts[0].y - pts[1].y).abs < 0.05.mm
              on_hole = pts.all? { |p| ((p.x - cx)**2 + (p.z - cz)**2 - r * r).abs < (2.mm * 2.mm) }
              on_rim = pts.all? do |p|
                p.x.abs < 0.05.mm || (p.x - WIDTH_MM.mm).abs < 0.05.mm ||
                  (p.z - C::GRAPHIC_Z_BOT_MM.mm).abs < 0.05.mm ||
                  (p.z - DOOR_HEIGHT_MM.mm).abs < 0.05.mm
              end
              next if on_hole || on_rim
              edge.hidden = true
              edge.soft = true
              edge.smooth = true
            end
          end

          def add_hardware!(ents, model, hinge)
            hinge_left = hinge.to_s != 'right'
            # Viewer left is local +X. Viewer right is local 0.
            handle_x = hinge_left ? 80.0 : WIDTH_MM - 80.0
            # Hinges are not visible on the real door. The handle still follows
            # hinge left or hinge right.
            place_handle!(ents, model, handle_x, HANDLE_CENTRE_Z_MM, hinge_left)
          end

          def graphic_outer_y
            (C::HALF_POST_MM + C::GRAPHIC_FRONT_CLEARANCE_MM + C::GRAPHIC_THICKNESS_MM).mm
          end

          def place_hinge!(ents, model, x_mm, z_mm, hinge_left)
            defn = load_obj_defn(model, 'ISOframe Universal Door Hinge', HINGE_OBJ, HARDWARE_RGB)
            if defn
              inst = ents.add_instance(defn, hinge_transform(defn, x_mm, z_mm, hinge_left))
              inst.name = GROUP_HINGE
              paint_instance!(inst, HARDWARE_RGB)
            else
              half = 4.0
              y = graphic_outer_y - HINGE_BACK_MM.mm
              Geometry.add_box!(
                ents,
                Geom::Point3d.new((x_mm - half).mm, y, (z_mm - 35.0).mm),
                Geom::Point3d.new((x_mm + half).mm, y + 16.mm, (z_mm + 35.0).mm),
                Sketchup::Color.new(*HARDWARE_RGB),
                GROUP_HINGE
              )
            end
          end

          def place_handle!(ents, model, x_mm, z_mm, hinge_left)
            defn = load_obj_defn(model, 'ISOframe Universal Door Handle', HANDLE_OBJ, HARDWARE_RGB)
            if defn
              inst = ents.add_instance(defn, handle_transform(defn, x_mm, z_mm, hinge_left))
              inst.name = GROUP_HANDLE
              paint_instance!(inst, HARDWARE_RGB)
            else
              y = graphic_outer_y
              Geometry.add_box!(
                ents,
                Geom::Point3d.new((x_mm - 8.0).mm, y, (z_mm - 75.0).mm),
                Geom::Point3d.new((x_mm + 8.0).mm, y + 19.mm, (z_mm + 75.0).mm),
                Sketchup::Color.new(*HARDWARE_RGB),
                GROUP_HANDLE
              )
            end
          end

          def hinge_transform(defn, x_mm, z_mm, hinge_left)
            bb = defn.bounds
            cz = (bb.min.z + bb.max.z) / 2.0
            y = graphic_outer_y - HINGE_BACK_MM.mm
            target_x = hinge_left ? (x_mm.mm - bb.width) : x_mm.mm
            move = Geom::Transformation.translation(
              Geom::Vector3d.new(target_x - bb.min.x, y - bb.min.y, z_mm.mm - cz)
            )
            # 180 degrees looking from above, about the placed hinge centre.
            centre = Geom::Point3d.new(
              target_x + bb.width / 2.0,
              y + bb.height / 2.0,
              z_mm.mm
            )
            spin = Geom::Transformation.rotation(centre, Geom::Vector3d.new(0, 0, 1), Math::PI)
            spin * move
          end

          def handle_transform(defn, x_mm, z_mm, _hinge_left)
            bb = defn.bounds
            cx = (bb.min.x + bb.max.x) / 2.0
            cz = (bb.min.z + bb.max.z) / 2.0
            y = graphic_outer_y
            move = Geom::Transformation.translation(
              Geom::Vector3d.new(x_mm.mm - cx, y - bb.min.y, z_mm.mm - cz)
            )
            # 180 degrees looking from above, about the placed handle centre.
            # The hinge 180, edge shift, and 19 mm move stay as they were.
            centre = Geom::Point3d.new(x_mm.mm, y + bb.height / 2.0, z_mm.mm)
            spin = Geom::Transformation.rotation(centre, Geom::Vector3d.new(0, 0, 1), Math::PI)
            spin * move
          end

          def load_obj_defn(model, name, filename, rgb)
            return nil unless model && defined?(MeshImport)
            MeshImport.definition_from_obj!(
              model, name, filename,
              color: Sketchup::Color.new(*rgb),
              soften: true
            )
          rescue StandardError => e
            puts "[ISOframe][Fabric] door mesh #{filename} failed: #{e.message}"
            nil
          end

          def paint_instance!(inst, rgb)
            return unless inst && inst.valid?
            color = Sketchup::Color.new(*rgb)
            ents = inst.definition.entities
            ents.grep(Sketchup::Face).each do |f|
              f.material = color
              f.back_material = color
            end
          rescue StandardError
            nil
          end

          def place!(model, point, height_key, hinge, porthole)
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            hinge = hinge.to_s == 'right' ? 'right' : 'left'
            defn = definition_for!(model, height, hinge, porthole)
            origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
            tr = Geometry.placement_transform(origin)
            inst = model.active_entities.add_instance(defn, tr)
            inst.name = INSTANCE_NAME
            Attributes.set_many(inst, {
              ::ISOframe::StandDesigner::Constants::KEY_RANGE =>
                ::ISOframe::StandDesigner::Constants::RANGE_FABRIC,
              ::ISOframe::StandDesigner::Constants::KEY_TYPE =>
                ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL,
              ::ISOframe::StandDesigner::Constants::KEY_HEIGHT => height,
              ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM => WIDTH_MM,
              ::ISOframe::StandDesigner::Constants::KEY_FLOOR_SLIDE => '1',
              ::ISOframe::StandDesigner::Constants::KEY_FLEX => 0.0,
              KEY_DOOR => '1',
              KEY_HINGE => hinge,
              KEY_PORTHOLE => porthole ? '1' : '0',
              Place::KEY_SEQ => Place.next_seq(model)
            })
            Constraints.mark_floor_slide!(inst)
            Constraints.snap_floor_sitting_to_floor!(inst)
            inst
          end

          class PlaceTool
            def initialize(height_key, hinge, porthole)
              @height_key = height_key
              @hinge = hinge
              @porthole = porthole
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
              h = Geometry.height_mm(@height_key).to_i
              side = @hinge.to_s == 'right' ? 'hinge right' : 'hinge left'
              name = @porthole ? 'Universal Door with Window' : 'Universal Door'
              Sketchup.status_text =
                "#{name}: click floorspace to place 1000 × #{h} mm, #{side}. Esc cancels."
            end

            def place_at(point)
              return unless License.require_active!
              return unless Floorspace.require_defined!
              model = Sketchup.active_model
              name = @porthole ? 'Universal Door with Window' : 'Universal Door'
              model.start_operation(name, true)
              begin
                inst = UniversalDoor.place!(model, point, @height_key, @hinge, @porthole)
                model.selection.clear
                model.selection.add(inst)
                Sketchup.status_text =
                  "#{name} placed — 1000 mm wide. It stays this size."
                model.commit_operation
                FrameSize.prompt_door!(inst) if inst && inst.valid? && defined?(FrameSize)
              rescue StandardError => e
                model.abort_operation
                UI.messagebox("#{name} failed:\n#{e.message}")
              end
            end
          end
        end
      end
    end
  end
end
