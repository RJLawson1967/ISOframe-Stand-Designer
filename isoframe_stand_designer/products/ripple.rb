# frozen_string_literal: true
# Ripple. The 2200 mm panel SKP is placed as exported. Nothing in that file
# is rebuilt. 2000 mm is the same panel scaled in height only.
#
# In the component the graphic sheet lies flat. The file's own placement
# turns that sheet up with the frame. We keep that turn. If the sheet is
# still flat, it is rotated 90° clockwise about its base as seen from the
# right, so it stands with the frame. The copy lives in our own definition,
# so placing the next panel does not touch a deleted one.
#
# Place grows a run to the right. Midi is the 2200 mm graphic. Mini is that
# same panel scaled in height so the graphic is 2000 mm. Insert FlexiLink
# puts the upright flexible sheet between the panels. The sheet stays on
# the 189.5 mm plane and is 31.2 mm up. It is not a floor sitter.
# The sheet is 800 mm along its length at every angle, and a bend carries
# the modules on the swinging side so the run stays joined.
# Flex fixes the hinge on the left or the right. The angle is in the
# measurements box, and a green mark on the flexed side shows the degrees.
# Wave's own flex tool is not used and not changed.
# Rear graphic is a second rigid sheet on the back, and only when frames
# join straight to each other. A graphic link blocks it.
# Spotlight and the small media screen go on a module, never on a FlexiLink.

