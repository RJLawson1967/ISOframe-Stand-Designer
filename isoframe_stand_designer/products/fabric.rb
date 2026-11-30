# frozen_string_literal: true
# Fabric product (v0.1.105) — place Midi, Frame Size, Join, Rear Graphic.
# Fabric covers entire Al frame; all geometry above floorspace top.
# Firewall: no Wave flex / Geometry rebuild. Floorspace is shared UI only.
# ALL Fabric joins locked.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module_function

        PRODUCT_ID = 'fabric'

        JOIN_TYPE_LABELS = [
          ['internal_90', 'Internal 90°'],
          ['straight_180', 'Straight 180°'],
          ['external_270', 'External 90°'],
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
        # External 90 additionally asks connector variant (square/quadrant).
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
              ['External 90 connector'],
              [v_labels.first],
              [v_labels.join('|')],
              'Fabric Join — External 90 Variant'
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

        # Select a Fabric wall → place one rear graphic (same size as front).
        def run_rear_graphic!
          return unless License.require_active!
          model = Sketchup.active_model
          walls = FrameSize.fabric_walls_in_selection(model)
          if walls.empty?
            UI.messagebox(
              'Select a Fabric wall, then click Rear Graphic.'
            )
            return false
          end
          wall = walls.first
          model.start_operation('Fabric Rear Graphic', true)
          begin
            unless Geometry.place_rear_graphic!(wall)
              model.abort_operation
              UI.messagebox('Fabric Rear Graphic failed.')
              return false
            end
            model.selection.clear
            model.selection.add(wall)
            w = Geometry.wall_local_width_mm(wall).to_i
            h = FrameSize.label_for_height(Geometry.wall_height_key(wall))
            Sketchup.status_text =
              "Fabric Rear Graphic → same size as front (#{h} × #{w} mm)"
            model.commit_operation
            true
          rescue StandardError => e
            model.abort_operation
            UI.messagebox("Fabric Rear Graphic failed:\n#{e.message}")
            false
          end
        end
      end
    end
  end
end
