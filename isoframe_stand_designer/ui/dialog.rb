# frozen_string_literal: true
# HtmlDialog panel. v0.1.45: register action callbacks BEFORE set_file, recreate
# the dialog when closed, and wrap callbacks so Ruby errors surface. SketchUp
# 2026 stopped invoking sketchup.* when callbacks were added after set_file on a
# cached dialog — every panel button looked dead.
#
# v0.1.81: product tabs (Wave / Fabric / Lumen / Ripple / ISObar / Express).
# Wave actions go through Products::Wave facade only.
# v0.1.82: Floorspace shared above tabs; Fabric place + edge-snap callbacks.
# v0.1.83: Fabric graphic covers entire Al frame; all Z ≥ floorspace top.
# v0.1.84: Fabric Frame Size dialog (replaces Edge Snap); bottom rear Al rail.
# v0.1.85: Fabric outer-to-outer width; bottom rail coplanar with posts/top.
# v0.1.86: braces; Place always 900×Midi (no stale resized def).
# v0.1.87: snap_width 900+k×250 (fixes 900→1000); Super-Maxi 4 braces.
# v0.1.89: Frame Size grows right; Fabric Join 90° + join post.
# v0.1.90: Join pocket flush (no ~18.5mm overlap).
# v0.1.91: Outer-corner join per plan; starter packs viewer-left.
# v0.1.92: Join chooses left/right mating ends (L flips either way).
# v0.1.93: Join never mirrors/reflects walls (RH axes only).
# v0.1.94: Group-select Join keeps graphics inside (RH 180° yaw if needed).
# v0.1.95: Join snaps 90/180/270 only (rotate-and-snap; same square post).
# v0.1.96: Join type dialog + plan-matched 90/180/270 geometry.
# v0.1.97: External 270 quadrant variant + Height/Width callback aliases.
# v0.1.100: Keep fabric off join connectors; quadrant flats only.
# v0.1.101: Straight 180 Static/Dynamic opposite-face; one join post.
# v0.1.102: Replace connector on re-join; min-height tip; no stacked posts.
# v0.1.103: Live join height sync on Frame Size / Height Width.
# v0.1.104: Straight 180 — one post; erase strays on both tips (~900mm bug).
# v0.1.105: Rear Graphic button; brace Z from floor; joins locked.
# v0.1.111: robust models/ SKP resolve; Grey tables + Platinum top paint.
# v0.1.112: drop non-Grey Keyboard/Semi/Square SKPs — Grey only in models/.
# v0.1.113: Place Grey tables with fresh defs + reliable Platinum top paint.
# v0.1.114: never purge/delete ComponentDefinitions mid-Place (deleted-def crash).
# v0.1.115: cache table bake defs (fast Place); stronger Platinum top paint.
# v0.1.116: table Place like screens (no host rebuild/wallpaper); grey tops.
# v0.1.124: Grouped Table top Grey SKPs; tolerant models/ resolve; no Grey Top UI.
# v0.1.125: Fabric tab gets a Medium counter accessory + options (Wave counters untouched).
# v0.1.127: Lumen tab — Place Midi 800, Height / Width, Join (Products::Lumen only).

