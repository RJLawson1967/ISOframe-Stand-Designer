# frozen_string_literal: true
# Fabric product sizes (v0.1.105). Isolated from Wave Constants::HEIGHTS_MM / bay.
# Join types: Internal 90 / Straight 180 / External 270 (plans); RH never mirror.
# ALL Fabric joins locked — do not change join/geometry/connector code.
# v0.1.105: rear graphic button; brace Z from floor updated.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module Constants
          POST_MM = 37.0
          HALF_POST_MM = POST_MM / 2.0
          # Dialog join types (Fabric External = placeholder only).
          JOIN_TYPE_INTERNAL_90 = :internal_90
          JOIN_TYPE_STRAIGHT_180 = :straight_180
          JOIN_TYPE_EXTERNAL_270 = :external_270
          JOIN_TYPE_FABRIC_EXTERNAL = :fabric_external
          JOIN_VARIANT_SQUARE_POST = :square_post
          JOIN_VARIANT_QUADRANT = :quadrant_profile
          JOIN_TYPES_LIVE = [
            JOIN_TYPE_INTERNAL_90,
            JOIN_TYPE_STRAIGHT_180,
            JOIN_TYPE_EXTERNAL_270
          ].freeze
          # Kept for tests / angle helpers.
          JOIN_ANGLES_DEG = [90, 180, 270].freeze
          # Graphic fabric sheet thickness (mm) on the Al posts (front).
          GRAPHIC_THICKNESS_MM = 3.0
          GRAPHIC_FRONT_CLEARANCE_MM = 1.0
          # Fabric runs from floorspace top (local Z=0) so the whole Al frame is covered.
          GRAPHIC_Z_BOT_MM = 0.0
          # Fabric overhangs the post tip slightly (same idea as Wave).
          GRAPHIC_TOP_ABOVE_POST_MM = 5.0

          # Round Al bracing between posts (diameter mm). Length = bay outer − POST.
          BRACE_DIAMETER_MM = 12.5
          BRACE_SEGMENTS = 20
          # Brace centre-line Z (mm from floor / local Z) — 12.5 mm round Al.
          # v0.1.105: Midi 900/1370; Maxi 900/1570; Super-Maxi 900/2100 (two);
          # Ultra-Maxi 900/1900/2570 (three).
          BRACE_Z_MM = {
            'midi' => [900.0, 1370.0].freeze,
            'maxi' => [900.0, 1570.0].freeze,
            'super_maxi' => [900.0, 2100.0].freeze,
            'ultra_maxi' => [900.0, 1900.0, 2570.0].freeze
          }.freeze

          STARTER_WIDTH_MM = 900.0
          WIDTH_STEP_MM = 250.0
          # Compose remainder after starter (largest first).
          EXTENSION_WIDTHS_MM = [1000.0, 750.0, 500.0, 250.0].freeze

          HEIGHTS_MM = {
            'midi' => 2270.0,
            'maxi' => 2470.0,
            'super_maxi' => 3000.0,
            'ultra_maxi' => 3470.0
          }.freeze
          DEFAULT_HEIGHT = 'midi'
          HEIGHT_SNAP_ORDER = %w[midi maxi super_maxi ultra_maxi].freeze

          DEFN_PREFIX = 'ISOframe Fabric Wall v105'
          # Join defs frozen with joins lock (v0.1.104 tip-stray fix was last join change).
          JOIN_DEFN_PREFIX = 'ISOframe Fabric Join Post v104'
          INSTANCE_NAME = 'ISOframe Fabric Wall'
          JOIN_INSTANCE_NAME = 'ISOframe Fabric Join'
          # Join ↔ wall links (persistent_id strings) for live height sync.
          KEY_JOIN_WALL_A_PID = 'fabric_join_wall_a_pid'
          KEY_JOIN_WALL_B_PID = 'fabric_join_wall_b_pid'
          # 'square_post' | 'quadrant_profile'
          KEY_JOIN_KIND = 'fabric_join_kind'
          # Instance flag: rear fabric sheet present (same size as front).
          KEY_FABRIC_REAR_GRAPHIC = 'fabric_rear_graphic'
          GROUP_POST = 'FabricPost'
          GROUP_GRAPHIC = 'FabricGraphic'
          GROUP_GRAPHIC_REAR = 'FabricGraphicRear'
          GROUP_RAIL_TOP = 'FabricRailTop'
          GROUP_RAIL_BOT = 'FabricRailBot'
          GROUP_BRACE = 'FabricBrace'

          POST_RGB = [170, 176, 182].freeze
          GRAPHIC_RGB = [210, 220, 235].freeze
          BRACE_RGB = [160, 166, 172].freeze
        end
      end
    end
  end
end
