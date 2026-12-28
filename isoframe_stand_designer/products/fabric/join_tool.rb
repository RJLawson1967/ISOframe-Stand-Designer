# frozen_string_literal: true
# Fabric Join (v0.1.107) — pick mating ends after dialog chooses type/variant.
# Types: Internal 90 / Straight 180 / External 270 (+ optional soft quadrant).
# Static wall = first pick (fixed). Dynamic wall = second pick (moves).
# First-attempt: defer preload finish until tool is fully active.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        class JoinTool
          def initialize(join_type: Fabric::Constants::JOIN_TYPE_INTERNAL_90,
                         join_variant: Fabric::Constants::JOIN_VARIANT_SQUARE_POST,
                         preset_walls: nil)
            @join_type = Fabric::Geometry.normalize_join_type(join_type)
            @join_variant = Fabric::Geometry.normalize_join_variant(join_variant)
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
            @end_b = nil
            update_status
            view.invalidate
          end

          def onMouseMove(_flags, x, y, view)
            @ip.pick(view, x, y)
            wall = pick_fabric_wall(view, x, y)
            @hover_wall = wall
            @hover_end = if wall && wall.valid? && @ip.valid?
                           Fabric::Geometry.nearest_end_at_point(wall, @ip.position)
                         end
            update_status
            view.invalidate
          end

          def onLButtonDown(_flags, x, y, view)
            @ip.pick(view, x, y)
            wall = pick_fabric_wall(view, x, y) || selected_fabric_wall
            unless wall && wall.valid?
              UI.messagebox('Fabric Join: click near the left or right end of a Fabric wall.')
              return
            end
            point = @ip.valid? ? @ip.position : wall.transformation.origin
            which = Fabric::Geometry.nearest_end_at_point(wall, point)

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
            if walls.nil? || walls.size < 2
              walls = FrameSize.fabric_walls_in_selection
            end
            return unless walls && walls.size >= 2
            a = walls[0]
            b = walls[1]
            return unless a && a.valid? && b && b.valid?
            # Earlier wall stays. Later wall moves onto the earlier wall's right.
            a, b = Place.order_for_join(a, b)
            @wall_a = a
            @wall_b = b
            @end_a = :right
            @end_b = :left
            # Defer finish_join until tool is fully active — start_operation during
            # activate is a common first-attempt fail (second click then works).
            UI.start_timer(0.0, false) do
              next unless @wall_a && @wall_a.valid? && @wall_b && @wall_b.valid?
              finish_join!
            end
          rescue StandardError
            nil
          end

          def type_label
            case @join_type
            when Fabric::Constants::JOIN_TYPE_STRAIGHT_180 then 'Straight 180°'
            when Fabric::Constants::JOIN_TYPE_EXTERNAL_270 then 'External 90°'
            when Fabric::Constants::JOIN_TYPE_FABRIC_EXTERNAL then 'Fabric External'
            else 'Internal 90°'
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

          def add_wall_tips_to_bb!(bb, wall)
            return unless wall && wall.valid?
            bb.add(Fabric::Geometry.viewer_left_tip_world(wall))
            bb.add(Fabric::Geometry.viewer_right_tip_world(wall))
          end

          def update_status
            label = type_label
            if @wall_a && @wall_a.valid?
              side = @end_a == :left ? 'LEFT' : 'RIGHT'
              Sketchup.status_text =
                "Fabric Join (#{label}): Static #{side} — click LEFT/RIGHT end of Dynamic wall. Esc cancels."
            else
              Sketchup.status_text =
                "Fabric Join (#{label}): click near LEFT/RIGHT end of the Static wall."
            end
          end

          def finish_join!
            model = Sketchup.active_model
            unless @wall_a && @wall_a.valid? && @wall_b && @wall_b.valid?
              UI.messagebox('Fabric Join failed: wall selection is no longer valid.')
              @wall_a = @wall_b = nil
              @end_a = @end_b = nil
              update_status
              return
            end
            if @join_type == Fabric::Constants::JOIN_TYPE_STRAIGHT_180 ||
               @join_type == Fabric::Constants::JOIN_TYPE_FABRIC_EXTERNAL
              Fabric::Geometry.drop_selected_fabric_joins!(model)
            end
            if @join_type == Fabric::Constants::JOIN_TYPE_FABRIC_EXTERNAL
              refusal = Fabric::Geometry.fabric_external_refusal(@wall_a, @wall_b)
              if refusal
                UI.messagebox(refusal)
                return
              end
            end
            earlier, later = Place.order_for_join(@wall_a, @wall_b)
            earlier_end = earlier.entityID == @wall_a.entityID ? @end_a : @end_b
            later_end = later.entityID == @wall_b.entityID ? @end_b : @end_a
            later_end = :left if later_end.nil?
            @wall_a = earlier
            @wall_b = later
            # A later fabric wall joins the free right-hand side of a storage
            # room. A fabric wall still joins on the earlier wall's right end.
            if defined?(StorageRoom) && StorageRoom.room?(@wall_a)
              @end_a = StorageRoom.join_end_for_later_wall(@wall_a)
            else
              @end_a = :right
            end
            @end_b = later_end
            # Left to right: the later piece joins on its viewer-left side.
            # A storage room after a fabric wall uses the room's left side.
            # A fabric wall after a storage room uses that wall's left side.
            if defined?(StorageRoom) && (StorageRoom.room?(@wall_a) || StorageRoom.room?(@wall_b))
              @end_b = :left
            end
            model.start_operation("Fabric Join #{type_label}", true)
            begin
              join = Fabric::Geometry.join_walls_at_type!(
                @wall_a, @wall_b,
                join_type: @join_type,
                join_variant: @join_variant,
                end_a: @end_a,
                end_b: @end_b
              )
              unless join && join.respond_to?(:valid?) && join.valid?
                model.abort_operation
                # One silent retry — covers residual first-attempt races.
                unless @join_retried
                  @join_retried = true
                  model.start_operation("Fabric Join #{type_label}", true)
                  join = Fabric::Geometry.join_walls_at_type!(
                    @wall_a, @wall_b,
                    join_type: @join_type,
                    join_variant: @join_variant,
                    end_a: @end_a,
                    end_b: @end_b
                  )
                  unless join && join.respond_to?(:valid?) && join.valid?
                    model.abort_operation
                    UI.messagebox('Fabric Join failed.')
                    return
                  end
                else
                  UI.messagebox('Fabric Join failed.')
                  return
                end
              end
              begin
                model.selection.clear
                model.selection.add(@wall_a) if @wall_a && @wall_a.valid?
                model.selection.add(@wall_b) if @wall_b && @wall_b.valid?
                connector = join && join.valid? &&
                            join.entityID != @wall_a.entityID &&
                            join.entityID != @wall_b.entityID
                model.selection.add(join) if connector
              rescue StandardError
                nil
              end
              if @join_type == Fabric::Constants::JOIN_TYPE_STRAIGHT_180
                Sketchup.status_text =
                  'Fabric Join: Straight 180° — the frames meet and the post is removed.'
              elsif @join_type == Fabric::Constants::JOIN_TYPE_FABRIC_EXTERNAL
                Sketchup.status_text =
                  'Fabric Join: Fabric External — the outside graphics meet at the corner.'
              else
                vtxt = if @join_type == Fabric::Constants::JOIN_TYPE_EXTERNAL_270 &&
                          @join_variant == Fabric::Constants::JOIN_VARIANT_QUADRANT
                         'quadrant profile (soft edges)'
                       else
                         'square post'
                       end
                Sketchup.status_text =
                  "Fabric Join: #{type_label} placed (Static fixed, Dynamic moved; #{vtxt}; no mirror)."
              end
              model.commit_operation
              @wall_a = nil
              @end_a = nil
              @wall_b = nil
              @end_b = nil
              @join_retried = false
              Sketchup.active_model.select_tool(nil)
            rescue StandardError => e
              begin
                model.abort_operation
              rescue StandardError
                nil
              end
              msg = e.message.to_s
              msg = 'wall or connector was deleted during join — try again' if msg =~ /deleted Entity/i
              UI.messagebox("Fabric Join failed:\n#{msg}")
            end
          end

          def selected_fabric_wall
            model = Sketchup.active_model
            return nil unless model
            model.selection.grep(Sketchup::ComponentInstance).find { |e| fabric_wall?(e) }
          end

          def fabric_wall?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            return true if defined?(StorageRoom) && StorageRoom.room?(ent)
            if defined?(UniversalDoor) && UniversalDoor.door?(ent)
              return false if defined?(StorageRoom) && StorageRoom.parent_of(ent)
              return false if defined?(StorageRoom) && StorageRoom.room?(ent)
              return @join_type != Fabric::Constants::JOIN_TYPE_FABRIC_EXTERNAL
            end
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
              path.reverse_each do |ent|
                host = defined?(StorageRoom) ? StorageRoom.parent_of(ent) : nil
                if host
                  best = host
                  break
                end
                if fabric_wall?(ent)
                  best = ent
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