module ISOframe
  module StandDesigner
    module Dialog
      module_function

      # Edit > Select All, and Ctrl/Cmd+A, while the panel is focused must
      # select the model. The panel itself has no text selection.
      def select_model_all!
        model = Sketchup.active_model
        return false unless model
        model.selection.clear
        model.active_entities.each do |ent|
          next if ent.respond_to?(:visible?) && !ent.visible?
          model.selection.add(ent)
        end
        true
      rescue StandardError => e
        puts "[ISOframe] select all failed: #{e.message}"
        false
      end

      def show!
        if @dialog && @dialog.visible?
          # SketchUp 2027 can keep the page it already loaded for this file.
          # Read the panel from disk again so a new build's buttons appear.
          load_panel!(@dialog)
          @dialog.bring_to_front
          return
        end
        # Closed / never-shown: rebuild so callbacks bind to a live dialog.
        begin
          @dialog.close if @dialog
        rescue StandardError
          nil
        end
        @dialog = build_dialog
        @dialog.show
      end

      def build_dialog
        dlg = UI::HtmlDialog.new(
          dialog_title: 'ISOframe Stand Designer',
          preferences_key: 'ISOframeStandDesignerDialog_v0201_v0288',
          scrollable: true,
          resizable: true,
          width: 248,
          height: 740,
          style: UI::HtmlDialog::STYLE_DIALOG
        )

        # CRITICAL: add_action_callback BEFORE set_file / show (SketchUp 2026).
        wire_callbacks!(dlg)

        load_panel!(dlg)
        dlg
      end

      # set_html, not set_file: the 2027 dialog cache can keep an older panel.
      # HtmlDialog size is the content area. Keep the compact width.
      # Height follows the open tab so Fabric can grow and Wave can shrink.
      def fit_panel!(width, height)
        return unless @dialog
        w = width.to_i
        h = height.to_i
        w = 248 if w < 220 || w > 420
        h = 280 if h < 280
        h = 1600 if h > 1600
        @dialog.set_size(w, h)
      rescue StandardError => e
        puts "[ISOframe] panel resize failed: #{e.message}"
      end

      def load_panel!(dlg)
        html = File.join(File.dirname(__FILE__), 'dialog.html')
        text = File.read(html)
        ver = StandDesigner::EXTENSION_VERSION.to_s
        text = text.sub('ISOframe Stand Designer</h1>', "ISOframe Stand Designer #{ver}</h1>")
        dlg.set_html(text)
      end

      def wire_callbacks!(dlg)
        bind = lambda do |name, &block|
          dlg.add_action_callback(name) do |*args|
            begin
              block.call(*args)
            rescue StandardError => e
              puts "[ISOframe] panel #{name} failed: #{e.message}"
              UI.messagebox("ISOframe panel action failed:\n#{e.message}")
            end
          end
        end

        # Shared floorspace (above tabs) — Floorspace module only, not product-owned.
        bind.call('run_floorspace') { Floorspace.prompt_and_draw! }

        # Wave tab — Products::Wave facade (firewall).
        bind.call('run_starter') { Products::Wave.run_starter! }
        bind.call('run_extension') { Products::Wave.run_extension! }
        bind.call('run_oval_shelving') { Products::Wave.run_oval_shelving! }
        bind.call('run_wave_external') { Products::Wave.run_external! }
        bind.call('run_wave_product_join') { Products::Wave.run_product_join! }
        bind.call('run_flex') { Products::Wave.run_flex! }
        bind.call('run_height') { Products::Wave.run_height! }
        bind.call('run_artwork') { Products::Wave.run_artwork! }
        bind.call('run_wave_art_clear') { Products::Wave.run_clear_artwork! }
        bind.call('run_artwork_rotate') { ArtworkRotate.rotate_selected! }
        bind.call('run_artwork_reflect') { ArtworkRotate.reflect_selected! }
        bind.call('run_light_left') { Products::Wave.run_light_left! }
        bind.call('run_light_right') { Products::Wave.run_light_right! }
        bind.call('run_table_keyboard') { Products::Wave.run_table_keyboard! }
        bind.call('run_table_semi_circular') { Products::Wave.run_table_semi_circular! }
        bind.call('run_table_square') { Products::Wave.run_table_square! }
        bind.call('run_counter_oval') { Products::Wave.run_counter_oval! }
        bind.call('run_counter_kidney') { Products::Wave.run_counter_kidney! }
        bind.call('run_counter_large_circular') { Products::Wave.run_counter_large_circular! }
        bind.call('run_counter_large_rectangular') { Products::Wave.run_counter_large_rectangular! }
        bind.call('run_counter_small_rectangular') { Products::Wave.run_counter_small_rectangular! }
        bind.call('run_screen_small') { Products::Wave.run_screen_small! }
        bind.call('run_screen_large') { Products::Wave.run_screen_large! }

        # Fabric tab — Products::Fabric only (no Wave flex / no Edge Snap).
        bind.call('run_fabric_place') { Products::Fabric.run_place_midi! }
        bind.call('run_fabric_fixed_frame') { Products::Fabric.run_place_fixed_frame! }
        bind.call('run_fabric_universal_door') { Products::Fabric.run_place_universal_door! }
        bind.call('run_fabric_door_window') { Products::Fabric.run_place_door_window! }
        bind.call('run_fabric_storage_room') { Products::Fabric.run_place_right_storage_room! }
        bind.call('run_fabric_left_storage_room') { Products::Fabric.run_place_left_storage_room! }
        bind.call('run_fabric_right_storage_room') { Products::Fabric.run_place_right_storage_room! }
        bind.call('run_fabric_left_return') { Products::Fabric.run_place_left_return! }
        bind.call('run_fabric_right_return') { Products::Fabric.run_place_right_return! }
        bind.call('run_fabric_both_return') { Products::Fabric.run_place_both_return! }
        bind.call('run_fabric_ceiling') { Products::Fabric.run_place_ceiling! }
        bind.call('run_fabric_ceiling_screen') { Products::Fabric.run_ceiling_screen! }
        bind.call('run_fabric_lumen_ceiling') { Products::Fabric.run_place_lumen_ceiling! }
        bind.call('run_fabric_frame_size') { Products::Fabric.run_frame_size! }
        # Back-compat with older panel builds/users labeling this Height/Width.
        bind.call('run_fabric_height_width') { Products::Fabric.run_frame_size! }
        bind.call('run_fabric_height') { Products::Fabric.run_frame_size! }
        bind.call('run_fabric_join') { Products::Fabric.run_join! }
        bind.call('run_fabric_rear_graphic') { Products::Fabric.run_rear_graphic! }
        bind.call('run_fabric_art_front') { Products::Fabric.run_artwork_front! }
        bind.call('run_fabric_artwork') { Products::Fabric.run_artwork! }
        bind.call('run_fabric_art_rear') { Products::Fabric.run_artwork_rear! }
        bind.call('run_fabric_art_clear') { Products::Fabric.run_clear_artwork! }
        bind.call('run_fabric_side_double_left') { Products::Fabric.run_side_double_left! }
        bind.call('run_fabric_side_double_right') { Products::Fabric.run_side_double_right! }
        bind.call('run_fabric_side_wall_left') { Products::Fabric.run_side_wall_left! }
        bind.call('run_fabric_side_wall_right') { Products::Fabric.run_side_wall_right! }
        bind.call('run_fabric_mid_double') { Products::Fabric.run_mid_double! }
        bind.call('run_fabric_mid_single') { Products::Fabric.run_mid_single! }
        bind.call('run_fabric_floodlight') { Products::Fabric.run_floodlight! }
        bind.call('run_fabric_screen_double') { Products::Fabric.run_screen_double! }
        bind.call('run_fabric_screen_single') { Products::Fabric.run_screen_single! }
        bind.call('run_fabric_screen_post') { Products::Fabric.run_screen_post! }
        bind.call('run_fabric_shelf') { Products::Fabric.run_shelf! }
        bind.call('run_model_select_all') { Dialog.select_model_all! }
        bind.call('run_parts_list') { Parts.show! }
        bind.call('run_publish') { Parts::Publish.run! }
        bind.call('run_dimensioned_views') { DimensionedViews.run! }
        bind.call('run_ripple_place') { Products::Ripple.run_place! }
        bind.call('run_ripple_double') { Products::Ripple.run_double! }
        bind.call('run_ripple_height') { Products::Ripple.run_height! }
        bind.call('run_ripple_case') { Products::Ripple.run_case! }
        bind.call('run_ripple_tube') { Products::Ripple.run_tube! }
        bind.call('run_ripple_artwork') { Products::Ripple.run_artwork! }
        bind.call('run_ripple_art_rear') { Products::Ripple.run_artwork_rear! }
        bind.call('run_ripple_art_clear') { Products::Ripple.run_clear_artwork! }
        bind.call('run_ripple_straight') { Products::Ripple.run_straight! }
        bind.call('run_ripple_link') { Products::Ripple.run_link! }
        bind.call('run_ripple_flex') { Products::Ripple.run_flex! }
        bind.call('run_ripple_rear') { Products::Ripple.run_rear! }
        bind.call('run_ripple_spotlight') { Products::Ripple.run_spotlight_front! }
        bind.call('run_ripple_screen') { Products::Ripple.run_screen_front! }
        bind.call('run_ripple_spotlight_front') { Products::Ripple.run_spotlight_front! }
        bind.call('run_ripple_spotlight_rear') { Products::Ripple.run_spotlight_rear! }
        bind.call('run_ripple_screen_front') { Products::Ripple.run_screen_front! }
        bind.call('run_ripple_screen_rear') { Products::Ripple.run_screen_rear! }
        bind.call('run_ripple_reflect_front') { ArtworkRotate.reflect_selected!(:front) }
        bind.call('run_ripple_reflect_rear') { ArtworkRotate.reflect_selected!(:rear) }
        bind.call('run_ripple_rotate_front') { ArtworkRotate.rotate_selected!(:front) }
        bind.call('run_ripple_rotate_rear') { ArtworkRotate.rotate_selected!(:rear) }
        # Fabric counter accessory (v0.1.125): options come from the panel.
        bind.call('run_fabric_counter') { |_ctx, payload| Products::Fabric.run_counter!(payload) }
        bind.call('run_fabric_counter_art') { Products::Fabric.run_counter_artwork! }
        bind.call('run_fabric_counter_art_front') { Products::Fabric.run_counter_artwork_front! }
        bind.call('run_fabric_counter_art_right') { Products::Fabric.run_counter_artwork_right! }
        bind.call('run_fabric_counter_art_left') { Products::Fabric.run_counter_artwork_left! }
        bind.call('run_fabric_counter_art_clear') { Products::Fabric.run_counter_artwork_clear! }
        # The open tab asks for a panel height that shows every button.
        bind.call('resize_panel') do |_ctx, width, height|
          fit_panel!(width, height)
        end

        bind.call('fabric_counter_state') do |*_|
          begin
            dlg.execute_script("isoFabricCounterState(#{Products::Fabric.counter_panel_state_json})")
          rescue StandardError => e
            puts "[ISOframe] fabric_counter_state: #{e.message}"
          end
        end

        # Lumen tab — Products::Lumen only.
        bind.call('run_lumen_place') { Products::Lumen.run_place_midi! }
        bind.call('run_lumen_frame_size') { Products::Lumen.run_frame_size! }
        bind.call('run_lumen_join') { Products::Lumen.run_join! }
        bind.call('run_lumen_feet') { Products::Lumen.run_feet! }
        bind.call('run_lumen_art_front') { Products::Lumen.run_artwork_front! }
        bind.call('run_lumen_art_rear') { Products::Lumen.run_artwork_rear! }
        bind.call('run_lumen_art_clear') { Products::Lumen.run_clear_artwork! }
        bind.call('run_lumen_reflect_front') { ArtworkRotate.reflect_selected!(:front) }
        bind.call('run_lumen_reflect_rear') { ArtworkRotate.reflect_selected!(:rear) }
        bind.call('run_lumen_rotate_front') { ArtworkRotate.rotate_selected!(:front) }
        bind.call('run_lumen_rotate_rear') { ArtworkRotate.rotate_selected!(:rear) }

        bind.call('run_isobar_30_starter') { Products::ISObar.run_place!('starter', '30') }
        bind.call('run_isobar_30_extension') { Products::ISObar.run_place!('extension', '30') }
        bind.call('run_isobar_30_end') { Products::ISObar.run_place!('end', '30') }
        bind.call('run_isobar_straight_starter') { Products::ISObar.run_place!('starter', 'straight') }
        bind.call('run_isobar_straight_extension') { Products::ISObar.run_place!('extension', 'straight') }
        bind.call('run_isobar_straight_end') { Products::ISObar.run_place!('end', 'straight') }
      end
    end
  end
end
