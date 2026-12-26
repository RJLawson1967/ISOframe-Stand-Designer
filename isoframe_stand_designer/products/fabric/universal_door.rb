# frozen_string_literal: true
# Universal door module. Standalone, like a fixed frame. Width stays 1000 mm.
# Height is Midi, Maxi, Super-Maxi, or Ultra-Maxi. Inside is a second frame,
# 2 m high, holding the fabric-counter door with its handle and hinge.
# Place asks hinge left or hinge right, and whether to add a porthole.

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
          PORTHOLE_DIAMETER_MM = 125.0
          PORTHOLE_CENTRE_Z_MM = 1600.0
          HANDLE_CENTRE_Z_MM = 1000.0
          INSTANCE_NAME = 'ISOframe Universal Door Module'
          LEAF_OBJ = 'universal_door_leaf.obj'
          HANDLE_OBJ = 'universal_door_handle.obj'
          HINGE_OBJ = 'universal_door_hinge.obj'
          LEAF_RGB = [245, 245, 245].freeze
          HARDWARE_RGB = [67, 69, 69].freeze
          GLASS_RGB = [170, 205, 220].freeze
          GROUP_INNER = 'UniversalDoorInnerFrame'
          GROUP_LEAF = 'UniversalDoorLeaf'
          GROUP_HANDLE = 'UniversalDoorHandle'
          GROUP_HINGE = 'UniversalDoorHinge'
          GROUP_PORTHOLE = 'UniversalDoorPorthole'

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

          def prompt_place!
            labels = FrameSize::HEIGHT_CHOICES.map { |_, lab| lab }
            height_in = UI.inputbox(
              ['Height'],
              [labels.first],
              [labels.join('|')],
              'Universal door module — height'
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
              'Universal door module — hinge'
            )
            return nil unless hinge_in
            hinge = hinge_in[0].to_s.downcase.include?('right') ? 'right' : 'left'

            hole_in = UI.inputbox(
              ['Porthole window'],
              ['No'],
              ['Yes|No'],
              'Universal door module — porthole'
            )
            return nil unless hole_in
            porthole = hole_in[0].to_s.strip.casecmp('yes').zero?
            [height_key, hinge, porthole]
          end

          def start!
            return false unless License.require_active!
            choice = prompt_place!
            return false unless choice
            Sketchup.active_model.select_tool(PlaceTool.new(choice[0], choice[1], choice[2]))
            true
          end

          def definition_name(height_key, hinge, porthole)
            hole = porthole ? 'porthole' : 'plain'
            "ISOframe Universal Door #{height_key} #{hinge} #{hole}"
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
            Geometry.build_frame!(defn, WIDTH_MM, hkey, Geometry.fixed_post_centres_mm(WIDTH_MM))
            Geometry.remove_named_groups!(defn.entities, C::GROUP_GRAPHIC)
            add_door_opening_graphic!(defn, hkey)
            add_inner_door!(defn, model, hinge, porthole)
            want = definition_name(hkey, hinge, porthole)
            defn.name = want if defn.name.to_s != want
            ::ISOframe::StandDesigner::Geometry.soften_placed!(defn)
            defn
          end

          def rebuild_instance!(wall, height_key)
            return false unless door?(wall)
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            wall.make_unique if wall.respond_to?(:make_unique)
            rebuild!(wall.definition, wall.model, height, hinge_side(wall), porthole?(wall))
            true
          end

          # Fabric on the outer frame, with the 2 m door opening left clear.
          def add_door_opening_graphic!(defn, height_key)
            sole = C::GRAPHIC_Z_BOT_MM
            tip = Geometry.post_tip_mm(height_key) + sole
            z_bot = sole.mm
            z_top = tip.mm
            open_x0 = C::POST_MM.mm
            open_x1 = (WIDTH_MM - C::POST_MM).mm
            open_top = (sole + DOOR_HEIGHT_MM).mm
            open_top = z_top if open_top > z_top
            Geometry.add_graphic_panel!(defn.entities, 0.0, open_x0, z_bot, z_top, C::GROUP_GRAPHIC)
            Geometry.add_graphic_panel!(defn.entities, open_x1, WIDTH_MM.mm, z_bot, z_top, C::GROUP_GRAPHIC)
            if z_top > open_top
              Geometry.add_graphic_panel!(defn.entities, open_x0, open_x1, open_top, z_top, C::GROUP_GRAPHIC)
            end
          end

          def add_inner_door!(defn, model, hinge, porthole)
            sole = C::GRAPHIC_Z_BOT_MM
            member = C::POST_MM
            x0 = member
            x1 = WIDTH_MM - member
            z0 = sole
            z1 = sole + DOOR_HEIGHT_MM
            add_inner_frame!(defn.entities, x0, x1, z0, z1, member)

            leaf_x0 = x0 + member
            leaf_x1 = x1 - member
            leaf_z0 = z0 + member
            leaf_z1 = z1 - member
            add_leaf!(defn.entities, model, leaf_x0, leaf_x1, leaf_z0, leaf_z1, porthole)
            add_hardware!(defn.entities, model, hinge, leaf_x0, leaf_x1, leaf_z0, leaf_z1)
            add_porthole!(defn.entities, leaf_x0, leaf_x1, leaf_z0, leaf_z1) if porthole
          end

          def add_inner_frame!(ents, x0, x1, z0, z1, member)
            half_y = C::HALF_POST_MM
            group = ents.add_group
            group.name = GROUP_INNER
            color = Sketchup::Color.new(*C::POST_RGB)
            # Local mm boxes, Y centred on the frame plane.
            boxes = [
              [x0, x0 + member, z0, z1],
              [x1 - member, x1, z0, z1],
              [x0, x1, z1 - member, z1],
              [x0, x1, z0, z0 + member]
            ]
            boxes.each do |xa, xb, za, zb|
              Geometry.add_box!(
                group.entities,
                Geom::Point3d.new(xa.mm, -half_y.mm, za.mm),
                Geom::Point3d.new(xb.mm, half_y.mm, zb.mm),
                color,
                GROUP_INNER
              )
            end
            group
          end

          def add_leaf!(ents, model, x0, x1, z0, z1, porthole)
            width = x1 - x0
            height = z1 - z0
            thick = 38.0
            y0 = -thick / 2.0
            if porthole
              add_leaf_with_porthole!(ents, x0, x1, z0, z1, y0, thick)
              return
            end
            defn = load_obj_defn(model, 'ISOframe Universal Door Leaf', LEAF_OBJ, LEAF_RGB)
            if defn
              inst = ents.add_instance(defn, Geom::Transformation.new)
              inst.name = GROUP_LEAF
              bb = defn.bounds
              sx = width.mm / [bb.width, 0.001].max
              sy = thick.mm / [bb.height, 0.001].max
              sz = height.mm / [bb.depth, 0.001].max
              # OBJ is X width, Y thickness, Z height. Scale about the leaf's
              # own corner, then move that corner into the inner frame.
              scale = Geom::Transformation.scaling(bb.min, sx, sy, sz)
              move = Geom::Transformation.translation(
                Geom::Vector3d.new(x0.mm - bb.min.x, y0.mm - bb.min.y, z0.mm - bb.min.z)
              )
              inst.transformation = move * scale
              paint_instance!(inst, LEAF_RGB)
            else
              Geometry.add_box!(
                ents,
                Geom::Point3d.new(x0.mm, y0.mm, z0.mm),
                Geom::Point3d.new(x1.mm, (y0 + thick).mm, z1.mm),
                Sketchup::Color.new(*LEAF_RGB),
                GROUP_LEAF
              )
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] door leaf failed: #{e.message}"
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x0.mm, (-19).mm, z0.mm),
              Geom::Point3d.new(x1.mm, 19.mm, z1.mm),
              Sketchup::Color.new(*LEAF_RGB),
              GROUP_LEAF
            )
          end

          # Leaf as a slab with a 125 mm round opening. Used when the porthole is on.
          def add_leaf_with_porthole!(ents, x0, x1, z0, z1, y0, thick)
            cx = (x0 + x1) / 2.0
            cz = PORTHOLE_CENTRE_Z_MM
            r = PORTHOLE_DIAMETER_MM / 2.0
            color = Sketchup::Color.new(*LEAF_RGB)
            # Four slabs around the opening, plus the round hole left clear.
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x0.mm, y0.mm, z0.mm),
              Geom::Point3d.new(x1.mm, (y0 + thick).mm, (cz - r).mm),
              color,
              GROUP_LEAF
            )
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x0.mm, y0.mm, (cz + r).mm),
              Geom::Point3d.new(x1.mm, (y0 + thick).mm, z1.mm),
              color,
              GROUP_LEAF
            )
            Geometry.add_box!(
              ents,
              Geom::Point3d.new(x0.mm, y0.mm, (cz - r).mm),
              Geom::Point3d.new((cx - r).mm, (y0 + thick).mm, (cz + r).mm),
              color,
              GROUP_LEAF
            )
            Geometry.add_box!(
              ents,
              Geom::Point3d.new((cx + r).mm, y0.mm, (cz - r).mm),
              Geom::Point3d.new(x1.mm, (y0 + thick).mm, (cz + r).mm),
              color,
              GROUP_LEAF
            )
            # Fill the square corners outside the 125 mm circle.
            corner = r * (1.0 - Math.sqrt(2.0) / 2.0)
            [
              [cx - r, cx - r + corner, cz - r, cz - r + corner],
              [cx + r - corner, cx + r, cz - r, cz - r + corner],
              [cx - r, cx - r + corner, cz + r - corner, cz + r],
              [cx + r - corner, cx + r, cz + r - corner, cz + r]
            ].each do |xa, xb, za, zb|
              Geometry.add_box!(
                ents,
                Geom::Point3d.new(xa.mm, y0.mm, za.mm),
                Geom::Point3d.new(xb.mm, (y0 + thick).mm, zb.mm),
                color,
                GROUP_LEAF
              )
            end
          end

          def add_hardware!(ents, model, hinge, leaf_x0, leaf_x1, leaf_z0, leaf_z1)
            hinge_left = hinge.to_s != 'right'
            # Viewer left is local +X, the width side. Viewer right is local 0.
            hinge_x = hinge_left ? leaf_x1 : leaf_x0
            handle_x = hinge_left ? leaf_x0 + 40.0 : leaf_x1 - 40.0
            low_z = leaf_z0 + 80.0
            high_z = leaf_z1 - 150.0
            place_hinge!(ents, model, hinge_x, low_z, hinge_left)
            place_hinge!(ents, model, hinge_x, high_z, hinge_left)
            handle_z = HANDLE_CENTRE_Z_MM
            handle_z = (leaf_z0 + leaf_z1) / 2.0 if handle_z < leaf_z0 + 80.0 || handle_z > leaf_z1 - 80.0
            place_handle!(ents, model, handle_x, handle_z, hinge_left)
          end

          def place_hinge!(ents, model, x_mm, z_mm, hinge_left)
            defn = load_obj_defn(model, 'ISOframe Universal Door Hinge', HINGE_OBJ, HARDWARE_RGB)
            if defn
              inst = ents.add_instance(defn, hinge_transform(defn, x_mm, z_mm, hinge_left))
              inst.name = GROUP_HINGE
              paint_instance!(inst, HARDWARE_RGB)
            else
              half = 4.0
              Geometry.add_box!(
                ents,
                Geom::Point3d.new((x_mm - half).mm, 19.mm, (z_mm - 35.0).mm),
                Geom::Point3d.new((x_mm + half).mm, 35.mm, (z_mm + 35.0).mm),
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
              Geometry.add_box!(
                ents,
                Geom::Point3d.new((x_mm - 8.0).mm, 19.mm, (z_mm - 75.0).mm),
                Geom::Point3d.new((x_mm + 8.0).mm, 38.mm, (z_mm + 75.0).mm),
                Sketchup::Color.new(*HARDWARE_RGB),
                GROUP_HANDLE
              )
            end
          end

          def hinge_transform(defn, x_mm, z_mm, hinge_left)
            bb = defn.bounds
            cx = (bb.min.x + bb.max.x) / 2.0
            cz = (bb.min.z + bb.max.z) / 2.0
            # Sit the hinge on the outer face of the leaf, on the hinge edge.
            y = 19.mm
            target_x = hinge_left ? (x_mm.mm - bb.width) : x_mm.mm
            Geom::Transformation.translation(
              Geom::Vector3d.new(target_x - bb.min.x, y - bb.min.y, z_mm.mm - cz)
            )
          end

          def handle_transform(defn, x_mm, z_mm, _hinge_left)
            bb = defn.bounds
            cx = (bb.min.x + bb.max.x) / 2.0
            cz = (bb.min.z + bb.max.z) / 2.0
            Geom::Transformation.translation(
              Geom::Vector3d.new(x_mm.mm - cx, 19.mm - bb.min.y, z_mm.mm - cz)
            )
          end

          def add_porthole!(ents, leaf_x0, leaf_x1, _leaf_z0, _leaf_z1)
            cx = ((leaf_x0 + leaf_x1) / 2.0).mm
            cz = PORTHOLE_CENTRE_Z_MM.mm
            r = (PORTHOLE_DIAMETER_MM / 2.0).mm
            n = 24
            y0 = -20.mm
            y1 = 20.mm
            group = ents.add_group
            group.name = GROUP_PORTHOLE
            glass = Sketchup::Color.new(*GLASS_RGB)
            ring0 = []
            ring1 = []
            n.times do |i|
              ang = (2.0 * Math::PI * i) / n
              dx = r * Math.cos(ang)
              dz = r * Math.sin(ang)
              ring0 << Geom::Point3d.new(cx + dx, y0, cz + dz)
              ring1 << Geom::Point3d.new(cx + dx, y1, cz + dz)
            end
            group.entities.add_face(ring0)
            group.entities.add_face(ring1.reverse)
            n.times do |i|
              j = (i + 1) % n
              group.entities.add_face(ring0[i], ring0[j], ring1[j], ring1[i])
            end
            group.entities.grep(Sketchup::Face).each do |f|
              f.material = glass
              f.back_material = glass
            end
            group
          rescue StandardError => e
            puts "[ISOframe][Fabric] porthole failed: #{e.message}"
            nil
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
              KEY_PORTHOLE => porthole ? '1' : '0'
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
              view.draw_points([@ip.position], 8, 2, 'blue')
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
              Sketchup.status_text =
                "Universal door module: click floorspace to place 1000 × #{h} mm, #{side}. Esc cancels."
            end

            def place_at(point)
              return unless License.require_active!
              return unless Floorspace.require_defined!
              model = Sketchup.active_model
              model.start_operation('Place universal door module', true)
              begin
                inst = UniversalDoor.place!(model, point, @height_key, @hinge, @porthole)
                model.selection.clear
                model.selection.add(inst)
                Sketchup.status_text =
                  'Universal door module placed — 1000 mm wide. It stays this size.'
                model.commit_operation
              rescue StandardError => e
                model.abort_operation
                UI.messagebox("Place universal door module failed:\n#{e.message}")
              end
            end
          end
        end
      end
    end
  end
end
