# frozen_string_literal: true
# Click floorspace to place a Lumen Midi 800 module (800 × 2270). Products::Lumen only.
# v0.1.128: within Constants::SNAP_DISTANCE_MM of a free module end the new module
# snaps Straight (green outline previews it). Join… corrects a wrong snap.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        class PlaceTool
          def activate
            @ip = Sketchup::InputPoint.new
            @preview = nil
            refresh_scene!
            update_status
          end

          def deactivate(view)
            view.invalidate
          end

          def resume(view)
            refresh_scene!
            update_status
            view.invalidate
          end

          def onCancel(_reason, view)
            view.invalidate
          end

          def onMouseMove(_flags, x, y, view)
            return if @awaiting_size
            @ip.pick(view, x, y)
            view.tooltip = @ip.tooltip if @ip.valid?
            @preview = compute_preview
            update_status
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
            if @preview
              view.line_width = 2
              view.drawing_color = 'green'
              view.draw_polyline(@preview[:corners] + [@preview[:corners].first])
              view.draw_points([@preview[:tip]], 10, 2, 'green')
            else
              view.draw_points([@ip.position], 8, 2, 'blue')
            end
          end

          def getExtents
            bb = Geom::BoundingBox.new
            bb.add(@ip.position) if @ip && @ip.valid?
            @preview[:corners].each { |c| bb.add(c) } if @preview
            bb
          end

          private

          def update_status
            Sketchup.status_text = if @preview
                                     'Lumen: click to place — snaps Straight to the neighbouring module. Esc cancels.'
                                   else
                                     'Lumen: click floorspace to place Midi 800 (800 × 2270 mm). Esc cancels.'
                                   end
          end

          def refresh_scene!
            @scene = Lumen::Geometry.snap_scene(Sketchup.active_model)
          rescue StandardError
            @scene = { walls: [], joins: [] }
          end

          def compute_preview
            return nil unless @ip && @ip.valid? && @scene
            model = Sketchup.active_model
            Lumen::Geometry.snap_preview(@scene, @ip.position, Floorspace.module_base_z(model))
          end

          # After the place operation has committed. A mouse-move while the box
          # is opening used to invalidate the view and the box never appeared.
          def schedule_frame_size(inst)
            @awaiting_size = true
            opener = proc { open_frame_size(inst) }
            if defined?(UI) && UI.respond_to?(:start_timer)
              UI.start_timer(0.0, false, &opener)
            else
              opener.call
            end
          rescue StandardError => e
            @awaiting_size = false
            UI.messagebox("Lumen Frame Size failed:\n#{e.message}") if defined?(UI)
          end

          def open_frame_size(inst)
            wall = inst if inst && inst.respond_to?(:valid?) && inst.valid?
            wall ||= selected_lumen
            FrameSize.prompt_wall!(wall) if wall
          rescue StandardError => e
            UI.messagebox("Lumen Frame Size failed:\n#{e.message}") if defined?(UI)
          ensure
            @awaiting_size = false
          end

          def selected_lumen
            model = Sketchup.active_model
            return nil unless model && model.respond_to?(:selection)
            found = nil
            model.selection.each do |ent|
              if Lumen::Geometry.lumen_module?(ent)
                found = ent
                break
              end
            end
            found
          rescue StandardError
            nil
          end

          def place_at(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            model.start_operation('Place Lumen Midi 800', true)
            inst = nil
            begin
              inst = Lumen::Geometry.place_module!(model, point)
              snapped = Lumen::Geometry.snap_module!(model, inst, pointer: point, scene: @scene)
              model.selection.clear
              model.selection.add(inst)
              Sketchup.status_text = if snapped
                                       'Lumen Midi 800 placed and snapped Straight — set height and width, or Cancel to keep this size.'
                                     else
                                       'Lumen Midi 800 placed — set height and width. Cancel keeps this size.'
                                     end
              model.commit_operation
              refresh_scene!
              @preview = nil
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Place Lumen failed:\n#{e.message}")
              return
            end
            schedule_frame_size(inst)
          end
        end
      end
    end
  end
end
