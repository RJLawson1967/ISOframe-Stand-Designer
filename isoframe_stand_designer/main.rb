# frozen_string_literal: true
require 'sketchup.rb'

module ISOframe
  module StandDesigner
    EXTENSION_DIR = File.dirname(__FILE__).freeze unless defined?(EXTENSION_DIR)

    def self.load_files!
      relative = %w[
        constants
        attributes
        selection_util
        wall_math
        wall_graph
        license
        floorspace
        mesh_import
        geometry
        lights
        tables
        counters
        screens
        artwork
        constraints
        tools/place_starter
        tools/place_extension
        tools/place_counter
        tools/flex_tool
        tools/height_swap
        tools/add_light
        tools/add_table
        tools/add_screen
        products
        products/wave/oval_shelving
        products/wave/join
        products/wave
        products/fabric/constants
        products/fabric/geometry
        products/fabric/place_tool
        products/fabric/frame_size
        products/fabric/fixed_frame
        products/fabric/universal_door
        products/fabric/storage_room
        products/fabric/left_return
        products/fabric/storage_drawing
        products/fabric/ceiling
        products/fabric/side_feet
        products/fabric/mid_feet
        products/fabric/screen_holders
        products/fabric/floodlight
        products/fabric/join_tool
        products/fabric/counter
        products/fabric/shelf
        products/fabric
        products/lumen/constants
        products/lumen/geometry
        products/lumen/feet
        products/lumen/chains
        products/lumen/docking
        products/lumen/look
        products/lumen/follow
        products/lumen/follow_live
        products/lumen/join_guard
        products/lumen/place_tool
        products/lumen/frame_size
        products/lumen/join_tool
        products/lumen/bridges
        products/lumen
        products/fabric/lumen_ceiling
        products/lumen_right_place
        products/sheet_artwork
        products/ripple
        parts/parts
        dimensioned_views
        products/isobar
        products/express
        ui/dialog
        ui/menu
      ]
      relative.each do |rel|
        begin
          Sketchup.require "isoframe_stand_designer/#{rel}"
        rescue LoadError
          load File.join(EXTENSION_DIR, "#{rel}.rb")
        rescue StandardError => e
          # Do not abort the whole extension if one file fails — panel/menu
          # would otherwise never wire (looks like "all buttons dead").
          puts "[ISOframe] failed loading #{rel}: #{e.class}: #{e.message}"
        end
      end
    end

    unless file_loaded?(__FILE__)
      load_files!
      require File.join(EXTENSION_DIR, 'uv_artwork_bridge.rb')
      require File.join(EXTENSION_DIR, 'wave_uv_bridge.rb')
      require File.join(EXTENSION_DIR, 'ripple_uv_artwork.rb')
      require File.join(EXTENSION_DIR, 'counter_artwork_join.rb')
      require File.join(EXTENSION_DIR, 'artwork_rotate.rb')
      AppMenu.install!
      Constraints.install!
      file_loaded(__FILE__)
      puts "[ISOframe Stand Designer] v#{EXTENSION_VERSION} loaded"
    end
  end
end
