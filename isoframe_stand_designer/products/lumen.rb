# frozen_string_literal: true
# Lumen product — place Midi 800, Frame Size (Height / Width), Join, Feet.
# Backlit aluminium frame modules, front + rear fabric, 4 foldable base supports.
# Firewall: Products::Lumen only — no Wave flex / Geometry, no Fabric code.
# Floorspace is shared UI only. Modules cannot be extended.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module_function

        PRODUCT_ID = 'lumen'

        JOIN_TYPE_LABELS = [
          ['straight', 'Straight (click together, no post)'],
          ['internal_90', 'Internal 90° (37mm post)']
        ].freeze

        def ready?
          true
        end

        def coming_soon_message
          Products.coming_soon_message(PRODUCT_ID)
        end

        def run_floorspace!
          Floorspace.prompt_and_draw!
        end

        def run_place_midi!
          return unless License.require_active!
          size = FrameSize.prompt_place_size!
          return false unless size
          Sketchup.active_model.select_tool(PlaceTool.new(size[0], size[1]))
          true
        end

        def run_frame_size!
          FrameSize.prompt_selected!
        end

        # Dialog → join type. Default: Straight.
        def prompt_join_type!
          labels = JOIN_TYPE_LABELS.map { |_, lab| lab }
          input = UI.inputbox(['Join type'], [labels.first], [labels.join('|')], 'Lumen Join')
          return nil unless input && input[0]
          pair = JOIN_TYPE_LABELS.find { |_, lab| lab == input[0].to_s }
          return nil unless pair
          key = pair[0].to_s
          return Constants::JOIN_TYPE_INTERNAL_90 if key == 'internal_90'
          return Constants::JOIN_TYPE_STRAIGHT if key == 'straight'
          nil
        end

        # Join every selected group onto the others. Existing joins stay.
        # Straight or Internal 90 only. Straight keeps the largest group still.
        # Internal 90 keeps the left-hand side still and moves the right.
        def join_selected_groups!(walls, join_type)
          type = join_type == Constants::JOIN_TYPE_INTERNAL_90 ? Constants::JOIN_TYPE_INTERNAL_90 : Constants::JOIN_TYPE_STRAIGHT
          model = Sketchup.active_model
          selected = walls.select { |w| Geometry.entity_alive?(w) && Geometry.lumen_module?(w) }
          return Chains.fail_with('Select Lumen modules first.') if selected.size < 2
          graph = Chains.build_graph(model)
          units = Chains.ordered_units(graph, selected)
          return Chains.fail_with('The selected modules are already one connected group.') if units.size < 2
          anchor = units.each_index.max_by { |i| [units[i].size, -i] }
          merged = units[anchor].dup
          order = ((anchor - 1).downto(0).to_a) + ((anchor + 1)...units.size).to_a
          joined = 0
          order.each do |i|
            graph = Chains.build_graph(model)
            pair = Chains.best_pair(graph, merged, units[i])
            unless pair
              return Chains.fail_with('Could not line these modules up: no free ends that match. ' \
                                     'A group may be closed into a loop.')
            end
            wa, ea, wb, = pair
            res = Chains.join!(wa, wb, join_type: type, end_a: ea, allow_swap: false)
            return false unless res
            merged.concat(units[i])
            joined += 1
          end
          joined
        end

        def run_multi_join!(walls, join_type)
          model = Sketchup.active_model
          label = join_type == Constants::JOIN_TYPE_INTERNAL_90 ? 'Internal 90' : 'Straight'
          model.start_operation("Lumen Join #{label} (#{walls.size} modules)", true)
          begin
            n = join_type == Constants::JOIN_TYPE_STRAIGHT ? Chains.join_selected_straight!(model, walls) : join_selected_groups!(walls, join_type)
            unless n
              model.abort_operation
              UI.messagebox(Chains.failure_message)
              return false
            end
            Feet.refresh_all!(model)
            Sketchup.status_text =
              "Lumen Join: #{n + 1} groups joined (#{label}). Earlier joins stay. Undo is one step."
            model.commit_operation
            true
          rescue StandardError => e
            begin
              model.abort_operation
            rescue StandardError
              nil
            end
            UI.messagebox("Lumen Join failed:\n#{e.message}")
            false
          end
        end

        def run_feet!
          if defined?(Products::Fabric::LumenCeiling) &&
             Products::Fabric::LumenCeiling.prompt_feet_selected!
            return true
          end
          Feet.prompt_selected!
        end

        def run_join!
          return unless License.require_active!
          pair = Docking.selected_pair(Sketchup.active_model)
          if pair
            # One Wave module + one Lumen module: the Lumen goes on the Wave's
            # current right-hand end. The locked dock still places the strip.
            return true if Products::Wave::Join.dock_wave_lumen!(pair[0], pair[1])
            return false
          end
          walls = FrameSize.lumen_walls_in_selection
          join_type = prompt_join_type!
          return false unless join_type
          # Any number of modules. Ask Straight or Internal 90 first, then join
          # the groups. A join already made stays when the next module is added.
          return run_multi_join!(walls, join_type) if walls.size >= 3
          if walls.size >= 2
            Sketchup.active_model.select_tool(
              JoinTool.new(join_type: join_type, preset_walls: walls.take(2))
            )
          else
            Sketchup.active_model.select_tool(JoinTool.new(join_type: join_type))
          end
          true
        end

        def run_artwork_front!
          prompt_lumen_artwork!(:front)
        end

        def run_artwork_rear!
          prompt_lumen_artwork!(:rear)
        end

        # One picture across the joined Lumen wall, using the same continuous
        # UV method as a Wave wall. The picture is not painted module by module.
        def prompt_lumen_artwork!(side)
          return false unless License.require_active!
          model = Sketchup.active_model
          walls = SheetArtwork.selected(model, :lumen)
          walls = SheetArtwork.expand_lumen_run(model, walls)
          if walls.empty?
            UI.messagebox(side.to_sym == :rear ? 'Select the Lumen modules, then choose Artwork.' : 'Select the Lumen modules, then choose Place artwork.')
            return false
          end
          path = UI.openpanel(side.to_sym == :rear ? 'Artwork Rear' : 'Artwork', '', SheetArtwork::IMAGE_FILTER)
          return false if path.nil? || path.to_s.strip.empty?
          Artwork.apply_lumen_artwork!(model, walls, side, path)
        end

        def run_clear_artwork!
          SheetArtwork.clear_selected!
        end
      end
    end
  end
end
