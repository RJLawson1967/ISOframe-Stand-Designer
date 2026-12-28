# frozen_string_literal: true
# Place Lumen module. Height and width are asked first. The first click places
# that module. Each later click places the next module already joined Straight
# to the previous one. Join… can later change a pair to Internal 90.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        class PlaceTool
          def initialize(height_key = nil, width_mm = nil)
            @height = Lumen::Geometry.normalize_height_key(height_key || Constants::DEFAULT_HEIGHT)
            @width = Lumen::Geometry.snap_width_mm(width_mm || Constants::DEFAULT_WIDTH_MM)
            @anchor = nil
          end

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
            if @anchor && @anchor.valid?
              view.drawing_color = 'green'
              tip = Lumen::Geometry.tip_world_for_end(@anchor, join_end_of(@anchor))
              view.draw_points([tip], 10, 2, 'green')
              view.line_stipple = '_'
              view.draw_line(tip, @ip.position)
            elsif @preview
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
            Sketchup.status_text = if @anchor && @anchor.valid?
                                     'Lumen: click to place the next module, joined Straight to the previous one. Esc cancels.'
                                   else
                                     "Lumen: click floorspace to place the first module (#{@width.to_i} × #{@height}). Esc cancels."
                                   end
          end

          def refresh_scene!
            @scene = Lumen::Geometry.snap_scene(Sketchup.active_model)
          rescue StandardError
            @scene = { walls: [], joins: [] }
          end

          def compute_preview
            return nil unless @ip && @ip.valid? && @scene
            return nil if @anchor && @anchor.valid?
            model = Sketchup.active_model
            Lumen::Geometry.snap_preview(@scene, @ip.position, Floorspace.module_base_z(model))
          end

          def join_end_of(wall)
            graph = Chains.build_graph(wall.model)
            return :right unless Chains.end_taken?(graph, wall, :right)
            return :left unless Chains.end_taken?(graph, wall, :left)
            :right
          rescue StandardError
            :right
          end

          def place_at(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            model.start_operation('Place Lumen module', true)
            inst = nil
            begin
              inst = Lumen::Geometry.place_module!(model, point, @width, @height)
              if @anchor && @anchor.valid?
                end_a = join_end_of(@anchor)
                joined = Lumen::Geometry.join_walls_with_feet!(
                  @anchor, inst, join_type: Constants::JOIN_TYPE_STRAIGHT, end_a: end_a
                )
                raise 'Could not join the new Lumen module Straight to the previous one.' unless joined
              else
                Lumen::Geometry.snap_module!(model, inst, pointer: point, scene: @scene)
              end
              model.selection.clear
              model.selection.add(inst)
              Sketchup.status_text = 'Lumen module placed. Click again to join the next one Straight.'
              model.commit_operation
              @anchor = inst
              refresh_scene!
              @preview = nil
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
