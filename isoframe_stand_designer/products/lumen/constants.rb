# frozen_string_literal: true
# Lumen product sizes and tunables (v0.1.127). Isolated from Wave/Fabric.
#
# Every assumption Richard's spec left open is a constant here, so it is a
# one-line change. See ASSUMPTIONS at the bottom of each group.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module Constants
          # ---- Sizes (confirmed from Wave/Fabric code: Midi 2270, Maxi 2470) ----
          WIDTHS_MM = [800.0, 900.0, 1000.0].freeze
          DEFAULT_WIDTH_MM = 800.0
          HEIGHTS_MM = {
            'midi' => 2270.0,
            'maxi' => 2470.0
          }.freeze
          HEIGHT_ORDER = %w[midi maxi].freeze
          DEFAULT_HEIGHT = 'midi'

          # ---- Frame ----
          # Aluminium frame: 74 mm deep (local Y), 15 mm profile thickness (the
          # visible border width in the plane of the module). Mitred 45° corners.
          FRAME_DEPTH_MM = 74.0
          HALF_DEPTH_MM = FRAME_DEPTH_MM / 2.0
          FRAME_THICK_MM = 15.0
          # ASSUMPTION: Midi/Maxi is the FRAME height (like the Wave graphic
          # height). The frame sits on the 10 mm base supports, so the top of
          # the frame is FRAME_BOTTOM_Z_MM + height above the floor top.
          FOOT_THICKNESS_MM = 10.0
          FRAME_BOTTOM_Z_MM = FOOT_THICKNESS_MM

          # ---- Base supports (v0.1.129: 4 foldable arms per module) ----
          # ASSUMPTION: "set in 75 mm from the edge" = the CENTRE LINE of each
          # support is 75 mm from the module's left / right edge.
          FOOT_INSET_MM = 75.0
          OBJ_FOOT = 'lumen_foot.obj'
          # Plan outline fallback (copy of Wave FOOT_OUTLINE_MM) if the OBJ is missing.
          FOOT_OUTLINE_MM = [
            [0.0, 199.9], [5.0, 196.9], [10.4, 187.0], [19.7, 150.0],
            [27.4, 80.0], [29.8, 3.6], [22.9, -149.2], [0.0, -169.9],
            [-22.9, -149.2], [-29.8, 3.6], [-27.4, 80.0], [-19.7, 150.0],
            [-10.4, 187.0], [-5.0, 196.9]
          ].freeze

          # The Wave foot (370 mm long, 60 wide) is cut into a FRONT arm
          # (Y >= ARM_FRONT_Y0) and a REAR arm (Y <= ARM_REAR_Y1). The 15 mm
          # slice between them is hidden under the 74 mm frame and gives each
          # arm room to swing 45 deg without touching its neighbour.
          ARM_FRONT_Y0_MM = 23.0
          ARM_REAR_Y1_MM = 8.0
          # Vertical pivot axis of each arm (module Y, mm). Rear 7 mm behind
          # centre: a 90 deg rear fold then lies inside the 74 mm frame depth
          # (frame can sit tight to a wall). Front 53 mm in front: a 90 deg
          # front fold lies beside, never on, the folded rear arm.
          ARM_PIVOT_FRONT_Y_MM = 53.0
          ARM_PIVOT_REAR_Y_MM = -7.0
          FOLD_CORNER_DEG = 45.0
          FOLD_FULL_DEG = 90.0

          # ---- Graphics (fabric) ----
          # Both faces shown by default (standard). Thin sheet just outside the
          # frame face, same idea as Fabric: 1 mm clearance, 3 mm thick.
          GRAPHIC_THICKNESS_MM = 3.0
          GRAPHIC_CLEARANCE_MM = 1.0
          # ASSUMPTION: sheet covers the whole outer W × H of the frame.
          # Raise this to pull the sheet in from the frame edge (mm).
          GRAPHIC_INSET_MM = 0.0
          DEFAULT_FRONT_GRAPHIC = true
          DEFAULT_REAR_GRAPHIC = true

          # ---- Internal 90 connector ----
          POST_MM = 37.0
          HALF_POST_MM = POST_MM / 2.0

          # ---- Auto-snap on Place (v0.1.128) ----
          # Placing within this plan distance (mm) of a free module end snaps the
          # new module Straight (collinear, tips touching, same front side).
          # The pointer click and either tip of the new module both count.
          SNAP_DISTANCE_MM = 200.0
          # A module end counts as taken when another module's tip is this close,
          # or an Internal 90 connector sits within 1.5 posts of it.
          SNAP_OCCUPIED_TOL_MM = 5.0

          # ---- Colours ----
          FRAME_RGB = [196, 200, 204].freeze   # silver aluminium
          POST_RGB = [196, 200, 204].freeze
          FOOT_RGB = [168, 172, 176].freeze    # same as Wave base support
          GRAPHIC_RGB = [238, 242, 247].freeze # plain, ready to be painted

          # ---- Names / attribute keys (shared ISOframe dictionary) ----
          DEFN_VERSION = 'v129'
          DEFN_PREFIX = "ISOframe Lumen Module #{DEFN_VERSION}"
          DEFN_ARM_FRONT = "ISOframe Lumen Foot Front #{DEFN_VERSION}"
          DEFN_ARM_REAR = "ISOframe Lumen Foot Rear #{DEFN_VERSION}"
          JOIN_DEFN_PREFIX = "ISOframe Lumen Join Post #{DEFN_VERSION}"
          INSTANCE_NAME = 'ISOframe Lumen Module'
          JOIN_INSTANCE_NAME = 'ISOframe Lumen Join'

          RANGE_LUMEN = 'lumen'
          TYPE_MODULE = 'lumen_module'
          TYPE_JOIN = 'lumen_join'
          KEY_WIDTH_MM = 'lumen_width_mm'
          KEY_FRONT_GRAPHIC = 'lumen_front_graphic'
          KEY_REAR_GRAPHIC = 'lumen_rear_graphic'
          # Per-module fold choice made by the user: 4 chars, order
          # front-right-tip, front-left-tip, rear-right-tip, rear-left-tip
          # ('0' deployed, '9' folded 90). The 45 deg corner fold is derived
          # from the joins and never stored.
          KEY_FEET = 'lumen_feet'
          KEY_JOIN_WALL_A_PID = 'lumen_join_wall_a_pid'
          KEY_JOIN_WALL_B_PID = 'lumen_join_wall_b_pid'

          GROUP_FRAME = 'LumenFrame'
          GROUP_GRAPHIC_FRONT = 'LumenGraphicFront'
          GROUP_GRAPHIC_REAR = 'LumenGraphicRear'
          GROUP_FOOT = 'LumenBaseSupport'
          GROUP_POST = 'LumenPost'

          JOIN_TYPE_STRAIGHT = :straight
          JOIN_TYPE_INTERNAL_90 = :internal_90
        end
      end
    end
  end
end
