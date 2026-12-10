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

          # ---- Base supports (4 independent foldable feet per module) ----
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

          # v0.1.130: all four supports are the SAME foot (the Wave front foot),
          # narrowed to 37 mm wide. Rear feet are the same foot turned 180 deg.
          # Frame depth 74 = 18.5 + 37 + 18.5: each foot pivots on a vertical
          # axis 18.5 mm in from its frame face (so the two pivots are 37 mm
          # apart) and the foot starts at its pivot. Folded 90 deg it lies
          # exactly inside the 74 mm depth; front and rear never meet.
          FOOT_WIDTH_MM = 37.0
          FOOT_PIVOT_IN_MM = 18.5
          ARM_PIVOT_FRONT_Y_MM = HALF_DEPTH_MM - FOOT_PIVOT_IN_MM
          ARM_PIVOT_REAR_Y_MM = -(HALF_DEPTH_MM - FOOT_PIVOT_IN_MM)
          # Wave front-foot mesh is kept from this Y (module frame) outward;
          # it is moved so the pivot is the foot's origin.
          FOOT_MESH_CUT_Y_MM = ARM_PIVOT_FRONT_Y_MM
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
          # v0.1.132: light-box look. Wave graphic = 230,235,245 and Fabric = 210,220,235,
          # so the Lumen sheets are a brighter, cooler white. One constant = one tint.
          BACKLIT_RGB = [235, 245, 255].freeze
          BACKLIT_MATERIAL = 'Lumen_Backlit'
          GRAPHIC_RGB = BACKLIT_RGB # plain, ready to be painted (artwork replaces the material)

          # ---- Names / attribute keys (shared ISOframe dictionary) ----
          DEFN_VERSION = 'v130'
          DEFN_PREFIX = "ISOframe Lumen Module #{DEFN_VERSION}"
          DEFN_FOOT = "ISOframe Lumen Foot #{DEFN_VERSION}"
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

          # ---- Wave <-> Lumen join (v0.1.132, width v0.1.137) ----
          # A Wave graphic stops at the centre of its end post, so the outer
          # half of that post (18.5 mm) shows no graphic. The infill strip is
          # exactly that wide: the next panel's aluminium meets the post face
          # (clearance zero) and the strip fills the graphic-less half.
          WAVE_STRIP_WIDTH_MM = 18.5
          # Lumen graphic faces sit flush with the Wave graphic face: the Lumen
          # centre line is this far behind the Wave centre line (41 - 22.5).
          WAVE_FRONT_SHIFT_MM = 18.5
          # Wave end/ Lumen end tips this close count as one joined end (mm).
          WAVE_TIP_TOL_MM = 2.0
          WAVE_STRIP_DEFN_PREFIX = "ISOframe Wave Strip #{DEFN_VERSION}"
          WAVE_STRIP_INSTANCE_NAME = 'ISOframe Wave Strip'
          TYPE_WAVE_STRIP = 'lumen_wave_strip'
          KEY_STRIP_WAVE_PID = 'lumen_strip_wave_pid'
          KEY_STRIP_LUMEN_PID = 'lumen_strip_lumen_pid'
          KEY_STRIP_WAVE_END = 'lumen_strip_wave_end'
          KEY_STRIP_LUMEN_END = 'lumen_strip_lumen_end'
          KEY_STRIP_HEIGHT_MM = 'lumen_strip_height_mm'
          GROUP_WAVE_STRIP = 'WaveStripGraphic'
        end
      end
    end
  end
end
