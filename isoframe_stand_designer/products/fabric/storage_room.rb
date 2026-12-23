# frozen_string_literal: true
# Right-hand storage room. Looking at the door, the door is on the right.
# To its left is a 400 mm fixed frame, then a Fabric External corner with a
# 900 mm return. A 37 mm square connecting post sits beside that return, and
# another sits on the other side of the door. The left-hand room is not built yet.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module StorageRoom
          module_function

          C = Products::Fabric::Constants

          FRAME_MM = 400.0
          RETURN_MM = 900.0
          KEY_ROOM = 'fabric_storage_room'
          INSTANCE_POST = 'ISOframe Storage Connecting Post'

          def start!
            return false unless License.require_active!
            choice = prompt!
            return false unless choice
            Sketchup.active_model.select_tool(PlaceTool.new(choice[0], choice[1]))
            true
          end

          def prompt!
            labels = FrameSize::HEIGHT_CHOICES.map { |_, lab| lab }
            height_in = UI.inputbox(
              ['Height'],
              [labels.first],
              [labels.join('|')],
              'Right-hand storage room — height'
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
              'Right-hand storage room — hinge'
            )
            return nil unless hinge_in
            hinge = hinge_in[0].to_s.downcase.include?('right') ? 'right' : 'left'
            [height_key, hinge]
          end

          def place!(model, point, height_key, hinge)
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            hinge = hinge.to_s == 'right' ? 'right' : 'left'
            door = UniversalDoor.place!(model, point, height, hinge, false)
            raise 'Could not place the storage room door.' unless door && door.valid?
            Attributes.set(door, KEY_ROOM, 'right')

            frame = place_fixed_frame!(model, point, height)
            joined = Geometry.join_walls_at_type!(
              door, frame,
              join_type: C::JOIN_TYPE_STRAIGHT_180,
              end_a: :left,
              end_b: :right
            )
            raise 'Could not join the 400 mm fixed frame to the left of the door.' unless joined

            ret = place_return_wall!(model, point, height)
            corner = Geometry.pose_fabric_external_dynamic!(
              frame, ret, end_a: :left, end_b: :right, storage_corner: true
            )
            raise 'Could not make the fabric external corner.' unless corner
            Geometry.mark_fabric_external_end!(frame, :left)
            corner_end = mark_return_corner!(frame, ret)
            Geometry.clear_junction_supports!(frame, :left)
            Geometry.clear_junction_supports!(ret, corner_end)
            Geometry.reapply_fabric_external_graphics!(frame)
            Geometry.reapply_fabric_external_graphics!(ret)

            place_connecting_post!(model, door, :right, height)
            free_end = corner_end == :left ? :right : :left
            place_connecting_post!(model, ret, free_end, height)
            door
          end

          def place_fixed_frame!(model, point, height)
            defn = Geometry.definition_for_fixed!(model, FRAME_MM, height)
            origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
            inst = model.active_entities.add_instance(defn, Geometry.placement_transform(origin))
            inst.name = FixedFrame::INSTANCE_NAME
            seq = FixedFrame.frames(model).map { |w| FixedFrame.place_seq(w) }.max.to_i + 1
            Attributes.set_many(inst, {
              ::ISOframe::StandDesigner::Constants::KEY_RANGE =>
                ::ISOframe::StandDesigner::Constants::RANGE_FABRIC,
              ::ISOframe::StandDesigner::Constants::KEY_TYPE =>
                ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL,
              ::ISOframe::StandDesigner::Constants::KEY_HEIGHT => height,
              ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM => FRAME_MM,
              ::ISOframe::StandDesigner::Constants::KEY_FLOOR_SLIDE => '1',
              ::ISOframe::StandDesigner::Constants::KEY_FLEX => 0.0,
              FixedFrame::KEY_FIXED => '1',
              FixedFrame::KEY_SEQ => seq,
              KEY_ROOM => 'right'
            })
            Constraints.mark_floor_slide!(inst)
            Constraints.snap_floor_sitting_to_floor!(inst)
            inst
          end

          def place_return_wall!(model, point, height)
            defn = Geometry.definition_for!(model, RETURN_MM, height)
            origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
            inst = model.active_entities.add_instance(defn, Geometry.placement_transform(origin))
            inst.name = C::INSTANCE_NAME
            Attributes.set_many(inst, {
              ::ISOframe::StandDesigner::Constants::KEY_RANGE =>
                ::ISOframe::StandDesigner::Constants::RANGE_FABRIC,
              ::ISOframe::StandDesigner::Constants::KEY_TYPE =>
                ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL,
              ::ISOframe::StandDesigner::Constants::KEY_HEIGHT => height,
              ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM => RETURN_MM,
              ::ISOframe::StandDesigner::Constants::KEY_FLOOR_SLIDE => '1',
              ::ISOframe::StandDesigner::Constants::KEY_FLEX => 0.0,
              Place::KEY_SEQ => Place.next_seq(model),
              KEY_ROOM => 'right'
            })
            Constraints.mark_floor_slide!(inst)
            Constraints.snap_floor_sitting_to_floor!(inst)
            inst
          end

          def mark_return_corner!(frame, ret)
            tip = Geometry.viewer_left_tip_world(frame)
            left = Geometry.viewer_left_tip_world(ret)
            right = Geometry.viewer_right_tip_world(ret)
            end_sym = left.distance(tip) <= right.distance(tip) ? :left : :right
            Geometry.mark_fabric_external_end!(ret, end_sym)
            end_sym
          end

          def place_connecting_post!(model, wall, end_sym, height)
            frame = Geometry.join_frame_at_end(wall, end_sym)
            half = C::HALF_POST_MM.mm
            centre = Geom::Point3d.new(
              frame[:tip].x + frame[:outward].x * half,
              frame[:tip].y + frame[:outward].y * half,
              frame[:z]
            )
            defn = Geometry.join_post_definition!(model, Geometry.post_tip_mm(height))
            zb = Geom::Vector3d.new(0, 0, 1)
            tr = Geom::Transformation.new(frame[:xa], frame[:ya], zb, centre)
            post = model.active_entities.add_instance(defn, tr)
            post.name = INSTANCE_POST
            Attributes.set_many(post, {
              ::ISOframe::StandDesigner::Constants::KEY_RANGE =>
                ::ISOframe::StandDesigner::Constants::RANGE_FABRIC,
              ::ISOframe::StandDesigner::Constants::KEY_TYPE =>
                ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN,
              ::ISOframe::StandDesigner::Constants::KEY_HEIGHT => height,
              ::ISOframe::StandDesigner::Constants::KEY_FLOOR_SLIDE => '1',
              C::KEY_JOIN_KIND => C::JOIN_VARIANT_SQUARE_POST.to_s,
              KEY_ROOM => 'right'
            })
            Constraints.mark_floor_slide!(post)
            Constraints.snap_floor_sitting_to_floor!(post)
            post
          end

          class PlaceTool
            def initialize(height_key, hinge)
              @height_key = height_key
              @hinge = hinge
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
              side = @hinge.to_s == 'right' ? 'hinge right' : 'hinge left'
              Sketchup.status_text =
                "Right-hand storage room: click floorspace to place the door, #{side}. Esc cancels."
            end

            def place_at(point)
              return unless License.require_active!
              return unless Floorspace.require_defined!
              model = Sketchup.active_model
              model.start_operation('Right-hand storage room', true)
              begin
                inst = StorageRoom.place!(model, point, @height_key, @hinge)
                model.selection.clear
                model.selection.add(inst) if inst && inst.valid?
                Sketchup.status_text = 'Right-hand storage room placed. The door is on the right.'
                model.commit_operation
                FrameSize.prompt_door!(inst) if inst && inst.valid? && defined?(FrameSize)
              rescue StandardError => e
                model.abort_operation
                UI.messagebox("Right-hand storage room failed:\n#{e.message}")
              end
            end
          end
        end
      end
    end
  end
end
