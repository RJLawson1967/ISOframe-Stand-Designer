# frozen_string_literal: true
# Lumen Frame Size dialog — select a Lumen module → set height + width.
# Widths 800 / 900 / 1000 only; heights Midi / Maxi only. Modules cannot be extended.
# Viewer-LEFT edge stays fixed when the width changes. Linked connector posts
# resize to the shorter of the two modules.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module FrameSize
          module_function

          C = Products::Lumen::Constants

          HEIGHT_CHOICES = [
            ['midi', 'Midi 2270'],
            ['maxi', 'Maxi 2470']
          ].freeze

          WIDTH_CHOICES = C::WIDTHS_MM.map { |w| "#{w.to_i} mm" }.freeze

          # Asked before the first click. Cancel does not start the tool.
          def prompt_place_size!
            labels = HEIGHT_CHOICES.map { |_, lab| lab }
            input = UI.inputbox(
              ['Height', 'Width'],
              [labels.first, WIDTH_CHOICES.first],
              [labels.join('|'), WIDTH_CHOICES.join('|')],
              'Place Lumen module'
            )
            return nil unless input
            height_key = height_key_from_label(input[0])
            return nil unless height_key
            [height_key, Lumen::Geometry.snap_width_mm(input[1].to_f)]
          end

          def prompt_selected!
            return false unless License.require_active!
            model = Sketchup.active_model
            walls = lumen_walls_in_selection(model)
            if walls.empty?
              UI.messagebox('Select a Lumen module, then Height / Width.')
              return false
            end
            prompt_wall!(walls.first, count: walls.size)
          end

          # Height and width are both dropdowns. Width labels carry " mm", the
          # same shape as the height labels. A bare "800|900|1000" list is what
          # SketchUp rewrote into model units, and that dropped the box.
          def dialog_spec(wall)
            labels = HEIGHT_CHOICES.map { |_, lab| lab }
            height = label_for_height(Lumen::Geometry.wall_height_key(wall))
            height = labels.first unless labels.include?(height)
            width = width_label(Lumen::Geometry.wall_width_mm(wall))
            {
              prompts: ['Height', 'Width'],
              defaults: [height, width],
              lists: [labels.join('|'), WIDTH_CHOICES.join('|')]
            }
          end

          def width_label(width_mm)
            allowed = C::WIDTHS_MM.map(&:to_i)
            width = width_mm.to_i
            width = allowed.min_by { |c| (c - width).abs } unless allowed.include?(width)
            "#{width} mm"
          end

          # One module, already chosen. Cancel leaves the size it has.
          def prompt_wall!(wall, count: 1)
            return false unless License.require_active!
            return false unless wall && wall.respond_to?(:valid?) && wall.valid?
            spec = dialog_spec(wall)
            title = count.to_i <= 1 ? 'Lumen Frame Size' : "Lumen Frame Size (#{count} modules — first used)"
            input = UI.inputbox(spec[:prompts], spec[:defaults], spec[:lists], title)
            return false unless input
            height_key = height_key_from_label(input[0])
            unless height_key
              UI.messagebox("Unknown height: #{input[0]}")
              return false
            end
            apply!(wall, height_key, input[1].to_f)
          end

          def apply!(wall, height_key, width_mm)
            return false unless wall && wall.valid?
            model = wall.model
            height = Lumen::Geometry.normalize_height_key(height_key)
            width = Lumen::Geometry.snap_width_mm(width_mm)
            was_joined = joined?(wall)
            old_width = Lumen::Geometry.wall_width_mm(wall)

            model.start_operation('Lumen Frame Size', true)
            begin
              Lumen::Geometry.apply_size!(wall, width, height)
              model.selection.clear
              model.selection.add(wall)
              note = ''
              if was_joined && (width - old_width).abs > 0.5
                note = ' — left edge kept; re-run Join if its right edge was joined'
              end
              Sketchup.status_text =
                "Lumen Frame Size → #{label_for_height(height)} × #{width.to_i} mm#{note}"
              model.commit_operation
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Lumen Frame Size failed:\n#{e.message}")
              false
            end
          end

          def joined?(wall)
            pid = Lumen::Geometry.persistent_id_str(wall)
            return false if pid.empty?
            Lumen::Geometry.lumen_instances(wall.model).any? do |ent|
              next false unless Lumen::Geometry.entity_alive?(ent) && Lumen::Geometry.lumen_join?(ent)
              Attributes.get(ent, C::KEY_JOIN_WALL_A_PID, '').to_s == pid ||
                Attributes.get(ent, C::KEY_JOIN_WALL_B_PID, '').to_s == pid
            end
          end

          def label_for_height(key)
            pair = HEIGHT_CHOICES.find { |hk, _| hk == key.to_s }
            pair ? pair[1] : HEIGHT_CHOICES.first[1]
          end

          def height_key_from_label(raw)
            s = raw.to_s.strip
            pair = HEIGHT_CHOICES.find { |_, lab| lab.casecmp(s).zero? }
            return pair[0] if pair
            token = s.downcase.split(/[^a-z]+/).first.to_s
            HEIGHT_CHOICES.find { |hk, _| hk == token } ? token : nil
          end

          # Selected Lumen modules (top-level instances, or inside selected groups).
          def lumen_walls_in_selection(model = Sketchup.active_model)
            out = []
            return out unless model
            model.selection.each { |ent| collect_walls!(ent, out) }
            out.uniq
          end

          def collect_walls!(ent, out, depth = 0)
            return if ent.nil? || depth > 12
            if ent.is_a?(Sketchup::ComponentInstance)
              out << ent if Lumen::Geometry.lumen_module?(ent)
            elsif ent.is_a?(Sketchup::Group)
              ent.entities.each do |child|
                next unless child.is_a?(Sketchup::ComponentInstance) || child.is_a?(Sketchup::Group)
                collect_walls!(child, out, depth + 1)
              end
            end
          end
        end
      end
    end
  end
end
