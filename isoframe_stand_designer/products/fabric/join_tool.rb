# frozen_string_literal: true
# Fabric Join (v0.1.95) — fixed wall + rotating wall snaps to 90 / 180 / 270 only.
# Same 37mm square post. RH rotate+translate only — never mirror.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        class JoinTool
          # Optional preload for group-select: [wall_a, wall_b]
          def initialize(preset_walls = nil)
            @preset_walls = preset_walls
          end

          def activate
            @ip = Sketchup::InputPoint.new
            @wall_a = nil
            @end_a = nil
            @wall_b = nil
            @end_b = nil
            @hover_end = nil
            @hover_wall = nil
            @phase = :pick_a # :pick_a | :pick_b | :rotate
            @angle_deg = 90
            @orig_b_tr = nil
            @preview_centre = nil
            try_preload_from_selection!
            update_status
          end

          def deactivate(view)
            restore_wall_b_if_preview!
            view.invalidate
          end

          def resume(view)
            update_status
            view.invalidate
          end

          def onCancel(_reason, view)
            restore_wall_b_if_preview!
            @wall_a = nil
            @end_a = nil
            @wall_b = nil
            @end_b = nil
            @phase = :pick_a
            @angle_deg = 90
            @preview_centre = nil
            update_status
            view.invalidate
          end

          def onMouseMove(_flags, x, y, view)
            @ip.pick(view, x, y)
            if @phase == :rotate && @wall_a && @wall_a.valid? && @wall_b && @wall_b.valid?
              update_rotate_preview!
            else
              wall = pick_fabric_wall(view, x, y)
              @hover_wall = wall
              @hover_end = if wall && wall.valid? && @ip.valid?
                             Fabric::Geometry.nearest_end_at_point(wall, @ip.position)
                           end
            end
            update_status
            view.invalidate
          end

          def onLButtonDown(_flags, x, y, view)
            @ip.pick(view, x, y)
            case @phase
            when :pick_a
              pick_wall_a!(view, x, y)
            when :pick_b
              pick_wall_b!(view, x, y)
            when :rotate
              commit_join!
            end
            view.invalidate
          end

          def draw(view)
            if @wall_a && @wall_a.valid?
              draw_wall_ends(view, @wall_a, @end_a, true)
            end
            if @phase != :rotate && @hover_wall && @hover_wall.valid? &&
               (@wall_a.nil? || @hover_wall.entityID != @wall_a.entityID)
              draw_wall_ends(view, @hover_wall, @hover_end, false)
            end
            if @phase == :rotate && @preview_centre
              draw_join_preview(view, @preview_centre)
              draw_angle_label(view)
            end
            return unless @ip && @ip.valid?
            view.draw_points([@ip.position], 8, 2, 'red')
          end

          def getExtents
            bb = Geom::BoundingBox.new
            bb.add(@ip.position) if @ip && @ip.valid?
            add_wall_tips_to_bb!(bb, @wall_a)
            add_wall_tips_to_bb!(bb, @wall_b)
            add_wall_tips_to_bb!(bb, @hover_wall)
            if @preview_centre
              bb.add(@preview_centre)
            end
            bb
          end

          private

          def try_preload_from_selection!
            walls = @preset_walls
            if walls.nil? || walls.size < 2
              walls = FrameSize.fabric_walls_in_selection
            end
            return unless walls && walls.size >= 2
            a = walls[0]
            b = walls[1]
            return unless a && a.valid? && b && b.valid?
            end_a, end_b = Fabric::Geometry.best_mating_ends(a, b)
            @wall_a = a
            @wall_b = b
            @end_a = end_a
            @end_b = end_b
            @orig_b_tr = b.transformation
            @phase = :rotate
            @angle_deg = Fabric::Geometry.join_angle_from_wall_b(a, b, end_a)
            update_rotate_preview!
          rescue StandardError
            @phase = :pick_a
          end

          def pick_wall_a!(view, x, y)
            wall = pick_fabric_wall(view, x, y) || selected_fabric_wall
            unless wall && wall.valid?
              UI.messagebox('Fabric Join: click near the left or right end of the fixed wall.')
              return
            end
            point = @ip.valid? ? @ip.position : wall.transformation.origin
            @wall_a = wall
            @end_a = Fabric::Geometry.nearest_end_at_point(wall, point)
            @phase = :pick_b
            update_status
          end

          def pick_wall_b!(view, x, y)
            wall = pick_fabric_wall(view, x, y) || selected_fabric_wall
            unless wall && wall.valid?
              UI.messagebox('Fabric Join: click near the left or right end of the moving wall.')
              return
            end
            if wall.entityID == @wall_a.entityID
              @end_a = Fabric::Geometry.nearest_end_at_point(
                wall,
                @ip.valid? ? @ip.position : wall.transformation.origin
              )
              update_status
              return
            end
            point = @ip.valid? ? @ip.position : wall.transformation.origin
            @wall_b = wall
            @end_b = Fabric::Geometry.nearest_end_at_point(wall, point)
            @orig_b_tr = wall.transformation
            @phase = :rotate
            @angle_deg = Fabric::Geometry.join_angle_from_point(@wall_a, @end_a, point)
            update_rotate_preview!
            update_status
          end

          def update_rotate_preview!
            return unless @wall_a && @wall_a.valid? && @wall_b && @wall_b.valid?
            pt = if @ip && @ip.valid?
                   @ip.position
                 else
                   @wall_b.transformation.origin
                 end
            @angle_deg = Fabric::Geometry.join_angle_from_point(@wall_a, @end_a, pt)
            @preview_centre = Fabric::Geometry.pose_wall_for_join_angle!(
              @wall_a, @wall_b, @angle_deg, end_a: @end_a, end_b: @end_b
            )
          rescue StandardError => e
            puts "[ISOframe][Fabric] join preview failed: #{e.message}"
          end

          def restore_wall_b_if_preview!
            return unless @orig_b_tr && @wall_b && @wall_b.valid?
            @wall_b.transformation = @orig_b_tr
            Constraints.snap_floor_sitting_to_floor!(@wall_b)
          rescue StandardError
            nil
          ensure
            @orig_b_tr = nil
            @preview_centre = nil
          end

          def commit_join!
            return unless @wall_a && @wall_a.valid? && @wall_b && @wall_b.valid?
            # Preview already posed B; restore then commit in one operation.
            angle = @angle_deg
            end_a = @end_a
            end_b = @end_b
            wall_a = @wall_a
            wall_b = @wall_b
            restore_wall_b_if_preview!
            model = Sketchup.active_model
            model.start_operation("Fabric Join #{angle}°", true)
            begin
              join = Fabric::Geometry.join_walls_at_angle!(
                wall_a, wall_b, angle_deg: angle, end_a: end_a, end_b: end_b
              )
              unless join
                model.abort_operation
                UI.messagebox('Fabric Join failed.')
                return
              end
              model.selection.clear
              model.selection.add(wall_a)
              model.selection.add(wall_b)
              model.selection.add(join)
              Sketchup.status_text =
                "Fabric Join: snapped to #{angle}° (37 mm post; no mirror)."
              model.commit_operation
              @wall_a = nil
              @wall_b = nil
              @phase = :pick_a
              Sketchup.active_model.select_tool(nil)
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Fabric Join failed:\n#{e.message}")
            end
          end

          def draw_wall_ends(view, wall, selected_end, is_anchor)
            left = Fabric::Geometry.viewer_left_tip_world(wall)
            right = Fabric::Geometry.viewer_right_tip_world(wall)
            view.draw_points([left], 10, 2, selected_end == :left ? 'orange' : 'cyan')
            view.draw_points([right], 10, 2, selected_end == :right ? 'orange' : 'cyan')
            return unless is_anchor && selected_end
            tip = selected_end == :left ? left : right
            view.draw_points([tip], 14, 2, 'orange')
          end

          def draw_join_preview(view, centre)
            half = Fabric::Constants::HALF_POST_MM.mm
            # Axis-aligned guide square in plan at join centre (approximate).
            pts = [
              Geom::Point3d.new(centre.x - half, centre.y - half, centre.z),
              Geom::Point3d.new(centre.x + half, centre.y - half, centre.z),
              Geom::Point3d.new(centre.x + half, centre.y + half, centre.z),
              Geom::Point3d.new(centre.x - half, centre.y + half, centre.z)
            ]
            view.drawing_color = 'red'
            view.draw(GL_LINE_LOOP, pts)
            view.draw_points([centre], 10, 2, 'red')
          rescue StandardError
            nil
          end

          def draw_angle_label(view)
            return unless @ip && @ip.valid?
            label = case @angle_deg
                    when 90 then '90° internal'
                    when 180 then '180° straight'
                    when 270 then '270° external'
                    else "#{@angle_deg}°"
                    end
            view.draw_text(@ip.position, " Snap #{label}")
          rescue StandardError
            nil
          end

          def add_wall_tips_to_bb!(bb, wall)
            return unless wall && wall.valid?
            bb.add(Fabric::Geometry.viewer_left_tip_world(wall))
            bb.add(Fabric::Geometry.viewer_right_tip_world(wall))
          end

          def update_status
            case @phase
            when :pick_a
              Sketchup.status_text =
                'Fabric Join: click near LEFT/RIGHT end of the FIXED wall.'
            when :pick_b
              side = @end_a == :left ? 'LEFT' : 'RIGHT'
              Sketchup.status_text =
                "Fabric Join: fixed #{side} locked — click near LEFT/RIGHT end of the MOVING wall."
            when :rotate
              label = case @angle_deg
                      when 90 then '90° internal'
                      when 180 then '180° straight'
                      when 270 then '270° external'
                      else "#{@angle_deg}°"
                      end
              Sketchup.status_text =
                "Fabric Join: move mouse to snap #{label} — click to place. Esc cancels. (only 90/180/270)"
            end
          end

          def selected_fabric_wall
            model = Sketchup.active_model
            return nil unless model
            model.selection.grep(Sketchup::ComponentInstance).find { |e| fabric_wall?(e) }
          end

          def fabric_wall?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s ==
              ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL
          end

          def pick_fabric_wall(view, x, y)
            ph = view.pick_helper
            ph.do_pick(x, y)
            best = nil
            ph.count.times do |i|
              path = ph.path_at(i)
              next unless path
              path.reverse_each do |e|
                if fabric_wall?(e)
                  best = e
                  break
                end
              end
              break if best
            end
            best
          rescue StandardError
            nil
          end
        end
      end
    end
  end
end
