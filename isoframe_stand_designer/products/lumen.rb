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
          Sketchup.active_model.select_tool(PlaceTool.new)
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
          Geometry.normalize_join_type(pair ? pair[0] : 'straight')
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
          # 3 or more modules selected: Straight only, snapped end to end in one line.
          return Chains.run_multi_join!(walls) if walls.size >= 3
          join_type = prompt_join_type!
          return false unless join_type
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
          SheetArtwork.prompt!(:lumen, :front)
        end

        def run_artwork_rear!
          SheetArtwork.prompt!(:lumen, :rear)
        end

        def run_clear_artwork!
          SheetArtwork.clear_selected!
        end
      end
    end
  end
end
