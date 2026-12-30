# frozen_string_literal: true
# Storage rooms. A left-hand room is a left-hand return with the universal
# door on the free end of the 400 mm return. A right-hand room is the same
# with a right-hand return. The return keeps its own size prompt, so the
# 900 mm wall and the 400 mm wall can be lengthened after place. The door
# stays on that free end when the return changes size.
# The door continues straight on from that free end, the same way as
# v0.1.245. The graphic faces the same outside as the short return.
# It is not turned to face the stand front, and it is not moved onto
# the opposite side of the return.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module StorageRoom
          module_function

          C = Products::Fabric::Constants

          KEY_ROOM = 'fabric_storage_room'
          KEY_HOST = 'fabric_storage_host'
          KEY_DOOR_PID = 'fabric_storage_door_pid'
          KEY_RETURN_PID = 'fabric_storage_return_pid'
          KEY_PARENT_PID = 'fabric_storage_parent_pid'

          def start!(kind = LeftReturn::KIND_LEFT)
            return false unless License.require_active!
            kind = LeftReturn.normalize_kind(kind)
            kind = LeftReturn::KIND_LEFT if kind == LeftReturn::KIND_BOTH
            # Both storage rooms are Richard's drawing, placed as one entity.
            # The left-hand room is that drawing reflected across the green plane.
            if defined?(StorageDrawing)
              return StorageDrawing.start!(kind == LeftReturn::KIND_RIGHT ? :right : :left)
            end
            hinge = prompt_hinge!(kind)
            return false unless hinge
            Sketchup.active_model.select_tool(PlaceTool.new(kind, hinge))
            true
          end

          def prompt_hinge!(kind)
            hinge_in = UI.inputbox(
              ['Hinge'],
              ['Hinge left'],
              ['Hinge left|Hinge right'],
              "#{room_name(kind)} — hinge"
            )
            return nil unless hinge_in
            hinge_in[0].to_s.downcase.include?('right') ? 'right' : 'left'
          end

          def room_name(kind)
            kind.to_s == LeftReturn::KIND_RIGHT ? 'Right-hand storage room' : 'Left-hand storage room'
          end

          def short_run(kind)
            kind.to_s == LeftReturn::KIND_RIGHT ? LeftReturn::RUN_RIGHT : LeftReturn::RUN_LEFT
          end

          def place!(model, point, kind, hinge)
            kind = LeftReturn.normalize_kind(kind)
            kind = LeftReturn::KIND_LEFT if kind == LeftReturn::KIND_BOTH
            hinge = hinge.to_s == 'right' ? 'right' : 'left'
            ret = LeftReturn.place!(
              model, point, kind, C::DEFAULT_HEIGHT,
              LeftReturn::FRONT_START_MM, LeftReturn::RETURN_START_MM, LeftReturn::RETURN_START_MM
            )
            raise 'Could not place the storage room return.' unless ret && ret.valid?
            ret.name = room_name(kind)
            door = UniversalDoor.place!(model, point, C::DEFAULT_HEIGHT, hinge, false)
            raise 'Could not place the storage room door.' unless door && door.valid?
            Attributes.set(ret, KEY_ROOM, kind)
            Attributes.set(door, KEY_ROOM, kind)
            attach_door!(ret, door)
            room = group!(model, ret, door, kind)
            ensure_door_upper!(room)
            room
          end

          def room?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            # A standalone universal door is a door, even when the hinge is left.
            # Only the grouped storage host is a storage room.
            return false if defined?(UniversalDoor) && UniversalDoor.door?(ent) &&
                            Attributes.get(ent, KEY_HOST).to_s != '1'
            Attributes.get(ent, KEY_HOST).to_s == '1'
          rescue StandardError
            false
          end

          def rooms_in_selection(model = Sketchup.active_model)
            out = []
            return out unless model
            model.selection.each do |ent|
              host = room?(ent) ? ent : parent_of(ent)
              out << host if host && host.valid? && !out.include?(host)
            end
            out
          rescue StandardError
            []
          end

          def group!(model, ret, door, kind)
            seq = Place.next_seq(model)
            defn = model.definitions.add("#{room_name(kind)} #{seq}")
            # Parent stays at identity so the nested return keeps the same
            # world transform the return tools already use.
            parent = model.active_entities.add_instance(defn, Geom::Transformation.new)
            parent.name = room_name(kind)
            nested_ret = defn.entities.add_instance(ret.definition, ret.transformation)
            nested_ret.name = ret.name
            copy_attrs!(ret, nested_ret)
            nested_door = defn.entities.add_instance(door.definition, door.transformation)
            nested_door.name = door.name
            copy_attrs!(door, nested_door)
            Attributes.set(parent, KEY_HOST, '1')
            Attributes.set(parent, KEY_ROOM, kind)
            Attributes.set(parent, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, LeftReturn.height_key(ret).to_s)
            Attributes.set(parent, Place::KEY_SEQ, seq)
            Attributes.set(nested_ret, KEY_PARENT_PID, pid_of(parent))
            Attributes.set(nested_door, KEY_PARENT_PID, pid_of(parent))
            Attributes.set(parent, KEY_RETURN_PID, pid_of(nested_ret))
            Attributes.set(parent, KEY_DOOR_PID, pid_of(nested_door))
            Attributes.set(nested_ret, KEY_DOOR_PID, pid_of(nested_door))
            Attributes.set(nested_door, KEY_RETURN_PID, pid_of(nested_ret))
            ret.erase! if ret.valid?
            door.erase! if door.valid?
            parent
          end

          def copy_attrs!(src, dest)
            return unless src && dest && src.attribute_dictionaries
            src.attribute_dictionaries.each do |dict|
              dict.each { |key, value| dest.set_attribute(dict.name, key, value) }
            end
          rescue StandardError
            nil
          end

          def nested_return(room)
            find_nested(room, KEY_RETURN_PID) || find_nested_flag(room, :return)
          end

          def nested_door(room)
            find_nested(room, KEY_DOOR_PID) || find_nested_flag(room, :door)
          end

          def find_nested(room, key)
            return nil unless room?(room)
            pid = Attributes.get(room, key).to_s
            return nil if pid.empty?
            room.definition.entities.grep(Sketchup::ComponentInstance).find do |ent|
              ent.valid? && pid_of(ent) == pid
            end
          rescue StandardError
            nil
          end

          def find_nested_flag(room, kind)
            return nil unless room?(room)
            room.definition.entities.grep(Sketchup::ComponentInstance).find do |ent|
              next false unless ent.valid?
              kind == :door ? UniversalDoor.door?(ent) : LeftReturn.return_module?(ent)
            end
          rescue StandardError
            nil
          end

          def parent_of(ent)
            return ent if room?(ent)
            return nil unless ent && ent.valid? && ent.model
            pid = Attributes.get(ent, KEY_PARENT_PID).to_s
            hosts = ent.model.active_entities.grep(Sketchup::ComponentInstance)
            unless pid.empty?
              hit = hosts.find { |host| host.valid? && room?(host) && pid_of(host) == pid }
              return hit if hit
            end
            hosts.find do |host|
              next false unless host.valid? && room?(host)
              nested_return(host) == ent || nested_door(host) == ent
            end
          rescue StandardError
            nil
          end

          # Height only. Widths and the door window stay as they are.
          def apply_height_only!(room, height_key)
            return false unless room && room.valid? && room?(room)
            height = height_key.to_s
            if defined?(StorageDrawing) && StorageDrawing.drawing?(room)
              choice = StorageDrawing.current_choice(room)
              choice[:height] = height
              room.make_unique if room.respond_to?(:make_unique)
              StorageDrawing.fill_room!(room, room.model, choice)
              Geometry.sync_joins_for_wall_height!(room) if defined?(Geometry)
              return true
            end
            ret = nested_return(room)
            return false unless ret && ret.valid?
            LeftReturn.rebuild!(
              ret.definition,
              LeftReturn.kind_of(ret),
              LeftReturn.front_width_mm(ret),
              LeftReturn.return_width_mm(ret),
              LeftReturn.right_return_width_mm(ret),
              height
            )
            LeftReturn.write_attrs!(
              ret,
              LeftReturn.kind_of(ret),
              height,
              LeftReturn.front_width_mm(ret),
              LeftReturn.return_width_mm(ret),
              LeftReturn.right_return_width_mm(ret)
            )
            Attributes.set(room, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, height)
            follow_return!(ret)
            Geometry.sync_joins_for_wall_height!(room) if defined?(Geometry)
            true
          end

          def prompt_selected!(room)
            if defined?(StorageDrawing) && StorageDrawing.drawing?(room)
              return StorageDrawing.prompt_selected!(room)
            end
            ret = nested_return(room)
            door = nested_door(room)
            return false unless ret && ret.valid?
            size = LeftReturn.prompt_size!(
              LeftReturn.kind_of(ret),
              LeftReturn.height_key(ret),
              LeftReturn.front_width_mm(ret),
              LeftReturn.return_width_mm(ret),
              LeftReturn.right_return_width_mm(ret)
            )
            return false unless size
            LeftReturn.apply_size!(ret, size[0], size[1], size[2], size[3])
            prompt_window!(door) if door && door.valid?
            room.model.selection.clear
            room.model.selection.add(room) if room.valid?
            true
          end

          def prompt_window!(door)
            return false unless door && door.valid? && UniversalDoor.door?(door)
            window_now = UniversalDoor.porthole?(door) ? 'Window' : 'No window'
            input = UI.inputbox(
              ['Window'],
              [window_now],
              ['No window|Window'],
              room_name(Attributes.get(door, KEY_ROOM))
            )
            return false unless input
            window = input[0].to_s.strip.casecmp('Window').zero?
            Attributes.set(door, UniversalDoor::KEY_PORTHOLE, window ? '1' : '0')
            UniversalDoor.rebuild_instance!(door, Geometry.wall_height_key(door))
            true
          end

          # Keep the door on the free end of the short return after a size change.
          def follow_return!(ret)
            return unless ret && ret.valid?
            return if Attributes.get(ret, KEY_ROOM).to_s.empty?
            host = parent_of(ret)
            return if host && defined?(StorageDrawing) && StorageDrawing.drawing?(host)
            door = door_for(ret)
            return unless door && door.valid?
            height = LeftReturn.height_key(ret)
            if UniversalDoor.door?(door) && Geometry.wall_height_key(door).to_s != height.to_s
              UniversalDoor.rebuild_instance!(door, height)
              Attributes.set(door, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, height.to_s)
            end
            attach_door!(ret, door)
            ensure_door_upper!(parent_of(ret) || ret)
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage room door follow failed: #{e.message}"
            nil
          end

          # The door is 2000 mm. The panel above it follows Midi, Maxi,
          # Super-Maxi, and Ultra-Maxi. Rebuild that panel if it is missing,
          # including on a left-hand room.
          def ensure_door_upper!(room_or_ret)
            room = room?(room_or_ret) ? room_or_ret : parent_of(room_or_ret)
            return if room && defined?(StorageDrawing) && StorageDrawing.drawing?(room)
            ret = room ? nested_return(room) : room_or_ret
            door = room ? nested_door(room) : door_for(room_or_ret)
            return unless door && door.valid? && UniversalDoor.door?(door)
            height = ret && ret.valid? ? LeftReturn.height_key(ret) : Geometry.wall_height_key(door)
            upper = door.definition.entities.grep(Sketchup::Group).find do |group|
              group && group.valid? && group.name.to_s == UniversalDoor::GROUP_UPPER
            end
            if upper.nil?
              UniversalDoor.rebuild_instance!(door, height)
              upper = door.definition.entities.grep(Sketchup::Group).find do |group|
                group && group.valid? && group.name.to_s == UniversalDoor::GROUP_UPPER
              end
            elsif Geometry.wall_height_key(door).to_s != height.to_s
              UniversalDoor.rebuild_instance!(door, height)
              upper = door.definition.entities.grep(Sketchup::Group).find do |group|
                group && group.valid? && group.name.to_s == UniversalDoor::GROUP_UPPER
              end
            end
            if upper && upper.valid?
              upper.hidden = false if upper.respond_to?(:hidden=)
              upper.entities.grep(Sketchup::Group).each do |group|
                next unless group && group.valid?
                group.hidden = false if group.respond_to?(:hidden=)
              end
            end
            Attributes.set(door, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, height.to_s)
            door
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage door upper panel failed: #{e.message}"
            nil
          end

          def attach_door!(ret, door)
            run = short_run(LeftReturn.kind_of(ret))
            tip, outward, graphic = free_end(ret, run)
            raise 'Could not find the free end of the storage room return.' unless tip && outward && graphic
            # Same straight butt as a fabric join: the frames meet, and the
            # door graphic faces the same outside as the short return.
            xb, yb, zb = Geometry.rh_wall_axes_for_graphic(outward, graphic)
            raise 'Could not attach the storage room door.' unless Geometry.right_handed_axes?(xb, yb, zb)
            origin = Geometry.origin_for_straight_opposite_face(
              tip, xb, UniversalDoor::WIDTH_MM.mm, outward, :right
            )
            world = Geom::Transformation.new(xb, yb, zb, origin)
            parent = parent_of(door) || parent_of(ret)
            door.transformation = parent ? parent.transformation.inverse * world : world
            Constraints.mark_floor_slide!(door)
            Constraints.snap_floor_sitting_to_floor!(door)
            door
          end

          # The short return runs back from the front. Its free end is the far
          # end, and the door continues straight on from that end.
          def free_end(ret, run)
            tr = LeftReturn.run_transform(ret, run)
            width = LeftReturn.run_width_mm(ret, run).to_f.mm
            outward = tr.xaxis.clone
            outward.length = 1.0
            graphic = tr.yaxis.clone
            graphic.length = 1.0
            if run == LeftReturn::RUN_LEFT
              tip = tr.origin.offset(outward, width)
            else
              tip = tr.origin
              outward = Geom::Vector3d.new(-outward.x, -outward.y, -outward.z)
            end
            z = Floorspace.module_base_z(ret.model)
            tip = Geom::Point3d.new(tip.x, tip.y, z)
            [tip, outward, graphic]
          rescue StandardError
            [nil, nil, nil]
          end

          def door_for(ret)
            pid = Attributes.get(ret, KEY_DOOR_PID).to_s
            host = parent_of(ret)
            pool = if host
                     host.definition.entities.grep(Sketchup::ComponentInstance)
                   else
                     ret.model.active_entities.grep(Sketchup::ComponentInstance)
                   end
            return nil if pid.empty?
            pool.find { |ent| ent.valid? && pid_of(ent) == pid }
          rescue StandardError
            nil
          end

          def bake_parent!(room)
            return unless room?(room)
            move = room.transformation
            room.definition.entities.grep(Sketchup::ComponentInstance).each do |child|
              next unless child && child.valid?
              child.transformation = move * child.transformation
            end
            # Door outline lines are a group, not an instance. They must move
            # with the room, including when a join bakes the room transform.
            room.definition.entities.grep(Sketchup::Group).each do |child|
              next unless child && child.valid?
              child.transformation = move * child.transformation
            end
            room.transformation = Geom::Transformation.new
            room
          end

          # Viewer left and viewer right, looking at the stand from the front.
          # A left-hand room has the door on the left. A right-hand room has
          # the door on the right.
          def join_frame(room, end_sym)
            bake_parent!(room)
            end_sym = end_sym.to_sym == :left ? :left : :right
            tip, outward, graphic = viewer_end_geometry(room, end_sym)
            return nil unless tip && outward && graphic
            xa = Geom::Vector3d.new(-outward.x, -outward.y, 0)
            {
              tip: tip,
              z: tip.z,
              xa: xa,
              ya: graphic,
              outward: outward,
              into_a: Geom::Vector3d.new(-outward.x, -outward.y, 0),
              end_a: end_sym
            }
          end

          def nearest_join_end(room, point)
            bake_parent!(room)
            left_tip = viewer_end_geometry(room, :left)[0]
            right_tip = viewer_end_geometry(room, :right)[0]
            return :right unless left_tip && right_tip && point
            left_tip.distance(point) <= right_tip.distance(point) ? :left : :right
          rescue StandardError
            :right
          end

          def viewer_right_xy(room)
            ret = nested_return(room)
            front = ret ? LeftReturn.run_transform(ret, LeftReturn::RUN_FRONT) : room.transformation
            ya = front.yaxis
            Geom::Vector3d.new(-ya.y, ya.x, 0)
          rescue StandardError
            Geom::Vector3d.new(1, 0, 0)
          end

          def door_is_viewer_right?(room)
            door_tip = door_free_end(room)[0]
            front_tip = front_free_end(room)[0]
            return false unless door_tip && front_tip
            right = viewer_right_xy(room)
            door_along = door_tip.x * right.x + door_tip.y * right.y
            front_along = front_tip.x * right.x + front_tip.y * right.y
            door_along >= front_along
          rescue StandardError
            false
          end

          def viewer_end_geometry(room, end_sym)
            end_sym = end_sym.to_sym == :left ? :left : :right
            door_right = door_is_viewer_right?(room)
            use_door = end_sym == :right ? door_right : !door_right
            use_door ? door_free_end(room) : front_free_end(room)
          end

          def door_free_end(room)
            # The drawing's right-hand side is the free end of the whole
            # storage module. The door sits on that face, and its inner end
            # is not the join end.
            if defined?(StorageDrawing) && StorageDrawing.drawing?(room)
              return drawing_door_free_end(room)
            end
            door = nested_door(room)
            ret = nested_return(room)
            return [nil, nil, nil] unless door && ret
            run = short_run(LeftReturn.kind_of(ret))
            attach_tip = free_end(ret, run)[0]
            width = UniversalDoor::WIDTH_MM
            tip0 = Geometry.world_point_on_wall(door, 0.0)
            tip1 = Geometry.world_point_on_wall(door, width)
            free = tip0.distance(attach_tip) <= tip1.distance(attach_tip) ? tip1 : tip0
            other = free.equal?(tip1) || free.distance(tip1) < 0.1.mm ? tip0 : tip1
            outward = Geom::Vector3d.new(free.x - other.x, free.y - other.y, 0)
            outward.length = 1.0
            graphic = door.transformation.yaxis
            graphic.length = 1.0
            z = Floorspace.module_base_z(room.model)
            [Geom::Point3d.new(free.x, free.y, z), outward, graphic]
          rescue StandardError
            [nil, nil, nil]
          end

          # The door end is the free end nearer the door. A left-hand room is
          # the right-hand drawing reflected across the green plane, so that
          # end moves to the other side.
          def drawing_door_free_end(room)
            door = nested_door(room)
            right = module_right_free_end(room)
            left = module_left_free_end(room)
            return right unless door && door.valid? && left[0] && right[0]
            centre = door.bounds.center
            left[0].distance(centre) < right[0].distance(centre) ? left : right
          rescue StandardError
            module_right_free_end(room)
          end

          # Free end of the right-hand side of the whole storage module.
          def module_right_free_end(room)
            ret = nested_return(room)
            return [nil, nil, nil] unless ret
            free_end(ret, LeftReturn::RUN_RIGHT)
          rescue StandardError
            [nil, nil, nil]
          end

          # Free end of the left-hand side of the whole storage module.
          def module_left_free_end(room)
            ret = nested_return(room)
            return [nil, nil, nil] unless ret
            free_end(ret, LeftReturn::RUN_LEFT)
          rescue StandardError
            [nil, nil, nil]
          end

          def front_free_end(room)
            ret = nested_return(room)
            return [nil, nil, nil] unless ret
            kind = LeftReturn.kind_of(ret)
            end_sym = kind == LeftReturn::KIND_RIGHT ? :left : :right
            frame = Geometry.join_frame_at_end(ret, end_sym)
            [frame[:tip], frame[:outward], frame[:ya]]
          rescue StandardError
            [nil, nil, nil]
          end

          # Right-handed axes for a storage end. Some ends have an outward
          # that is left-handed with the graphic. Using that pair mirrors the
          # room, so a left-hand room reads as a right-hand room turned around.
          def rh_end_axes(outward, graphic)
            ox = outward.x
            oy = outward.y
            gx = graphic.x
            gy = graphic.y
            cross = (ox * gy) - (oy * gx)
            if cross < 0.0
              ox = -ox
              oy = -oy
            end
            [
              Geom::Vector3d.new(ox, oy, 0),
              Geom::Vector3d.new(gx, gy, 0),
              Geom::Vector3d.new(0, 0, 1)
            ]
          end

          def pose_for_join!(room, static_frame, join_type, end_sym)
            return nil unless room?(room)
            bake_parent!(room)
            kind = Attributes.get(room, KEY_ROOM).to_s
            end_sym = end_sym.to_sym == :left ? :left : :right
            tip, outward, graphic = viewer_end_geometry(room, end_sym)
            return nil unless tip && outward && graphic && static_frame
            type = Geometry.normalize_join_type(join_type)
            along, graphic_target = Geometry.join_type_dirs(static_frame, type)
            if type == C::JOIN_TYPE_STRAIGHT_180
              along = static_frame[:outward]
              graphic_target = static_frame[:ya]
            end
            xb, yb, zb = Geometry.rh_wall_axes_for_graphic(along, graphic_target)
            return nil unless Geometry.right_handed_axes?(xb, yb, zb)
            target_tip = static_frame[:tip]
            if type != C::JOIN_TYPE_STRAIGHT_180
              half = C::HALF_POST_MM.mm
              target_tip = Geom::Point3d.new(
                static_frame[:tip].x + static_frame[:outward].x * half + along.x * half,
                static_frame[:tip].y + static_frame[:outward].y * half + along.y * half,
                static_frame[:z]
              )
            end
            # Move the whole room so the chosen free end meets the join.
            # The axes stay right-handed, so a left-hand room stays left-hand.
            cx, cy, cz = rh_end_axes(outward, graphic)
            return nil unless Geometry.right_handed_axes?(cx, cy, cz)
            current = Geom::Transformation.new(cx, cy, cz, tip)
            wanted = Geom::Transformation.new(xb, yb, zb, target_tip)
            room.transformation = wanted * current.inverse * room.transformation
            bake_parent!(room)
            Attributes.set(room, KEY_ROOM, kind) unless kind.empty?
            ret = nested_return(room)
            Attributes.set(ret, LeftReturn::KEY_KIND, kind) if ret && ret.valid? && !kind.empty?
            follow_return!(ret)
            # The post centre is half a post out from the static tip. The room
            # tip sits on the far face of that post, 18.5 mm further on.
            if type == C::JOIN_TYPE_STRAIGHT_180
              static_frame[:tip]
            else
              half = C::HALF_POST_MM.mm
              Geom::Point3d.new(
                static_frame[:tip].x + static_frame[:outward].x * half,
                static_frame[:tip].y + static_frame[:outward].y * half,
                static_frame[:z]
              )
            end
          end

          def end_joined?(room, end_sym)
            return false unless room?(room)
            end_sym = end_sym.to_sym == :left ? :left : :right
            tip = viewer_end_geometry(room, end_sym)[0]
            return false unless tip
            pid = pid_of(room)
            limit = (C::POST_MM * 1.5).mm
            room.model.active_entities.grep(Sketchup::ComponentInstance).any? do |ent|
              next false unless ent && ent.valid?
              type = Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s
              next false unless type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN
              a_pid = Attributes.get(ent, C::KEY_JOIN_WALL_A_PID, '').to_s
              b_pid = Attributes.get(ent, C::KEY_JOIN_WALL_B_PID, '').to_s
              next false unless a_pid == pid || b_pid == pid
              Geometry.plan_distance(ent.transformation.origin, tip) <= limit
            end
          rescue StandardError
            false
          end

          # A later fabric wall joins the viewer-right side of the storage room
          # when that side is free. Build left to right.
          def join_end_for_later_wall(room)
            return :right unless end_joined?(room, :right)
            :left
          end

          # A storage room placed after a fabric wall joins on its viewer-left
          # side, onto that wall's viewer-right side.
          def free_join_end(room, _point = nil)
            return :left unless end_joined?(room, :left)
            :right
          end

          def pid_of(ent)
            return '' unless ent
            ent.respond_to?(:persistent_id) ? ent.persistent_id.to_s : ent.entityID.to_s
          end

          RUN_DOOR = 'door'

          # Floodlight hosts. The parent stays at identity, so the light uses
          # the nested return or the door, the same runs a fabric wall uses.
          def flood_run_at(room, world_point)
            bake_parent!(room)
            ret = nested_return(room)
            door = nested_door(room)
            return LeftReturn::RUN_FRONT unless ret && world_point
            best = LeftReturn.nearest_run(ret, world_point)
            best_d = run_distance_mm(ret, best, world_point)
            if door && door.valid?
              d = door_distance_mm(door, world_point)
              best = RUN_DOOR if d < best_d
            end
            best
          rescue StandardError
            LeftReturn::RUN_FRONT
          end

          def flood_width_mm(room, run)
            if run.to_s == RUN_DOOR
              UniversalDoor::WIDTH_MM
            else
              ret = nested_return(room)
              ret ? LeftReturn.host_width_mm(ret, run) : LeftReturn::FRONT_START_MM
            end
          end

          def flood_transform(room, run)
            bake_parent!(room)
            if run.to_s == RUN_DOOR
              door = nested_door(room)
              return room.transformation * door.transformation if door && door.valid?
            end
            ret = nested_return(room)
            return room.transformation unless ret && ret.valid?
            LeftReturn.host_transform(ret, run || LeftReturn::RUN_FRONT)
          end

          def run_distance_mm(ret, run, world_point)
            tr = LeftReturn.run_transform(ret, run)
            local = world_point.transform(tr.inverse)
            x = local.x.to_f * 25.4
            y = local.y.to_f * 25.4
            width = LeftReturn.run_width_mm(ret, run)
            LeftReturn.dist_to_rail(x, y, 0.0, 0.0, width, 0.0)
          rescue StandardError
            1e9
          end

          def door_distance_mm(door, world_point)
            local = world_point.transform(door.transformation.inverse)
            x = local.x.to_f * 25.4
            y = local.y.to_f * 25.4
            LeftReturn.dist_to_rail(x, y, 0.0, 0.0, UniversalDoor::WIDTH_MM, 0.0)
          rescue StandardError
            1e9
          end

          # Remember each storage room joined to this wall before Frame Size
          # moves the viewer-right tip.
          def snapshot_wall_joins(wall)
            return [] unless wall && wall.valid? && wall.model
            snaps = []
            wall.model.active_entities.grep(Sketchup::ComponentInstance).each do |room|
              next unless room?(room)
              bake_parent!(room)
              %i[left right].each do |wall_end|
                frame = Geometry.join_frame_at_end(wall, wall_end)
                next unless frame && frame[:tip]
                %i[left right].each do |room_end|
                  tip = viewer_end_geometry(room, room_end)[0]
                  next unless tip
                  dist = Geometry.plan_distance(tip, frame[:tip])
                  next unless dist <= (C::POST_MM * 1.6).mm
                  type = dist <= C::HALF_POST_MM.mm ? C::JOIN_TYPE_STRAIGHT_180 : C::JOIN_TYPE_INTERNAL_90
                  snaps << {
                    room: room,
                    wall_end: wall_end,
                    room_end: room_end,
                    type: type,
                    dist: dist,
                    kind: Attributes.get(room, KEY_ROOM).to_s,
                    wall_tip: Geom::Point3d.new(frame[:tip].x, frame[:tip].y, frame[:tip].z),
                    join: join_near(wall, room, frame[:tip])
                  }
                end
              end
            end
            # One follow per room. A second pose on the other end turns the room.
            snaps.group_by { |snap| snap[:room].entityID }.map do |_id, group|
              group.min_by { |snap| [snap[:join] ? 0 : 1, snap[:dist].to_f] }
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage join snapshot failed: #{e.message}"
            []
          end

          # A wall that slid to stay joined carries any storage room on it.
          def follow_wall_shift!(wall, dx, dy, seen = nil)
            return unless wall && wall.valid?
            return if dx.to_f.abs < 0.05.mm && dy.to_f.abs < 0.05.mm
            seen ||= {}
            snaps = snapshot_wall_joins(wall)
            shift = Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, 0))
            snaps.each do |snap|
              room = snap[:room]
              next unless room && room.valid? && room?(room)
              next if seen[room.entityID]
              seen[room.entityID] = true
              # Find the far wall while it still meets the room.
              far = walls_joined_to_room(room)
              room.transform!(shift)
              bake_parent!(room)
              join = snap[:join]
              join.transform!(shift) if join && join.valid?
              follow_walls_beyond!(room, wall, dx, dy, seen, far)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage wall shift failed: #{e.message}"
            nil
          end

          # Keep the joined room where it is, with the same hand and orientation.
          # Only slide it if the joined wall tip moved.
          def follow_wall_resize!(wall, snaps)
            Array(snaps).each do |snap|
              room = snap[:room]
              next unless room && room.valid? && wall && wall.valid? && room?(room)
              kind = snap[:kind].to_s
              kind = Attributes.get(room, KEY_ROOM).to_s if kind.empty?
              frame = Geometry.join_frame_at_end(wall, snap[:wall_end])
              next unless frame && frame[:tip] && snap[:wall_tip]
              dx = frame[:tip].x - snap[:wall_tip].x
              dy = frame[:tip].y - snap[:wall_tip].y
              # Find the far wall while it still meets the room.
              far = walls_joined_to_room(room)
              if dx.abs > 0.05.mm || dy.abs > 0.05.mm
                room.transform!(
                  Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, 0))
                )
                bake_parent!(room)
              end
              Attributes.set(room, KEY_ROOM, kind) unless kind.empty?
              ret = nested_return(room)
              if ret && ret.valid? && !kind.empty?
                Attributes.set(ret, LeftReturn::KEY_KIND, kind)
              end
              follow_return!(ret)
              join = snap[:join]
              if join && join.valid? && (dx.abs > 0.05.mm || dy.abs > 0.05.mm)
                join.transform!(
                  Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, 0))
                )
                Constraints.snap_floor_sitting_to_floor!(join)
              end
              follow_walls_beyond!(room, wall, dx, dy, nil, far)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage room follow failed: #{e.message}"
            nil
          end

          # A wall joined on the other side of the storage room stays joined,
          # even when that slide leaves the floorspace.
          def follow_walls_beyond!(room, source, dx, dy, seen = nil, walls = nil)
            return unless room && room.valid? && room?(room)
            return if dx.to_f.abs < 0.05.mm && dy.to_f.abs < 0.05.mm
            seen ||= {}
            seen[room.entityID] = true
            seen[source.entityID] = true if source && source.valid?
            source_id = source && source.valid? ? source.entityID : nil
            Array(walls || walls_joined_to_room(room)).each do |other|
              next unless other && other.valid?
              next if other.entityID == source_id
              next if seen[other.entityID]
              old_tips = {
                left: Geometry.join_member_tip_world(other, :left),
                right: Geometry.join_member_tip_world(other, :right)
              }
              other.transform!(
                Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, 0))
              )
              Constraints.snap_floor_sitting_to_floor!(other)
              seen[other.entityID] = true
              Geometry.follow_connected_walls!(other, old_tips)
              follow_wall_shift!(other, dx, dy, seen)
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage far wall follow failed: #{e.message}"
            nil
          end

          def walls_joined_to_room(room)
            return [] unless room && room.valid? && room.model
            pid = pid_of(room)
            found = []
            room.model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent && ent.valid?
              type = Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s
              next unless type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN
              a_pid = Attributes.get(ent, C::KEY_JOIN_WALL_A_PID, '').to_s
              b_pid = Attributes.get(ent, C::KEY_JOIN_WALL_B_PID, '').to_s
              next unless a_pid == pid || b_pid == pid
              Geometry.partner_walls_for_join(ent, room).each do |partner|
                next unless partner && partner.valid? && !room?(partner)
                found << partner unless found.any? { |wall| wall.entityID == partner.entityID }
              end
            end
            if found.empty?
              limit = (C::POST_MM * 1.6).mm
              tips = %i[left right].map { |ending| viewer_end_geometry(room, ending)[0] }.compact
              room.model.active_entities.grep(Sketchup::ComponentInstance).each do |wall|
                next unless wall && wall.valid? && !room?(wall)
                type = Attributes.get(wall, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s
                next unless type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL
                wall_tips = [Geometry.viewer_left_tip_world(wall), Geometry.viewer_right_tip_world(wall)]
                next unless tips.any? { |tip| wall_tips.any? { |other| Geometry.plan_distance(tip, other) <= limit } }
                found << wall
              end
            end
            found
          rescue StandardError
            []
          end

          def join_near(wall, room, tip)
            return nil unless wall && room && tip
            pid_w = pid_of(wall)
            pid_r = pid_of(room)
            limit = (C::POST_MM * 1.6).mm
            wall.model.active_entities.grep(Sketchup::ComponentInstance).find do |ent|
              next false unless ent && ent.valid?
              type = Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s
              next false unless type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN
              a_pid = Attributes.get(ent, C::KEY_JOIN_WALL_A_PID, '').to_s
              b_pid = Attributes.get(ent, C::KEY_JOIN_WALL_B_PID, '').to_s
              linked = [a_pid, b_pid]
              next false unless linked.include?(pid_w) || linked.include?(pid_r)
              Geometry.plan_distance(ent.transformation.origin, tip) <= limit
            end
          rescue StandardError
            nil
          end

          class PlaceTool
            def initialize(kind, hinge)
              @kind = kind
              @hinge = hinge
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
              side = @hinge.to_s == 'right' ? 'hinge right' : 'hinge left'
              Sketchup.status_text =
                "#{StorageRoom.room_name(@kind)}: click floorspace to place, #{side}. Esc cancels."
            end

            def place_at(point)
              return unless License.require_active!
              return unless Floorspace.require_defined!
              model = Sketchup.active_model
              model.start_operation(StorageRoom.room_name(@kind), true)
              begin
                inst = StorageRoom.place!(model, point, @kind, @hinge)
                model.selection.clear
                model.selection.add(inst) if inst && inst.valid?
                Sketchup.status_text =
                  "#{StorageRoom.room_name(@kind)} placed. Set the 900 mm wall and the 400 mm wall."
                model.commit_operation
                schedule_size(inst)
              rescue StandardError => e
                model.abort_operation
                UI.messagebox("#{StorageRoom.room_name(@kind)} failed:\n#{e.message}")
              end
            end

            def schedule_size(inst)
              opener = proc do
                StorageRoom.prompt_selected!(inst) if inst && inst.valid?
              end
              if defined?(UI) && UI.respond_to?(:start_timer)
                UI.start_timer(0.0, false, &opener)
              else
                opener.call
              end
            end
          end
        end
      end
    end
  end
end
