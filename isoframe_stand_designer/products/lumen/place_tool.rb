# frozen_string_literal: true
# Click floorspace to place a Lumen Midi 800 module (800 × 2270). Products::Lumen only.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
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
            Sketchup.status_text =
              'Lumen: click floorspace to place Midi 800 (800 × 2270 mm). Esc cancels.'
          end

          def place_at(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            model.start_operation('Place Lumen Midi 800', true)
            begin
              inst = Lumen::Geometry.place_module!(model, point)
              model.selection.clear
              model.selection.add(inst)
              Sketchup.status_text =
                'Lumen Midi 800 placed — select it, then Height / Width… to change size.'
              model.commit_operation
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Place Lumen failed:\n#{e.message}")
            end
          end
        end
      end
    end
  end
end
