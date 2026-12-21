# frozen_string_literal: true
# Click floorspace to place a Fabric Midi starter (900 × 2270). No flex.
# v0.1.199: the first wall stays where he clicks. Each later wall joins the
# right-hand side of the previous wall, using that wall's current position
# and orientation. Internal, external, and straight Join are unchanged.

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
            fabric_walls(model).map { |w| place_seq(w) }.max.to_i + 1
          end

          # Last wall placed, or the newest wall if this model has no place order yet.
          def previous_wall(model)
            walls = fabric_walls(model)
            return nil if walls.empty?
            walls.max_by { |w| [place_seq(w), w.persistent_id.to_i] }
          end

          def tip_near?(a, b, tol_mm = 2.0)
            a.distance(b) <= tol_mm.mm
          rescue StandardError
            false
          end

          # The free right-hand end of the run that starts at `wall`.
          # Tips are read from each wall's current transform.
          def right_anchor(model, wall)
            return nil unless wall && wall.valid?
            seen = {}
            current = wall
            while current && current.valid? && !seen[current.entityID]
              seen[current.entityID] = true
              tip = Geometry.viewer_right_tip_world(current)
              nxt = fabric_walls(model).find do |other|
                next false if other.entityID == current.entityID || seen[other.entityID]
                tip_near?(Geometry.viewer_left_tip_world(other), tip) ||
                  tip_near?(Geometry.viewer_right_tip_world(other), tip)
              end
              break unless nxt
              current = nxt
            end
            current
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

          # Place one Midi wall. The first wall uses `point`. Each later wall
          # is joined straight onto the previous wall's current right-hand side.
          def place_wall!(model, point)
            width = Fabric::Constants::STARTER_WIDTH_MM
            height = Fabric::Constants::DEFAULT_HEIGHT
            Fabric::Geometry.purge_unused_fabric_defs!(model)
            defn = Fabric::Geometry.definition_for!(model, width, height)
            prev = previous_wall(model)
            anchor = prev ? right_anchor(model, prev) : nil
            origin = if anchor && anchor.valid?
                       Fabric::Geometry.viewer_right_tip_world(anchor)
                     else
                       Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
                     end
            tr = Fabric::Geometry.placement_transform(origin)
            inst = model.active_entities.add_instance(defn, tr)
            inst.name = Fabric::Constants::INSTANCE_NAME
            write_wall_attrs!(inst, width, height, next_seq(model))
            Constraints.mark_floor_slide!(inst)
            Constraints.snap_floor_sitting_to_floor!(inst)
            if anchor && anchor.valid?
              joined = Fabric::Geometry.join_walls_at_type!(
                anchor, inst,
                join_type: Fabric::Constants::JOIN_TYPE_STRAIGHT_180,
                end_a: :right,
                end_b: :left
              )
              raise 'Could not join the new wall to the right of the previous wall.' unless joined
            end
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
            view.draw_points([@ip.position], 8, 2, 'blue')
          end

          def getExtents
            bb = Geom::BoundingBox.new
            bb.add(@ip.position) if @ip && @ip.valid?
            bb
          end

          private

          def update_status
            model = Sketchup.active_model
            if Place.previous_wall(model)
              Sketchup.status_text =
                'Fabric: click to join the next Midi wall to the right of the previous wall. Esc cancels.'
            else
              Sketchup.status_text =
                'Fabric: click floorspace to place Midi starter (900 × 2270 mm). Esc cancels.'
            end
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
              Sketchup.status_text = if Place.fabric_walls(model).size > 1
                                       'Fabric wall joined on the right — set height and width. Cancel keeps this size.'
                                     else
                                       'Fabric Midi 900×2270 placed — set height and width. Cancel keeps this size.'
                                     end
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
