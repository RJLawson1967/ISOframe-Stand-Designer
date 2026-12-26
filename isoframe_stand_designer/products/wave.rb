# frozen_string_literal: true
# Wave product facade — UI entry points only. Delegates to existing Wave
# modules (Floorspace, Geometry tools, Artwork, …). Do not put Fabric/etc.
# logic here. No mutable product state.

module ISOframe
  module StandDesigner
    module Products
      module Wave
        module_function

        def run_floorspace!
          Floorspace.prompt_and_draw!
        end

        # Mini, Midi, or Maxi only. Cancel does not start the tool, so nothing
        # is placed. Extensions copy the starter's height and do not ask again.
        def run_starter!
          height = prompt_starter_height
          return false unless height
          Sketchup.active_model.select_tool(Tools::PlaceStarterTool.new(height))
          true
        rescue StandardError => e
          UI.messagebox("Wave Starter failed:\n#{e.message}") if defined?(UI)
          false
        end

        def prompt_starter_height
          input = UI.inputbox(
            ['Height'],
            ['Midi'],
            ['Mini|Midi|Maxi'],
            'Wave Starter Height'
          )
          return nil unless input
          accept_starter_height(input[0])
        end

        def accept_starter_height(raw)
          key = raw.to_s.strip.downcase
          return nil unless %w[mini midi maxi].include?(key)
          return nil unless Constants::HEIGHTS_MM.key?(key)
          key
        end

        def run_extension!
          Sketchup.active_model.select_tool(Tools::PlaceExtensionTool.new)
        end

        def run_oval_shelving!
          Sketchup.active_model.select_tool(OvalShelving::PlaceTool.new)
        end

        def run_external!
          Join.run_external!
        end

        def run_product_join!
          Join.run_product_join!
        end

        def run_flex!
          Sketchup.active_model.select_tool(Tools::FlexTool.new)
        end

        def run_height!
          Tools::HeightSwap.swap_selected!
        end

        def run_artwork!
          Artwork.prompt_and_add!
        end

        def run_clear_artwork!
          # The UV kit owns Artwork.clear_selected! and only clears Wave walls.
          # The Wave panel also clears a highlighted table and every table
          # attachment and counter.
          Artwork.clear_from_wave_panel!
        end

        def run_light_left!
          Tools::AddLight.toggle_selected!(:left)
        end

        def run_light_right!
          Tools::AddLight.toggle_selected!(:right)
        end

        def run_table_keyboard!
          Tools::AddTable.toggle_selected!('keyboard')
        end

        def run_table_semi_circular!
          Tools::AddTable.toggle_selected!('semi_circular')
        end

        def run_table_square!
          Tools::AddTable.toggle_selected!('square')
        end

        def run_counter_oval!
          Counters.place_selected!('oval')
        end

        def run_counter_kidney!
          Counters.place_selected!('kidney')
        end

        def run_counter_large_circular!
          Counters.place_selected!('large_circular')
        end

        def run_counter_large_rectangular!
          Counters.place_selected!('large_rectangular')
        end

        def run_counter_small_rectangular!
          Counters.place_selected!('small_rectangular')
        end

        def run_screen_small!
          Tools::AddScreen.toggle_selected!('small')
        end

        def run_screen_large!
          Tools::AddScreen.toggle_selected!('large')
        end
      end
    end
  end
end
