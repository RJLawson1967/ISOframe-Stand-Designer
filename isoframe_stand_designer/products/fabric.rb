# frozen_string_literal: true
# Fabric product (v0.1.95) — place Midi, Frame Size, Join 90/180/270.
# Fabric covers entire Al frame; all geometry above floorspace top.
# Firewall: no Wave flex / Geometry rebuild. Floorspace is shared UI only.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module_function

        PRODUCT_ID = 'fabric'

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

        def run_join!
          return unless License.require_active!
          walls = FrameSize.fabric_walls_in_selection
          # Two selected → interactive rotate-and-snap (90/180/270 only).
          if walls.size >= 2
            Sketchup.active_model.select_tool(JoinTool.new(walls.take(2)))
            return true
          end
          Sketchup.active_model.select_tool(JoinTool.new)
          true
        end
      end
    end
  end
end
