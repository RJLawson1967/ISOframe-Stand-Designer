# frozen_string_literal: true
# Storage rooms. A left-hand room is a left-hand return with the universal
# door on the free end of the 400 mm return. A right-hand room is the same
# with a right-hand return. The return keeps its own size prompt, so the
# 900 mm wall and the 400 mm wall can be lengthened after place. The door
# stays on that free end when the return changes size.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module StorageRoom
          module_function

          C = Products::Fabric::Constants

          KEY_ROOM = 'fabric_storage_room'
          KEY_DOOR_PID = 'fabric_storage_door_pid'
          KEY_RETURN_PID = 'fabric_storage_return_pid'

          def start!(kind = LeftReturn::KIND_LEFT)
            return false unless License.require_active!
            kind = LeftReturn.normalize_kind(kind)
            kind = LeftReturn::KIND_LEFT if kind == LeftReturn::KIND_BOTH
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
            Attributes.set(ret, KEY_DOOR_PID, pid_of(door))
            Attributes.set(door, KEY_RETURN_PID, pid_of(ret))
            attach_door!(ret, door)
            ret
          end

          # Keep the door on the free end of the short return after a size change.
          def follow_return!(ret)
            return unless ret && ret.valid?
            return if Attributes.get(ret, KEY_ROOM).to_s.empty?
            door = door_for(ret)
            return unless door && door.valid?
            height = LeftReturn.height_key(ret)
            if UniversalDoor.door?(door) && Geometry.wall_height_key(door).to_s != height.to_s
              UniversalDoor.rebuild_instance!(door, height)
              Attributes.set(door, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, height.to_s)
            end
            attach_door!(ret, door)
          rescue StandardError => e
            puts "[ISOframe][Fabric] storage room door follow failed: #{e.message}"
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
            door.transformation = Geom::Transformation.new(xb, yb, zb, origin)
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
            return nil if pid.empty?
            ret.model.active_entities.grep(Sketchup::ComponentInstance).find do |ent|
              ent.valid? && pid_of(ent) == pid
            end
          rescue StandardError
            nil
          end

          def pid_of(ent)
            return '' unless ent
            ent.respond_to?(:persistent_id) ? ent.persistent_id.to_s : ent.entityID.to_s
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
                LeftReturn.prompt_selected!(inst) if inst && inst.valid?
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
