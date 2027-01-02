# frozen_string_literal: true
# Parts List — read-only names this module looks for in the model.
#
# Every literal below mirrors a constant owned by Wave / Fabric / Lumen code
# (cited per group). They are copied, not required, so the Parts List never
# depends on product internals and cannot change them. test_v01140_parts.py
# fails if any of these drift from their source constants.

module ISOframe
  module StandDesigner
    module Parts
      module Keys
        # Constants::DICT and the shared attribute keys.
        DICT = 'ISOframe_StandDesigner'
        KEY_RANGE = 'range'
        KEY_TYPE = 'type'
        KEY_HEIGHT = 'height'
        KEY_LIGHT_LEFT = 'light_left'
        KEY_LIGHT_RIGHT = 'light_right'
        KEY_TABLE_KIND = 'table_kind'
        KEY_COUNTER_KIND = 'counter_kind'
        KEY_SCREEN_KIND = 'screen_kind'

        # Constants::TYPE_* (Wave / Fabric) + Fabric::Counter + Lumen::Constants.
        TYPE_STARTER = 'starter'
        TYPE_EXTENSION = 'extension'
        TYPE_FLOORSPACE = 'floorspace'
        TYPE_COUNTER = 'counter'
        TYPE_FABRIC_WALL = 'fabric_wall'
        TYPE_FABRIC_JOIN = 'fabric_join'
        TYPE_FABRIC_COUNTER = 'fabric_counter'
        TYPE_LUMEN_MODULE = 'lumen_module'
        TYPE_LUMEN_JOIN = 'lumen_join'
        RANGE_FABRIC = 'fabric'

        KEY_FABRIC_COUNTER_SIZE = 'fabric_counter_size'
        KEY_FABRIC_COUNTER_VARIANT = 'fabric_counter_variant'
        KEY_FABRIC_JOIN_KIND = 'fabric_join_kind'
        KEY_LUMEN_WIDTH_MM = 'lumen_width_mm'
        KEY_OVAL_SHELVING = 'oval_shelving'
        KEY_COUNTER_SHELF = 'counter_shelf'
        RANGE_ISOBAR = 'isobar'
        RIPPLE_REAR_GRAPHIC = 'Ripple Rear Graphic'
        KEY_FABRIC_FIXED = 'fabric_fixed_frame'
        KEY_FABRIC_DOOR = 'fabric_universal_door'
        KEY_FABRIC_DOOR_WINDOW = 'fabric_universal_door_porthole'
        KEY_FABRIC_RETURN = 'fabric_left_return'
        KEY_FABRIC_RETURN_KIND = 'fabric_return_kind'
        KEY_FABRIC_STORAGE_HOST = 'fabric_storage_host'
        KEY_FABRIC_STORAGE_ROOM = 'fabric_storage_room'
        KEY_FABRIC_STORAGE_PARENT = 'fabric_storage_parent_pid'
        KEY_FABRIC_CEILING_DEPTH = 'fabric_ceiling_depth_mm'
        KEY_LUMEN_CEILING_DEPTH = 'lumen_ceiling_depth_mm'
        KEY_FABRIC_WIDTH_MM = 'fabric_width_mm'
        KEY_SCREEN_HOLDER_HEIGHT = 'fabric_screen_holder_height'
        KEY_SCREEN_FOOT = 'fabric_screen_foot'

        # Group / instance names inside the product definitions.
        # Wave (Geometry::GROUP_*)
        WAVE_POST_NAMES = %w[PostA PostB PostNew].freeze
        WAVE_FOOT_PREFIX = 'BaseSupport'
        WAVE_FLEXILINK_NAME = 'FlexiBeam'
        WAVE_GRAPHIC_NAME = 'GraphicHint'
        # Fabric (Fabric::Constants::GROUP_*)
        FABRIC_POST_PREFIX = 'FabricPost'
        FABRIC_RAIL_TOP = 'FabricRailTop'
        FABRIC_RAIL_BOT = 'FabricRailBot'
        FABRIC_BRACE_PREFIX = 'FabricBrace'
        FABRIC_GRAPHIC = 'FabricGraphic'
        FABRIC_GRAPHIC_REAR = 'FabricGraphicRear'
        # Lumen (Lumen::Constants::GROUP_*)
        LUMEN_FRAME_PREFIX = 'LumenFrame'
        LUMEN_GRAPHIC_FRONT = 'LumenGraphicFront'
        LUMEN_GRAPHIC_REAR = 'LumenGraphicRear'
        LUMEN_FOOT_PREFIX = 'LumenBaseSupport'

        # Wave: Constants::HEIGHTS_MM (graphic panel height) and GRAPHIC_BAY_MM.
        WAVE_HEIGHTS_MM = { 'mini' => 2070.0, 'midi' => 2270.0, 'maxi' => 2470.0 }.freeze
        WAVE_GRAPHIC_BAY_MM = 800.0
        WAVE_DEFAULT_HEIGHT = 'midi'

        # Fabric::Constants (starter + greedy extensions) and heights.
        FABRIC_STARTER_MM = 900.0
        FABRIC_HEIGHTS_MM = {
          'midi' => 2270.0, 'maxi' => 2470.0, 'super_maxi' => 3000.0, 'ultra_maxi' => 3470.0
        }.freeze

        # Lumen::Constants (widths, heights, straight-join snap tolerance).
        LUMEN_WIDTHS_MM = [800.0, 900.0, 1000.0].freeze
        LUMEN_DEFAULT_WIDTH_MM = 800.0
        LUMEN_HEIGHTS_MM = { 'midi' => 2270.0, 'maxi' => 2470.0 }.freeze
        LUMEN_DEFAULT_HEIGHT = 'midi'
        LUMEN_TIP_TOL_MM = 5.0
      end
    end
  end
end
