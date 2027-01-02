# frozen_string_literal: true
# Click floorspace to place a Fabric Midi starter (900 × 2270). No flex.
# v0.1.200: every wall stays where he clicks. A later wall does not join
# the previous wall on place. He selects both walls and chooses the join.
# The earlier wall stays put. The later wall moves onto the earlier wall's
# right-hand side. Internal, external, and straight Join geometry is unchanged.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module Place
          module_function

          KEY_SEQ = 'fabric_place_seq'

          def fabric_wall?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            return false if defined?(FixedFrame) && FixedFrame.fixed?(ent)
            return false if defined?(UniversalDoor) && UniversalDoor.door?(ent)
            Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s ==
              ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL
          rescue StandardError
            false
          end

          def fabric_walls(model)
            return [] unless model
            model.active_entities.grep(Sketchup::ComponentInstance).select { |e| fabric_wall?(e) }
          rescue StandardError
            []
          end

          def place_seq(wall)
            Attributes.get(wall, KEY_SEQ, 0).to_i
          rescue StandardError
            0
          end

          def next_seq(model)
            seqs = fabric_walls(model).map { |w| place_seq(w) }
            if model && defined?(StorageRoom)
              model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
                seqs << place_seq(ent) if StorageRoom.room?(ent)
              end
            end
            seqs.max.to_i + 1
          end

          # Earlier wall first. Place order wins. Walls from before this order
          # use the lower persistent id as the earlier wall.
          def earlier_wall?(a, b)
            sa = place_seq(a)
            sb = place_seq(b)
            return sa < sb if sa != sb && sa > 0 && sb > 0
            return true if sa > 0 && sb <= 0
            return false if sb > 0 && sa <= 0
            a.persistent_id.to_i <= b.persistent_id.to_i
          rescue StandardError
            true
          end

          def order_for_join(wall_a, wall_b)
            return [wall_a, wall_b] if earlier_wall?(wall_a, wall_b)
            [wall_b, wall_a]
          end

          def write_wall_attrs!(inst, width, height, seq)
            Attributes.set_many(inst, {
              ::ISOframe::StandDesigner::Constants::KEY_RANGE =>
                ::ISOframe::StandDesigner::Constants::RANGE_FABRIC,
              ::ISOframe::StandDesigner::Constants::KEY_TYPE =>
                ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL,
              ::ISOframe::StandDesigner::Constants::KEY_HEIGHT => height.to_s,
              ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM => width.to_f,
              ::ISOframe::StandDesigner::Constants::KEY_FLOOR_SLIDE => '1',
              ::ISOframe::StandDesigner::Constants::KEY_FLEX => 0.0,
              KEY_SEQ => seq.to_i
            })
          end

          # Place one Midi wall at the click. It does not join another wall.
          def place_wall!(model, point)
            width = Fabric::Constants::STARTER_WIDTH_MM
            height = Fabric::Constants::DEFAULT_HEIGHT
            Fabric::Geometry.purge_unused_fabric_defs!(model)
            defn = Fabric::Geometry.definition_for!(model, width, height)
            origin = Fabric::Geometry.snap_back_to_floor_edge!(
              model, Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
            )
            tr = Fabric::Geometry.placement_transform(origin)
            inst = model.active_entities.add_instance(defn, tr)
            inst.name = Fabric::Constants::INSTANCE_NAME
            write_wall_attrs!(inst, width, height, next_seq(model))
            Constraints.mark_floor_slide!(inst)
            Constraints.snap_floor_sitting_to_floor!(inst)
            inst
          end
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
              'Fabric: click floorspace to place Midi starter (900 × 2270 mm). Esc cancels.'
          end

          def place_at(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            model.start_operation('Place Fabric Midi Starter', true)
            begin
              inst = Place.place_wall!(model, point)
              model.selection.clear
              model.selection.add(inst)
              Sketchup.status_text =
                'Fabric Midi 900×2270 placed — set height and width. Cancel keeps this size.'
              model.commit_operation
              schedule_frame_size(inst)
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Place Fabric failed:\n#{e.message}")
            end
          end

          def schedule_frame_size(inst)
            opener = proc do
              next unless inst && inst.valid?
              FrameSize.prompt_wall!(inst)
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
