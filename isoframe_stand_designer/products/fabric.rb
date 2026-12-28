# frozen_string_literal: true
# Fabric product (v0.1.107) — place Midi, Frame Size, Join, Rear Graphic toggle.
# v0.1.125/126: run_counter! / run_counter_variant! (counter accessory); rest unchanged.
# Fabric covers entire Al frame; all geometry above floorspace top.
# Firewall: no Wave flex / Geometry rebuild. Floorspace is shared UI only.
# Join geometry locked; join lifecycle validates entities after erase.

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
          ['fabric_external', 'Fabric External']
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

        def run_place_fixed_frame!
          FixedFrame.start!
        end

        def run_place_universal_door!
          UniversalDoor.start!(false)
        end

        def run_place_door_window!
          UniversalDoor.start!(true)
        end

        def run_place_storage_room!
          StorageRoom.start!(LeftReturn::KIND_RIGHT)
        end

        def run_place_left_storage_room!
          StorageRoom.start!(LeftReturn::KIND_LEFT)
        end

        def run_place_right_storage_room!
          StorageRoom.start!(LeftReturn::KIND_RIGHT)
        end

        def run_place_left_return!
          LeftReturn.start!(LeftReturn::KIND_LEFT)
        end

        def run_place_right_return!
          LeftReturn.start!(LeftReturn::KIND_RIGHT)
        end

        def run_place_both_return!
          LeftReturn.start!(LeftReturn::KIND_BOTH)
        end

        def run_place_ceiling!
          Ceiling.start!
        end

        def run_ceiling_screen!
          Ceiling.start_screen!
        end

        def run_place_lumen_ceiling!
          LumenCeiling.start!
        end

        # Back-compat aliases: older panel builds used "Height/Width" naming.
        def run_height_width!
          run_frame_size!
        end
        alias run_fabric_height_width! run_height_width!

        # Dialog → join config.
        # Default: Internal 90° + square post.
        # External 90 additionally asks connector variant (square/quadrant).
        # Fabric External is an outside corner of two standard fabric walls.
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

          walls = FrameSize.fabric_walls_in_selection
          if join_type == Constants::JOIN_TYPE_FABRIC_EXTERNAL &&
             walls.any? { |w| defined?(UniversalDoor) && UniversalDoor.door?(w) }
            UI.messagebox('Fabric External is for standard fabric walls only.')
            return false
          end
          if join_type == Constants::JOIN_TYPE_FABRIC_EXTERNAL && walls.size >= 2
            refusal = Geometry.fabric_external_refusal(walls[0], walls[1])
            if refusal
              UI.messagebox(refusal)
              return false
            end
          end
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

        # Counter: Small, Medium, or Large. Ruby then asks shelf, then door.
        def run_counter!(payload = nil)
          Counter.run!(payload)
        end

        def run_counter_size!(size)
          Counter.run_size!(size)
        end

        def run_counter_artwork!
          Counter.run_artwork_face!
        end

        def run_counter_artwork_front!
          Counter.run_artwork_side!('front')
        end

        def run_counter_artwork_right!
          Counter.run_artwork_side!('right')
        end

        def run_counter_artwork_left!
          Counter.run_artwork_side!('left')
        end

        def run_counter_artwork_clear!
          Counter.clear_artwork!
        end

        def run_counter_variant!(size, variant)
          Counter.run_variant!(size, variant)
        end

        def counter_panel_state_json
          Counter.panel_state_json
        end

        def run_artwork_front!
          run_artwork!
        end

        # Place artwork: choose the picture, then click the fabric module.
        # Every fabric module can be clicked, including a ceiling upright and
        # a storage room. The ceiling inside uses Rear graphic artwork.
        def run_artwork!
          SheetArtwork.start_fabric!(:front)
        end

        def run_artwork_rear!
          SheetArtwork.start_fabric!(:rear)
        end

        def run_clear_artwork!
          SheetArtwork.clear_selected!
        end

        def run_side_double_left!
          SideFeet.place_selected!('double_left')
        end

        def run_side_double_right!
          SideFeet.place_selected!('double_right')
        end

        def run_side_wall_left!
          SideFeet.place_selected!('wall_left')
        end

        def run_side_wall_right!
          SideFeet.place_selected!('wall_right')
        end

        def run_mid_double!
          MidFeet.start!('double')
        end

        def run_mid_single!
          MidFeet.start!('single')
        end

        def run_floodlight!
          Floodlight.start!
        end

        def run_screen_double!
          ScreenHolders.start!('double')
        end

        def run_screen_single!
          ScreenHolders.start!('single')
        end

        def run_screen_post!
          ScreenHolders.start!('postmount')
        end

        def run_shelf!
          Shelf.start!
        end

        # Select a Fabric wall → toggle rear graphic (add if absent, remove if present).
        def run_rear_graphic!
          return unless License.require_active!
          model = Sketchup.active_model
          returns = defined?(LeftReturn) ? LeftReturn.returns_in_selection(model) : []
          unless returns.empty?
            UI.messagebox(
              'A return module has an external corner and cannot take a fabric graphic on the rear.'
            )
            return false
          end
          walls = FrameSize.fabric_walls_in_selection(model)
          if walls.any? { |w| defined?(UniversalDoor) && UniversalDoor.door?(w) }
            UI.messagebox('A universal door module cannot take a rear graphic.')
            return false
          end
          if walls.empty?
            UI.messagebox(
              'Select a Fabric wall, then click Rear Graphic.'
            )
            return false
          end
          wall = walls.first
          removing = Geometry.rear_graphic_enabled?(wall)
          model.start_operation(
            removing ? 'Fabric Remove Rear Graphic' : 'Fabric Rear Graphic',
            true
          )
          begin
            unless Geometry.toggle_rear_graphic!(wall)
              model.abort_operation
              UI.messagebox('Fabric Rear Graphic failed.')
              return false
            end
            model.selection.clear
            model.selection.add(wall) if wall.valid?
            w = Geometry.wall_local_width_mm(wall).to_i
            h = FrameSize.label_for_height(Geometry.wall_height_key(wall))
            Sketchup.status_text = if removing
                                     "Fabric Rear Graphic removed (#{h} × #{w} mm)"
                                   else
                                     "Fabric Rear Graphic → same size as front (#{h} × #{w} mm)"
                                   end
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
