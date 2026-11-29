# frozen_string_literal: true
# Fabric product (v0.1.97) — place Midi, Frame Size, Join type+variant dialog.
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
        EXTERNAL_VARIANT_LABELS = [
          ['square_post', 'Square post (37mm)'],
          ['quadrant_profile', 'Quadrant profile (37mm legs)']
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

        # Back-compat aliases: older panel builds used "Height/Width" naming.
        def run_height_width!
          run_frame_size!
        end
        alias run_fabric_height_width! run_height_width!

        # Dialog → join config.
        # Default: Internal 90° + square post.
        # External 270 additionally asks connector variant (square/quadrant).
        # Fabric External is placeholder only.
        def prompt_join_config!
          labels = JOIN_TYPE_LABELS.map { |_, lab| lab }
          default = labels.first
          input = UI.inputbox(
            ['Join type'],
            [default],
            [labels.join('|')],
            'Fabric Join'
          )
          return nil unless input && input[0]
          pair = JOIN_TYPE_LABELS.find { |_, lab| lab == input[0].to_s }
          key = pair ? pair[0] : 'internal_90'
          join_type = Geometry.normalize_join_type(key)

          if join_type == Constants::JOIN_TYPE_EXTERNAL_270
            v_labels = EXTERNAL_VARIANT_LABELS.map { |_, lab| lab }
            v_in = UI.inputbox(
              ['External 270 connector'],
              [v_labels.first],
              [v_labels.join('|')],
              'Fabric Join — External 270 Variant'
            )
            return nil unless v_in && v_in[0]
            v_pair = EXTERNAL_VARIANT_LABELS.find { |_, lab| lab == v_in[0].to_s }
            v_key = v_pair ? v_pair[0] : 'square_post'
            return [join_type, Geometry.normalize_join_variant(v_key)]
          end

          [join_type, Constants::JOIN_VARIANT_SQUARE_POST]
        end

        def run_join!
          return unless License.require_active!
          config = prompt_join_config!
          return false unless config
          join_type, join_variant = config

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
              JoinTool.new(
                join_type: join_type,
                join_variant: join_variant,
                preset_walls: walls.take(2)
              )
            )
            return true
          end
          Sketchup.active_model.select_tool(
            JoinTool.new(join_type: join_type, join_variant: join_variant)
          )
          true
        end
      end
    end
  end
end
