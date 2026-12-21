# frozen_string_literal: true
# Fixed frame modules. Same fabric wall geometry and layout, including the
# rail heights and the bracing beam heights. The width stays as placed.
# After placement the height can change to Midi, Maxi, Super-Maxi, or Ultra-Maxi.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module FixedFrame
          module_function

          KEY_FIXED = 'fabric_fixed_frame'
          KEY_SEQ = 'fabric_fixed_seq'
          WIDTHS_MM = [250.0, 400.0, 500.0, 750.0, 1000.0].freeze
          WIDTH_MIN_MM = 250.0
          WIDTH_MAX_MM = 1000.0
          SPECIAL = 'Special'
          INSTANCE_NAME = 'ISOframe Fixed Frame'

          def fixed?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            Attributes.get(ent, KEY_FIXED).to_s == '1'
          rescue StandardError
            false
          end

          def width_allowed?(width_mm)
            w = width_mm.to_f
            w >= WIDTH_MIN_MM && w <= WIDTH_MAX_MM
          end

          # Dropdown labels are "250 mm". A typed special width may be "500" or "500 mm".
          def parse_width(raw)
            text = raw.to_s.strip.tr(',', '.')
            return nil if text.empty?
            match = text.match(/\A(-?\d+(?:\.\d+)?)/)
            return nil unless match
            Float(match[1])
          rescue StandardError
            nil
          end

          # Ask height, then width. Returns [height_key, width_mm] or nil.
          def prompt_size!
            labels = FrameSize::HEIGHT_CHOICES.map { |_, lab| lab }
            height_in = UI.inputbox(
              ['Height'],
              [labels.first],
              [labels.join('|')],
              'Fixed frame module — height'
            )
            return nil unless height_in
            height_key = FrameSize.height_key_from_label(height_in[0])
            unless height_key
              UI.messagebox("Unknown height: #{height_in[0]}")
              return nil
            end

            width_labels = WIDTHS_MM.map { |w| "#{w.to_i} mm" } + [SPECIAL]
            width_in = UI.inputbox(
              ['Width'],
              [width_labels.first],
              [width_labels.join('|')],
              'Fixed frame module — width'
            )
            return nil unless width_in
            choice = width_in[0].to_s.strip
            width = if choice == SPECIAL
                      special = UI.inputbox(
                        ['Width (mm)'],
                        ['500'],
                        [''],
                        'Fixed frame module — special width'
                      )
                      return nil unless special
                      parse_width(special[0])
                    else
                      parse_width(choice)
                    end
            unless width && width_allowed?(width)
              UI.messagebox('Width must be from 250 mm to 1000 mm.')
              return nil
            end
            [height_key, width.to_f]
          end

          def start!
            return false unless License.require_active!
            size = prompt_size!
            return false unless size
            Sketchup.active_model.select_tool(PlaceTool.new(size[0], size[1]))
            true
          end

          def frames(model)
            return [] unless model
            model.active_entities.grep(Sketchup::ComponentInstance).select { |e| fixed?(e) }
          rescue StandardError
            []
          end

          def place_seq(inst)
            Attributes.get(inst, KEY_SEQ, 0).to_i
          rescue StandardError
            0
          end

          def previous_frame(model)
            list = frames(model)
            return nil if list.empty?
            list.max_by { |w| [place_seq(w), w.persistent_id.to_i] }
          end

          def tip_near?(a, b, tol_mm = 2.0)
            a.distance(b) <= tol_mm.mm
          rescue StandardError
            false
          end

          # Free right-hand end of the fixed-frame run, using current transforms.
          def right_anchor(model, frame)
            return nil unless frame && frame.valid?
            seen = {}
            current = frame
            while current && current.valid? && !seen[current.entityID]
              seen[current.entityID] = true
              tip = Geometry.viewer_right_tip_world(current)
              nxt = frames(model).find do |other|
                next false if other.entityID == current.entityID || seen[other.entityID]
                tip_near?(Geometry.viewer_left_tip_world(other), tip) ||
                  tip_near?(Geometry.viewer_right_tip_world(other), tip)
              end
              break unless nxt
              current = nxt
            end
            current
          end

          def place!(model, point, height_key, width_mm)
            width = width_mm.to_f
            raise 'Width must be from 250 mm to 1000 mm.' unless width_allowed?(width)
            height = height_key.to_s
            height = Constants::DEFAULT_HEIGHT unless Constants::HEIGHTS_MM.key?(height)
            defn = Geometry.definition_for_fixed!(model, width, height)
            prev = previous_frame(model)
            anchor = prev ? right_anchor(model, prev) : nil
            origin = if anchor && anchor.valid?
                       Geometry.viewer_right_tip_world(anchor)
                     else
                       Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
                     end
            tr = Geometry.placement_transform(origin)
            inst = model.active_entities.add_instance(defn, tr)
            inst.name = INSTANCE_NAME
            seq = frames(model).map { |w| place_seq(w) }.max.to_i + 1
            Attributes.set_many(inst, {
              ::ISOframe::StandDesigner::Constants::KEY_RANGE =>
                ::ISOframe::StandDesigner::Constants::RANGE_FABRIC,
              ::ISOframe::StandDesigner::Constants::KEY_TYPE =>
                ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL,
              ::ISOframe::StandDesigner::Constants::KEY_HEIGHT => height,
              ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM => width,
              ::ISOframe::StandDesigner::Constants::KEY_FLOOR_SLIDE => '1',
              ::ISOframe::StandDesigner::Constants::KEY_FLEX => 0.0,
              KEY_FIXED => '1',
              KEY_SEQ => seq
            })
            Constraints.mark_floor_slide!(inst)
            Constraints.snap_floor_sitting_to_floor!(inst)
            if anchor && anchor.valid?
              joined = Geometry.join_walls_at_type!(
                anchor, inst,
                join_type: Constants::JOIN_TYPE_STRAIGHT_180,
                end_a: :right,
                end_b: :left
              )
              raise 'Could not join the new fixed frame to the right of the previous frame.' unless joined
            end
            inst
          end

          class PlaceTool
            def initialize(height_key, width_mm)
              @height_key = height_key
              @width_mm = width_mm.to_f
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
              h = Geometry.height_mm(@height_key).to_i
              Sketchup.status_text =
                "Fixed frame: click floorspace to place #{@width_mm.to_i} × #{h} mm. Esc cancels."
            end

            def place_at(point)
              return unless License.require_active!
              return unless Floorspace.require_defined!
              model = Sketchup.active_model
              model.start_operation('Place fixed frame module', true)
              begin
                inst = FixedFrame.place!(model, point, @height_key, @width_mm)
                model.selection.clear
                model.selection.add(inst)
                Sketchup.status_text =
                  "Fixed frame placed — #{@width_mm.to_i} × #{Geometry.height_mm(@height_key).to_i} mm. It stays this size."
                model.commit_operation
              rescue StandardError => e
                model.abort_operation
                UI.messagebox("Place fixed frame failed:\n#{e.message}")
              end
            end
          end
        end
      end
    end
  end
end
