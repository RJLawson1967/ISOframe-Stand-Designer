# frozen_string_literal: true
# Right-hand storage room from Richard's drawing.
# The drawing is placed as exported. It is not rebuilt from the return and
# door tools. The return face is one graphic, and the door outline is lines
# on that face. The door stays 1000 mm wide and 2000 mm high. Extra width on
# the door face goes into the gap between the corner and the door, and the
# door moves outward. The panel above the door follows the fabric height.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module StorageDrawing
          module_function

          C = Products::Fabric::Constants

          SKP_NAME = 'Right-hand Storage Module.skp'
          MODULE_NAME = 'Right-hand Storage Module'
          KEY_DRAWING = 'fabric_storage_drawing'
          GROUP_OUTLINE = 'StorageDoorOutline'
          FRONT_MM = 900.0
          DOOR_FACE_MM = 1400.0
          GAP_MM = 400.0
          DOOR_MM = 1000.0
          AUTHORED_TOP_MM = 2275.0
          DOOR_TOP_MM = 2000.0
          DOOR_OUTLINE_LIFT_MM = 10.0
          OUTLINE_PROUD_MM = 1.0

          def drawing?(room)
            return false unless room && room.valid?
            Attributes.get(room, KEY_DRAWING).to_s == '1'
          rescue StandardError
            false
          end

          def start!(hand = :right)
            return false unless License.require_active!
            choice = prompt_place!(hand)
            return false unless choice
            Sketchup.active_model.select_tool(PlaceTool.new(choice))
            true
          end

          def left_hand?(choice)
            choice && choice[:hand].to_s == 'left'
          end

          def room_title(choice)
            left_hand?(choice) ? 'Left-hand storage room' : 'Right-hand storage room'
          end

          def prompt_place!(hand = :right)
            title = hand.to_s == 'left' ? 'Left-hand storage room' : 'Right-hand storage room'
            hinge_in = UI.inputbox(
              ['Hinge'],
              ['Hinge left'],
              ['Hinge left|Hinge right'],
              "#{title} — hinge"
            )
            return nil unless hinge_in
            hinge = hinge_in[0].to_s.downcase.include?('right') ? 'right' : 'left'

            window_in = UI.inputbox(
              ['Door window'],
              ['No window'],
              ['No window|Window'],
              "#{title} — door window"
            )
            return nil unless window_in
            window = window_in[0].to_s.strip.casecmp('Window').zero?

            size = prompt_size!('midi', FRONT_MM, DOOR_FACE_MM, title)
            return nil unless size
            {
              hand: hand.to_s == 'left' ? 'left' : 'right',
              hinge: hinge,
              window: window,
              height: size[0],
              front: size[1],
              door_face: size[2]
            }
          end

          def prompt_size!(height_key, front_mm, door_face_mm, title = 'Right-hand storage room')
            labels = FrameSize::HEIGHT_CHOICES.map { |_, lab| lab }
            cur = FrameSize.label_for_height(height_key)
            input = UI.inputbox(
              ['Height', 'Front width (mm)', 'Door face (mm)'],
              [cur, front_mm.to_i, door_face_mm.to_i],
              [labels.join('|'), '', ''],
              title
            )
            return nil unless input
            hkey = FrameSize.height_key_from_label(input[0])
            unless hkey
              UI.messagebox("Unknown height: #{input[0]}")
              return nil
            end
            front_typed = LeftReturn.parse_width(input[1])
            door_typed = LeftReturn.parse_width(input[2])
            return nil unless front_typed && door_typed
            front = LeftReturn.resolve_width!(front_typed, Geometry.snap_width_mm(front_typed), 'Front width')
            return nil unless front
            door_face = resolve_door_face!(door_typed)
            return nil unless door_face
            [hkey, front, door_face]
          end

          # The door stays 1000 mm. The door face cannot be shorter than the
          # 400 mm gap plus that door.
          def resolve_door_face!(typed)
            typed = typed.to_f
            if typed + 0.05 < DOOR_FACE_MM
              UI.messagebox("The door face must be at least #{DOOR_FACE_MM.to_i} mm.")
              return nil
            end
            snapped = snap_door_face_mm(typed)
            if (typed - snapped).abs >= 0.5
              UI.messagebox("Door face #{typed.round} mm is nearest #{snapped.round} mm, filled with 1000, 750, 500, and 250 mm extensions.")
            end
            snapped
          end

          # 1400 mm plus the nearest combination of 1000, 750, 500, and 250.
          # Those pieces are all multiples of 250, so the nearest width is the
          # nearest 250 mm step at or above 1400 mm.
          def snap_door_face_mm(typed)
            extra = typed.to_f - DOOR_FACE_MM
            extra = 0.0 if extra < 0.0
            steps = (extra / C::WIDTH_STEP_MM).round
            steps = 0 if steps < 0
            (DOOR_FACE_MM + (steps * C::WIDTH_STEP_MM)).to_f
          end

          def return_bays(gap_mm)
            bays = [GAP_MM]
            rem = gap_mm.to_f - GAP_MM
            C::EXTENSION_WIDTHS_MM.each do |piece|
              while rem + 0.05 >= piece
                bays << piece.to_f
                rem -= piece
              end
            end
            bays
          end

          def place!(model, point, choice)
            origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
            # The third drawing is already oriented. Place it as exported.
            tr = Geom::Transformation.translation(origin)
            seq = Place.next_seq(model)
            defn = model.definitions.add("#{room_title(choice)} #{seq}")
            fill!(defn, model, choice)
            room = model.active_entities.add_instance(defn, tr)
            room.name = room_title(choice)
            write_room_attrs!(room, choice, seq)
            Constraints.mark_floor_slide!(room)
            Constraints.snap_floor_sitting_to_floor!(room)
            # Floor slide softens every edge. Show the door and header lines again.
            show_outline!(defn)
            room
          end

          # Height / Width on the nested return must rebuild the drawing room,
          # including the door, the overhead panel, and the window.
          def apply_room_size!(room, height_key, front_mm, door_face_mm)
            return false unless drawing?(room)
            choice = current_choice(room)
            choice[:height] = height_key.to_s
            choice[:front] = front_mm.to_f
            choice[:door_face] = door_face_mm.to_f
            model = room.model
            model.start_operation("#{room_title(choice)} size", true)
            begin
              room.make_unique if room.respond_to?(:make_unique)
              fill_room!(room, model, choice)
              model.commit_operation
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("#{room_title(choice)} size failed:\n#{e.message}")
              false
            end
          end

          def prompt_selected!(room)
            return false unless drawing?(room)
            choice = current_choice(room)
            size = prompt_size!(choice[:height], choice[:front], choice[:door_face], room_title(choice))
            return false unless size
            window_now = choice[:window] ? 'Window' : 'No window'
            window_in = UI.inputbox(
              ['Door window'],
              [window_now],
              ['No window|Window'],
              room_title(choice)
            )
            return false unless window_in
            choice[:height] = size[0]
            choice[:front] = size[1]
            choice[:door_face] = size[2]
            choice[:window] = window_in[0].to_s.strip.casecmp('Window').zero?
            model = room.model
            model.start_operation("#{room_title(choice)} size", true)
            begin
              room.make_unique if room.respond_to?(:make_unique)
              fill_room!(room, model, choice)
              model.selection.clear
              model.selection.add(room) if room.valid?
              model.commit_operation
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("#{room_title(choice)} size failed:\n#{e.message}")
              false
            end
          end

          # A height change rebuilds the drawing. One retry covers a reload
          # that SketchUp drops on the first pass, so the change does not
          # flash an error and then succeed.
          def fill_room!(room, model, choice)
            pose = room_pose(room)
            begin
              fill!(room.definition, model, choice)
            rescue StandardError
              @loaded_module = nil
              fill!(room.definition, model, choice)
            end
            restore_room_pose!(room, pose)
            write_room_attrs!(room, choice, Attributes.get(room, Place::KEY_SEQ))
            Constraints.mark_floor_slide!(room)
            Constraints.snap_floor_sitting_to_floor!(room)
            # Floor slide softens every edge. Show the door and header lines again.
            show_outline!(room.definition)
            Geometry.sync_joins_for_wall_height!(room) if defined?(Geometry)
          end

          # World pose of the nested return. A join can bake the room transform
          # into that return, so the room instance alone is not the pose.
          def room_pose(room)
            return nil unless room && room.valid?
            ret = nested_named(room, 'ISOframe Right-hand Return')
            return room.transformation unless ret && ret.valid?
            room.transformation * ret.transformation
          rescue StandardError
            room.transformation
          end

          def restore_room_pose!(room, pose)
            return unless room && room.valid? && pose
            ret = nested_named(room, 'ISOframe Right-hand Return')
            return unless ret && ret.valid?
            current = room.transformation * ret.transformation
            delta = pose * current.inverse
            room.transform!(delta) unless delta.identity?
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage pose restore failed: #{e.message}"
            nil
          end

          def current_choice(room)
            {
              hinge: Attributes.get(room, UniversalDoor::KEY_HINGE, 'left').to_s == 'right' ? 'right' : 'left',
              window: Attributes.get(room, UniversalDoor::KEY_PORTHOLE, '0').to_s == '1',
              height: Attributes.get(room, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, 'midi').to_s,
              front: Attributes.get(room, ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM, FRONT_MM).to_f,
              door_face: Attributes.get(room, LeftReturn::KEY_RETURN_RIGHT_MM, DOOR_FACE_MM).to_f,
              hand: Attributes.get(room, StorageRoom::KEY_ROOM, LeftReturn::KIND_RIGHT).to_s == LeftReturn::KIND_LEFT ? 'left' : 'right'
            }
          end

          def write_room_attrs!(room, choice, seq)
            Attributes.set_many(room, {
              StorageRoom::KEY_HOST => '1',
              StorageRoom::KEY_ROOM => left_hand?(choice) ? LeftReturn::KIND_LEFT : LeftReturn::KIND_RIGHT,
              KEY_DRAWING => '1',
              ::ISOframe::StandDesigner::Constants::KEY_HEIGHT => choice[:height].to_s,
              ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM => choice[:front].to_f,
              LeftReturn::KEY_RETURN_RIGHT_MM => choice[:door_face].to_f,
              UniversalDoor::KEY_HINGE => choice[:hinge].to_s,
              UniversalDoor::KEY_PORTHOLE => choice[:window] ? '1' : '0',
              Place::KEY_SEQ => seq
            })
            ret = nested_named(room, 'ISOframe Right-hand Return')
            door = nested_named(room, UniversalDoor::INSTANCE_NAME)
            if ret && ret.valid?
              if left_hand?(choice)
                LeftReturn.write_attrs!(ret, LeftReturn::KIND_LEFT, choice[:height], choice[:front], choice[:door_face], choice[:door_face])
              else
                LeftReturn.write_attrs!(ret, LeftReturn::KIND_RIGHT, choice[:height], choice[:front], LeftReturn::RETURN_START_MM, choice[:door_face])
              end
              Attributes.set(ret, StorageRoom::KEY_PARENT_PID, StorageRoom.pid_of(room))
              Attributes.set(room, StorageRoom::KEY_RETURN_PID, StorageRoom.pid_of(ret))
            end
            if door && door.valid?
              Attributes.set(door, UniversalDoor::KEY_DOOR, '1')
              Attributes.set(door, UniversalDoor::KEY_HINGE, choice[:hinge].to_s)
              Attributes.set(door, UniversalDoor::KEY_PORTHOLE, choice[:window] ? '1' : '0')
              Attributes.set(door, StorageRoom::KEY_ROOM, left_hand?(choice) ? LeftReturn::KIND_LEFT : LeftReturn::KIND_RIGHT)
              Attributes.set(door, StorageRoom::KEY_PARENT_PID, StorageRoom.pid_of(room))
              Attributes.set(door, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, choice[:height].to_s)
              Attributes.set(room, StorageRoom::KEY_DOOR_PID, StorageRoom.pid_of(door))
            end
          end

          def nested_named(room, name)
            return nil unless room && room.definition
            room.definition.entities.grep(Sketchup::ComponentInstance).find do |ent|
              ent.valid? && (ent.name.to_s == name || ent.definition.name.to_s == name)
            end
          rescue StandardError
            nil
          end

          # Copy Richard's module as exported. Floorspace from the drawing stays out.
          # The return, the door, and the door lines stay in the places he drew.
          def fill!(defn, model, choice)
            defn.entities.clear! if defn.entities.size > 0
            # Reload the drawing so a later height never starts from a rail
            # that was already moved on an earlier height.
            @loaded_module = nil
            src = load_module!(model)
            ret_src = find_named_child(src.entities, 'ISOframe Right-hand Return')
            door_src = find_named_child(src.entities, 'ISOframe Universal Door Module')
            raise 'The right-hand storage drawing is missing the return or the door.' unless ret_src && door_src
            ret = defn.entities.add_instance(ret_src.definition, ret_src.transformation)
            ret.name = 'ISOframe Right-hand Return'
            copy_attrs!(ret_src, ret)
            door = defn.entities.add_instance(door_src.definition, door_src.transformation)
            door.name = UniversalDoor::INSTANCE_NAME
            copy_attrs!(door_src, door)
            ret.make_unique if ret.respond_to?(:make_unique)
            door.make_unique if door.respond_to?(:make_unique)
            uniquify_tree!(ret)
            uniquify_tree!(door)
            erase_hinges!(door)
            copy_outline!(defn, src)
            apply_front!(ret, choice[:front])
            apply_door_face!(ret, door, defn, choice[:door_face])
            build_return_bays!(ret, choice[:door_face])
            apply_height!(ret, door, defn, choice[:height])
            fit_upper_braces!(door, choice[:height])
            add_extension_top_beams!(ret, choice[:door_face], choice[:height])
            remove_stray_return_beams!(ret, choice[:height])
            rebuild_braces!(ret, choice[:front], choice[:door_face], choice[:height])
            remove_thin_poles!(ret)
            remove_narrow_return_beams!(ret, choice[:height])
            drop_extra_super_maxi_braces!(ret, door, choice[:height])
            drop_listed_height_braces!(ret, door, choice[:height])
            apply_hinge!(door, choice[:hinge])
            fit_door_face_fabric!(ret, choice[:door_face], choice[:height])
            keep_side_top_beam!(ret, choice[:height])
            restore_bottom_beams!(ret)
            cut_window!(ret, door) if choice[:window]
            # Left-hand room is the finished right-hand module reflected
            # across the green plane, so the door moves to the other side.
            mirror_left_hand!(defn) if left_hand?(choice)
            if left_hand?(choice)
              ret = find_instance(defn.entities, 'ISOframe Right-hand Return')
              door = find_instance(defn.entities, UniversalDoor::INSTANCE_NAME)
              drop_listed_height_braces!(ret, door, choice[:height])
              restore_bottom_beams!(ret)
              fit_door_face_fabric!(ret, choice[:door_face], choice[:height]) if ret
            end
            draw_outline!(defn)
            show_outline!(defn)
            defn
          end

          def uniquify_tree!(inst)
            return unless inst && inst.valid?
            inst.make_unique if inst.respond_to?(:make_unique)
            ents = if inst.respond_to?(:definition) && inst.definition
                     inst.definition.entities
                   elsif inst.respond_to?(:entities)
                     inst.entities
                   end
            return unless ents
            ents.each do |ent|
              next unless ent && ent.valid?
              next unless ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
              uniquify_tree!(ent)
            end
          rescue StandardError
            nil
          end

          # Green axis is Y. Reflecting across that plane swaps the door side
          # and leaves the front wall where it was drawn.
          # Mirror each placed piece. Baking a negative scale into every face
          # and then reversing those faces raised a SketchUp Internal Error
          # and left the left-hand graphic off the frame.
          def mirror_left_hand!(defn)
            return unless defn
            mirror = Geom::Transformation.scaling(ORIGIN, 1, -1, 1)
            defn.entities.to_a.each do |ent|
              next unless ent && ent.valid?
              next unless ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
              ent.transformation = mirror * ent.transformation
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] left-hand storage mirror failed: #{e.message}"
            raise
          end

          def reverse_faces!(entities, depth = 0)
            return unless entities && depth <= 8
            entities.grep(Sketchup::Face).each do |face|
              face.reverse! if face && face.valid?
            end
            entities.each do |ent|
              next unless ent && ent.valid?
              if ent.is_a?(Sketchup::Group)
                reverse_faces!(ent.entities, depth + 1)
              elsif ent.is_a?(Sketchup::ComponentInstance) && ent.definition
                reverse_faces!(ent.definition.entities, depth + 1)
              end
            end
          rescue StandardError
            nil
          end

          def copy_attrs!(src, dest)
            return unless src && dest && src.attribute_dictionaries
            src.attribute_dictionaries.each do |dict|
              dict.each { |key, value| dest.set_attribute(dict.name, key, value) }
            end
          rescue StandardError
            nil
          end

          def load_module!(model)
            @loaded_module = nil unless @loaded_module && @loaded_module.valid?
            # A height change must start from the authored Midi drawing.
            # A definition already stretched to Super Maxi makes Maxi drop
            # the door-face graphic and the top beam beside the door.
            if @loaded_module && !authored_drawing?(@loaded_module)
              @loaded_module = nil
            end
            return @loaded_module if @loaded_module
            root = nil
            begin
              root = MeshImport.load_definition!(model, SKP_NAME)
            rescue StandardError => e
              puts "[ISOframe][Fabric] storage drawing reload failed: #{e.message}"
              root = nil
            end
            raise "Could not load #{SKP_NAME}" unless root && root.valid?
            if root && !authored_drawing?(resolved_module(root, model))
              root = reload_authored_drawing!(model) || root
            end
            # The loaded drawing can be the module itself, or a wrapper whose
            # inner definition was renamed on a later load.
            if module_definition?(root) && find_instance(root.entities, 'ISOframe Right-hand Return')
              @loaded_module = root
              return @loaded_module
            end
            found = find_module_instance(root)
            found ||= find_loaded_module(model)
            @loaded_module = found.definition if found && found.definition
            @loaded_module ||= find_loaded_module_definition(model)
            raise "No #{MODULE_NAME} in #{SKP_NAME}" unless @loaded_module && @loaded_module.valid?
            @loaded_module = nil unless authored_drawing?(@loaded_module)
            raise "No #{MODULE_NAME} in #{SKP_NAME}" unless @loaded_module && @loaded_module.valid?
            @loaded_module
          end

          def resolved_module(root, model)
            return root if module_definition?(root) && find_instance(root.entities, 'ISOframe Right-hand Return')
            found = find_module_instance(root)
            found ||= find_loaded_module(model)
            return found.definition if found && found.definition
            find_loaded_module_definition(model)
          rescue StandardError
            root
          end

          def authored_drawing?(defn)
            return false unless defn && defn.valid?
            ret = find_named_child(defn.entities, 'ISOframe Right-hand Return')
            return false unless ret
            rail = named_child(ret, 'FabricRailTop') || named_child(ret, 'FabricRailTop_R')
            return true unless rail && rail.respond_to?(:bounds)
            rail.bounds.max.z.to_mm < (AUTHORED_TOP_MM + 20.0)
          rescue StandardError
            false
          end

          def reload_authored_drawing!(model)
            require 'fileutils'
            require 'tmpdir'
            path = MeshImport.model_path!(SKP_NAME)
            dir = File.join(Dir.tmpdir, 'isoframe-skp', 'storage-authored')
            FileUtils.mkdir_p(dir)
            dest = File.join(dir, "Right-hand-Storage-#{Time.now.to_i}-#{rand(100000)}.skp")
            FileUtils.cp(path, dest)
            root = model.definitions.load(dest)
            resolved_module(root, model)
          rescue StandardError => e
            puts "[ISOframe][Fabric] authored storage reload failed: #{e.message}"
            nil
          end

          def module_definition?(defn)
            return false unless defn
            name = defn.name.to_s
            name == MODULE_NAME || name.start_with?("#{MODULE_NAME}#")
          end

          def find_module_instance(root)
            return nil unless root && root.respond_to?(:entities)
            root.entities.grep(Sketchup::ComponentInstance).find do |ent|
              ent.valid? && module_definition?(ent.definition)
            end
          end

          # A second load of the same drawing can rename the definition.
          # The placed module is still in the model, and height change uses it.
          def find_loaded_module(model)
            return nil unless model && model.respond_to?(:definitions)
            model.definitions.each do |defn|
              next unless defn && defn.valid?
              hit = find_module_instance(defn)
              return hit if hit
            end
            nil
          rescue StandardError
            nil
          end

          def find_loaded_module_definition(model)
            return nil unless model && model.respond_to?(:definitions)
            model.definitions.each do |defn|
              next unless defn && defn.valid? && module_definition?(defn)
              return defn if find_instance(defn.entities, 'ISOframe Right-hand Return')
            end
            nil
          rescue StandardError
            nil
          end

          def find_instance(entities, name)
            entities.grep(Sketchup::ComponentInstance).find do |ent|
              ent.valid? && ent.name.to_s == name
            end
          end

          def find_named_child(entities, name)
            hit = find_instance(entities, name)
            return hit if hit
            entities.find do |ent|
              next false unless ent && ent.valid?
              label = ent.respond_to?(:name) ? ent.name.to_s : ''
              label = ent.definition.name.to_s if label.empty? && ent.respond_to?(:definition) && ent.definition
              label == name || label.start_with?("#{name}#")
            end
          rescue StandardError
            nil
          end

          def copy_outline!(defn, src)
            draw_outline!(defn, src)
          end

          # Door rectangle and header rectangle, 1 mm off the outer door face.
          # The lines stay in the room definition, so a move or a height
          # change keeps them on the module.
          def draw_outline!(defn, src = nil)
            return unless defn
            defn.entities.grep(Sketchup::Group).each do |group|
              next unless group && group.valid? && group.name.to_s == GROUP_OUTLINE
              group.erase! if group.valid?
            end
            door = find_instance(defn.entities, UniversalDoor::INSTANCE_NAME)
            ret = find_instance(defn.entities, 'ISOframe Right-hand Return')
            x = door_face_proud_x(ret)
            y0, y1, z_bot, z_door, z_top = outline_span(door, ret, src)
            return unless x && y0 && y1 && z_top
            group = defn.entities.add_group
            group.name = GROUP_OUTLINE
            add_outline_rect!(group, x, y0, y1, z_bot, z_door)
            add_outline_rect!(group, x, y0, y1, z_door, z_top)
            show_outline_group!(group)
            group
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage door outline failed: #{e.message}"
            nil
          end

          def door_face_proud_x(ret)
            group = named_child(ret, LeftReturn::GROUP_GRAPHIC_RETURN_RIGHT)
            return (903.0 + OUTLINE_PROUD_MM).mm unless group && ret
            tr = ret.transformation * group.transformation
            xs = (0..7).map { |i| group.bounds.corner(i).transform(tr).x }
            xs.max + OUTLINE_PROUD_MM.mm
          rescue StandardError
            (903.0 + OUTLINE_PROUD_MM).mm
          end

          def outline_span(door, ret, src)
            if door && door.valid?
              bb = door.bounds
              y0 = bb.min.y
              y1 = bb.max.y
              z_bot = bb.min.z
              z_bot = 10.mm if z_bot < 0
            else
              y0 = 403.35.mm
              y1 = 1403.35.mm
              z_bot = 10.mm
            end
            # Move the door outline 10 mm up and shorten it by 10 mm.
            # The top stays at 2000 mm. The door itself is not moved.
            z_bot = z_bot + DOOR_OUTLINE_LIFT_MM.mm
            z_door = DOOR_TOP_MM.mm
            z_top = nil
            graphic = named_child(ret, LeftReturn::GROUP_GRAPHIC_RETURN_RIGHT) if ret
            if graphic && ret
              tr = ret.transformation * graphic.transformation
              z_top = (0..7).map { |i| graphic.bounds.corner(i).transform(tr).z }.max
            end
            z_top ||= AUTHORED_TOP_MM.mm
            [y0, y1, z_bot, z_door, z_top]
          end

          def add_outline_rect!(group, x, y0, y1, z0, z1)
            return unless group && (z1 - z0).abs > 1.mm && (y1 - y0).abs > 1.mm
            pts = [
              Geom::Point3d.new(x, y0, z0),
              Geom::Point3d.new(x, y1, z0),
              Geom::Point3d.new(x, y1, z1),
              Geom::Point3d.new(x, y0, z1)
            ]
            4.times { |i| group.entities.add_line(pts[i], pts[(i + 1) % 4]) }
          end

          def show_outline!(defn)
            return unless defn
            group = defn.entities.grep(Sketchup::Group).find { |g| g.valid? && g.name.to_s == GROUP_OUTLINE }
            group = draw_outline!(defn) unless group && group.entities.grep(Sketchup::Edge).any?
            show_outline_group!(group)
          end

          def show_outline_group!(group)
            return unless group && group.valid?
            group.hidden = false if group.respond_to?(:hidden=)
            group.entities.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              edge.hidden = false
              edge.soft = false
              edge.smooth = false
            end
          end

          # Finish the return before the door. The first 400 mm is already in
          # the drawing. A vertical post closes that piece. Any extra width is
          # built from 1000, 750, 500, and 250 mm extensions, each closed by a post.
          def build_return_bays!(ret, door_face_mm)
            return unless ret && ret.definition
            gap = door_face_mm.to_f - DOOR_MM
            bays = return_bays(gap)
            post_src = named_child(ret, 'FabricPost_f0')
            rail_src = named_child(ret, 'FabricRailTop_R')
            along = 0.0
            bays.each_with_index do |bay, index|
              along += bay.to_f
              if post_src && post_src.respond_to?(:copy)
                post = post_src.copy
                post.name = "StorageReturnPost_#{index}"
                # Same far post as the right-hand return: 37 mm square, outer
                # face on the outside edge of this bay, running top to bottom.
                centre_y = C::HALF_POST_MM - along
                post.transform!(Geom::Transformation.translation(Geom::Vector3d.new(0, centre_y.mm, 0)))
              end
              next if index.zero?
              next unless rail_src && rail_src.respond_to?(:copy)
              rail = rail_src.copy
              rail.name = "StorageReturnRail_#{index}"
              factor = bay.to_f / GAP_MM
              rail.transform!(Geom::Transformation.scaling(Geom::Point3d.new(0, 0, 0), 1, factor, 1))
              start = along - bay.to_f
              rail.transform!(Geom::Transformation.translation(Geom::Vector3d.new(0, -start.mm, 0)))
            end
          end

          def named_child(inst, name)
            return nil unless inst && inst.definition
            inst.definition.entities.find do |ent|
              next false unless ent && ent.valid?
              label = ent.respond_to?(:name) ? ent.name.to_s : ''
              label = ent.definition.name.to_s if label.empty? && ent.respond_to?(:definition) && ent.definition
              label == name
            end
          end

          def apply_front!(ret, front_mm)
            delta = front_mm.to_f - FRONT_MM
            return if delta.abs < 0.05
            factor = front_mm.to_f / FRONT_MM
            %w[FabricRailTop FabricRailBot_front FabricGraphic FabricBrace_f0_0 FabricBrace_f0_1].each do |name|
              scale_axis!(named_child(ret, name), :x, 0.0, factor)
            end
            shift = Geom::Transformation.translation(Geom::Vector3d.new(delta.mm, 0, 0))
            %w[FabricPost_f1 FabricFoot_f1].each do |name|
              child = named_child(ret, name)
              child.transform!(shift) if child
            end
          end

          # Only the gap between the corner and the door grows. The door stays
          # 1000 mm and moves outward with the free end of the door face.
          def apply_door_face!(ret, door, defn, door_face_mm)
            extra = door_face_mm.to_f - DOOR_FACE_MM
            return if extra.abs < 0.05
            face_factor = door_face_mm.to_f / DOOR_FACE_MM
            scale_axis!(named_child(ret, 'FabricGraphicReturnRight'), :y, corner_y(named_child(ret, 'FabricGraphicReturnRight')), face_factor)
            # The 400 mm rail stays 400 mm. Extra width is built as its own
            # extension rails. Braces are rebuilt to the return-module rules.
            # In the drawing the door face runs along module +Y. Extra width
            # moves the door and its outline outward. The door stays 1000 mm.
            move = Geom::Transformation.translation(Geom::Vector3d.new(0, extra.mm, 0))
            door.transform!(move) if door
            draw_outline!(defn)
          end

          def corner_y(group)
            return 0.0 unless group
            group.bounds.max.y
          end

          def apply_height!(ret, door, defn, height_key)
            new_top = graphic_top_mm(height_key)
            apply_door_height!(door, new_top)
            return if (new_top - AUTHORED_TOP_MM).abs < 0.05
            %w[FabricPost_f0 FabricPost_f1 FabricGraphic FabricGraphicReturnRight].each do |name|
              stretch_top!(named_child(ret, name), AUTHORED_TOP_MM, new_top)
            end
            lift_to_top!(named_child(ret, 'FabricRailTop'), AUTHORED_TOP_MM, new_top)
            # FabricRailTop_R holds both the top beam and the bottom beam.
            # Stretching that group from the floor makes those 37 mm beams
            # taller. Move only the top beam, and keep both beams 37 mm.
            fit_return_beams!(named_child(ret, 'FabricRailTop_R'), new_top)
            ret.definition.entities.each do |ent|
              next unless ent && ent.valid? && ent.respond_to?(:name)
              name = ent.name.to_s
              if name.start_with?('StorageReturnPost_')
                stretch_top!(ent, AUTHORED_TOP_MM, new_top)
              elsif name.start_with?('StorageReturnRail_')
                fit_return_beams!(ent, new_top)
              end
            end
          end

          # The door stays 2000 mm. The overhead panel and its top beam follow
          # the selected height, including when that height is reduced.
          # The drawing door is Midi, so its upper frame has no brace.
          # Super Maxi and Ultra Maxi fabric walls carry a brace above the
          # door. Put that same brace on the storage door header.
          def fit_upper_braces!(door, height_key)
            return unless door && door.definition
            upper = door.definition.entities.grep(Sketchup::Group).find do |group|
              group && group.valid? && group.name.to_s == UniversalDoor::GROUP_UPPER
            end
            return unless upper
            ents = upper.entities
            doomed = []
            ents.each do |ent|
              next unless ent && ent.valid?
              name = ent.respond_to?(:name) ? ent.name.to_s : ''
              doomed << ent if name.start_with?('FabricBrace_upper_') || name.start_with?("#{C::GROUP_BRACE}_upper_")
            end
            doomed.each { |ent| ent.erase! if ent.valid? }
            sole = C::GRAPHIC_Z_BOT_MM
            tip = Geometry.post_tip_mm(height_key) + sole
            centres = Geometry.fixed_post_centres_mm(UniversalDoor::WIDTH_MM)
            Geometry.brace_z_list(height_key).each_with_index do |z_mm, zi|
              next if z_mm <= UniversalDoor::DOOR_HEIGHT_MM + C::POST_MM
              next if z_mm >= tip - C::POST_MM
              Geometry.add_brace!(ents, centres.first.mm, centres.last.mm, z_mm, "#{C::GROUP_BRACE}_upper_#{zi}")
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage upper brace failed: #{e.message}"
            nil
          end

          def apply_door_height!(door, new_top_mm)
            return unless door && door.definition
            upper = door.definition.entities.grep(Sketchup::Group).find do |group|
              group && group.valid? && group.name.to_s == UniversalDoor::GROUP_UPPER
            end
            return unless upper
            %w[FabricPost_upper_0 FabricPost_upper_1 FabricGraphic].each do |name|
              child = upper.entities.find { |ent| ent.respond_to?(:name) && ent.name.to_s == name }
              stretch_to_top!(child, new_top_mm)
            end
            top_rail = upper.entities.find { |ent| ent.respond_to?(:name) && ent.name.to_s == 'FabricRailTop' }
            seat_top_beam!(top_rail, new_top_mm)
          end

          def stretch_to_top!(group, new_top_mm)
            return unless group && group.valid?
            z0 = group.bounds.min.z
            z1 = group.bounds.max.z
            return if (z1 - z0).abs < 0.1.mm
            target = new_top_mm.to_f.mm
            return if (z1 - target).abs < 0.05.mm
            factor = (target - z0) / (z1 - z0)
            group.transform!(Geom::Transformation.scaling(Geom::Point3d.new(0, 0, z0), 1, 1, factor))
          end

          def erase_hinges!(door)
            return unless door && door.definition
            doomed = []
            door.definition.entities.each do |ent|
              next unless ent && ent.valid?
              name = ent.respond_to?(:name) ? ent.name.to_s : ''
              defn_name = ent.respond_to?(:definition) && ent.definition ? ent.definition.name.to_s : ''
              doomed << ent if name == UniversalDoor::GROUP_HINGE || defn_name == 'ISOframe Universal Door Hinge'
            end
            doomed.each { |ent| ent.erase! if ent.valid? }
          rescue StandardError
            nil
          end

          # One 37 mm square beam across the top of each extension, the full
          # width of that extension. The copied return rail keeps the bottom beam.
          def add_extension_top_beams!(ret, door_face_mm, height_key)
            return unless ret && ret.definition
            gap = door_face_mm.to_f - DOOR_MM
            bays = return_bays(gap)
            top = graphic_top_mm(height_key)
            along = 0.0
            bays.each_with_index do |bay, index|
              start = along
              along += bay.to_f
              next if index.zero?
              rail = named_child(ret, "StorageReturnRail_#{index}")
              strip_copied_top_beam!(rail)
              y_far = (C::HALF_POST_MM - along).mm
              y_near = (C::HALF_POST_MM - start).mm
              Geometry.add_box!(
                ret.definition.entities,
                Geom::Point3d.new(0, y_far, (top - C::POST_MM).mm),
                Geom::Point3d.new(C::POST_MM.mm, y_near, top.mm),
                Sketchup::Color.new(*C::POST_RGB),
                "StorageReturnTop_#{index}"
              )
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage extension top beam failed: #{e.message}"
            nil
          end

          def strip_copied_top_beam!(group)
            return unless group && group.valid? && group.respond_to?(:entities)
            doomed = []
            group.entities.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              doomed << edge if edge.vertices.any? { |vertex| vertex.position.z.to_mm > 1000.0 }
            end
            group.entities.erase_entities(doomed) unless doomed.empty?
          rescue StandardError
            nil
          end

          # The 400 mm return keeps only the top beam and the bottom beam.
          # A leftover 37 mm beam between them is removed. The 12.5 mm braces stay.
          def remove_stray_return_beams!(ret, height_key)
            return unless ret && ret.definition
            top = graphic_top_mm(height_key)
            rail = named_child(ret, 'FabricRailTop_R')
            strip_middle_beam!(rail, top)
            doomed = []
            ret.definition.entities.each do |ent|
              next unless ent && ent.valid? && ent.respond_to?(:bounds)
              name = ent.respond_to?(:name) ? ent.name.to_s : ''
              next if name.start_with?('StorageBrace_') || name.start_with?('FabricBrace_')
              next if name == 'FabricRailTop_R' || name.start_with?('StorageReturnRail_') || name.start_with?('StorageReturnTop_')
              bb = ent.bounds
              tall = (bb.max.z - bb.min.z).to_mm
              long = (bb.max.y - bb.min.y).to_mm
              next unless (tall - C::POST_MM).abs < 2.0
              next unless long > 300.0 && long < 450.0
              mid = ((bb.min.z + bb.max.z) / 2.0).to_mm
              next unless mid > 80.0 && mid < (top - C::POST_MM - 2.0)
              doomed << ent
            end
            doomed.each { |ent| ent.erase! if ent.valid? }
          rescue StandardError => e
            puts "[ISOframe][Fabric] stray return beam failed: #{e.message}"
            nil
          end

          def strip_middle_beam!(group, top_mm)
            return unless group && group.valid? && group.respond_to?(:entities)
            # Only a beam that sits wholly between the bottom beam and the top
            # beam. A partial erase of either 37 mm beam leaves a broken rail.
            # The beam beside the door stays even when the height drops and
            # that beam has not yet moved up to the new top.
            floor = C::POST_MM + 2.0
            rail_top = group.bounds.max.z.to_mm
            ceiling = [top_mm.to_f, rail_top].max - C::POST_MM - 2.0
            keep_above = rail_top - C::POST_MM - 2.0
            doomed = []
            group.entities.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              zs = edge.vertices.map { |vertex| vertex.position.z.to_mm }
              next if zs.empty?
              next if zs.max >= keep_above
              # A bottom-beam edge stays, even when one end sits a little high.
              next if zs.min <= floor
              next unless zs.all? { |z| z > floor && z < ceiling }
              doomed << edge
            end
            group.entities.erase_entities(doomed) unless doomed.empty?
          rescue StandardError
            nil
          end

          def seat_top_beam!(group, new_top_mm)
            return unless group && group.valid?
            current_top = group.bounds.max.z.to_mm
            delta = (new_top_mm.to_f - current_top).mm
            return if delta.abs < 0.05.mm
            group.transform!(Geom::Transformation.translation(Geom::Vector3d.new(0, 0, delta)))
          end

          # The door line stays at 2000 mm. Only the marks at the top of the
          # panel follow Midi, Maxi, Super Maxi, and Ultra Maxi.
          def lift_outline_top!(defn, new_top_mm)
            group = defn.entities.grep(Sketchup::Group).find { |g| g.valid? && g.name.to_s == GROUP_OUTLINE }
            return unless group
            delta = (new_top_mm - AUTHORED_TOP_MM).mm
            verts = []
            group.entities.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              edge.vertices.each do |vertex|
                next unless vertex && vertex.valid?
                next unless (vertex.position.z - AUTHORED_TOP_MM.mm).abs < 1.mm
                verts << vertex unless verts.include?(vertex)
              end
            end
            unless verts.empty?
              up = Geom::Transformation.translation(Geom::Vector3d.new(0, 0, delta))
              group.entities.transform_entities(up, verts)
            end
          rescue StandardError
            nil
          end

          def graphic_top_mm(height_key)
            key = height_key.to_s
            key = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(key)
            C::HEIGHTS_MM[key].to_f + C::GRAPHIC_TOP_ABOVE_POST_MM
          end

          def apply_hinge!(door, hinge)
            return unless door && door.definition
            return unless hinge.to_s == 'right'
            mid = (DOOR_MM / 2.0).mm
            mirror = Geom::Transformation.scaling(Geom::Point3d.new(mid, 0, 0), -1, 1, 1)
            door.definition.entities.each do |ent|
              next unless ent && ent.valid?
              name = ent.respond_to?(:name) ? ent.name.to_s : ''
              next unless name == UniversalDoor::GROUP_HINGE || name == UniversalDoor::GROUP_HANDLE
              ent.transform!(mirror)
            end
          end

          # 250 mm window, centred on the door. Centre is 1600 mm, so the base
          # sits about 1500 mm from the floor, the same as the earlier storage window.
          def cut_window!(ret, door)
            group = named_child(ret, LeftReturn::GROUP_GRAPHIC_RETURN_RIGHT)
            return unless group && door
            bb = door.bounds
            centre = Geom::Point3d.new(
              (bb.min.x + bb.max.x) / 2.0,
              (bb.min.y + bb.max.y) / 2.0,
              UniversalDoor::PORTHOLE_CENTRE_Z_MM.mm
            )
            local = centre.transform(ret.transformation.inverse)
            # Height stretch scales the graphic group. Bake that scale first,
            # then cut a true 250 mm circle so the window stays round.
            bake_group!(group)
            radius = (UniversalDoor::PORTHOLE_DIAMETER_MM / 2.0).mm
            faces = group.entities.grep(Sketchup::Face).select do |face|
              face.valid? && face.normal.x.abs > face.normal.y.abs && face.normal.x.abs > face.normal.z.abs
            end
            faces.each do |face|
              cut_round_hole!(group, face, local.y, UniversalDoor::PORTHOLE_CENTRE_Z_MM.mm, radius)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage door window failed: #{e.message}"
            nil
          end

          # Door-face fabric matches the framework: the entered door-face width
          # and the selected fabric height, including Maxi.
          def fit_door_face_fabric!(ret, door_face_mm, height_key)
            group = named_child(ret, LeftReturn::GROUP_GRAPHIC_RETURN_RIGHT)
            return unless group && group.valid?
            bake_group!(group)
            bb = group.bounds
            width = (bb.max.y - bb.min.y).to_mm
            height = (bb.max.z - bb.min.z).to_mm
            # A height drop must not leave the door face without its graphic.
            return if width < 1.0 || height < 1.0
            y_factor = door_face_mm.to_f / width
            z_top = graphic_top_mm(height_key)
            z_bot = bb.min.z.to_mm
            z_factor = (z_top - z_bot) / height
            origin = Geom::Point3d.new(0, bb.max.y, bb.min.z)
            group.entities.transform_entities(
              Geom::Transformation.scaling(origin, 1.0, y_factor, z_factor),
              group.entities.to_a
            )
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage door-face fabric failed: #{e.message}"
            nil
          end

          def bake_group!(group)
            return unless group && group.valid?
            tr = group.transformation
            return if tr.identity?
            group.entities.transform_entities(tr, group.entities.to_a)
            group.transformation = Geom::Transformation.new
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage graphic bake failed: #{e.message}"
            nil
          end

          def cut_round_hole!(group, face, cy, cz, radius)
            return unless group && face && face.valid?
            cx = face.vertices.first.position.x
            edges = group.entities.add_circle(Geom::Point3d.new(cx, cy, cz), face.normal, radius, 32)
            disk = Array(edges).flat_map { |edge| edge.faces }.select do |item|
              item && item.valid? && item.area < (Math::PI * radius * radius * 1.2)
            end.min_by(&:area)
            disk.erase! if disk && disk.valid?
          end

          def print_face(group, thin_axis, outward_sign)
            faces = group.entities.grep(Sketchup::Face).select { |face| face.valid? }
            return nil if faces.empty?
            faces.max_by do |face|
              pts = face.vertices.map(&:position)
              centre = pts.map { |pt| thin_axis == :y ? pt.y.to_f : pt.x.to_f }.inject(0.0, :+) / pts.size
              centre * outward_sign.to_f
            end
          end

          def scale_axis!(group, axis, anchor, factor)
            return unless group && group.valid?
            return if (factor - 1.0).abs < 1e-6
            origin = if axis == :x
                       Geom::Point3d.new(anchor, 0, 0)
                     else
                       Geom::Point3d.new(0, anchor, 0)
                     end
            sx = axis == :x ? factor : 1.0
            sy = axis == :y ? factor : 1.0
            group.transform!(Geom::Transformation.scaling(origin, sx, sy, 1.0))
          end

          # Keep the return top and bottom beams 37 mm, matching the rest of
          # the fabric system. Only the top beam moves with the fabric height.
          # The beam beside the door is the highest beam in the rail, even
          # when a previous height left it away from the authored Midi top.
          def fit_return_beams!(group, new_top_mm)
            return unless group && group.valid? && group.respond_to?(:entities)
            top_target = new_top_mm.to_f
            under_target = top_target - C::POST_MM
            verts = []
            group.entities.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              edge.vertices.each do |vertex|
                next unless vertex && vertex.valid?
                verts << vertex unless verts.include?(vertex)
              end
            end
            return if verts.empty?
            current_top = verts.map { |vertex| vertex.position.z.to_mm }.max
            top_verts = verts.select { |vertex| vertex.position.z.to_mm >= (current_top - 1.5) }
            under_verts = verts.select do |vertex|
              z_mm = vertex.position.z.to_mm
              z_mm < (current_top - 1.5) && z_mm >= (current_top - C::POST_MM - 2.0)
            end
            unless top_verts.empty?
              delta = (top_target - current_top).mm
              group.entities.transform_entities(Geom::Transformation.translation(Geom::Vector3d.new(0, 0, delta)), top_verts) unless delta.abs < 0.05.mm
            end
            unless under_verts.empty?
              sample = under_verts.map { |vertex| vertex.position.z.to_mm }.max
              delta = (under_target - sample).mm
              group.entities.transform_entities(Geom::Transformation.translation(Geom::Vector3d.new(0, 0, delta)), under_verts) unless delta.abs < 0.05.mm
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage return beams failed: #{e.message}"
            nil
          end

          # After the height is set, the top beam on the door side of the
          # return stays at that height and stays 37 mm thick.
          def keep_side_top_beam!(ret, height_key)
            return unless ret && ret.definition
            top = graphic_top_mm(height_key)
            rail = named_child(ret, 'FabricRailTop_R')
            fit_return_beams!(rail, top) if rail
            # Extension rails keep only the bottom beam. Their top is a
            # separate 37 mm beam, so do not treat that bottom rail as the
            # door-side top beam.
            ret.definition.entities.grep(Sketchup::Group).each do |group|
              next unless group && group.valid? && group.name.to_s.start_with?('StorageReturnTop_')
              seat_top_beam!(group, top)
            end
            fit_return_beams!(rail, top) if rail && (rail.bounds.max.z.to_mm - top).abs > 2.0
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage side top beam failed: #{e.message}"
            nil
          end

          # Front and return braces follow the right-hand return module:
          # 12.5 mm round braces between post centres, at the fabric brace heights.
          def rebuild_braces!(ret, front_mm, door_face_mm, height_key)
            return unless ret && ret.definition
            ents = ret.definition.entities
            doomed = []
            ents.each do |ent|
              next unless ent && ent.valid?
              name = ent.respond_to?(:name) ? ent.name.to_s : ''
              defn_name = ent.respond_to?(:definition) && ent.definition ? ent.definition.name.to_s : ''
              label = name.empty? ? defn_name : name
              doomed << ent if label.start_with?('FabricBrace_') || label.start_with?('StorageBrace_')
            end
            doomed.each { |ent| ent.erase! if ent.valid? }
            tip = graphic_top_mm(height_key)
            zs = Geometry.brace_z_list(height_key)
            front = front_mm.to_f
            front_centres = [C::HALF_POST_MM, front - C::HALF_POST_MM]
            zs.each_with_index do |z_mm, zi|
              next if z_mm >= tip
              Geometry.add_brace!(
                ents, front_centres.first.mm, front_centres.last.mm, z_mm,
                "StorageBrace_f_#{zi}"
              )
            end
            gap = door_face_mm.to_f - DOOR_MM
            centres = [0.0]
            along = 0.0
            return_bays(gap).each do |bay|
              along += bay.to_f
              centres << (C::HALF_POST_MM - along)
            end
            ordered = centres.sort
            (0...(ordered.size - 1)).each do |i|
              zs.each_with_index do |z_mm, zi|
                next if z_mm >= tip
                LeftReturn.add_brace_y!(
                  ents, C::HALF_POST_MM, ordered[i], ordered[i + 1], z_mm,
                  "StorageBrace_R#{i}_#{zi}"
                )
              end
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage braces failed: #{e.message}"
            nil
          end

          # Super Maxi keeps the 900 mm brace and the 2100 mm brace.
          # An extra brace sitting just below the upper brace is removed.
          def drop_extra_super_maxi_braces!(ret, door, height_key)
            return unless height_key.to_s == 'super_maxi'
            keep = Geometry.brace_z_list('super_maxi')
            [ret, door].each do |host|
              next unless host && host.definition
              drop_unlisted_braces!(host.definition.entities, keep)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] Super Maxi extra brace failed: #{e.message}"
            nil
          end

          def drop_unlisted_braces!(ents, keep)
            return unless ents
            doomed = []
            ents.each do |ent|
              next unless ent && ent.valid?
              name = ent.respond_to?(:name) ? ent.name.to_s : ''
              # Graphics, outlines, and posts are not braces. Walking into a
              # graphic group treated its long edges as braces and erased the
              # Super Maxi sheet. Rails are walked, because a fine leftover
              # brace can sit inside the rail, but the rail itself stays.
              rail = name.start_with?('FabricRail') || name.start_with?('StorageReturnRail_')
              next if graphic_or_frame?(name) && !rail
              if ent.respond_to?(:definition) && ent.definition
                drop_unlisted_braces!(ent.definition.entities, keep)
              elsif ent.is_a?(Sketchup::Group)
                drop_unlisted_braces!(ent.entities, keep)
              end
              next if rail
              next unless brace_piece?(ent) || fine_brace_piece?(ent)
              z = ((ent.bounds.min.z + ent.bounds.max.z) / 2.0).to_mm
              listed = keep.any? { |want| (z - want.to_f).abs <= 8.0 }
              doomed << ent unless listed
            end
            doomed.each { |ent| ent.erase! if ent.valid? }
          end

          # Every storage height keeps only the braces listed for that height.
          # A fine leftover just above the middle beam is removed on both hands.
          def drop_listed_height_braces!(ret, door, height_key)
            keep = Geometry.brace_z_list(height_key)
            [ret, door].each do |host|
              next unless host && host.definition
              drop_unlisted_braces!(host.definition.entities, keep)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage brace cleanup failed: #{e.message}"
            nil
          end

          def graphic_or_frame?(name)
            text = name.to_s
            text.start_with?('FabricGraphic') || text.start_with?('FabricPost') ||
              text.start_with?('FabricRail') || text.start_with?('StorageReturn') ||
              text.start_with?('StorageDoor') || text == GROUP_OUTLINE
          end

          def brace_piece?(ent)
            return false unless ent && ent.respond_to?(:bounds)
            return false if ent.is_a?(Sketchup::Face) || ent.is_a?(Sketchup::Edge)
            return false unless ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
            name = ent.respond_to?(:name) ? ent.name.to_s : ''
            defn_name = ent.respond_to?(:definition) && ent.definition ? ent.definition.name.to_s : ''
            label = name.empty? ? defn_name : name
            return false if graphic_or_frame?(label)
            return true if label.start_with?('FabricBrace') || label.start_with?('StorageBrace_')
            bb = ent.bounds
            spans = [
              (bb.max.x - bb.min.x).to_mm,
              (bb.max.y - bb.min.y).to_mm,
              (bb.max.z - bb.min.z).to_mm
            ].sort
            spans[0] <= (C::BRACE_DIAMETER_MM + 1.5) &&
              spans[1] <= (C::BRACE_DIAMETER_MM + 1.5) &&
              spans[2] >= 200.0
          rescue StandardError
            false
          end

          # A leftover thinner than a brace, including the fine centre-pole
          # piece that shows in the 400 mm return.
          def fine_brace_piece?(ent)
            return false unless ent && ent.respond_to?(:bounds)
            return false if ent.is_a?(Sketchup::Face) || ent.is_a?(Sketchup::Edge)
            return false unless ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
            name = ent.respond_to?(:name) ? ent.name.to_s : ''
            return false if graphic_or_frame?(name)
            bb = ent.bounds
            spans = [
              (bb.max.x - bb.min.x).to_mm,
              (bb.max.y - bb.min.y).to_mm,
              (bb.max.z - bb.min.z).to_mm
            ].sort
            spans[0] < (C::BRACE_DIAMETER_MM - 0.4) &&
              spans[1] <= (C::BRACE_DIAMETER_MM + 1.5) &&
              spans[2] >= 80.0
          rescue StandardError
            false
          end

          # A beam in the 400 mm return that is thinner than a brace.
          # Ultra Maxi has shown one about 300 mm above the mid brace.
          # Midi, Maxi, and Super Maxi keep the beams they already have
          # unless a leftover is thinner than the 12.5 mm brace.
          def remove_narrow_return_beams!(ret, height_key)
            return unless ret && ret.definition
            top = graphic_top_mm(height_key)
            doomed = []
            ret.definition.entities.each do |ent|
              next unless ent && ent.valid? && ent.respond_to?(:bounds)
              name = ent.respond_to?(:name) ? ent.name.to_s : ''
              next if name.start_with?('FabricGraphic') || name.start_with?('StorageBrace_')
              next if name.start_with?('FabricBrace_') || name == GROUP_OUTLINE
              next if name.start_with?('FabricPost') || name.start_with?('FabricRail')
              next if name.start_with?('StorageReturnPost_') || name.start_with?('StorageReturnRail_')
              next if name.start_with?('StorageReturnTop_') || name.start_with?('FabricFoot')
              bb = ent.bounds
              spans = [
                (bb.max.x - bb.min.x).to_mm,
                (bb.max.y - bb.min.y).to_mm,
                (bb.max.z - bb.min.z).to_mm
              ].sort
              next unless spans[0] < (C::BRACE_DIAMETER_MM - 0.4)
              next unless spans[2] >= 200.0
              mid_z = ((bb.min.z + bb.max.z) / 2.0).to_mm
              next unless mid_z > 80.0 && mid_z < (top - 40.0)
              # The 400 mm return sits on the door-face side of the corner.
              next unless bb.max.x.to_mm > 800.0
              doomed << ent
            end
            doomed.each { |ent| ent.erase! if ent.valid? }
            ret.definition.entities.grep(Sketchup::Group).each do |group|
              next unless group && group.valid?
              name = group.name.to_s
              next if name.start_with?('FabricGraphic') || name.start_with?('StorageBrace_')
              next unless name.start_with?('FabricRail') || name.start_with?('StorageReturnRail_')
              strip_narrow_rail_bits!(group, top)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] narrow return beam cleanup failed: #{e.message}"
            nil
          end

          # A rail group can hold a leftover thinner than a brace. Drop those
          # edges only when the whole piece is thinner than 12.5 mm.
          def strip_narrow_rail_bits!(group, top_mm)
            return unless group && group.valid?
            bb = group.bounds
            spans = [
              (bb.max.x - bb.min.x).to_mm,
              (bb.max.y - bb.min.y).to_mm,
              (bb.max.z - bb.min.z).to_mm
            ].sort
            return unless spans[0] < (C::BRACE_DIAMETER_MM - 0.4) && spans[2] >= 200.0
            mid_z = ((bb.min.z + bb.max.z) / 2.0).to_mm
            return unless mid_z > 80.0 && mid_z < (top_mm.to_f - 40.0)
            group.erase! if group.valid?
          rescue StandardError
            nil
          end

          # Ultra Maxi must not keep a pole thinner than half a brace.
          # Graphics stay: they are 2 mm sheets, not poles.
          def remove_thin_poles!(ret)
            return unless ret && ret.definition
            doomed = []
            ret.definition.entities.each do |ent|
              next unless ent && ent.valid? && ent.respond_to?(:bounds)
              name = ent.respond_to?(:name) ? ent.name.to_s : ''
              next if name.start_with?('FabricGraphic') || name.start_with?('StorageBrace_')
              next if name == GROUP_OUTLINE
              bb = ent.bounds
              spans = [
                (bb.max.x - bb.min.x).to_mm,
                (bb.max.y - bb.min.y).to_mm,
                (bb.max.z - bb.min.z).to_mm
              ].sort
              next unless spans[0] >= 2.5 && spans[0] <= 6.5
              next unless spans[2] >= 200.0
              doomed << ent
            end
            doomed.each { |ent| ent.erase! if ent.valid? }
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage thin pole cleanup failed: #{e.message}"
            nil
          end

          # The 400 mm return and each extension keep a full 37 mm bottom beam.
          # A partial beam is replaced. This runs on both hands.
          def restore_bottom_beams!(ret)
            return unless ret && ret.definition
            rails = []
            rail = named_child(ret, 'FabricRailTop_R')
            rails << rail if rail
            ret.definition.entities.grep(Sketchup::Group).each do |group|
              next unless group && group.valid?
              rails << group if group.name.to_s.start_with?('StorageReturnRail_')
            end
            rails.each do |group|
              strip_rail_leftovers!(group) if group.name.to_s.start_with?('StorageReturnRail_')
              restore_rail_bottom!(group)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage bottom beam repair failed: #{e.message}"
            nil
          end

          # An extension rail keeps only the bottom beam. A fine leftover
          # above that beam is removed.
          def strip_rail_leftovers!(rail)
            return unless rail && rail.valid? && rail.respond_to?(:entities)
            zs = []
            rail.entities.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              edge.vertices.each { |vertex| zs << vertex.position.z.to_mm if vertex && vertex.valid? }
            end
            return if zs.empty?
            floor = zs.min + C::POST_MM + 2.0
            doomed = []
            rail.entities.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              next unless edge.vertices.all? { |vertex| vertex.position.z.to_mm > floor }
              doomed << edge
            end
            rail.entities.erase_entities(doomed) unless doomed.empty?
          rescue StandardError
            nil
          end

          def restore_rail_bottom!(rail)
            return unless rail && rail.valid? && rail.respond_to?(:entities)
            pts = []
            rail.entities.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              edge.vertices.each { |vertex| pts << vertex.position if vertex && vertex.valid? }
            end
            return if pts.empty?
            xs = pts.map { |pt| pt.x.to_mm }
            ys = pts.map { |pt| pt.y.to_mm }
            zs = pts.map { |pt| pt.z.to_mm }
            x0, x1 = xs.min, xs.max
            y0, y1 = ys.min, ys.max
            z0 = zs.min
            along_y = (y1 - y0) >= (x1 - x0)
            span = along_y ? (y1 - y0) : (x1 - x0)
            return if span < 80.0
            band = pts.select { |pt| pt.z.to_mm <= (z0 + C::POST_MM + 2.0) }
            covered = bottom_coverage(band, along_y, along_y ? y0 : x0, span)
            return if covered >= 0.92
            doomed = []
            rail.entities.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              next unless edge.vertices.all? { |vertex| vertex.position.z.to_mm <= (z0 + C::POST_MM + 2.0) }
              doomed << edge
            end
            rail.entities.erase_entities(doomed) unless doomed.empty?
            z_bot = z0.mm
            z_top = (z0 + C::POST_MM).mm
            if along_y
              pmin = Geom::Point3d.new(x0.mm, y0.mm, z_bot)
              pmax = Geom::Point3d.new(x1.mm, y1.mm, z_top)
            else
              pmin = Geom::Point3d.new(x0.mm, y0.mm, z_bot)
              pmax = Geom::Point3d.new(x1.mm, y1.mm, z_top)
            end
            Geometry.add_box!(rail.entities, pmin, pmax, Sketchup::Color.new(*C::POST_RGB), 'StorageBottomBeam')
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage rail bottom repair failed: #{e.message}"
            nil
          end

          def bottom_coverage(points, along_y, start_mm, span_mm)
            return 0.0 if points.nil? || points.empty? || span_mm <= 0.0
            bins = 20
            hit = Array.new(bins, false)
            points.each do |pt|
              along = along_y ? pt.y.to_mm : pt.x.to_mm
              index = (((along - start_mm) / span_mm) * bins).floor
              index = 0 if index < 0
              index = bins - 1 if index >= bins
              hit[index] = true
            end
            hit.count(true).to_f / bins
          end

          def stretch_top!(group, old_top_mm, new_top_mm)
            return unless group && group.valid?
            z0 = group.bounds.min.z
            z1 = group.bounds.max.z
            return if (z1 - z0).abs < 0.1.mm
            target = new_top_mm.mm
            factor = (target - z0) / (z1 - z0)
            group.transform!(Geom::Transformation.scaling(Geom::Point3d.new(0, 0, z0), 1, 1, factor))
          end

          def stretch_from!(group, base_mm, old_top_mm, new_top_mm)
            return unless group && group.valid?
            base = base_mm.mm
            old_span = old_top_mm.mm - base
            return if old_span.abs < 0.1.mm
            factor = (new_top_mm.mm - base) / old_span
            group.transform!(Geom::Transformation.scaling(Geom::Point3d.new(0, 0, base), 1, 1, factor))
          end

          def lift_to_top!(group, old_top_mm, new_top_mm)
            return unless group && group.valid?
            delta = (new_top_mm - old_top_mm).mm
            group.transform!(Geom::Transformation.translation(Geom::Vector3d.new(0, 0, delta)))
          end

          class PlaceTool
            def initialize(choice)
              @choice = choice
            end

            def activate
              @ip = Sketchup::InputPoint.new
              update_status
            end

            def deactivate(view)
              view.invalidate if view
            end

            def resume(view)
              update_status
              view.invalidate if view
            end

            def onCancel(_reason, view)
              view.invalidate if view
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
              side = @choice[:hinge].to_s == 'right' ? 'hinge right' : 'hinge left'
              title = StorageDrawing.room_title(@choice)
              Sketchup.status_text =
                "#{title}: click floorspace to place, #{side}. Esc cancels."
            end

            def place_at(point)
              return unless License.require_active!
              return unless Floorspace.require_defined!
              model = Sketchup.active_model
              title = StorageDrawing.room_title(@choice)
              model.start_operation(title, true)
              begin
                inst = StorageDrawing.place!(model, point, @choice)
                model.selection.clear
                model.selection.add(inst) if inst && inst.valid?
                Sketchup.status_text = "#{title} placed."
                model.commit_operation
              rescue StandardError => e
                model.abort_operation
                UI.messagebox("#{title} failed:\n#{e.message}")
              end
            end
          end
        end
      end
    end
  end
end
