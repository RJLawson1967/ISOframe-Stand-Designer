# frozen_string_literal: true
# Lumen Join — pick Static end then Dynamic wall, after the dialog chose the type.
# Types: Straight (modules click together, no post) / Internal 90 (37 mm post).
# Static wall = first pick (fixed). Dynamic wall = second pick (moves).
# Same flow as Fabric's JoinTool (deferred preload, one silent retry), Lumen only.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        class JoinTool
          def initialize(join_type: Lumen::Constants::JOIN_TYPE_STRAIGHT, preset_walls: nil)
            @join_type = Lumen::Geometry.normalize_join_type(join_type)
            @preset_walls = preset_walls
          end

          def activate
            @ip = Sketchup::InputPoint.new
            @wall_a = nil
            @end_a = nil
            @wall_b = nil
            @end_b = nil
            @hover_wall = nil
            @hover_end = nil
            @join_retried = false
            try_preload_from_selection!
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
            @wall_a = nil
            @end_a = nil
            @wall_b = nil
            update_status
            view.invalidate
          end

          def onMouseMove(_flags, x, y, view)
            @ip.pick(view, x, y)
            wall = pick_lumen_wall(view, x, y)
            @hover_wall = wall
            @hover_end = if wall && wall.valid? && @ip.valid?
                           Lumen::Docking.nearest_end(wall, @ip.position)
                         end
            update_status
            view.invalidate
          end

          def onLButtonDown(_flags, x, y, view)
            @ip.pick(view, x, y)
            wall = pick_lumen_wall(view, x, y) || selected_lumen_wall
            unless wall && wall.valid?
              UI.messagebox('Lumen Join: click a Lumen module (or a Wave module) near the end you want to join.')
              return
            end
            point = @ip.valid? ? @ip.position : wall.transformation.origin
            which = Lumen::Docking.nearest_end(wall, point)

            if @wall_a.nil? || !@wall_a.valid?
              @wall_a = wall
              @end_a = which
              update_status
              view.invalidate
              return
            end
            if wall.entityID == @wall_a.entityID
              @end_a = which
              update_status
              view.invalidate
              return
            end
            @wall_b = wall
            @end_b = which
            finish_join!
            view.invalidate
          end

          def draw(view)
            draw_wall_ends(view, @wall_a, @end_a, true) if @wall_a && @wall_a.valid?
            if @hover_wall && @hover_wall.valid? &&
               (@wall_a.nil? || @hover_wall.entityID != @wall_a.entityID)
              draw_wall_ends(view, @hover_wall, @hover_end, false)
            end
            return unless @ip && @ip.valid?
            view.draw_points([@ip.position], 8, 2, 'red')
          end

          def getExtents
            bb = Geom::BoundingBox.new
            bb.add(@ip.position) if @ip && @ip.valid?
            add_wall_tips_to_bb!(bb, @wall_a)
            add_wall_tips_to_bb!(bb, @hover_wall)
            bb
          end

          private

          def try_preload_from_selection!
            walls = @preset_walls
            walls = FrameSize.lumen_walls_in_selection if walls.nil? || walls.size < 2
            return unless walls && walls.size >= 2
            a = walls[0]
            b = walls[1]
            return unless a && a.valid? && b && b.valid?
            end_a, end_b = Lumen::Docking.best_mating_ends(a, b)
            @wall_a = a
            @wall_b = b
            @end_a = end_a
            @end_b = end_b
            # Defer until the tool is fully active (start_operation inside activate
            # is a known first-attempt failure in Fabric).
            UI.start_timer(0.0, false) do
              next unless @wall_a && @wall_a.valid? && @wall_b && @wall_b.valid?
              finish_join!
            end
          rescue StandardError
            nil
          end

          def type_label
            if @join_type == Lumen::Constants::JOIN_TYPE_INTERNAL_90
              'Internal 90°'
            else
              'Straight'
            end
          end

          def draw_wall_ends(view, wall, selected_end, is_anchor)
            left = Lumen::Docking.tip_for_end(wall, :left)
            right = Lumen::Docking.tip_for_end(wall, :right)
            view.draw_points([left], 10, 2, selected_end == :left ? 'orange' : 'cyan')
            view.draw_points([right], 10, 2, selected_end == :right ? 'orange' : 'cyan')
            return unless is_anchor && selected_end
            view.draw_points([selected_end == :left ? left : right], 14, 2, 'orange')
          end

          def add_wall_tips_to_bb!(bb, wall)
            return unless wall && wall.valid?
            bb.add(Lumen::Docking.tip_for_end(wall, :left))
            bb.add(Lumen::Docking.tip_for_end(wall, :right))
          end

          def update_status
            label = type_label
            if @wall_a && @wall_a.valid?
              if @join_type == Lumen::Constants::JOIN_TYPE_INTERNAL_90
                Sketchup.status_text =
                  "Lumen Join (#{label}): click the other module. The left-hand side stays, the right-hand side moves. Esc cancels."
              else
                side = @end_a == :left ? 'LEFT' : 'RIGHT'
                Sketchup.status_text =
                  "Lumen Join (#{label}): Static #{side} end chosen — click the Dynamic module (it moves). Esc cancels."
              end
            elsif @join_type == Lumen::Constants::JOIN_TYPE_INTERNAL_90
              Sketchup.status_text =
                "Lumen Join (#{label}): click near the join. The left-hand side stays, the right-hand side moves. Esc cancels."
            else
              Sketchup.status_text =
                "Lumen Join (#{label}): click near the LEFT/RIGHT end of the Static module (stays put)."
            end
          end

          def finish_join!
            model = Sketchup.active_model
            unless @wall_a && @wall_a.valid? && @wall_b && @wall_b.valid?
              UI.messagebox('Lumen Join failed: module selection is no longer valid.')
              @wall_a = @wall_b = nil
              @end_a = nil
              update_status
              return
            end
            model.start_operation("Lumen Join #{type_label}", true)
            begin
              join = run_join
              unless join_ok?(join)
                model.abort_operation
                unless @join_retried
                  @join_retried = true
                  model.start_operation("Lumen Join #{type_label}", true)
                  join = run_join
                  unless join_ok?(join)
                    model.abort_operation
                    UI.messagebox(Lumen::Chains.failure_message)
                    return
                  end
                else
                  UI.messagebox(Lumen::Chains.failure_message)
                  return
                end
              end
              model.selection.clear
              model.selection.add(@wall_a) if @wall_a.valid?
              model.selection.add(@wall_b) if @wall_b.valid?
              Sketchup.status_text = if @join_type == Lumen::Constants::JOIN_TYPE_INTERNAL_90
                                       "Lumen Join: #{type_label} done (left-hand side stayed, right-hand side moved; no mirror)."
                                     else
                                       "Lumen Join: #{type_label} done (Static fixed, Dynamic moved; no mirror)."
                                     end
              model.commit_operation
              @wall_a = nil
              @end_a = nil
              @wall_b = nil
              @join_retried = false
              Sketchup.active_model.select_tool(nil)
            rescue StandardError => e
              begin
                model.abort_operation
              rescue StandardError
                nil
              end
              msg = e.message.to_s
              msg = 'module or connector was deleted during join — try again' if msg =~ /deleted Entity/i
              UI.messagebox("Lumen Join failed:\n#{msg}")
            end
          end

          def run_join
            if Lumen::Docking.mixed?(@wall_a, @wall_b)
              return Lumen::Docking.join_pair!(@wall_a, @end_a, @wall_b, @end_b)
            end
            if Lumen::Docking.wave_module?(@wall_a) || Lumen::Docking.wave_module?(@wall_b)
              return Lumen::Chains.fail_with('Pick one Wave module and one Lumen module.')
            end
            Lumen::Geometry.join_walls_with_feet!(
              @wall_a, @wall_b, join_type: @join_type, end_a: @end_a
            )
          end

          def join_ok?(join)
            join && join.respond_to?(:valid?) && join.valid?
          end

          def selected_lumen_wall
            model = Sketchup.active_model
            return nil unless model
            model.selection.grep(Sketchup::ComponentInstance).find { |e| Lumen::Docking.joinable?(e) }
          end

          def pick_lumen_wall(view, x, y)
            ph = view.pick_helper
            ph.do_pick(x, y)
            ph.count.times do |i|
              path = ph.path_at(i)
              next unless path
              path.reverse_each do |ent|
                return ent if Lumen::Docking.joinable?(ent)
              end
            end
            nil
          rescue StandardError
            nil
          end
        end
      end
    end
  end
end
