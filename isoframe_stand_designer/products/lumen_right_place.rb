# frozen_string_literal: true
# v0.1.199 Lumen place. The locked Place tool is left as it was.
# The first Lumen stays where he clicks. Each later Lumen joins the
# right-hand side of the previous Lumen, using that module's current
# position and orientation. A selected Wave takes the Lumen on its
# current right-hand end.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module RightPlace
          module_function

          KEY_SEQ = 'lumen_place_seq'

          def lumen_modules(model)
            return [] unless model
            model.active_entities.grep(Sketchup::ComponentInstance).select { |e| Geometry.lumen_module?(e) }
          rescue StandardError
            []
          end

          def place_seq(mod)
            Attributes.get(mod, KEY_SEQ, 0).to_i
          rescue StandardError
            0
          end

          def next_seq(model)
            lumen_modules(model).map { |m| place_seq(m) }.max.to_i + 1
          end

          def previous_lumen(model)
            mods = lumen_modules(model)
            return nil if mods.empty?
            mods.max_by { |m| [place_seq(m), m.persistent_id.to_i] }
          end

          def selected_wave(model)
            return nil unless model && model.respond_to?(:selection)
            model.selection.grep(Sketchup::ComponentInstance).find { |e| Docking.wave_module?(e) }
          rescue StandardError
            nil
          end

          def tip_near?(a, b, tol_mm = 2.0)
            a.distance(b) <= tol_mm.mm
          rescue StandardError
            false
          end

          def right_anchor(model, mod)
            return nil unless mod && mod.valid?
            seen = {}
            current = mod
            while current && current.valid? && !seen[current.entityID]
              seen[current.entityID] = true
              tip = Geometry.viewer_right_tip_world(current)
              nxt = lumen_modules(model).find do |other|
                next false if other.entityID == current.entityID || seen[other.entityID]
                tip_near?(Geometry.viewer_left_tip_world(other), tip) ||
                  tip_near?(Geometry.viewer_right_tip_world(other), tip)
              end
              break unless nxt
              current = nxt
            end
            current
          end

          def lumen_on_wave_right(model, wave)
            dock = Products::Wave::Join.wall_free_dock(wave)
            host, wave_end = dock if dock
            host ||= wave
            wave_end ||= :right
            strip = Docking.strip_for_wave_end(model, host, wave_end)
            return nil unless strip
            pid = Docking.strip_lumen_pid(strip).to_s
            lumen_modules(model).find { |m| Geometry.persistent_id_str(m) == pid }
          rescue StandardError
            nil
          end

          def place_module!(model, point, wave: nil)
            wave ||= selected_wave(model)
            inst = Geometry.place_module!(model, point)
            Attributes.set(inst, KEY_SEQ, next_seq(model))
            if wave && wave.valid?
              dock_to_wave!(model, wave, inst)
            else
              prev = previous_lumen_except(model, inst)
              anchor = prev ? right_anchor(model, prev) : nil
              if anchor && anchor.valid?
                joined = Geometry.join_walls_with_feet!(
                  anchor, inst,
                  join_type: Constants::JOIN_TYPE_STRAIGHT,
                  end_a: :right
                )
                raise 'Could not join the new Lumen to the right of the previous module.' unless joined
              end
            end
            inst
          end

          def previous_lumen_except(model, inst)
            mods = lumen_modules(model).reject { |m| m.entityID == inst.entityID }
            return nil if mods.empty?
            mods.max_by { |m| [place_seq(m), m.persistent_id.to_i] }
          end

          def dock_to_wave!(model, wave, inst)
            hosted = lumen_on_wave_right(model, wave)
            if hosted && hosted.valid?
              anchor = right_anchor(model, hosted)
              joined = Geometry.join_walls_with_feet!(
                anchor, inst,
                join_type: Constants::JOIN_TYPE_STRAIGHT,
                end_a: :right
              )
              raise 'Could not join the new Lumen to the right of the Lumen on the Wave.' unless joined
            else
              dock = Products::Wave::Join.wall_free_dock(wave)
              host, wave_end = dock if dock
              host ||= wave
              wave_end ||= :right
              strip = Docking.join!(host, wave_end, inst)
              raise 'Could not join the Lumen to the right of the Wave.' unless strip && strip.valid?
            end
            inst
          end
        end

        class RightPlaceTool
          def activate
            @ip = Sketchup::InputPoint.new
            @awaiting_size = false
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
            return if @awaiting_size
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
            if RightPlace.selected_wave(model)
              Sketchup.status_text =
                'Lumen: click to place on the right of the selected Wave. Esc cancels.'
            elsif RightPlace.previous_lumen(model)
              Sketchup.status_text =
                'Lumen: click to join the next module to the right of the previous Lumen. Esc cancels.'
            else
              Sketchup.status_text =
                'Lumen: click floorspace to place Midi 800 (800 × 2270 mm). Esc cancels.'
            end
          end

          def place_at(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            model.start_operation('Place Lumen Midi 800', true)
            inst = nil
            begin
              inst = RightPlace.place_module!(model, point)
              model.selection.clear
              model.selection.add(inst)
              Sketchup.status_text =
                'Lumen Midi 800 placed — set height and width. Cancel keeps this size.'
              model.commit_operation
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Place Lumen failed:\n#{e.message}")
              return
            end
            schedule_frame_size(inst)
          end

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
            FrameSize.prompt_wall!(wall) if wall
          rescue StandardError => e
            UI.messagebox("Lumen Frame Size failed:\n#{e.message}") if defined?(UI)
          ensure
            @awaiting_size = false
          end
        end
      end
    end
  end
end