module ISOframe
  module StandDesigner
    module Products
      module Ripple
        module_function

        PRODUCT_ID = 'ripple'
        SKP_NAME = 'Ripple with Graphic 2200mm.skp'
        AUTHORED_MM = 2200.0
        WIDTH_MM = 800.0
        GRAPHIC_MM = 2.2
        FRAME_RGB = [178, 178, 178].freeze
        # Authored colours in the SKP. Graphic is repainted to the Wave sheet.
        SRC_FRAME_RGB = [168, 172, 176].freeze
        SRC_GRAPHIC_RGB = [220, 220, 210].freeze

        KEY_WIDTH = 'ripple_width_mm'
        KEY_KIND = 'ripple_kind'
        KEY_FIXED = 'ripple_fixed_pid'
        KEY_FREE = 'ripple_free_pid'
        PANEL = 'panel'
        LINK = 'link'
        INSTANCE_PANEL = 'ISOframe Ripple'
        INSTANCE_LINK = 'ISOframe Ripple Link'
        PANEL_DEF_NAME = 'ISOframe Ripple Panel'
        MINI_DEF_NAME = 'ISOframe Ripple Panel 2000'
        MINI_MM = 2000.0
        REAR_GROUP = 'Ripple Rear Graphic'
        REAR_LINK_MSG = 'A graphic link is already on that run. You cannot have two flexible graphics.'
        REAR_STRAIGHT_MSG = 'Rear graphic is only for a straight run where the frames join each other.'
        # Baked frame is 470 mm deep. The placed link shares the panel origin,
        # and in that definition local Y = 0 is the front face (the foot),
        # local Y = 470 is the back, and the centre line is 235 mm back.
        # The correct reference moves the flex sheet 188.6 mm back from that
        # front, so the 2.2 mm sheet runs 188.4–190.6 mm: 45.5 mm forward of
        # the centre line, on the module graphic. v0.1.158 treated local Y = 0
        # as the centre, so 235.9 mm back landed on the front of the foot.
        FRAME_DEPTH_MM = 470.0
        # Confirmed centre of the flex sheet, back from the front face.
        GRAPHIC_PLANE_FROM_FRONT_MM = 189.5
        # 64.4 mm, then 33.2 mm lower. Still clear of the floor. The link is
        # not a floor sitter, so nothing pulls it down.
        SHEET_UP_MM = 64.4 - 33.2
        # Drag and typed angle. Inclusive.
        FLEX_LIMIT_DEG = 180.0
        # Outer face of the graphic, toward the viewer, from the front face.
        GRAPHIC_FRONT_FACE_MM = 186.815
        # Rear face of the centre spine, from the front face of the frame.
        SPINE_REAR_FROM_FRONT_MM = 218.1
        SPOT_CX_MM = 26.0
        SPOT_CLAMP_Y_MM = 265.0
        SPOT_HEAD_Z_MM = 119.0
        # Same placement Wave uses for a media screen on its graphic,
        # then 250 mm further back so it sits on the Ripple module.
        SCREEN_IN_FRONT_MM = 50.0
        SCREEN_BACK_MM = 250.0
        SCREEN_Z_MM = 1500.0
        # From the previous clamp: 272 mm back (toward +Y) and 817.2 mm up,
        # then 12 mm forward and 12 mm down.
        SPOT_BACK_MM = 272.0
        SPOT_UP_MM = 817.2
        SPOT_FORWARD_MM = 12.0
        SPOT_DOWN_MM = 12.0
        # 65% black: 35% of white.
        SPOT_BLACK = 0.65
        SPOT_SKP = 'Ripple Spotlight.skp'
        SPOT_DEF_NAME = 'ISOframe Ripple Spotlight'
        SCREEN_DEF_NAME = 'ISOframe Ripple Media Screen'
        KEY_HOST = 'ripple_host_pid'
        KEY_ACC = 'ripple_acc'
        ACC_SPOT = 'spot'
        ACC_SCREEN = 'screen'
        LINK_ONLY_MSG = 'That goes on a Ripple module, not on a FlexiLink.'

        def ready?
          true
        end

        def coming_soon_message
          Products.coming_soon_message(PRODUCT_ID)
        end

        def graphic_rgb
          Geometry::GRAPHIC_PLAIN_RGB
        end

        def z_scale_for(height_mm, authored_mm = AUTHORED_MM)
          height_mm.to_f / authored_mm.to_f
        end

        def mini_height?(height_mm)
          height_mm.to_f.round == MINI_MM.round
        end

        # Midi keeps the exported 2200 mm graphic. Mini's graphic is 2000 mm.
        def graphic_height_mm(height_mm)
          mini_height?(height_mm) ? MINI_MM : AUTHORED_MM
        end

        # Mini is baked into its own definition, so the instance is not scaled
        # again. Midi stays at the exported size.
        def placed_z_scale(height_mm)
          return 1.0 if mini_height?(height_mm)
          z_scale_for(height_mm)
        end

        def accept_height(raw)
          n = raw.to_s.strip
          return nil unless %w[2000 2200].include?(n)
          n.to_f
        end

        def quantize_angle(degrees)
          limit = FLEX_LIMIT_DEG
          a = [[degrees.to_f, -limit].max, limit].min
          a = a.round(0)
          a = [[a.to_f, -limit].max, limit].min
          Constants::FLEX_SNAP_DEG.each do |snap|
            next if snap.to_f.abs > limit
            return snap.to_f if (a - snap.to_f).abs <= Constants::FLEX_SNAP_TOLERANCE_DEG
          end
          [[a, -limit].max, limit].min.to_f
        end

        # Centreline the modules follow. Its arc is longer or shorter than
        # 800 mm so the sheet, offset onto the graphic plane, stays 800 mm.
        def link_plan(angle)
          plan_points(angle, 0.0)
        end

        # Local Y of the sheet path when the run is straight. Local Y = 0 is
        # the front face. The path is the face toward the viewer; thickness
        # grows toward +Y, so the sheet is centred on the 189.5 mm plane.
        def sheet_shift_y_mm
          GRAPHIC_PLANE_FROM_FRONT_MM - (GRAPHIC_MM / 2.0)
        end

        def sheet_up_mm
          SHEET_UP_MM
        end

        # Same bend as the centreline, offset along the left normal so each
        # end stays on the module. The centreline length is chosen so this
        # path is 800 mm. A fixed Y shift leaves the sheet when the end turns.
        def link_sheet_plan(angle)
          plan_points(angle, sheet_shift_y_mm.mm)
        end

        # Signed centreline arc (mm in inches) that leaves an 800 mm sheet
        # after the normal offset. Straight runs use the 800 mm bay.
        def centerline_mid_inch(angle)
          bay = (WIDTH_MM - Constants::POST_MM).mm
          ang = angle.to_f
          return bay if ang.abs < 0.5
          theta = ang * Math::PI / 180.0
          bay + sheet_shift_y_mm.mm * theta
        end

        def plan_points(angle, offset_inch)
          ang = angle.to_f
          hinge = Geometry.hinge_center_local
          half = Constants::HALF_POST_MM.mm
          mid_len = centerline_mid_inch(ang)
          off = offset_inch.to_f
          t0 = Geom::Vector3d.new(1, 0, 0)
          t1 = Geometry.rotate_xy(t0, ang)
          t0.length = 1
          t1.length = 1
          n0 = Geometry.left_normal(t0)
          n1 = Geometry.left_normal(t1)
          free = centerline_end(hinge, ang, mid_len)
          a0 = Geometry.offset_point(hinge, n0, off)
          a1 = Geometry.offset_point(a0, t0, half)
          b1 = Geometry.offset_point(free, n1, off)
          b0 = Geometry.offset_point(b1, t1, -half)
          pts = []
          flat_segs = 4
          (0..flat_segs).each { |i| pts << Geometry.lerp_xy(a0, a1, i / flat_segs.to_f) }
          if ang.abs < 0.5
            (1..flat_segs).each { |i| pts << Geometry.lerp_xy(a1, b0, i / flat_segs.to_f) }
          else
            theta = ang * Math::PI / 180.0
            r_center = mid_len / theta
            r_path = r_center - off
            s_center = Geometry.offset_point(hinge, t0, half)
            c = Geometry.offset_point(s_center, n0, r_center)
            v0 = Geom::Vector3d.new(s_center.x - c.x, s_center.y - c.y, 0)
            mid_segs = [Geometry::ARC_SEGMENTS, 8].max
            (1...mid_segs).each do |i|
              vi = Geometry.rotate_xy(v0, ang * (i / mid_segs.to_f))
              scale = r_path / r_center
              pts << Geom::Point3d.new(c.x + vi.x * scale, c.y + vi.y * scale, 0)
            end
            pts << b0 unless Geometry.points_nearly_equal?(pts.last, b0)
          end
          (1..flat_segs).each { |i| pts << Geometry.lerp_xy(b0, b1, i / flat_segs.to_f) }
          dx = -hinge.x
          dy = -hinge.y
          pts.map { |p| Geom::Point3d.new(p.x + dx, p.y + dy, 0) }
        end

        def centerline_end(hinge, ang, mid_len)
          t0 = Geom::Vector3d.new(1, 0, 0)
          half = Constants::HALF_POST_MM.mm
          return Geometry.offset_point(hinge, t0, WIDTH_MM.mm) if ang.to_f.abs < 0.5
          theta = ang.to_f * Math::PI / 180.0
          radius = mid_len / theta
          s = Geometry.offset_point(hinge, t0, half)
          e = Geom::Point3d.new(
            s.x + radius * Math.sin(theta),
            s.y + radius * (1.0 - Math.cos(theta)),
            0
          )
          t1 = Geometry.rotate_xy(t0, ang)
          t1.length = 1
          Geometry.offset_point(e, t1, half)
        end

        def flex_status(angle, hinge_side)
          label = hinge_side.to_s == Constants::HINGE_RIGHT ? 'RIGHT' : 'LEFT'
          snapped = Constants::FLEX_SNAP_DEG.include?(angle.to_i) ? ' [snap]' : ''
          'Ripple Flex: hinge ' + label + ' (L/R or click near end). ' \
            "Drag or type ° (−180…180). Current #{angle.to_f.round}°#{snapped}"
        end

        def flex_vcb_label(hinge_side)
          letter = hinge_side.to_s == Constants::HINGE_RIGHT ? 'R' : 'L'
          "Angle [#{letter}]"
        end

        # Degrees drawn in green on the end that is flexing.
        def flex_side_label(angle)
          "#{angle.to_f.round}°"
        end

        # Screen centre: middle of the module, 50 mm in front of the graphic,
        # 1500 mm up. Same offsets Wave uses on its graphic.
        def screen_center_mm
          front = GRAPHIC_FRONT_FACE_MM - (FRAME_DEPTH_MM / 2.0)
          y = front - SCREEN_IN_FRONT_MM + SCREEN_BACK_MM
          [WIDTH_MM / 2.0, y, SCREEN_Z_MM]
        end

        # Clamp tip of the spotlight, on the rear face of the centre spine.
        # 12 mm forward and 12 mm down from the previous clamp. Still 65% black.
        def spotlight_origin_mm
          spine = SPINE_REAR_FROM_FRONT_MM - (FRAME_DEPTH_MM / 2.0)
          [
            (WIDTH_MM / 2.0) - SPOT_CX_MM,
            spine - SPOT_CLAMP_Y_MM + SPOT_BACK_MM - SPOT_FORWARD_MM,
            SCREEN_Z_MM - SPOT_HEAD_Z_MM + SPOT_UP_MM - SPOT_DOWN_MM
          ]
        end

        def spotlight_rgb
          level = (255.0 * (1.0 - SPOT_BLACK)).round
          [level, level, level]
        end

        def sheet_end_local(angle)
          pts = link_plan(angle)
          last = pts[-1]
          prev = pts[-2] || pts[0]
          tx = last.x - prev.x
          ty = last.y - prev.y
          len = Math.hypot(tx, ty)
          len = 1.0 if len < 1e-9
          tx /= len
          ty /= len
          Geom::Transformation.new(
            Geom::Vector3d.new(tx, ty, 0),
            Geom::Vector3d.new(-ty, tx, 0),
            Geom::Vector3d.new(0, 0, 1),
            last
          )
        end

        def straight_on_end(panel_tr, width_mm)
          tip = Geom::Point3d.new(width_mm.to_f.mm, 0, 0).transform(panel_tr)
          Geom::Transformation.new(panel_tr.xaxis, panel_tr.yaxis, panel_tr.zaxis, tip)
        end

        def run_place!(height_mm = AUTHORED_MM)
          return false unless License.require_active!
          mm = accept_height(height_mm) || AUTHORED_MM
          Sketchup.active_model.select_tool(PlaceTool.new(mm))
          true
        rescue StandardError => e
          UI.messagebox("Ripple place failed:\n#{e.message}")
          false
        end

        def run_place_midi!
          run_place!(AUTHORED_MM)
        end

        def run_place_mini!
          run_place!(MINI_MM)
        end

        def run_straight!
          return false unless License.require_active!
          panels = selected(PANEL)
          unless panels.size == 2
            UI.messagebox('Select two Ripple panels, then Straight Join.')
            return false
          end
          join_straight!(panels[0], panels[1])
        end

        def run_link!
          return false unless License.require_active!
          panels = selected(PANEL)
          unless panels.size == 2
            UI.messagebox('Select the two Ripple panels, left and right, then Insert FlexiLink.')
            return false
          end
          if panels.any? { |panel| link_for(panel) }
            UI.messagebox(REAR_LINK_MSG)
            return false
          end
          left, right = order_left_to_right(panels[0], panels[1])
          place_link!(left, right)
        end

        def run_rear!
          return false unless License.require_active!
          if selected(LINK).any?
            UI.messagebox(REAR_LINK_MSG)
            return false
          end
          panels = selected(PANEL)
          if panels.empty?
            UI.messagebox('Select the Ripple panels in a straight run, then Rear Graphic.')
            return false
          end
          if panels.any? { |panel| link_for(panel) }
            UI.messagebox(REAR_LINK_MSG)
            return false
          end
          run = straight_run(panels)
          reason = rear_block_reason(false, run.size, run.size >= 2 && (panels - run).empty?)
          if reason
            UI.messagebox(REAR_STRAIGHT_MSG)
            return false
          end
          model = panels.first.model
          model.start_operation('Ripple Rear Graphic', true)
          begin
            if run.all? { |panel| rear_on?(panel) }
              run.each { |panel| remove_rear!(panel) }
            else
              run.each { |panel| add_rear!(panel) }
            end
            model.commit_operation
            true
          rescue StandardError => e
            model.abort_operation
            UI.messagebox("Ripple Rear Graphic failed:\n#{e.message}")
            false
          end
        end

        def run_flex!
          link = selected(LINK).first
          unless link
            UI.messagebox('Select the Ripple graphic link, then Flex.')
            return false
          end
          Sketchup.active_model.select_tool(FlexTool.new(link))
          true
        rescue StandardError => e
          UI.messagebox("Ripple Flex failed:\n#{e.message}")
          false
        end

        def run_spotlight!
          toggle_fitting!(ACC_SPOT, 'Spotlight')
        end

        def run_screen!
          toggle_fitting!(ACC_SCREEN, 'Media Screen')
        end

        def toggle_fitting!(kind, label)
          return false unless License.require_active!
          if selected(LINK).any? && selected(PANEL).empty?
            UI.messagebox(LINK_ONLY_MSG)
            return false
          end
          panels = selected(PANEL)
          if panels.empty?
            UI.messagebox("Select a Ripple module, then #{label}.")
            return false
          end
          model = panels.first.model
          model.start_operation("Ripple #{label}", true)
          begin
            panels.each do |panel|
              if fitting_on?(panel, kind)
                remove_fitting!(panel, kind)
              else
                add_fitting!(panel, kind)
              end
            end
            model.commit_operation
            true
          rescue StandardError => e
            model.abort_operation
            UI.messagebox("Ripple #{label} failed:\n#{e.message}")
            false
          end
        end

        def selected(kind)
          model = Sketchup.active_model
          return [] unless model
          model.selection.grep(Sketchup::ComponentInstance).select do |ent|
            next false unless ent.valid?
            Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID &&
              Attributes.get(ent, KEY_KIND).to_s == kind.to_s
          end
        end

        def join_straight!(panel_a, panel_b)
          model = panel_a.model
          width = width_mm_of(panel_a)
          model.start_operation('Ripple Straight Join', true)
          begin
            panel_b.transformation = straight_on_end(panel_a.transformation, width)
            Constraints.snap_floor_sitting_to_floor!(panel_b) if defined?(Constraints)
            model.commit_operation
            true
          rescue StandardError => e
            model.abort_operation
            UI.messagebox("Ripple Straight Join failed:\n#{e.message}")
            false
          end
        end

        def place_link!(panel_a, panel_b)
          model = panel_a.model
          height = Attributes.get(panel_a, Constants::KEY_HEIGHT, AUTHORED_MM).to_f
          height = AUTHORED_MM if height < 100
          width = width_mm_of(panel_a)
          model.start_operation('Insert FlexiLink', true)
          begin
            defn = definition_named(model, link_definition_name(height, 0))
            rebuild_link!(defn, 0, height)
            link_tr = straight_on_end(panel_a.transformation, width)
            link = model.active_entities.add_instance(defn, link_tr)
            link.name = INSTANCE_LINK
            panel_b.transformation = link_tr * sheet_end_local(0)
            tag!(panel_a, PANEL, height, width)
            tag!(panel_b, PANEL, Attributes.get(panel_b, Constants::KEY_HEIGHT, height).to_f, width_mm_of(panel_b))
            tag!(link, LINK, height, WIDTH_MM)
            Attributes.set(link, Constants::KEY_FLEX, 0.0)
            Attributes.set(link, KEY_FIXED, pid_of(panel_a))
            Attributes.set(link, KEY_FREE, pid_of(panel_b))
            # Not a floor-sitter. The clamp would treat the sheet bottom as a
            # foot and pull the graphic down onto the floor.
            model.selection.clear
            model.selection.add(link)
            model.commit_operation
            true
          rescue StandardError => e
            model.abort_operation
            UI.messagebox("Insert FlexiLink failed:\n#{e.message}")
            false
          end
        end

        def rebuild_link!(defn, angle, height_mm)
          defn.entities.clear! if defn.entities.size > 0
          # Upright sheet: the path is the plan, and Z runs from the floor to the top.
          z0 = sheet_up_mm.mm
          Geometry.add_continuous_slab_along!(
            defn.entities,
            link_sheet_plan(angle),
            z_bot: z0,
            z_top: height_mm.to_f.mm + z0,
            thickness_mm: GRAPHIC_MM,
            name: 'RippleGraphic',
            color: Sketchup::Color.new(*graphic_rgb),
            front_biased: true,
            front_clearance_mm: 0
          )
          Geometry.soften_definition_edges!(defn) if Geometry.respond_to?(:soften_definition_edges!)
          defn
        end

        def apply_link_flex!(link, angle, hinge_side, pin_point, pin_yaw, stick = nil)
          return unless link && link.valid?
          angle = quantize_angle(angle)
          height = Attributes.get(link, Constants::KEY_HEIGHT, AUTHORED_MM).to_f
          defn = definition_named(link.model, link_definition_name(height, angle))
          link.definition = defn if link.definition != defn
          rebuild_link!(defn, angle, height)
          if hinge_side.to_s == Constants::HINGE_RIGHT && pin_point && !pin_yaw.nil?
            pin_sheet_end!(link, angle, pin_point, pin_yaw)
          end
          Attributes.set(link, Constants::KEY_FLEX, angle)
          if stick
            stick_flex_sides!(link, angle, hinge_side, stick)
          else
            park_ends!(link)
          end
          link
        end

        def pin_sheet_end!(link, angle, pin_point, pin_yaw)
          yaw_inst = pin_yaw.to_f - angle.to_f
          xaxis, yaxis, zaxis = Geometry.axes_from_yaw_deg(yaw_inst)
          local_end = sheet_end_local(angle).origin
          z = link.transformation.origin.z
          origin = Geom::Point3d.new(
            pin_point.x - local_end.x * xaxis.x - local_end.y * yaxis.x,
            pin_point.y - local_end.x * xaxis.y - local_end.y * yaxis.y,
            z
          )
          link.transformation = Geom::Transformation.new(xaxis, yaxis, zaxis, origin)
        end

        def park_ends!(link)
          return unless link && link.valid?
          fixed = find_pid(link.model, Attributes.get(link, KEY_FIXED))
          free = find_pid(link.model, Attributes.get(link, KEY_FREE))
          angle = Attributes.get(link, Constants::KEY_FLEX, 0).to_f
          if fixed && fixed.valid?
            width = width_mm_of(fixed)
            tip = Geom::Point3d.new(0, 0, 0).transform(link.transformation)
            x = link.transformation.xaxis
            origin = Geom::Point3d.new(
              tip.x - x.x * width.mm,
              tip.y - x.y * width.mm,
              link.transformation.origin.z
            )
            move_with_run!(
              fixed,
              Geom::Transformation.new(
                link.transformation.xaxis,
                link.transformation.yaxis,
                link.transformation.zaxis,
                origin
              ),
              link
            )
          end
          if free && free.valid?
            move_with_run!(free, link.transformation * sheet_end_local(angle), link)
          end
        end

        # Wave's rule: the hinge-side module stays where it is, and the module
        # on the swinging end keeps the pose it had relative to that end.
        def copy_transform(tr)
          return nil unless tr
          Geom::Transformation.new(
            Geom::Vector3d.new(tr.xaxis.x, tr.xaxis.y, tr.xaxis.z),
            Geom::Vector3d.new(tr.yaxis.x, tr.yaxis.y, tr.yaxis.z),
            Geom::Vector3d.new(tr.zaxis.x, tr.zaxis.y, tr.zaxis.z),
            Geom::Point3d.new(tr.origin.x, tr.origin.y, tr.origin.z)
          )
        end

        def flex_stick_snapshot(link, angle)
          return nil unless link && link.valid?
          left = find_pid(link.model, Attributes.get(link, KEY_FIXED))
          right = find_pid(link.model, Attributes.get(link, KEY_FREE))
          {
            left: left,
            right: right,
            left_tr: left && left.valid? ? copy_transform(left.transformation) : nil,
            right_tr: right && right.valid? ? copy_transform(right.transformation) : nil,
            left_frame: copy_transform(link.transformation),
            right_frame: copy_transform(link.transformation * sheet_end_local(angle))
          }
        end

        def stick_flex_sides!(link, angle, hinge_side, snap)
          return unless link && link.valid? && snap
          left_now = copy_transform(link.transformation)
          right_now = copy_transform(link.transformation * sheet_end_local(angle))
          if hinge_side.to_s == Constants::HINGE_RIGHT
            follow_frame!(snap[:left], snap[:left_frame], left_now, snap[:left_tr], link)
          else
            follow_frame!(snap[:right], snap[:right_frame], right_now, snap[:right_tr], link)
          end
        end

        def follow_frame!(panel, frame0, frame1, tr0, link = nil)
          return unless panel && panel.valid? && frame0 && frame1 && tr0
          move_with_run!(panel, frame1 * (frame0.inverse * tr0), link)
        end

        # The swinging module keeps its pose on the sheet end, and every
        # module and link beyond it moves with it. The flexed link is the
        # hinge, so the walk does not cross to the side that stays put.
        def move_with_run!(panel, new_tr, link)
          return unless panel && panel.valid? && new_tr
          old = copy_transform(panel.transformation)
          return unless old
          delta = new_tr * old.inverse
          run = linked_run(panel, link)
          panel.transformation = new_tr
          reposition_fittings!(panel)
          run.each do |ent|
            next unless ent && ent.valid?
            next if ent.equal?(panel) || (link && ent.equal?(link))
            ent.transformation = delta * ent.transformation
            reposition_fittings!(ent) if Attributes.get(ent, KEY_KIND).to_s == PANEL
          end
        end

        JOIN_MM = 30.0

        def linked_run(seed, skip)
          return [] unless seed && seed.valid?
          members = ripple_members(seed.model)
          seen = {}
          seen[skip.object_id] = true if skip
          seen[seed.object_id] = true
          out = []
          queue = [seed]
          until queue.empty?
            ent = queue.shift
            out << ent
            ends = joint_points(ent)
            members.each do |other|
              next if seen[other.object_id]
              next unless ends.any? { |p| joint_points(other).any? { |q| p.distance(q) < JOIN_MM.mm } }
              seen[other.object_id] = true
              queue << other
            end
          end
          out
        rescue StandardError
          [seed]
        end

        def ripple_members(model)
          return [] unless model
          model.active_entities.grep(Sketchup::ComponentInstance).select do |ent|
            ent.valid? &&
              Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID &&
              [PANEL, LINK].include?(Attributes.get(ent, KEY_KIND).to_s)
          end
        rescue StandardError
          []
        end

        def joint_points(ent)
          return [] unless ent && ent.valid?
          if Attributes.get(ent, KEY_KIND).to_s == LINK
            angle = Attributes.get(ent, Constants::KEY_FLEX, 0).to_f
            tip = sheet_end_local(angle).origin.transform(ent.transformation)
            [ent.transformation.origin, tip]
          else
            [ent.transformation.origin, end_point(ent)]
          end
        rescue StandardError
          []
        end

        # Later modules are already the authored graphic height. The first
        # place used to scale the whole mesh span (about 2221.5 mm) into
        # 2200 mm, which shrank only that graphic to 2178.7 mm. Scale the
        # 2200 mm graphic, and only reapply it when a copied transform lost it.
        # Mini is already 2000 mm in its definition, so it is left alone.
        def with_authored_graphic_scale(tr, height_mm)
          want = placed_z_scale(height_mm)
          have = tr.zaxis.length
          have = 1.0 if have < 1e-9
          ratio = want / have
          return tr if (ratio - 1.0).abs < 1e-4
          tr * Geom::Transformation.scaling(Geom::Point3d.new(0, 0, 0), 1, 1, ratio)
        end

        def fitting_on?(panel, kind)
          !fitting_for(panel, kind).nil?
        end

        def fitting_for(panel, kind)
          return nil unless panel && panel.valid?
          pid = pid_of(panel)
          panel.model.active_entities.grep(Sketchup::ComponentInstance).find do |ent|
            ent.valid? &&
              Attributes.get(ent, KEY_HOST).to_s == pid &&
              Attributes.get(ent, KEY_ACC).to_s == kind.to_s
          end
        end

        def remove_fitting!(panel, kind)
          ent = fitting_for(panel, kind)
          ent.erase! if ent && ent.valid?
        end

        def add_fitting!(panel, kind)
          defn = kind.to_s == ACC_SCREEN ? screen_definition(panel.model) : spotlight_definition(panel.model)
          raise "Could not prepare the #{kind}." unless live?(defn)
          local = kind.to_s == ACC_SCREEN ? screen_local : spotlight_local
          inst = panel.model.active_entities.add_instance(defn, panel.transformation * local)
          inst.name = kind.to_s == ACC_SCREEN ? 'ISOframe Ripple Media Screen' : 'ISOframe Ripple Spotlight'
          Attributes.set(inst, KEY_HOST, pid_of(panel))
          Attributes.set(inst, KEY_ACC, kind.to_s)
          Attributes.set(inst, Constants::KEY_RANGE, PRODUCT_ID)
          inst
        end

        def reposition_fittings!(panel)
          return unless panel && panel.valid?
          [ACC_SPOT, ACC_SCREEN].each do |kind|
            ent = fitting_for(panel, kind)
            next unless ent && ent.valid?
            local = kind == ACC_SCREEN ? screen_local : spotlight_local
            ent.transformation = panel.transformation * local
          end
        end

        def screen_local
          x, y, z = screen_center_mm
          spin = Geom::Transformation.rotation(
            Geom::Point3d.new(0, 0, 0),
            Geom::Vector3d.new(0, 0, 1),
            Math::PI
          )
          move = Geom::Transformation.translation(Geom::Vector3d.new(x.mm, y.mm, z.mm))
          move * spin
        end

        def spotlight_local
          x, y, z = spotlight_origin_mm
          Geom::Transformation.translation(Geom::Vector3d.new(x.mm, y.mm, z.mm))
        end

        def screen_definition(model)
          existing = model.definitions[SCREEN_DEF_NAME]
          return existing if live?(existing) && existing.entities.size > 0
          src = Screens.screen_definition!(model, Screens::REGISTRY['small'])
          raise 'Could not prepare the small media screen.' unless live?(src)
          defn = model.definitions.add(SCREEN_DEF_NAME)
          copy = defn.entities.add_instance(src, Geom::Transformation.new)
          copy.explode if copy
          raise 'Could not copy the small media screen.' if defn.entities.size == 0
          Geometry.soften_definition_edges!(defn) if Geometry.respond_to?(:soften_definition_edges!)
          defn
        end

        def spotlight_definition(model)
          existing = model.definitions[SPOT_DEF_NAME]
          if live?(existing) && existing.entities.size > 0
            paint_spotlight!(existing)
            return existing
          end
          src_defn, src_tr = read_spotlight(model)
          defn = model.definitions.add(SPOT_DEF_NAME)
          copy = defn.entities.add_instance(src_defn, src_tr)
          copy.explode if copy
          raise 'Could not copy the Ripple spotlight.' if defn.entities.grep(Sketchup::Face).empty?
          paint_spotlight!(defn)
          Geometry.soften_definition_edges!(defn) if Geometry.respond_to?(:soften_definition_edges!)
          defn
        end

        def paint_spotlight!(defn)
          mat = support_material(defn.model, 'ISOframe Ripple Spotlight', spotlight_rgb)
          paint_all_faces!(defn.entities, mat, {}) if mat
        end

        def paint_all_faces!(ents, mat, seen)
          return unless ents && mat
          ents.each do |ent|
            next unless ent
            if ent.is_a?(Sketchup::Face)
              ent.material = mat
              ent.back_material = mat
            elsif ent.is_a?(Sketchup::ComponentInstance) && ent.definition
              next if seen[ent.definition.object_id]
              seen[ent.definition.object_id] = true
              paint_all_faces!(ent.definition.entities, mat, seen)
            elsif ent.is_a?(Sketchup::Group)
              paint_all_faces!(ent.entities, mat, seen)
            end
          end
        end

        def read_spotlight(model)
          path = MeshImport.model_path!(SPOT_SKP)
          root = model.definitions.load(path)
          raise "Could not load #{SPOT_SKP}" unless live?(root)
          found = find_named(root.entities, Geom::Transformation.new, /light|spot/)
          found = [root, Geom::Transformation.new] if found.nil? && root.entities.grep(Sketchup::Face).any?
          raise "No spotlight in #{SPOT_SKP}" unless found && live?(found[0])
          found
        end

        def find_named(entities, parent_tr, pattern, depth = 0)
          return nil if entities.nil? || depth > 6
          entities.each do |ent|
            next unless ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
            label = "#{ent.respond_to?(:name) ? ent.name : ''} #{ent.respond_to?(:definition) && ent.definition ? ent.definition.name : ''}"
            child = parent_tr * ent.transformation
            text = label.downcase
            next if text =~ /floor/
            return [ent.definition, child] if text =~ pattern
            inner = if ent.respond_to?(:definition) && ent.definition
                      ent.definition.entities
                    elsif ent.respond_to?(:entities)
                      ent.entities
                    end
            found = find_named(inner, child, pattern, depth + 1)
            return found if found
          end
          nil
        end

        def width_mm_of(inst)
          n = Attributes.get(inst, KEY_WIDTH, WIDTH_MM).to_f
          n = WIDTH_MM if n < 10
          n
        end

        def definition_named(model, name)
          existing = model.definitions[name]
          return existing if existing && existing.valid? && !existing.image?
          model.definitions.add(name)
        end

        def link_definition_name(height_mm, angle)
          "ISOframe Ripple Link #{height_mm.to_i} a#{angle.to_f.round}"
        end

        def tag!(inst, kind, height_mm, width_mm)
          Attributes.set_many(inst, {
            Constants::KEY_RANGE => PRODUCT_ID,
            Constants::KEY_TYPE => "ripple_#{kind}",
            KEY_KIND => kind.to_s,
            Constants::KEY_HEIGHT => height_mm.to_i.to_s,
            KEY_WIDTH => width_mm.to_f
          })
          # The flex sheet's bottom is above the floor. Flagging the link as a
          # floor sitter makes the clamp treat that bottom as a foot and pull
          # the whole graphic down. Panels still sit on the floor.
          slide = kind.to_s == LINK ? '' : '1'
          Attributes.set(inst, Constants::KEY_FLOOR_SLIDE, slide)
        end

        def live?(ent)
          ent && (!ent.respond_to?(:valid?) || ent.valid?)
        rescue StandardError
          false
        end

        def load_panel(model)
          if @loaded.is_a?(Array) && live?(@loaded[0])
            return @loaded
          end
          @loaded = nil
          path = MeshImport.model_path!(SKP_NAME)
          root = model.definitions.load(path)
          raise "Could not load #{SKP_NAME}" unless root && root.valid?
          found = find_panel(root.entities, Geom::Transformation.new)
          raise "No Ripple panel in #{SKP_NAME}" unless found
          raise "Ripple panel definition was deleted." unless found[0] && found[0].valid?
          @loaded = found
          found
        end

        # Our own definition. The loaded SKP definition is only copied, never
        # rewritten, so a later place cannot hit a deleted definition.
        def panel_definition(model, height_mm = AUTHORED_MM)
          name = mini_height?(height_mm) ? MINI_DEF_NAME : PANEL_DEF_NAME
          existing = model.definitions[name]
          return existing if live?(existing) && panel_standing?(existing)
          defn = build_panel_definition(model, name)
          bake_mini_height!(defn) if mini_height?(height_mm)
          defn
        end

        # The exported graphic is 2200 mm. Scaling the definition about its
        # sole makes the Mini graphic 2000 mm. Midi never calls this.
        def bake_mini_height!(defn)
          return unless defn
          bb = bounds_of(defn.entities)
          return unless bb
          scale = z_scale_for(MINI_MM)
          origin = Geom::Point3d.new(0, 0, bb.min.z)
          tr = Geom::Transformation.scaling(origin, 1, 1, scale)
          ents = defn.entities.to_a
          defn.entities.transform_entities(tr, ents) unless ents.empty?
        end

        def build_panel_definition(model, name = PANEL_DEF_NAME)
          src_defn, src_tr = load_panel(model)
          defn = model.definitions[name]
          defn = model.definitions.add(name) unless live?(defn)
          defn.entities.clear! if defn.entities.size > 0
          copy = defn.entities.add_instance(src_defn, src_tr)
          copy.explode if copy
          raise 'Could not copy the Ripple panel.' if defn.entities.grep(Sketchup::Face).empty?
          raise_graphic_if_flat!(defn)
          paint_panel!(defn)
          Geometry.soften_definition_edges!(defn) if Geometry.respond_to?(:soften_definition_edges!)
          defn
        end

        def run_axis_key(origin, axis)
          origin.x * axis.x + origin.y * axis.y + origin.z * axis.z
        end

        def order_left_to_right(panel_a, panel_b)
          axis = panel_a.transformation.xaxis
          ka = run_axis_key(panel_a.transformation.origin, axis)
          kb = run_axis_key(panel_b.transformation.origin, axis)
          ka <= kb ? [panel_a, panel_b] : [panel_b, panel_a]
        end

        def ripple_panels(model)
          return [] unless model
          model.active_entities.grep(Sketchup::ComponentInstance).select do |ent|
            ent.valid? &&
              Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID &&
              Attributes.get(ent, KEY_KIND).to_s == PANEL
          end
        rescue StandardError
          []
        end

        def open_right_panel(model)
          panels = ripple_panels(model)
          return nil if panels.empty?
          free = panels.select do |panel|
            tip = end_point(panel)
            panels.none? do |other|
              other != panel && other.transformation.origin.distance(tip) < 8.mm
            end
          end
          free = panels if free.empty?
          free.max_by { |panel| run_axis_key(end_point(panel), panel.transformation.xaxis) }
        end

        def find_panel(entities, parent_tr, depth = 0)
          return nil if entities.nil? || depth > 8
          entities.each do |ent|
            next unless ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
            label = "#{ent.respond_to?(:name) ? ent.name : ''} #{ent.respond_to?(:definition) && ent.definition ? ent.definition.name : ''}"
            child = parent_tr * ent.transformation
            text = label.downcase
            return [ent.definition, child] if text =~ /ripple/ && text !~ /floor/
            inner = if ent.respond_to?(:definition) && ent.definition
                      ent.definition.entities
                    elsif ent.respond_to?(:entities)
                      ent.entities
                    end
            found = find_panel(inner, child, depth + 1)
            return found if found
          end
          nil
        end

        def fit_shift(defn, src_tr)
          bb = Geom::BoundingBox.new
          points_of(defn, src_tr).each { |p| bb.add(Geom::Point3d.new(*p)) }
          return [Geom::Transformation.new, AUTHORED_MM] if bb.empty?
          span = (bb.max.z - bb.min.z) / 1.mm
          span = AUTHORED_MM if span < 10
          shift = Geom::Transformation.translation(Geom::Vector3d.new(-bb.min.x, -((bb.min.y + bb.max.y) / 2.0), -bb.min.z))
          [shift, span]
        rescue StandardError
          [Geom::Transformation.new, AUTHORED_MM]
        end

        def points_of(defn, src_tr)
          out = []
          walk_points(defn.entities, src_tr, out, 0)
          out
        end

        def walk_points(entities, tr, out, depth)
          return if entities.nil? || depth > 8
          entities.each do |ent|
            if ent.is_a?(Sketchup::Face)
              ent.vertices.each do |vertex|
                p = vertex.position.transform(tr)
                out << [p.x.to_f, p.y.to_f, p.z.to_f]
              end
            elsif ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
              nxt = tr * ent.transformation
              inner = ent.respond_to?(:definition) && ent.definition ? ent.definition.entities : ent.entities
              walk_points(inner, nxt, out, depth + 1)
            end
          end
        end

        def paint_panel!(defn)
          frame = support_material(defn.model, 'ISOframe Ripple Frame', FRAME_RGB)
          sheet = support_material(defn.model, 'ISOframe Ripple Graphic', graphic_rgb)
          return unless frame && sheet
          paint_entities!(defn.entities, frame, sheet, {})
        rescue StandardError
          nil
        end

        def support_material(model, name, rgb)
          return nil unless model && model.respond_to?(:materials)
          mat = model.materials[name] || model.materials.add(name)
          mat.color = Sketchup::Color.new(*rgb)
          mat.alpha = 1.0 if mat.respond_to?(:alpha=)
          mat
        rescue StandardError
          nil
        end

        def paint_entities!(ents, frame, sheet, seen)
          return unless ents
          ents.each do |ent|
            next unless ent
            if ent.is_a?(Sketchup::Face)
              mat = face_role(ent) == :frame ? frame : sheet
              ent.material = mat
              ent.back_material = mat
            elsif ent.is_a?(Sketchup::ComponentInstance) && ent.definition
              next if seen[ent.definition.object_id]
              seen[ent.definition.object_id] = true
              paint_entities!(ent.definition.entities, frame, sheet, seen)
            elsif ent.is_a?(Sketchup::Group)
              paint_entities!(ent.entities, frame, sheet, seen)
            end
          end
        end

        def face_role(face)
          rgb = rgb_of(face.material) || rgb_of(face.back_material)
          return :graphic unless rgb
          df = colour_distance(rgb, SRC_FRAME_RGB)
          dg = colour_distance(rgb, SRC_GRAPHIC_RGB)
          df <= dg ? :frame : :graphic
        end

        def rgb_of(mat)
          return nil unless mat && mat.respond_to?(:color) && mat.color
          c = mat.color
          if c.respond_to?(:red)
            [c.red.to_i, c.green.to_i, c.blue.to_i]
          elsif c.respond_to?(:rgb)
            c.rgb.to_a[0, 3].map(&:to_i)
          end
        rescue StandardError
          nil
        end

        def colour_distance(a, b)
          (a[0] - b[0])**2 + (a[1] - b[1])**2 + (a[2] - b[2])**2
        end

        def pid_of(ent)
          return '' unless ent
          ent.respond_to?(:persistent_id) ? ent.persistent_id.to_s : ent.entityID.to_s
        rescue StandardError
          ''
        end

        def find_pid(model, pid)
          want = pid.to_s
          return nil if want.empty?
          model.active_entities.grep(Sketchup::ComponentInstance).find do |ent|
            ent.valid? && pid_of(ent) == want
          end
        end

        # Flat sheet: thin in Z. From the right (+X looking toward −X), clockwise
        # is −90° about +X. The pivot is the edge at max Y, so the sheet rises.
        def graphic_stand_spec(min_y, max_y, min_z, max_z)
          return nil if (max_z - min_z) >= (max_y - min_y)
          { axis: :x, angle: -Math::PI / 2, pivot_y: max_y, pivot_z: min_z }
        end

        def rear_block_reason(linked, panel_count, straight)
          return :link if linked
          return :straight unless straight && panel_count.to_i >= 2
          nil
        end

        # The rear sheet sits on the frame face farther from the front graphic.
        def rear_y_limits(graphic_y, frame_min_y, frame_max_y, thickness)
          if (frame_max_y - graphic_y) >= (graphic_y - frame_min_y)
            [frame_max_y, frame_max_y + thickness]
          else
            [frame_min_y - thickness, frame_min_y]
          end
        end

        def prepare_panel!(defn, src)
          return unless defn
          return if panel_standing?(defn)
          bake_source!(defn, src) unless identity_transform?(src)
          raise_graphic_if_flat!(defn)
        end

        def panel_standing?(defn)
          bb = bounds_of(defn.entities)
          return false unless bb
          (bb.max.z - bb.min.z) > 1500.mm
        rescue StandardError
          false
        end

        def identity_transform?(tr)
          return true unless tr
          x = tr.xaxis
          y = tr.yaxis
          z = tr.zaxis
          o = tr.origin
          (x.x - 1).abs < 1e-6 && x.y.abs < 1e-6 && x.z.abs < 1e-6 &&
            y.x.abs < 1e-6 && (y.y - 1).abs < 1e-6 && y.z.abs < 1e-6 &&
            z.x.abs < 1e-6 && z.y.abs < 1e-6 && (z.z - 1).abs < 1e-6 &&
            o.x.abs < 1e-6 && o.y.abs < 1e-6 && o.z.abs < 1e-6
        rescue StandardError
          false
        end

        def bake_source!(defn, src)
          faces = defn.entities.grep(Sketchup::Face)
          return if faces.empty?
          defn.entities.transform_entities(src, faces)
        end

        def raise_graphic_if_flat!(defn)
          faces = graphic_faces(defn)
          return if faces.empty?
          bb = bounds_of_faces(faces)
          return unless bb
          spec = graphic_stand_spec(bb.min.y, bb.max.y, bb.min.z, bb.max.z)
          return unless spec
          pivot = Geom::Point3d.new(bb.min.x, spec[:pivot_y], spec[:pivot_z])
          axis = Geom::Vector3d.new(1, 0, 0)
          tr = Geom::Transformation.rotation(pivot, axis, spec[:angle])
          defn.entities.transform_entities(tr, faces)
        end

        def graphic_faces(defn)
          defn.entities.grep(Sketchup::Face).select { |face| face_role(face) == :graphic }
        rescue StandardError
          []
        end

        def bounds_of(entities)
          bb = Geom::BoundingBox.new
          walk_bounds(entities, bb, 0)
          bb.empty? ? nil : bb
        rescue StandardError
          nil
        end

        def walk_bounds(entities, bb, depth)
          return if entities.nil? || depth > 8
          entities.each do |ent|
            if ent.is_a?(Sketchup::Face)
              ent.vertices.each { |vertex| bb.add(vertex.position) }
            elsif ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
              inner = ent.respond_to?(:definition) && ent.definition ? ent.definition.entities : ent.entities
              walk_bounds(inner, bb, depth + 1)
            end
          end
        end

        def bounds_of_faces(faces)
          bb = Geom::BoundingBox.new
          faces.each do |face|
            face.vertices.each { |vertex| bb.add(vertex.position) }
          end
          bb.empty? ? nil : bb
        rescue StandardError
          nil
        end

        def link_for(panel)
          pid = pid_of(panel)
          return nil if pid.empty?
          panel.model.active_entities.grep(Sketchup::ComponentInstance).find do |ent|
            next false unless ent.valid?
            Attributes.get(ent, KEY_KIND).to_s == LINK &&
              [Attributes.get(ent, KEY_FIXED), Attributes.get(ent, KEY_FREE)].map(&:to_s).include?(pid)
          end
        rescue StandardError
          nil
        end

        def straight_run(panels)
          pool = panels.select { |panel| panel && panel.valid? }
          return [] if pool.empty?
          left = pool.dup
          run = [left.shift]
          grew = true
          while grew
            grew = false
            left.dup.each do |panel|
              next unless run.any? { |other| butted?(other, panel) }
              run << panel
              left.delete(panel)
              grew = true
            end
          end
          run
        end

        def butted?(panel_a, panel_b)
          return false unless panel_a && panel_b && panel_a.valid? && panel_b.valid?
          return false unless axes_aligned?(panel_a, panel_b)
          a_max = end_point(panel_a)
          b_max = end_point(panel_b)
          a_min = panel_a.transformation.origin
          b_min = panel_b.transformation.origin
          [[a_max, b_min], [b_max, a_min]].any? { |p, q| p.distance(q) < 8.mm }
        rescue StandardError
          false
        end

        def axes_aligned?(panel_a, panel_b)
          ax = panel_a.transformation.xaxis
          bx = panel_b.transformation.xaxis
          az = panel_a.transformation.zaxis
          bz = panel_b.transformation.zaxis
          ax.dot(bx) > 0.99 && az.dot(bz) > 0.99
        rescue StandardError
          false
        end

        def end_point(panel)
          origin = panel.transformation.origin
          axis = panel.transformation.xaxis
          width = width_mm_of(panel).mm
          Geom::Point3d.new(origin.x + axis.x * width, origin.y + axis.y * width, origin.z + axis.z * width)
        end

        def rear_on?(panel)
          return false unless panel && panel.valid? && panel.definition
          panel.definition.entities.grep(Sketchup::Group).any? { |group| group.name.to_s == REAR_GROUP }
        rescue StandardError
          false
        end

        def add_rear!(panel)
          return unless panel && panel.valid?
          panel.make_unique if panel.respond_to?(:make_unique)
          defn = panel.definition
          return if rear_on?(panel)
          graphic = bounds_of_faces(graphic_faces(defn))
          frame = bounds_of_faces(defn.entities.grep(Sketchup::Face).reject { |face| face_role(face) == :graphic })
          return unless graphic && frame
          gy = (graphic.min.y + graphic.max.y) / 2.0
          y0, y1 = rear_y_limits(gy, frame.min.y, frame.max.y, GRAPHIC_MM.mm)
          add_rear_box!(defn.entities, graphic.min.x, graphic.max.x, y0, y1, graphic.min.z, graphic.max.z)
        end

        def remove_rear!(panel)
          return unless panel && panel.valid?
          panel.make_unique if panel.respond_to?(:make_unique)
          panel.definition.entities.grep(Sketchup::Group).each do |group|
            group.erase! if group.valid? && group.name.to_s == REAR_GROUP
          end
        end

        def add_rear_box!(ents, x0, x1, y0, y1, z0, z1)
          group = ents.add_group
          group.name = REAR_GROUP
          ge = group.entities
          p = lambda do |x, y, z|
            Geom::Point3d.new(x, y, z)
          end
          face = ge.add_face(p.call(x0, y0, z0), p.call(x1, y0, z0), p.call(x1, y0, z1), p.call(x0, y0, z1))
          face.reverse! if face.normal.y < 0
          face.pushpull((y1 - y0).abs)
          model = Sketchup.active_model
          mat = support_material(model, 'ISOframe Ripple Graphic', graphic_rgb)
          if mat
            ge.grep(Sketchup::Face).each do |side|
              side.material = mat
              side.back_material = mat
            end
          end
          Geometry.soften_definition_edges!(group.definition) if Geometry.respond_to?(:soften_definition_edges!)
          group
        end

        class PlaceTool
          def initialize(height_mm)
            @height = height_mm.to_f
          end

          def activate
            @ip = Sketchup::InputPoint.new
            Sketchup.status_text = place_status
          end

          def place_status
            if Ripple.open_right_panel(Sketchup.active_model)
              'Ripple: click to add the next panel on the right. Esc cancels.'
            else
              "Ripple: click the floor to place the first #{@height.to_i} mm panel. Esc cancels."
            end
          end

          def deactivate(view)
            view.invalidate if view
          end

          def onMouseMove(_flags, x, y, view)
            @ip.pick(view, x, y) if @ip
            view.invalidate
          end

          def onLButtonDown(_flags, x, y, view)
            @ip.pick(view, x, y) if @ip
            return unless @ip && @ip.valid?
            place_at(@ip.position)
          end

          def onCancel(_reason, view)
            view.invalidate if view
          end

          def place_at(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            model.start_operation('Place Ripple', true)
            begin
              anchor = Ripple.open_right_panel(model)
              if anchor && anchor.valid?
                height = Attributes.get(anchor, Constants::KEY_HEIGHT, @height).to_f
                height = @height if height < 100
              else
                height = @height
              end
              defn = Ripple.panel_definition(model, height)
              raise 'Could not prepare the Ripple panel.' unless Ripple.live?(defn)
              if anchor && anchor.valid?
                tr = Ripple.with_authored_graphic_scale(
                  Ripple.straight_on_end(anchor.transformation, Ripple.width_mm_of(anchor)),
                  height
                )
              else
                shift, = Ripple.fit_shift(defn, Geom::Transformation.new)
                scale = Ripple.placed_z_scale(height)
                zlift = Geom::Transformation.scaling(Geom::Point3d.new(0, 0, 0), 1, 1, scale)
                origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
                world = Geom::Transformation.translation(Geom::Vector3d.new(origin.x, origin.y, origin.z))
                tr = world * zlift * shift
              end
              inst = model.active_entities.add_instance(defn, tr)
              inst.name = INSTANCE_PANEL
              Ripple.tag!(inst, PANEL, height, WIDTH_MM)
              Constraints.mark_floor_slide!(inst)
              Constraints.snap_floor_sitting_to_floor!(inst)
              model.selection.clear
              model.selection.add(inst)
              model.commit_operation
              Sketchup.status_text = place_status
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Place Ripple failed:\n#{e.message}")
            end
          end
        end

        class FlexTool
          def initialize(link)
            @link = link
          end

          def enableVCB?
            true
          end

          def activate
            unless @link && @link.valid?
              UI.messagebox('Select the Ripple graphic link, then Flex.')
              Sketchup.active_model.select_tool(nil)
              return
            end
            @hinge = Constants::HINGE_LEFT
            @angle = Attributes.get(@link, Constants::KEY_FLEX, 0).to_f
            @drag = @angle
            @pivoting = false
            @open = false
            @base_tr = nil
            update_status
          end

          def deactivate(view)
            abort_open!
            view.invalidate if view
          end

          def onCancel(_reason, view)
            abort_open!
            @pivoting = false
            @drag = Attributes.get(@link, Constants::KEY_FLEX, 0).to_f if @link && @link.valid?
            update_status
            view.invalidate if view
          end

          def onKeyDown(key, _repeat, _flags, view)
            return if @pivoting
            @hinge = Constants::HINGE_RIGHT if key == 82 || key == 114
            @hinge = Constants::HINGE_LEFT if key == 76 || key == 108
            update_status
            view.invalidate if view
          end

          def onLButtonDown(_flags, x, y, view)
            return unless @link && @link.valid?
            abort_open!
            pick_hinge_from_click!(view, x, y)
            @pivoting = true
            @down_x = x
            snapshot_pin!
            @drag = @angle
            @link.model.start_operation('Flex Ripple Link', true)
            @open = true
            update_status
            view.invalidate if view
          end

          def onMouseMove(_flags, x, _y, view)
            return unless @pivoting && @open && @link && @link.valid?
            @drag = Ripple.quantize_angle(@angle + (x - @down_x) * 0.5)
            apply_drag!(@drag)
            update_status
            view.invalidate if view
          end

          def onLButtonUp(_flags, _x, _y, view)
            return unless @pivoting
            @pivoting = false
            if @open && @link && @link.valid?
              apply_drag!(@drag)
              @link.model.commit_operation
              @open = false
              @angle = @drag
            end
            update_status
            view.invalidate if view
          end

          def onUserText(text, view)
            return unless @link && @link.valid?
            begin
              val = Float(text)
            rescue ArgumentError
              UI.beep
              return
            end
            abort_open!
            @pivoting = false
            angle = Ripple.quantize_angle(val)
            snapshot_pin!
            model = @link.model
            model.start_operation('Flex Ripple Link', true)
            begin
              apply_drag!(angle)
              model.commit_operation
              @angle = angle
              @drag = angle
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Ripple Flex failed:\n#{e.message}")
            end
            update_status
            view.invalidate if view
          end

          def draw(view)
            return unless @link && @link.valid?
            hinge = hinge_point
            free = free_point
            return unless hinge && free
            view.draw_points([hinge], 12, 2, 'orange')
            view.draw_points([free], 10, 2, 'green')
            view.drawing_color = 'orange'
            view.draw_text(
              view.screen_coords(hinge),
              " HINGE #{@hinge == Constants::HINGE_RIGHT ? 'RIGHT' : 'LEFT'}",
              size: 12,
              bold: true,
              color: 'orange'
            )
            view.drawing_color = 'green'
            view.draw_text(
              view.screen_coords(free),
              " #{Ripple.flex_side_label(@drag || 0)}",
              size: 12,
              bold: true,
              color: 'green'
            )
          rescue StandardError
            nil
          end

          def getExtents
            bb = Geom::BoundingBox.new
            hinge = hinge_point
            free = free_point
            bb.add(hinge) if hinge
            bb.add(free) if free
            bb
          rescue StandardError
            Geom::BoundingBox.new
          end

          def update_status
            Sketchup.status_text = Ripple.flex_status(@drag || 0, @hinge)
            Sketchup.vcb_label = Ripple.flex_vcb_label(@hinge)
            Sketchup.vcb_value = (@drag || 0).to_f.round.to_s
          end

          def snapshot_pin!
            @angle = Attributes.get(@link, Constants::KEY_FLEX, 0).to_f
            @base_tr = @link.transformation
            @stick = Ripple.flex_stick_snapshot(@link, @angle)
            if @hinge.to_s == Constants::HINGE_RIGHT
              tip = Ripple.sheet_end_local(@angle).origin.transform(@link.transformation)
              @pin = Geom::Point3d.new(tip.x, tip.y, tip.z)
              @pin_yaw = Geometry.transformation_yaw_deg(@link.transformation) + @angle
            else
              @pin = nil
              @pin_yaw = nil
            end
          end

          def apply_drag!(angle)
            if @hinge.to_s != Constants::HINGE_RIGHT && @base_tr
              @link.transformation = @base_tr
            end
            Ripple.apply_link_flex!(@link, angle, @hinge, @pin, @pin_yaw, @stick)
          end

          def hinge_point
            return nil unless @link && @link.valid?
            angle = @drag || 0
            if @hinge.to_s == Constants::HINGE_RIGHT
              Ripple.sheet_end_local(angle).origin.transform(@link.transformation)
            else
              @link.transformation.origin
            end
          end

          def free_point
            return nil unless @link && @link.valid?
            angle = @drag || 0
            if @hinge.to_s == Constants::HINGE_RIGHT
              @link.transformation.origin
            else
              Ripple.sheet_end_local(angle).origin.transform(@link.transformation)
            end
          end

          def pick_hinge_from_click!(view, x, y)
            return unless @link && @link.valid? && view
            angle = Attributes.get(@link, Constants::KEY_FLEX, 0).to_f
            left = @link.transformation.origin
            right = Ripple.sheet_end_local(angle).origin.transform(@link.transformation)
            sl = view.screen_coords(left)
            sr = view.screen_coords(right)
            dl = Math.hypot(sl.x - x, sl.y - y)
            dr = Math.hypot(sr.x - x, sr.y - y)
            if dl + 12 < dr
              @hinge = Constants::HINGE_LEFT
            elsif dr + 12 < dl
              @hinge = Constants::HINGE_RIGHT
            end
          rescue StandardError
            nil
          end

          def abort_open!
            return unless @open
            Sketchup.active_model.abort_operation
            @open = false
          rescue StandardError
            @open = false
          end
        end
      end
    end
  end
end
