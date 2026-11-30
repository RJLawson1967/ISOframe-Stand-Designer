# frozen_string_literal: true
# Fabric product (v0.1.96) — place Midi, Frame Size, Join type dialog.
# Fabric covers entire Al frame; all geometry above floorspace top.
# Firewall: no Wave flex / Geometry rebuild. Floorspace is shared UI only.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module_function

        PRODUCT_ID = 'fabric'

        JOIN_TYPE_LABELS = [
          ['internal_90', 'Internal 90°'],
          ['straight_180', 'Straight 180°'],
          ['external_270', 'External 270°'],
          ['fabric_external', 'Fabric External (coming soon)']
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

        # Dialog → join type (default Internal 90°). Fabric External = placeholder.
        def prompt_join_type!
          labels = JOIN_TYPE_LABELS.map { |_, lab| lab }
          default = labels.first
          input = UI.inputbox(
            ['Join type'],
            [default],
            [labels.join('|')],
            'Fabric Join'
          )
          return nil unless input
          pair = JOIN_TYPE_LABELS.find { |_, lab| lab == input[0].to_s }
          key = pair ? pair[0] : 'internal_90'
          Geometry.normalize_join_type(key)
        end

        def run_join!
          return unless License.require_active!
          join_type = prompt_join_type!
          return false unless join_type

          if join_type == Constants::JOIN_TYPE_FABRIC_EXTERNAL
            UI.messagebox(
              "Fabric External join — coming soon.\n\n" \
              'Choose Internal 90°, Straight 180°, or External 270° for now.'
            )
            return false
          end

          walls = FrameSize.fabric_walls_in_selection
          if walls.size >= 2
            Sketchup.active_model.select_tool(
              JoinTool.new(join_type: join_type, preset_walls: walls.take(2))
            )
            return true
          end
          Sketchup.active_model.select_tool(JoinTool.new(join_type: join_type))
          true
        end
      end
    end
  end
end
