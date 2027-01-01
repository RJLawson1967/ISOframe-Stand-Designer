# frozen_string_literal: true
# Extensions → ISOframe Stand Designer.
# v0.1.81: Panel / License / About at top level; Wave tools under Wave submenu.
# Other product lines get empty “coming soon” submenus (firewall shells).
# v0.1.82: Fabric submenu — Place Midi + Edge Snap (no flex).
# v0.1.84: Frame Size replaces Edge Snap.
# v0.1.127: Lumen submenu — Place Midi 800 / Height / Width / Join.

module ISOframe
  module StandDesigner
    module AppMenu
      module_function

      def install!
        return if @installed
        menu = UI.menu('Extensions').add_submenu('ISOframe Stand Designer')

        menu.add_item('Panel…') { Dialog.show! }
        menu.add_item('License…') { License.prompt_and_set! }
        menu.add_item('About') do
          UI.messagebox(
            "#{EXTENSION_NAME} v#{EXTENSION_VERSION}\n" \
            "Wave · Fabric · Lumen · Ripple · ISObar · Express\n" \
            'ISOframe / Richard Lawson'
          )
        end
        menu.add_separator
        menu.add_item('New Job / Floorspace…') { Floorspace.prompt_and_draw! }
        menu.add_item('Parts List…') { Parts.show! }
        menu.add_item('Publish…') { Parts::Publish.run! }
        menu.add_item('Dimensioned views') { DimensionedViews.run! }
        menu.add_separator

        install_wave_submenu!(menu)
        install_fabric_submenu!(menu)
        install_lumen_submenu!(menu)
        install_ripple_submenu!(menu)
        # ISObar stays in the plugin. The tab and menu are hidden for now.
        install_shell_submenu!(menu, 'express', Products::Express)

        @installed = true
      end

      def install_wave_submenu!(menu)
        wave = menu.add_submenu(Products.label_for('wave'))
        wave.add_item('Place Starter') { Products::Wave.run_starter! }
        wave.add_item('Place Extension') { Products::Wave.run_extension! }
        wave.add_item('Oval Shelving') { Products::Wave.run_oval_shelving! }
        wave.add_item('External 90°') { Products::Wave.run_external! }
        wave.add_item('Join to Lumen / Fabric') { Products::Wave.run_product_join! }
        wave.add_item('Flex…') { Products::Wave.run_flex! }
        wave.add_item('Height…') { Products::Wave.run_height! }
        wave.add_item('Apply artwork') { Products::Wave.run_artwork! }
        wave.add_item('Clear Artwork') { Products::Wave.run_clear_artwork! }
        wave.add_item('Rotate artwork') { ArtworkRotate.rotate_selected! }
        wave.add_item('Reflect artwork') { ArtworkRotate.reflect_selected! }
        wave.add_item('Add Light Left') { Products::Wave.run_light_left! }
        wave.add_item('Add Light Right') { Products::Wave.run_light_right! }
        wave.add_separator
        wave.add_item('Keyboard Table') { Products::Wave.run_table_keyboard! }
        wave.add_item('Semi-circular table attachment') { Products::Wave.run_table_semi_circular! }
        wave.add_item('Square Table attachment') { Products::Wave.run_table_square! }
        wave.add_separator
        wave.add_item('Oval Counter') { Products::Wave.run_counter_oval! }
        wave.add_item('Kidney Counter') { Products::Wave.run_counter_kidney! }
        wave.add_item('Large Circular Table') { Products::Wave.run_counter_large_circular! }
        wave.add_item('Large Rectangular Table') { Products::Wave.run_counter_large_rectangular! }
        wave.add_item('Small Rectangular Table') { Products::Wave.run_counter_small_rectangular! }
        wave.add_separator
        wave.add_item('Media Screen Small') { Products::Wave.run_screen_small! }
        wave.add_item('Media Screen Large') { Products::Wave.run_screen_large! }
      end

      def install_fabric_submenu!(menu)
        fabric = menu.add_submenu(Products.label_for('fabric'))
        fabric.add_item('Fabric wall') { Products::Fabric.run_place_midi! }
        fabric.add_item('LH return module') { Products::Fabric.run_place_left_return! }
        fabric.add_item('RH return module') { Products::Fabric.run_place_right_return! }
        fabric.add_item('L and RH return module') { Products::Fabric.run_place_both_return! }
        fabric.add_item('Join…') { Products::Fabric.run_join! }
        fabric.add_item('Height / Width…') { Products::Fabric.run_frame_size! }
        fabric.add_item('Fixed frame module') { Products::Fabric.run_place_fixed_frame! }
        fabric.add_item('Universal Door') { Products::Fabric.run_place_universal_door! }
        fabric.add_item('Universal Door with Window') { Products::Fabric.run_place_door_window! }
        fabric.add_item('Left-hand storage room') { Products::Fabric.run_place_left_storage_room! }
        fabric.add_item('Right-hand storage room') { Products::Fabric.run_place_right_storage_room! }
        fabric.add_item('Place ceiling module') { Products::Fabric.run_place_ceiling! }
        fabric.add_item('Lumen ceiling module') { Products::Fabric.run_place_lumen_ceiling! }
        fabric.add_separator
        fabric.add_item('Double-sided Left') { Products::Fabric.run_side_double_left! }
        fabric.add_item('Double-sided Right') { Products::Fabric.run_side_double_right! }
        fabric.add_item('Close to Wall Left') { Products::Fabric.run_side_wall_left! }
        fabric.add_item('Close to Wall Right') { Products::Fabric.run_side_wall_right! }
        fabric.add_item('Mid Double-sided') { Products::Fabric.run_mid_double! }
        fabric.add_item('Mid Single-sided') { Products::Fabric.run_mid_single! }
        fabric.add_separator
        fabric.add_item('Screen Holder Double') { Products::Fabric.run_screen_double! }
        fabric.add_item('Screen Holder Single') { Products::Fabric.run_screen_single! }
        fabric.add_item('Screen Holder Post Mount') { Products::Fabric.run_screen_post! }
        fabric.add_item('Ceiling') { Products::Fabric.run_ceiling_screen! }
        fabric.add_separator
        fabric.add_item('Apply artwork') { Products::Fabric.run_artwork! }
        fabric.add_item('Apply rear artwork') { Products::Fabric.run_artwork_rear! }
        fabric.add_item('Clear Artwork') { Products::Fabric.run_clear_artwork! }
        fabric.add_item('Rotate artwork') { ArtworkRotate.rotate_selected! }
        fabric.add_item('Reflect artwork') { ArtworkRotate.reflect_selected! }
        fabric.add_item('Rear Graphic') { Products::Fabric.run_rear_graphic! }
        fabric.add_separator
        install_fabric_counter_menu!(fabric)
      end

      def install_lumen_submenu!(menu)
        lumen = menu.add_submenu(Products.label_for('lumen'))
        lumen.add_item('Place Lumen module') { Products::Lumen.run_place_midi! }
        lumen.add_item('Height / Width…') { Products::Lumen.run_frame_size! }
        lumen.add_item('Join…') { Products::Lumen.run_join! }
        lumen.add_item('Base supports') { Products::Lumen.run_feet! }
        lumen.add_item('Apply artwork front') { Products::Lumen.run_artwork_front! }
        lumen.add_item('Apply artwork rear') { Products::Lumen.run_artwork_rear! }
        lumen.add_item('Clear Artwork') { Products::Lumen.run_clear_artwork! }
        lumen.add_item('Rotate front artwork') { ArtworkRotate.rotate_selected!(:front) }
        lumen.add_item('Rotate rear artwork') { ArtworkRotate.rotate_selected!(:rear) }
        lumen.add_item('Reflect front artwork') { ArtworkRotate.reflect_selected!(:front) }
        lumen.add_item('Reflect rear artwork') { ArtworkRotate.reflect_selected!(:rear) }
      end

      # Counter ▸ Small / Medium / Large. Shelf and door are asked after.
      def install_fabric_counter_menu!(fabric)
        counter = Products::Fabric::Counter
        top = fabric.add_submenu('Counters')
        counter::SIZE_ORDER.each do |size|
          label = counter::SIZES[size][:label]
          top.add_item(label) { Products::Fabric.run_counter_size!(size) }
        end
        top.add_item('Apply artwork to the front') { Products::Fabric.run_counter_artwork_front! }
        top.add_item('Apply artwork to the right-hand side') { Products::Fabric.run_counter_artwork_right! }
        top.add_item('Apply artwork to the left-hand side') { Products::Fabric.run_counter_artwork_left! }
        top.add_item('Delete artwork') { Products::Fabric.run_counter_artwork_clear! }
      end

      def install_ripple_submenu!(menu)
        ripple = menu.add_submenu(Products.label_for('ripple'))
        ripple.add_item('Single sided module') { Products::Ripple.run_place! }
        ripple.add_item('Double sided module') { Products::Ripple.run_double! }
        ripple.add_item('Height') { Products::Ripple.run_height! }
        ripple.add_item('Straight Join') { Products::Ripple.run_straight! }
        ripple.add_item('Insert FlexiLink') { Products::Ripple.run_link! }
        ripple.add_item('Flex Link') { Products::Ripple.run_flex! }
        ripple.add_item('Apply spotlight front') { Products::Ripple.run_spotlight_front! }
        ripple.add_item('Apply spotlight rear') { Products::Ripple.run_spotlight_rear! }
        ripple.add_item('Media screen front') { Products::Ripple.run_screen_front! }
        ripple.add_item('Media screen rear') { Products::Ripple.run_screen_rear! }
        ripple.add_item('Case to Counter') { Products::Ripple.run_case! }
        ripple.add_item('Tube to Counter') { Products::Ripple.run_tube! }
        ripple.add_item('Apply artwork') { Products::Ripple.run_artwork! }
        ripple.add_item('Apply rear artwork') { Products::Ripple.run_artwork_rear! }
        ripple.add_item('Clear Artwork') { Products::Ripple.run_clear_artwork! }
        ripple.add_item('Rotate front artwork') { ArtworkRotate.rotate_selected!(:front) }
        ripple.add_item('Rotate rear artwork') { ArtworkRotate.rotate_selected!(:rear) }
        ripple.add_item('Reflect front artwork') { ArtworkRotate.reflect_selected!(:front) }
        ripple.add_item('Reflect rear artwork') { ArtworkRotate.reflect_selected!(:rear) }
      end

      def install_isobar_submenu!(menu)
        sub = menu.add_submenu(Products.label_for('isobar'))
        sub.add_item('30° Starter') { Products::ISObar.run_place!('starter', '30') }
        sub.add_item('30° Extension') { Products::ISObar.run_place!('extension', '30') }
        sub.add_item('30° End') { Products::ISObar.run_place!('end', '30') }
        sub.add_separator
        sub.add_item('Straight Starter') { Products::ISObar.run_place!('starter', 'straight') }
        sub.add_item('Straight Extension') { Products::ISObar.run_place!('extension', 'straight') }
        sub.add_item('Straight End') { Products::ISObar.run_place!('end', 'straight') }
      end

      def install_shell_submenu!(menu, id, mod)
        sub = menu.add_submenu(Products.label_for(id))
        sub.add_item(mod.coming_soon_message) do
          UI.messagebox(mod.coming_soon_message)
        end
      end
    end
  end
end
