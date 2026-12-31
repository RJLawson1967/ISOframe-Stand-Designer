# frozen_string_literal: true
# Ripple. Richard's Wave-style single-sided and double-sided drawings are
# placed as exported, including the GraphicHint. The 2.0 m modules are the
# same drawings scaled in height only. Fixed graphics stay rigid and do not
# flex. A FlexiLink flexes on the Wave path, with the Wave flats, and its
# artwork uses the Wave kit. Double-sided modules stay rigid and cannot
# join a flexible module.
#
# Place grows a run to the right, the way a Wave extension does.
# The first module is placed on its own. Each later module joins the free
# right end of the previous one. Height is asked once, then reused.
# Insert FlexiLink puts one upright sheet in a gap that has a module on
# each side. Every such gap can hold one. A sheet cannot sit at a free end.
# The sheet stays on the 189.5 mm plane and is 31.3 mm up. It is not a floor sitter.
# The sheet is 800 mm along its length at every angle, and a bend carries
# the modules on the swinging side so the run stays joined.
# Flex fixes the hinge on the left or the right. The angle is in the
# measurements box, and a green mark on the flexed side shows the degrees.
# Wave's own flex tool is not used and not changed.
# Rear graphic is a second rigid sheet on the back, and only when frames
# join straight to each other. A graphic link blocks it.
# Spotlight and the small media screen go on a module, never on a FlexiLink.
# Double-sided modules use RIPPLE-DOUBLE-SIDED-MODULE.skp as exported.
# Single-sided 2200 mm modules use RIPPLE-SINGLE-SIDED-MODULE.skp as exported.
# The FlexiLink panel uses RIPPLE-FLEXILINK-PANEL.skp. That drawing sits
# 21.3 mm low in the saved scene, so the panel is placed on the module
# graphic height. A 2000 mm run uses the same bottom and a 2000 mm graphic.
# They click together in a straight line only, and they cannot take a FlexiLink.
# Apply Artwork paints the front of that wall. Rear artwork paints the back.

module ISOframe
  module StandDesigner
    module Products
      module Ripple
        module_function

        PRODUCT_ID = 'ripple'
        SKP_NAME = 'RIPPLE-SINGLE-SIDED-MODULE.skp'
        SKP_MINI = 'RIPPLE-SINGLE-SIDED-MODULE.skp'
        DOUBLE_SKP = 'RIPPLE-DOUBLE-SIDED-MODULE.skp'
        DOUBLE_MINI_SKP = 'RIPPLE-DOUBLE-SIDED-MODULE.skp'
        LINK_SKP = 'ISOFRAME-RIPPLE-FLEXILINK-wave-Style.skp'
        # The FlexiLink drawing is authored on the module graphic: bottom
        # 31.3 mm, top 2231.3 mm. The saved scene drops that panel 21.3 mm.
        LINK_GRAPHIC_BOT_MM = 31.3
        # The earlier 19.7 mm lift put the FlexiLink graphic above the module
        # graphic. The sheet stays on the module graphic height.
        LINK_DRAWING_MM = 2200.0
        AUTHORED_MM = 2200.0
        WIDTH_MM = 800.0
        GRAPHIC_MM = 2.2
        FRAME_RGB = [178, 178, 178].freeze
        # Authored colours in the SKP. face_role still uses these to tell the
        # graphic from the frame. The placed graphic is plain white.
        SRC_FRAME_RGB = [168, 172, 176].freeze
        SRC_GRAPHIC_RGB = [220, 220, 210].freeze
        PLAIN_GRAPHIC_RGB = [255, 255, 255].freeze

        KEY_WIDTH = 'ripple_width_mm'
        KEY_KIND = 'ripple_kind'
        KEY_FIXED = 'ripple_fixed_pid'
        KEY_FREE = 'ripple_free_pid'
        PANEL = 'panel'
        LINK = 'link'
        DOUBLE = 'double'
        INSTANCE_PANEL = 'ISOframe Ripple'
        INSTANCE_LINK = 'ISOframe Ripple Link'
        INSTANCE_DOUBLE = 'ISOframe Ripple Double'
        PANEL_DEF_NAME = 'ISOframe Ripple Module 2200 v278'
        MINI_DEF_NAME = 'ISOframe Ripple Module 2000 v278'
        DOUBLE_DEF_NAME = 'ISOframe Ripple Double v278'
        DOUBLE_MINI_DEF_NAME = 'ISOframe Ripple Double 2000 v278'
        DOUBLE_SOURCE_NAME = 'ISOframe Ripple Double Source v278'
        # Module GraphicHint in the exported drawing, SketchUp millimetres.
        # The FlexiLink sheet sits on this same plane.
        MODULE_GRAPHIC_Y0_MM = 186.462
        MODULE_GRAPHIC_Y1_MM = 189.462
        MODULE_GRAPHIC_Z0_MM = 29.69
        MODULE_GRAPHIC_Z1_MM = 2229.69
        MODULE_SOLE_Z_MM = 10.0
        REAR_SHEET_GROUP = 'Ripple Rear Sheet'
        GRAPHIC_GROUP = 'RippleGraphic'
        WRAP_GROUP = 'Graphic wrap'
        ART_PREFIX = 'ISOframe Ripple Art'
        WRAP_PREFIX = 'ISOframe Ripple Wrap'
        KEY_ART = 'ripple_artwork_path'
        KEY_ART_INDEX = 'ripple_artwork_index'
        KEY_ART_COUNT = 'ripple_artwork_count'
        KEY_RUN_HEIGHT = 'ripple_run_height_mm'
        HEIGHT_LIST = '2.0 m|2.2 m'
        IMAGE_FILTER = 'JPEG Image|*.jpg;*.jpeg;*.JPG;*.JPEG|Image Files|*.jpg;*.jpeg;*.png;*.tif;*.tiff||'
        COUNTERS = {
          'case' => {
            label: 'Case to Counter',
            skp: 'Ripple Case to Counter.skp',
            defn: 'ISOframe Ripple Case to Counter v234'
          },
          'tube' => {
            label: 'Tube to Counter',
            skp: 'Tube-to-counter.skp',
            defn: 'ISOframe Ripple Tube to Counter v234'
          }
        }.freeze
        MINI_MM = 2000.0
        REAR_GROUP = 'Ripple Rear Graphic'
        REAR_LINK_MSG = 'A FlexiLink graphic is on that run. Rear Graphic needs the frames joined straight, with no flexible graphic.'
        LINK_TAKEN_MSG = 'A FlexiLink graphic is already between those modules.'
        LINK_END_MSG = 'Select two Ripple modules that meet. A FlexiLink needs a module on each side and cannot sit at a free end.'
        REAR_STRAIGHT_MSG = 'Rear graphic is only for a straight run where the frames join each other.'
        FLEX_DOUBLE_MSG = 'Double-sided modules cannot be used with the flex ceiling graphic.'
        DOUBLE_REAR_MSG = 'Double-sided modules already have a back graphic. Use Rear artwork to place the picture.'
        DOUBLE_HEIGHT_MSG = 'Double-sided modules stay rigid. They can be 2.0 m or 2.2 m.'
        DOUBLE_JOIN_MSG = 'Double-sided Ripple modules stay rigid and cannot join flexible modules.'
        DOUBLE_FLEX_JOIN_MSG = 'Double-sided Ripple modules cannot join flexible modules.'
        # Baked frame is 470 mm deep. The placed link shares the panel origin,
        # and in that definition local Y = 0 is the front face (the foot),
        # local Y = 470 is the back, and the centre line is 235 mm back.
        # The correct reference moves the flex sheet 188.6 mm back from that
        # front, so the 2.2 mm sheet runs 188.4–190.6 mm: 45.5 mm forward of
        # the centre line, on the module graphic. v0.1.158 treated local Y = 0
        # as the centre, so 235.9 mm back landed on the front of the foot.
        FRAME_DEPTH_MM = 470.0
        # LOCKED v0.1.165. Richard confirmed this placement. The sheet is
        # centred 189.5 mm back from the front of the foot, then 1.6 mm
        # forward of that plane. Do not move it.
        GRAPHIC_PLANE_FROM_FRONT_MM = 189.5
        SHEET_TOWARD_FRONT_MM = 1.6
        # 64.4 mm, then 33.2 mm lower, then 0.1 mm higher than v0.1.165.
        # v0.1.176 raised this 21.3 mm and it sat too high, so v0.1.177
        # puts that 21.3 mm back. The front-to-back plane is unchanged.
        # The link is not a floor sitter, and the modules are not moved.
        SHEET_LIFT_MM = 0.1
        SHEET_UP_MM = 64.4 - 33.2 + SHEET_LIFT_MM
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
        # A 2.0 m module only. A 2.2 m module keeps the height above.
        SPOT_MINI_DOWN_MM = 200.0
        # 65% black: 35% of white.
        SPOT_BLACK = 0.65
        SPOT_SKP = 'Ripple Spotlight.skp'
        SPOT_DEF_NAME = 'ISOframe Ripple Spotlight'
        SCREEN_DEF_NAME = 'ISOframe Ripple Media Screen'
        KEY_HOST = 'ripple_host_pid'
        KEY_ACC = 'ripple_acc'
        KEY_SIDE = 'ripple_acc_side'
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

        # Both files are the exported height. Place never scales either one.
        def placed_z_scale(_height_mm)
          1.0
        end

        def chosen_height
          remembered_height(Sketchup.active_model)
        rescue StandardError
          accept_height(@chosen_height)
        end

        # The choice lives on the model, so the next Place in this file does
        # not ask again. A fresh model still asks on its first module.
        def remembered_height(model = nil)
          model ||= Sketchup.active_model if defined?(Sketchup)
          if model
            stored = accept_height(Attributes.get(model, KEY_RUN_HEIGHT))
            return stored if stored
          end
          accept_height(@chosen_height)
        end

        def remember_height!(height_mm, model = nil)
          picked = accept_height(height_mm)
          return nil unless picked
          @chosen_height = picked
          model ||= Sketchup.active_model if defined?(Sketchup)
          Attributes.set(model, KEY_RUN_HEIGHT, picked.to_i.to_s) if model
          picked
        end

        def height_label(height_mm)
          mini_height?(height_mm) ? '2.0 m' : '2.2 m'
        end

        def prompt_height(default_mm = nil)
          current = default_mm || chosen_height || AUTHORED_MM
          ans = UI.inputbox(['Height'], [height_label(current)], [HEIGHT_LIST], 'Ripple')
          return nil unless ans && ans[0]
          accept_height(ans[0])
        end

        def skp_for_height(height_mm)
          mini_height?(height_mm) ? SKP_MINI : SKP_NAME
        end

        def accept_height(raw)
          n = raw.to_s.strip.downcase.sub(/\s*m\z/, '')
          return 2000.0 if n == '2000' || n == '2.0' || n == '2000.0'
          return 2200.0 if n == '2200' || n == '2.2' || n == '2200.0'
          nil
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
        # Viewer face of the sheet. 1.6 mm forward of the 189.5 mm plane.
        # Local +Y is the back, so forward is a smaller Y.
        def sheet_shift_y_mm
          GRAPHIC_PLANE_FROM_FRONT_MM - (GRAPHIC_MM / 2.0) - SHEET_TOWARD_FRONT_MM
        end

        # The flex sheet is this tall. A 2.0 m run is 2000 mm, a 2.2 m run is 2200 mm.
        def sheet_span_mm(height_mm)
          picked = accept_height(height_mm)
          picked || height_mm.to_f
        end

        # Plain white on the flex sheet and on the module graphic.
        def sheet_rgb
          PLAIN_GRAPHIC_RGB
        end

        def sheet_up_mm
          SHEET_UP_MM
        end

        # Same bend as the centreline, offset along the left normal so each
        # end stays on the module. The centreline length is chosen so this
        # path is 800 mm. The path has no 18.5 mm end strips.
        # FlexiLink flex matches the Wave graphic path: 18.5 mm flats and the
        # same arc. Fixed module graphics do not use this path.
        def link_sheet_plan(angle)
          hinge = Geometry.hinge_center_local
          free = Geometry.end_post_center_local(angle)
          Geometry.face_path(hinge, free, angle, Constants::HALF_POST_MM.mm)
        end

        # Distance in the plan from a point to the viewer face of the sheet.
        # The viewer face sits on the path. The back face is one sheet thickness away.
        def path_distance(point, path)
          best, = nearest_on_path(point, path)
          best
        end

        # 0 at the left end of the sheet, 1 at the right end.
        def path_parameter(point, path)
          _dist, along, total = nearest_on_path(point, path)
          return 0.0 if total < 1e-9
          along / total
        end

        def nearest_on_path(point, path)
          return [1e9, 0.0, 0.0] if point.nil? || path.nil? || path.size < 2
          best = 1e9
          best_along = 0.0
          covered = 0.0
          path.each_cons(2) do |a, b|
            abx = b.x - a.x
            aby = b.y - a.y
            len2 = abx * abx + aby * aby
            len = Math.sqrt(len2)
            t = len2 < 1e-18 ? 0.0 : ((point.x - a.x) * abx + (point.y - a.y) * aby) / len2
            t = 0.0 if t < 0.0
            t = 1.0 if t > 1.0
            dx = point.x - (a.x + abx * t)
            dy = point.y - (a.y + aby * t)
            dist = Math.sqrt(dx * dx + dy * dy)
            if dist < best
              best = dist
              best_along = covered + t * len
            end
            covered += len
          end
          [best, best_along, covered]
        end

        # Signed centreline arc (mm in inches) that leaves an 800 mm sheet
        # after the normal offset. Straight runs use the 800 mm bay.
        # A FlexiLink has no posts, so the path has no 18.5 mm end flats.
        def centerline_mid_inch(angle)
          bay = WIDTH_MM.mm
          ang = angle.to_f
          return bay if ang.abs < 0.5
          theta = ang * Math::PI / 180.0
          bay + sheet_shift_y_mm.mm * theta
        end

        def plan_points(angle, offset_inch)
          ang = angle.to_f
          hinge = Geometry.hinge_center_local
          mid_len = centerline_mid_inch(ang)
          off = offset_inch.to_f
          t0 = Geom::Vector3d.new(1, 0, 0)
          t1 = Geometry.rotate_xy(t0, ang)
          t0.length = 1
          t1.length = 1
          n0 = Geometry.left_normal(t0)
          n1 = Geometry.left_normal(t1)
          free = centerline_end(hinge, ang, mid_len)
          segs = [Geometry::ARC_SEGMENTS, 8].max
          centre = sample_centerline(hinge, free, ang, mid_len, segs)
          pts = offset_centerline(centre, off, n0, n1)
          dx = -hinge.x
          dy = -hinge.y
          pts.map { |p| Geom::Point3d.new(p.x + dx, p.y + dy, 0) }
        end

        def sample_centerline(hinge, free, ang, mid_len, segs)
          if ang.to_f.abs < 0.5
            return (0..segs).map { |i| Geometry.lerp_xy(hinge, free, i / segs.to_f) }
          end
          theta = ang.to_f * Math::PI / 180.0
          radius = mid_len / theta
          (0..segs).map do |i|
            th = theta * (i / segs.to_f)
            Geom::Point3d.new(
              hinge.x + radius * Math.sin(th),
              hinge.y + radius * (1.0 - Math.cos(th)),
              0
            )
          end
        end

        def offset_centerline(pts, off, n0, n1)
          return pts if off.to_f.abs < 1e-12
          last = pts.size - 1
          pts.each_with_index.map do |pt, i|
            normal = if i <= 0
                       n0
                     elsif i >= last
                       n1
                     else
                       prev = pts[i - 1]
                       nxt = pts[i + 1]
                       tx = nxt.x - prev.x
                       ty = nxt.y - prev.y
                       len = Math.hypot(tx, ty)
                       len = 1.0 if len < 1e-9
                       Geom::Vector3d.new(-ty / len, tx / len, 0)
                     end
            Geometry.offset_point(pt, normal, off)
          end
        end

        def centerline_end(hinge, ang, mid_len)
          t0 = Geom::Vector3d.new(1, 0, 0)
          return Geometry.offset_point(hinge, t0, WIDTH_MM.mm) if ang.to_f.abs < 0.5
          theta = ang.to_f * Math::PI / 180.0
          radius = mid_len / theta
          Geom::Point3d.new(
            hinge.x + radius * Math.sin(theta),
            hinge.y + radius * (1.0 - Math.cos(theta)),
            0
          )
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
        def spotlight_origin_mm(height_mm = AUTHORED_MM)
          spine = SPINE_REAR_FROM_FRONT_MM - (FRAME_DEPTH_MM / 2.0)
          z = SCREEN_Z_MM - SPOT_HEAD_Z_MM + SPOT_UP_MM - SPOT_DOWN_MM
          z -= SPOT_MINI_DOWN_MM if mini_height?(height_mm)
          [
            (WIDTH_MM / 2.0) - SPOT_CX_MM,
            spine - SPOT_CLAMP_Y_MM + SPOT_BACK_MM - SPOT_FORWARD_MM,
            z
          ]
        end

        def spotlight_rgb
          level = (255.0 * (1.0 - SPOT_BLACK)).round
          [level, level, level]
        end

        # The FlexiLink graphic is an 800 mm arc. Straight, the free module
        # origin stays 800 mm along the link. Bent, that module sits so its
        # graphic meets the arc end. At ±180 the graphic faces are 509.29 mm
        # apart and the joins line up on the red axis.
        def sheet_end_local(angle)
          ang = angle.to_f
          t1 = Geometry.rotate_xy(Geom::Vector3d.new(1, 0, 0), ang)
          t1.length = 1
          n1 = Geometry.left_normal(t1)
          n1.length = 1
          if ang.abs < 0.01
            origin = Geom::Point3d.new(WIDTH_MM.mm, 0, 0)
          else
            finish = graphic_arc_point(ang, WIDTH_MM)
            yg = MODULE_GRAPHIC_Y0_MM.mm
            origin = Geom::Point3d.new(
              finish.x - n1.x * yg,
              finish.y - n1.y * yg,
              0
            )
          end
          Geom::Transformation.new(
            t1,
            n1,
            Geom::Vector3d.new(0, 0, 1),
            origin
          )
        end

        # Point on the 800 mm graphic arc. Positive flex bends toward the
        # back. At 180 degrees the arc ends 509.29 mm from the start plane.
        def graphic_arc_point(angle, dist_mm)
          yg = MODULE_GRAPHIC_Y0_MM.mm
          dist = dist_mm.to_f.mm
          ang = angle.to_f
          return Geom::Point3d.new(dist, yg, 0) if ang.abs < 0.01
          theta = ang * Math::PI / 180.0
          radius = WIDTH_MM.mm / theta
          phi = dist / radius
          Geom::Point3d.new(
            radius * Math.sin(phi),
            yg + radius * (1.0 - Math.cos(phi)),
            0
          )
        end

        def straight_on_end(panel_tr, width_mm)
          tip = Geom::Point3d.new(width_mm.to_f.mm, 0, 0).transform(panel_tr)
          Geom::Transformation.new(panel_tr.xaxis, panel_tr.yaxis, panel_tr.zaxis, tip)
        end

        # The next module copies the previous transform and steps one width
        # along it. The fit shift is already inside that transform, so it is
        # not applied again. A FlexiLink on the open end is stepped over.
        def follow_on_transform(anchor, height_mm)
          link = link_fixed_on(anchor)
          host = link && link.valid? && !panel_on_right(anchor) ? link : anchor
          base = straight_on_end(host.transformation, width_mm_of(host))
          with_authored_graphic_scale(base, height_mm)
        end

        def run_place!(_height_mm = nil)
          return false unless License.require_active!
          Sketchup.active_model.select_tool(PlaceTool.new)
          true
        rescue StandardError => e
          UI.messagebox("Ripple place failed:\n#{e.message}")
          false
        end

        def run_double!
          return false unless License.require_active!
          Sketchup.active_model.select_tool(DoublePlaceTool.new)
          true
        rescue StandardError => e
          UI.messagebox("Ripple double-sided place failed:\n#{e.message}")
          false
        end

        def install_erase_observer!(model)
          return unless model
          @erase_observers ||= {}
          return if @erase_observers[model.object_id]
          obs = FittingEraseObserver.new
          model.entities.add_observer(obs)
          @erase_observers[model.object_id] = obs
        rescue StandardError
          nil
        end

        # Screens and spotlights are separate instances. When their module is
        # deleted, they have no host left and must go with it.
        def erase_orphan_fittings!(model)
          return unless model && model.respond_to?(:active_entities)
          live = {}
          model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
            next unless ent && ent.valid?
            next unless panel_instance?(ent) || double_instance?(ent)
            live[pid_of(ent)] = true
          end
          model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
            next unless ent && ent.valid?
            host = Attributes.get(ent, KEY_HOST).to_s
            next if host.empty?
            kind = Attributes.get(ent, KEY_ACC).to_s
            next unless [ACC_SPOT, ACC_SCREEN].include?(kind)
            next if live[host]
            ent.erase!
          end
        rescue StandardError
          nil
        end

        class FittingEraseObserver < Sketchup::EntitiesObserver
          def onElementRemoved(entities, _entity_id)
            return if @sweeping
            @sweeping = true
            model = entities.respond_to?(:model) ? entities.model : Sketchup.active_model
            Ripple.erase_orphan_fittings!(model)
          rescue StandardError
            nil
          ensure
            @sweeping = false
          end
        end

        def run_height!
          return false unless License.require_active!
          picked = prompt_height(chosen_height || AUTHORED_MM)
          return false unless picked
          remember_height!(picked)
          model = Sketchup.active_model
          panels = model.selection.grep(Sketchup::ComponentInstance).select { |ent| panel_instance?(ent) }
          links = model.selection.grep(Sketchup::ComponentInstance).select { |ent| link_instance?(ent) }
          doubles = model.selection.grep(Sketchup::ComponentInstance).select { |ent| double_instance?(ent) }
          return true if panels.empty? && links.empty? && doubles.empty?
          model.start_operation('Ripple Height', true)
          begin
            panels.each { |panel| apply_height!(panel, picked) }
            links.each { |link| resize_link!(link, picked) }
            doubles.each { |panel| apply_double_height!(panel, picked) }
            model.commit_operation
            true
          rescue StandardError => e
            model.abort_operation
            UI.messagebox("Ripple Height failed:\n#{e.message}")
            false
          end
        end

        def panel_instance?(ent)
          ent && ent.valid? &&
            Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID &&
            Attributes.get(ent, KEY_KIND).to_s == PANEL
        rescue StandardError
          false
        end

        def link_instance?(ent)
          ent && ent.valid? &&
            Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID &&
            Attributes.get(ent, KEY_KIND).to_s == LINK
        rescue StandardError
          false
        end

        def double_instance?(ent)
          ent && ent.valid? &&
            Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID &&
            Attributes.get(ent, KEY_KIND).to_s == DOUBLE
        rescue StandardError
          false
        end

        def run_straight!
          return false unless License.require_active!
          doubles = selected(DOUBLE)
          if doubles.size == 2 && selected(PANEL).empty?
            join_straight!(doubles[0], doubles[1])
            return
          end
          if doubles.any?
            UI.messagebox(DOUBLE_FLEX_JOIN_MSG)
            return false
          end
          panels = selected(PANEL)
          unless panels.size == 2
            UI.messagebox('Select two Ripple panels, then Straight Join.')
            return false
          end
          join_straight!(panels[0], panels[1])
        end

        def run_link!
          return false unless License.require_active!
          if selected(DOUBLE).any?
            UI.messagebox(FLEX_DOUBLE_MSG)
            return false
          end
          panels = selected(PANEL)
          unless panels.size == 2
            UI.messagebox(LINK_END_MSG)
            return false
          end
          left, right = order_left_to_right(panels[0], panels[1])
          if link_between?(left, right)
            UI.messagebox(LINK_TAKEN_MSG)
            return false
          end
          unless modules_meet?(left, right)
            UI.messagebox(LINK_END_MSG)
            return false
          end
          place_link!(left, right)
        end

        def run_rear!
          return false unless License.require_active!
          if selected(DOUBLE).any?
            UI.messagebox(DOUBLE_REAR_MSG)
            return false
          end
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
          if selected(DOUBLE).any?
            UI.messagebox(FLEX_DOUBLE_MSG)
            return false
          end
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
          run_spotlight_front!
        end

        def run_screen!
          run_screen_front!
        end

        def run_spotlight_front!
          place_fitting_side!(ACC_SPOT, 'Apply spotlight front', 'front')
        end

        def run_spotlight_rear!
          place_fitting_side!(ACC_SPOT, 'Apply spotlight rear', 'rear')
        end

        def run_screen_front!
          place_fitting_side!(ACC_SCREEN, 'Media screen front', 'front')
        end

        def run_screen_rear!
          place_fitting_side!(ACC_SCREEN, 'Media screen rear', 'rear')
        end

        def place_fitting_side!(kind, label, side)
          return false unless License.require_active!
          if selected(LINK).any? && fitting_hosts.empty?
            UI.messagebox(LINK_ONLY_MSG)
            return false
          end
          panels = fitting_hosts
          if panels.empty?
            UI.messagebox("Select a Ripple module, then #{label}.")
            return false
          end
          if side.to_s == 'rear' && panels.any? { |panel| !double_instance?(panel) }
            UI.messagebox('A single-sided Ripple module has no rear.')
            return false
          end
          model = panels.first.model
          model.start_operation("Ripple #{label}", true)
          begin
            panels.each do |panel|
              if kind.to_s == ACC_SPOT
                apply_spotlight_side!(panel, side)
              else
                toggle_screen_side!(panel, side)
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

        def fitting_hosts
          selected(PANEL) + selected(DOUBLE)
        end

        # A double-sided module holds one spotlight. The other side turns it.
        def apply_spotlight_side!(panel, side)
          spot = fitting_for(panel, ACC_SPOT)
          unless spot
            add_fitting!(panel, ACC_SPOT, side)
            return
          end
          current = fitting_side(spot)
          if current == side.to_s
            spot.erase! if spot.valid?
          else
            turn_fitting!(panel, spot, side)
          end
        end

        def toggle_screen_side!(panel, side)
          screen = fitting_for(panel, ACC_SCREEN, side)
          if screen
            screen.erase! if screen.valid?
          else
            add_fitting!(panel, ACC_SCREEN, side)
          end
        end

        def fitting_side(ent)
          side = Attributes.get(ent, KEY_SIDE, 'front').to_s
          side.empty? ? 'front' : side
        rescue StandardError
          'front'
        end

        def selected(kind)
          return [] unless defined?(Sketchup) && Sketchup.respond_to?(:active_model)
          model = Sketchup.active_model
          return [] unless model && model.respond_to?(:selection) && model.selection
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
            isolate_link_sheet!(link)
            finish_run_graphic!(link)
            # The module on the right, and anything already joined beyond it,
            # moves to the free end of the new sheet. The left module stays.
            move_right_chain!(panel_b, link_tr * sheet_end_local(0), [panel_a, link])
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
          # Straight, the FlexiLink keeps Richard's drawing, with the current
          # shading and surface. Bent, it uses the earlier Wave flex that kept
          # both ends on the modules. Wave face_path is not changed.
          if angle.to_f.abs > 0.01
            flex_link_slab!(defn, angle, height_mm)
          else
            copy_flexilink_drawing!(defn, height_mm)
          end
          defn
        end

        # Each flex redraws the FlexiLink drawing onto the bent panel. The
        # flat drawing stays the graphic, including its height. A slab is
        # used only when that redraw leaves no faces.
        def flex_link_graphic!(defn, angle, height_mm)
          copy_flexilink_drawing!(defn, height_mm)
          flex_copied_graphic!(defn, angle)
          # Do not hide the flexed end flats with the thin-cap finish.
          # The straight drawing is not changed.
          finish_flex_hint!(defn)
          defn
        rescue StandardError => e
          puts "[ISOframe][Ripple] FlexiLink graphic redraw failed: #{e.message}"
          defn
        end

        def graphic_faces?(defn)
          return false unless defn
          group = defn.entities.grep(Sketchup::Group).find { |item| item && item.valid? && item.name.to_s == Geometry::GROUP_GRAPHIC }
          group ||= defn.entities.grep(Sketchup::ComponentInstance).find { |item| item && item.valid? && item.name.to_s == Geometry::GROUP_GRAPHIC }
          return false unless group
          ents = group.respond_to?(:definition) && group.definition ? group.definition.entities : group.entities
          ents.grep(Sketchup::Face).any? { |face| face && face.valid? && !face.hidden? }
        rescue StandardError
          false
        end

        # The flex that stayed joined on both ends. The sheet follows the
        # 800 mm graphic arc and sits on the module graphic plane.
        def flex_link_slab!(defn, angle, height_mm)
          # Redraw the drawing graphic onto the bent panel first. The slab
          # below is only the fallback when that redraw leaves no faces.
          flex_link_graphic!(defn, angle, height_mm)
          return defn if graphic_faces?(defn)
          defn.entities.clear! if defn.entities.size > 0
          # Build the slab on the 800 mm graphic arc. Both ends meet the
          # module graphics. The bend stays that arc.
          path = link_graphic_path(angle)
          return defn if path.nil? || path.size < 2
          z0, z1 = module_graphic_z_mm(height_mm)
          Geometry.add_continuous_slab_along!(
            defn.entities,
            path,
            z_bot: z0.mm,
            z_top: z1.mm,
            thickness_mm: Geometry::GRAPHIC_THICKNESS_MM,
            name: Geometry::GROUP_GRAPHIC,
            color: Sketchup::Color.new(*PLAIN_GRAPHIC_RGB),
            front_biased: false,
            front_clearance_mm: 0.0
          )
          # The arc is already on the module graphic. Only the height is set.
          seat_link_graphic!(defn, height_mm, angle)
          paint_flex_from_drawing!(defn)
          finish_link_hint!(defn)
          defn
        rescue StandardError => e
          puts "[ISOframe][Ripple] FlexiLink flex failed: #{e.message}"
          defn
        end

        # Place the GraphicHint from the FlexiLink drawing on the same
        # transform as the Ripple module front graphic. The drawing is the
        # graphic. It is not rebuilt.
        def copy_flexilink_drawing!(defn, height_mm)
          hit = flexilink_graphic_hint(defn.model)
          raise 'The FlexiLink drawing graphic is missing.' unless hit && hit[:definition]
          # The module graphic transform already follows the run height.
          # Scale the drawing only when that seat is missing.
          seat = module_graphic_transform(defn.model, height_mm)
          copy = defn.entities.add_instance(hit[:definition], seat || hit[:transform])
          raise 'Could not copy the FlexiLink drawing graphic.' unless copy
          copy.name = Geometry::GROUP_GRAPHIC
          scale_link_graphic_height!(copy, height_mm) unless seat
          copy
        end

        def flexilink_graphic_hint(model)
          # The FlexiLink file uses the same Wave starter name as the module
          # drawing. Hold the module names so SketchUp cannot reuse them.
          held = hold_flexilink_names!(model)
          begin
            root = MeshImport.load_definition!(model, LINK_SKP)
            return nil unless root && root.valid?
            rename_flexilink_tree!(root)
            front_graphic_hint(root)
          ensure
            restore_flexilink_names!(held)
          end
        rescue StandardError
          nil
        end

        def hold_flexilink_names!(model)
          names = [
            'ISOframe Wave Starter Midi',
            'Group113#3',
            'Group1',
            'ISOframe Ripple Module 2200 v166'
          ]
          names.map { |name| [name, hold_definition_name!(model, name)] }
        end

        def restore_flexilink_names!(held)
          Array(held).each do |name, defn|
            next unless defn && live?(defn)
            defn.name = name if defn.model.definitions[name].nil?
          end
        rescue StandardError
          nil
        end

        def rename_flexilink_tree!(defn, seen = {})
          return unless defn && live?(defn)
          return if seen[defn.object_id]
          seen[defn.object_id] = true
          unless defn.name.to_s.start_with?('ISOframe Ripple FlexiLink')
            base = "ISOframe Ripple FlexiLink #{defn.name}"
            name = base
            n = 1
            while defn.model.definitions[name] && defn.model.definitions[name] != defn
              n += 1
              name = "#{base} #{n}"
            end
            defn.name = name
          end
          defn.entities.each do |ent|
            next unless ent && ent.valid?
            next unless ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
            rename_flexilink_tree!(ent.definition, seen)
          end
        rescue StandardError
          nil
        end

        def module_graphic_transform(model, height_mm)
          src = panel_definition(model, height_mm)
          hit = front_graphic_hint(src)
          hit && hit[:transform]
        rescue StandardError
          nil
        end

        def scale_link_graphic_height!(inst, height_mm)
          return unless inst && inst.valid?
          span = sheet_span_mm(height_mm)
          return if (span - AUTHORED_MM).abs < 0.5
          factor = span / AUTHORED_MM
          pivot = Geom::Point3d.new(0, 0, MODULE_GRAPHIC_Z0_MM.mm)
          inst.transform!(Geom::Transformation.scaling(pivot, 1, 1, factor))
        rescue StandardError
          nil
        end

        def front_graphic_hint(defn, tr = nil, depth = 0)
          return nil unless defn && defn.respond_to?(:entities) && depth <= 8
          tr ||= Geom::Transformation.new
          defn.entities.each do |ent|
            next unless ent && ent.valid?
            next unless ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
            child = tr * ent.transformation
            name = ent.name.to_s
            defn_name = ent.definition ? ent.definition.name.to_s : ''
            if name == Geometry::GROUP_GRAPHIC && defn_name !~ /rear/i && name !~ /rear/i
              return { definition: ent.definition, transform: child }
            end
            found = front_graphic_hint(ent.definition, child, depth + 1)
            return found if found
          end
          nil
        rescue StandardError
          nil
        end

        # Bend the copied module graphic on the Wave path. The bend itself
        # stays the Wave arc. Only the sheet follows that arc.
        def flex_copied_graphic!(defn, angle)
          inst = defn.entities.find { |ent| ent && ent.valid? && ent.respond_to?(:name) && ent.name.to_s == Geometry::GROUP_GRAPHIC }
          return unless inst && inst.definition
          group = defn.entities.add_group
          group.name = Geometry::GROUP_GRAPHIC
          inner = group.entities.add_instance(inst.definition, inst.transformation)
          inner.explode if inner && inner.valid?
          inst.erase! if inst.valid?
          # The copied module graphic has only the straight Wave stations.
          # Split it along its length so the bend has Wave facet density.
          split_graphic_stations!(group, Geometry::ARC_SEGMENTS)
          bend_graphic_group!(group, angle)
          # The straight drawing stays as copied. A flexed graphic must not
          # leave the 18.5 mm end flats see-through.
          close_flex_graphic_ends!(group, angle)
          fill_flex_graphic_ends!(group, angle)
          group
        end

        # Cut the flat sheet into stations along X. Each station can stay
        # planar after the bend. Wave face_path itself is not changed.
        def split_graphic_stations!(group, stations)
          return unless group && group.valid?
          count = stations.to_i
          return if count < 2
          bb = group.bounds
          return if bb.empty?
          x0 = bb.min.x
          span = bb.max.x - x0
          return if span < 1.mm
          (1...count).each do |i|
            begin
              split_graphic_at_x!(group, x0 + span * i.to_f / count)
            rescue StandardError => e
              puts "[ISOframe][Ripple] FlexiLink station split failed: #{e.message}"
            end
          end
        rescue StandardError => e
          puts "[ISOframe][Ripple] FlexiLink graphic split failed: #{e.message}"
          nil
        end

        def split_graphic_at_x!(group, x)
          ents = group.entities
          tol = 0.2.mm
          ents.grep(Sketchup::Edge).to_a.each do |edge|
            next unless edge && edge.valid?
            a = edge.start.position
            b = edge.end.position
            next if (a.x - x).abs <= tol || (b.x - x).abs <= tol
            next unless (a.x - x) * (b.x - x) < 0.0
            t = (x - a.x) / (b.x - a.x)
            begin
              edge.split(Geom::Point3d.new(x, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t))
            rescue StandardError
              nil
            end
          end
          verts = []
          ents.grep(Sketchup::Edge).each do |edge|
            next unless edge && edge.valid?
            edge.vertices.each do |vertex|
              next unless vertex && vertex.valid?
              next unless (vertex.position.x - x).abs <= tol
              verts << vertex unless verts.include?(vertex)
            end
          end
          verts.combination(2) do |va, vb|
            next unless va.valid? && vb.valid?
            next if va.position.distance(vb.position) < tol
            next if (va.faces & vb.faces).empty?
            next if va.edges.any? { |edge| edge.valid? && edge.other_vertex(va) == vb }
            ents.add_line(va.position, vb.position)
          end
        end

        def bend_graphic_group!(group, angle)
          return unless group && group.valid?
          path = link_graphic_path(angle)
          return if path.nil? || path.size < 2
          bb = group.bounds
          return if bb.empty?
          y0 = bb.min.y
          @bend_x0 = bb.min.x
          @bend_span = bb.max.x - bb.min.x
          @bend_span = WIDTH_MM.mm if @bend_span < 1.mm
          # The arc already sits on the module graphic. Seat only if the
          # copied drawing is on a slightly different Y.
          path = seat_graphic_path(path, y0) if (path.first.y - y0).abs > 0.2.mm
          lengths = [0.0]
          path.each_cons(2) { |a, b| lengths << (lengths.last + Math.hypot(b.x - a.x, b.y - a.y)) }
          total = lengths.last
          return if total < 1.mm
          verts = []
          group.entities.grep(Sketchup::Edge).each do |edge|
            next unless edge && edge.valid?
            edge.vertices.each { |vertex| verts << vertex unless verts.include?(vertex) }
          end
          targets = verts.map { |vertex| [vertex, bent_graphic_point(vertex.position, path, lengths, total, y0)] }
          targets.each do |vertex, point|
            next unless vertex && vertex.valid? && point
            delta = point - vertex.position
            next if delta.length < 1e-6
            group.entities.transform_entities(Geom::Transformation.translation(delta), vertex)
          end
        rescue StandardError => e
          puts "[ISOframe][Ripple] FlexiLink graphic bend failed: #{e.message}"
          nil
        end

        def flex_graphic_vertices(group)
          verts = []
          group.entities.grep(Sketchup::Edge).each do |edge|
            next unless edge && edge.valid?
            edge.vertices.each { |vertex| verts << vertex unless verts.include?(vertex) }
          end
          verts
        end

        def flex_path_span(group, path)
          verts = flex_graphic_vertices(group)
          return nil if verts.empty?
          alongs = verts.map do |vertex|
            _dist, along, total = nearest_on_path(vertex.position, path)
            [along, total]
          end
          total = alongs.map(&:last).max.to_f
          [alongs.map(&:first).min.to_f, alongs.map(&:first).max.to_f, total]
        end

        # If a flexed graphic stops short of either arc end, pull that end
        # out to the arc. The 800 mm arc and the module poses stay put.
        def close_flex_graphic_ends!(group, angle)
          return unless group && group.valid?
          path = link_graphic_path(angle)
          return if path.nil? || path.size < 2
          span = flex_path_span(group, path)
          return unless span
          lo, hi, total = span
          return if total < 1.mm
          verts = flex_graphic_vertices(group)
          if lo > 1.mm && lo <= 25.mm
            movers = verts.select do |vertex|
              _dist, along, = nearest_on_path(vertex.position, path)
              (along - lo).abs <= 1.mm
            end
            tangent = Geom::Vector3d.new(path[0].x - path[1].x, path[0].y - path[1].y, 0)
            if tangent.length > 1.0e-9 && !movers.empty?
              tangent.length = lo
              group.entities.transform_entities(Geom::Transformation.translation(tangent), movers)
            end
          end
          span = flex_path_span(group, path)
          return unless span
          _lo, hi, total = span
          gap = total - hi
          if gap > 1.mm && gap <= 25.mm
            movers = verts.select do |vertex|
              next false unless vertex && vertex.valid?
              _dist, along, = nearest_on_path(vertex.position, path)
              (along - hi).abs <= 1.mm
            end
            tangent = Geom::Vector3d.new(path[-1].x - path[-2].x, path[-1].y - path[-2].y, 0)
            if tangent.length > 1.0e-9 && !movers.empty?
              tangent.length = gap
              group.entities.transform_entities(Geom::Transformation.translation(tangent), movers)
            end
          end
        rescue StandardError => e
          puts "[ISOframe][Ripple] FlexiLink end close failed: #{e.message}"
          nil
        end

        # If an end is still open after the close, add a solid strip out to
        # the arc end. Straight graphics do not use this.
        def fill_flex_graphic_ends!(group, angle)
          return unless group && group.valid?
          path = link_graphic_path(angle)
          return if path.nil? || path.size < 2
          span = flex_path_span(group, path)
          return unless span
          lo, hi, total = span
          bb = group.bounds
          return if bb.empty?
          z0 = bb.min.z
          z1 = bb.max.z
          # The copied graphic is 3 mm thick. The bent bounds are wider than that.
          thick = (MODULE_GRAPHIC_Y1_MM - MODULE_GRAPHIC_Y0_MM).mm
          thick = 3.mm if thick < 1.mm
          sample = nil
          group.entities.grep(Sketchup::Face).each do |face|
            sample ||= face.material || face.back_material if face && face.valid?
          end
          [[lo, path[0], path[1]], [total - hi, path[-1], path[-2]]].each do |gap, end_pt, inner|
            next unless gap > 1.mm && gap <= 25.mm
            tangent = Geom::Vector3d.new(end_pt.x - inner.x, end_pt.y - inner.y, 0)
            next if tangent.length < 1.0e-9
            tangent.length = 1
            normal = Geometry.left_normal(tangent)
            normal.length = 1
            outer = end_pt
            inner_pt = Geom::Point3d.new(end_pt.x - tangent.x * gap, end_pt.y - tangent.y * gap, 0)
            half = thick * 0.5
            [-half, half].each do |side|
              p0 = Geom::Point3d.new(inner_pt.x + normal.x * side, inner_pt.y + normal.y * side, z0)
              p1 = Geom::Point3d.new(outer.x + normal.x * side, outer.y + normal.y * side, z0)
              face = group.entities.add_face(
                p0,
                p1,
                Geom::Point3d.new(p1.x, p1.y, z1),
                Geom::Point3d.new(p0.x, p0.y, z1)
              )
              next unless face
              face.material = sample if sample
              face.back_material = sample if sample
            end
          end
        rescue StandardError => e
          puts "[ISOframe][Ripple] FlexiLink end fill failed: #{e.message}"
          nil
        end

        # Flexed finish hides only the thin 3 mm caps. The 18.5 mm end flats
        # stay as the bend left them. Hidden faces are not shown again.
        def finish_flex_hint!(defn)
          return unless defn
          defn.entities.each do |group|
            next unless group && group.valid?
            next unless group.respond_to?(:name) && group.name.to_s == Geometry::GROUP_GRAPHIC
            next unless group.respond_to?(:entities)
            group.entities.grep(Sketchup::Edge).each do |edge|
              next unless edge && edge.valid?
              edge.soft = true
              edge.hidden = true
              edge.smooth = false
            end
            Geometry.soften_longitudinal_seams!(group.entities) if Geometry.respond_to?(:soften_longitudinal_seams!)
            hide_flex_end_caps!(group)
            # Smoothed edges on the end flats shade the ends. Keep those
            # edges hard. The end flats stay visible, so the strips stay closed.
            unsmooth_flex_end_edges!(group)
          end
        rescue StandardError
          nil
        end

        def unsmooth_flex_end_edges!(group)
          return unless group && group.valid?
          group.entities.grep(Sketchup::Face).each do |face|
            next unless face && face.valid?
            next if face.normal.z.abs >= 0.45
            plan_len = face.edges.map do |edge|
              next 0.0 unless edge && edge.valid?
              a = edge.start.position
              b = edge.end.position
              Math.hypot(a.x - b.x, a.y - b.y)
            end.max.to_f
            next unless plan_len > 4.mm && plan_len <= 25.mm
            face.edges.each do |edge|
              next unless edge && edge.valid?
              edge.smooth = false if edge.respond_to?(:smooth=)
            end
          end
        rescue StandardError
          nil
        end

        def hide_flex_end_caps!(group)
          return unless group && group.valid?
          group.entities.grep(Sketchup::Face).each do |face|
            next unless face && face.valid?
            next if face.normal.z.abs >= 0.45
            plan_len = face.edges.map do |edge|
              next 0.0 unless edge && edge.valid?
              a = edge.start.position
              b = edge.end.position
              Math.hypot(a.x - b.x, a.y - b.y)
            end.max.to_f
            next unless plan_len <= 4.mm
            face.hidden = true if face.respond_to?(:hidden=)
          end
        rescue StandardError
          nil
        end

        def bent_graphic_point(pos, path, lengths, total, y0)
          x0 = @bend_x0 || 0.0
          span = @bend_span || WIDTH_MM.mm
          t = span > 1.0e-9 ? (pos.x.to_f - x0.to_f) / span.to_f : 0.0
          t = 0.0 if t < 0.0
          t = 1.0 if t > 1.0
          dist = t * total
          index = 0
          index += 1 while index < lengths.size - 2 && lengths[index + 1] < dist
          a = path[index]
          b = path[index + 1]
          span = lengths[index + 1] - lengths[index]
          local = span > 1e-9 ? (dist - lengths[index]) / span : 0.0
          x = a.x + (b.x - a.x) * local
          y = a.y + (b.y - a.y) * local
          tangent = Geom::Vector3d.new(b.x - a.x, b.y - a.y, 0)
          tangent = Geom::Vector3d.new(1, 0, 0) if tangent.length < 1e-9
          tangent.length = 1
          normal = Geometry.left_normal(tangent)
          normal.length = 1
          y_off = pos.y - y0
          Geom::Point3d.new(x + normal.x * y_off, y + normal.y * y_off, pos.z)
        end

        # Seat the Wave path on the module graphic before the slab is built.
        # The slab back then lands on MODULE_GRAPHIC_Y0, so both ends meet
        # the module graphics. The curve stays the same Wave bend.
        def seated_link_path(angle)
          path = link_graphic_path(angle)
          return path if path.nil? || path.size < 2
          target = MODULE_GRAPHIC_Y0_MM.mm - Geometry::GRAPHIC_FRONT_CLEARANCE_MM.mm
          seat_graphic_path(path, target)
        end

        # Move each path point onto the module graphic along that point's
        # normal. The left end stays on the left module. The right end lands
        # on the right module graphic, which follows the free-end normal.
        def seat_graphic_path(path, y0)
          return path if path.nil? || path.size < 2
          shift = y0 - path.first.y
          return path if shift.abs < 1.0e-9
          path.each_with_index.map do |pt, i|
            prev = i.zero? ? path[0] : path[i - 1]
            nxt = i.zero? ? path[1] : path[i + 1]
            if i == path.size - 1
              prev = path[-2]
              nxt = path[-1]
            end
            tangent = Geom::Vector3d.new(nxt.x - prev.x, nxt.y - prev.y, 0)
            tangent = Geom::Vector3d.new(1, 0, 0) if tangent.length < 1.0e-9
            tangent.length = 1
            normal = Geometry.left_normal(tangent)
            normal.length = 1
            Geom::Point3d.new(pt.x + normal.x * shift, pt.y + normal.y * shift, 0)
          end
        end

        # 800 mm graphic arc. The ends meet the module graphics. Wave
        # face_path stays the Wave bend and is not changed.
        def link_graphic_path(angle)
          segs = Geometry::ARC_SEGMENTS
          pts = (0..segs).map { |i| graphic_arc_point(angle, WIDTH_MM * i / segs.to_f) }
          finish = sheet_end_local(angle)
          pts[-1] = graphic_arc_point(angle, WIDTH_MM) if finish
          pts
        end

        def module_graphic_z_mm(height_mm)
          span = sheet_span_mm(height_mm)
          factor = span / AUTHORED_MM
          z0 = MODULE_SOLE_Z_MM + (MODULE_GRAPHIC_Z0_MM - MODULE_SOLE_Z_MM) * factor
          z1 = MODULE_SOLE_Z_MM + (MODULE_GRAPHIC_Z1_MM - MODULE_SOLE_Z_MM) * factor
          [z0, z1]
        end

        # The bent slab is already built on the seated path. Only the height
        # is set here, onto the module graphic bottom. The 19.7 mm lift is gone.
        def seat_link_graphic!(defn, height_mm, angle = 0.0)
          return unless defn
          group = defn.entities.grep(Sketchup::Group).find { |g| g.valid? && g.name.to_s == Geometry::GROUP_GRAPHIC }
          return unless group
          bb = group.bounds
          return if bb.empty?
          z0, = module_graphic_z_mm(height_mm)
          if angle.to_f.abs <= 0.01
            dy = MODULE_GRAPHIC_Y0_MM.mm - bb.min.y
            group.transform!(Geom::Transformation.translation(Geom::Vector3d.new(0, dy, 0)))
          end
          dz = z0.mm - group.bounds.min.z
          group.transform!(Geom::Transformation.translation(Geom::Vector3d.new(0, 0, dz)))
        rescue StandardError => e
          puts "[ISOframe][Ripple] FlexiLink graphic seat failed: #{e.message}"
          nil
        end

        # A straight sheet can slide in local Y. A bent sheet cannot: that
        # slide keeps the left end and pushes the right end behind the module.
        # Each station takes the same step along its own left normal.
        def seat_along_normals!(group, angle)
          path = link_graphic_path(angle)
          return if path.nil? || path.size < 2
          back = path.first.y + Geometry::GRAPHIC_FRONT_CLEARANCE_MM.mm
          shift = MODULE_GRAPHIC_Y0_MM.mm - back
          return if shift.abs < 0.05.mm
          verts = []
          group.entities.grep(Sketchup::Edge).each do |edge|
            next unless edge && edge.valid?
            edge.vertices.each { |vertex| verts << vertex unless verts.include?(vertex) }
          end
          verts.each do |vertex|
            next unless vertex && vertex.valid?
            pt = vertex.position
            normal = normal_on_path(path, pt)
            vertex.position = Geom::Point3d.new(
              pt.x + normal.x * shift,
              pt.y + normal.y * shift,
              pt.z
            )
          end
        end

        def normal_on_path(path, point)
          best = nil
          best_d = 1.0e12
          path.each_cons(2) do |a, b|
            abx = b.x - a.x
            aby = b.y - a.y
            len2 = (abx * abx) + (aby * aby)
            next if len2 < 1.0e-12
            t = (((point.x - a.x) * abx) + ((point.y - a.y) * aby)) / len2
            t = 0.0 if t < 0.0
            t = 1.0 if t > 1.0
            qx = a.x + (abx * t)
            qy = a.y + (aby * t)
            dist = Math.hypot(point.x - qx, point.y - qy)
            next if dist >= best_d
            best_d = dist
            span = Math.sqrt(len2)
            best = Geom::Vector3d.new(-aby / span, abx / span, 0)
          end
          best || Geom::Vector3d.new(0, 1, 0)
        end

        # The flexed sheet keeps the FlexiLink drawing graphic. The Wave slab
        # is only the bend. Its faces take the drawing material.
        def paint_flex_from_drawing!(defn)
          return unless defn
          hit = flexilink_graphic_hint(defn.model)
          return unless hit && hit[:definition]
          sample = drawing_graphic_material(hit[:definition])
          sample ||= drawing_graphic_material(panel_definition(defn.model))
          return unless sample
          group = defn.entities.grep(Sketchup::Group).find { |item| item.valid? && item.name.to_s == Geometry::GROUP_GRAPHIC }
          return unless group
          group.material = nil if group.respond_to?(:material=)
          group.entities.grep(Sketchup::Face).each do |face|
            next unless face && face.valid?
            face.material = sample
            face.back_material = sample
          end
        rescue StandardError => e
          puts "[ISOframe][Ripple] FlexiLink graphic paint failed: #{e.message}"
          nil
        end

        def drawing_graphic_material(defn, depth = 0)
          return nil unless defn && defn.respond_to?(:entities) && depth <= 6
          defn.entities.grep(Sketchup::Face).each do |face|
            next unless face && face.valid?
            return face.material if face.material
            return face.back_material if face.back_material
          end
          defn.entities.each do |ent|
            next unless ent && ent.valid?
            next unless ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
            found = drawing_graphic_material(ent.definition, depth + 1)
            return found if found
          end
          nil
        rescue StandardError
          nil
        end

        # Straight FlexiLink uses Richard's panel drawing. The drawing
        # geometry already sits on the module graphic. The scene instance
        # in the SKP drops it 21.3 mm, so that scene shift is not applied.
        # A 2000 mm run keeps the same bottom and matches the 2000 mm graphic.
        def place_link_drawing!(defn, height_mm)
          return false unless defn
          src = link_panel_definition(defn.model)
          return false unless live?(src)
          group = defn.entities.add_group
          group.name = GRAPHIC_GROUP
          copy = group.entities.add_instance(src, Geom::Transformation.new)
          copy.explode if copy
          if group.entities.size == 0
            group.erase! if group.valid?
            return false
          end
          span = sheet_span_mm(height_mm)
          if (span - LINK_DRAWING_MM).abs > 0.5
            scale = span / LINK_DRAWING_MM
            pivot = Geom::Point3d.new(0, 0, LINK_GRAPHIC_BOT_MM.mm)
            group.transform!(Geom::Transformation.scaling(pivot, 1, 1, scale))
          end
          true
        rescue StandardError
          false
        end

        LINK_DRAWING_DEF = 'ISOframe Ripple FlexiLink Drawing v248'

        def link_panel_definition(model)
          existing = model.definitions[LINK_DRAWING_DEF]
          if live?(existing) && existing.entities.size > 0
            @link_panel_defn = existing
            return existing
          end
          # The FlexiLink drawing and the single-sided module both carry the
          # exported name "ISOframe Ripple Module 2200 v166". Hold that name
          # so SketchUp cannot reuse the module mesh as the panel.
          held = hold_definition_name!(model, 'ISOframe Ripple Module 2200 v166')
          begin
            root = MeshImport.load_definition!(model, LINK_SKP)
            raise "Could not load #{LINK_SKP}" unless root && root.valid?
            found = find_panel(root.entities, Geom::Transformation.new)
            raise "No FlexiLink panel in #{LINK_SKP}" unless found && found[0] && found[0].valid?
            defn = model.definitions[LINK_DRAWING_DEF]
            defn = model.definitions.add(LINK_DRAWING_DEF) unless live?(defn)
            defn.entities.clear! if defn.entities.size > 0
            # Identity keeps the panel on the module graphic. The scene
            # instance in the SKP is the 21.3 mm drop, and it is not copied.
            copy = defn.entities.add_instance(found[0], Geom::Transformation.new)
            copy.explode if copy
            raise 'Could not copy the FlexiLink panel.' if defn.entities.size == 0
            rename_loaded_link_source!(found[0])
            @link_panel_defn = defn
            defn
          ensure
            held.name = 'ISOframe Ripple Module 2200 v166' if held && live?(held) && model.definitions['ISOframe Ripple Module 2200 v166'].nil?
          end
        end

        def rename_loaded_link_source!(defn)
          return unless defn && live?(defn)
          return if defn.name.to_s == LINK_DRAWING_DEF
          name = 'ISOframe Ripple FlexiLink Source v248'
          n = 1
          while defn.model.definitions[name] && defn.model.definitions[name] != defn
            n += 1
            name = "ISOframe Ripple FlexiLink Source v248 #{n}"
          end
          defn.name = name
        rescue StandardError
          nil
        end

        # Turn the print faces so the front is the side the viewer sees.
        # The sheet stays on the locked plane and keeps its 800 mm length.
        def orient_sheet_faces!(defn, angle)
          return unless defn
          path = link_sheet_plan(angle)
          defn.entities.grep(Sketchup::Group).each do |group|
            next unless group.valid? && group.name.to_s == GRAPHIC_GROUP
            group.entities.grep(Sketchup::Face).each do |face|
              next unless face.valid?
              rec = vertical_record(face, Geom::Transformation.new, nil, 0.45)
              next unless rec
              viewer = sheet_viewer(rec[:center], path)
              face.reverse! if vec_dot(rec[:normal], viewer) < 0
            end
          end
        rescue StandardError
          nil
        end

        def paint_sheet!(defn)
          return unless defn
          mat = support_material(defn.model, 'ISOframe Ripple Module Graphic', sheet_rgb)
          return unless mat
          defn.entities.grep(Sketchup::Group).each do |group|
            next unless group.valid? && group.name.to_s == GRAPHIC_GROUP
            group.material = nil if group.respond_to?(:material=)
            group.entities.grep(Sketchup::Face).each do |face|
              next unless face.valid?
              face.material = mat
              face.back_material = mat
            end
          end
        rescue StandardError
          nil
        end

        # Same material and the same Wave slab finish as a rigid Ripple module.
        # Longitudinal seams are smoothed so the sheet reads as one face.
        # The short thickness edges stay unsmoothed, so the tone stays even.
        def match_module_sheet!(defn)
          paint_sheet!(defn)
          return unless defn
          finish_wave_graphics!(defn)
        rescue StandardError
          nil
        end

        # Wave graphic finish. Soft and hidden edges, seams smoothed along
        # the panel, thickness edges left unsmoothed. A smoothed thickness
        # edge pulls the shade across the face, darker on the right.
        def finish_wave_graphics!(defn)
          return unless defn
          defn.entities.grep(Sketchup::Group).each do |group|
            next unless group.valid?
            name = group.name.to_s
            next unless name == GRAPHIC_GROUP || name == REAR_SHEET_GROUP || name == REAR_GROUP
            finish_wave_graphic_group!(group)
          end
        rescue StandardError
          nil
        end

        def finish_wave_graphic_group!(group)
          return unless group && group.valid?
          group.entities.grep(Sketchup::Edge).each do |edge|
            next unless edge && edge.valid?
            edge.soft = true
            edge.hidden = true
            edge.smooth = false
          end
          Geometry.soften_longitudinal_seams!(group.entities) if Geometry.respond_to?(:soften_longitudinal_seams!)
          hide_graphic_end_caps!(group)
        rescue StandardError
          nil
        end

        # The 2.2 mm end faces read as dark vertical lines where panels meet.
        # Hide those thin ends so the print faces meet the way Wave joins do.
        # FlexiLink stays 800 mm and keeps no 18.5 mm end strips.
        def hide_graphic_end_caps!(group)
          return unless group && group.valid?
          group.entities.grep(Sketchup::Face).each do |face|
            next unless face && face.valid?
            next if face.normal.z.abs >= 0.45
            plan_len = face.edges.map do |edge|
              next 0.0 unless edge && edge.valid?
              a = edge.start.position
              b = edge.end.position
              Math.hypot(a.x - b.x, a.y - b.y)
            end.max.to_f
            next unless plan_len <= 8.mm
            face.hidden = true if face.respond_to?(:hidden=)
            face.edges.each do |edge|
              next unless edge && edge.valid?
              edge.hidden = true if edge.faces.all? { |other| other.hidden? }
            end
          end
        rescue StandardError
          nil
        end

        # The imported module sheet shades left to right. Hide that sheet and
        # put a Wave-style slab in the same place. The frame stays as exported.
        def replace_module_graphics!(defn, rear: false)
          return unless defn
          front_bb = sheet_bounds(front_sheet_records(defn))
          back_bb = rear ? sheet_bounds(module_rear_records(defn)) : nil
          hide_sheet_in_bounds!(defn, front_bb)
          hide_sheet_in_bounds!(defn, back_bb)
          add_module_slab!(defn, front_bb, GRAPHIC_GROUP, :front) if front_bb
          add_module_slab!(defn, back_bb, REAR_SHEET_GROUP, :rear) if rear && back_bb
        rescue StandardError
          nil
        end

        def front_sheet_records(defn)
          records = module_vertical_records(defn)
          return [] if records.empty?
          plane = GRAPHIC_FRONT_FACE_MM.mm
          near = records.select { |rec| (rec[:center].y - plane).abs <= 25.mm }
          near = records.select { |rec| (rec[:center].y - plane).abs <= 60.mm } if near.empty?
          near
        rescue StandardError
          []
        end

        def sheet_bounds(records)
          return nil if records.nil? || records.empty?
          bb = Geom::BoundingBox.new
          records.each do |rec|
            world_points(rec[:face], rec[:tr]).each { |point| bb.add(point) }
          end
          bb.empty? ? nil : bb
        rescue StandardError
          nil
        end

        # Hide the imported sheet, including its top, bottom, and ends, so
        # the old left-to-right shade cannot show through the new slab.
        def hide_sheet_in_bounds!(defn, bb)
          return unless defn && bb
          pad = 2.mm
          walk_faces_all(defn.entities, Geom::Transformation.new, 0) do |face, tr, inherited|
            next if frame_rgb?(face_rgb(face, inherited))
            center = transformed_center(face, tr)
            next unless center
            next unless center.x >= bb.min.x - pad && center.x <= bb.max.x + pad
            next unless center.y >= bb.min.y - pad && center.y <= bb.max.y + pad
            next unless center.z >= bb.min.z - pad && center.z <= bb.max.z + pad
            face.hidden = true if face.respond_to?(:hidden=)
            face.edges.each do |edge|
              next unless edge && edge.valid?
              edge.hidden = true if edge.faces.all? { |other| other.hidden? }
            end
          end
        rescue StandardError
          nil
        end

        def walk_faces_all(entities, tr, depth, inherited = nil, &block)
          return if entities.nil? || depth > 8
          entities.each do |ent|
            next unless ent && (ent.respond_to?(:valid?) ? ent.valid? : true)
            if ent.is_a?(Sketchup::Face)
              yield ent, tr, inherited
            elsif ent.is_a?(Sketchup::Group)
              walk_faces_all(ent.entities, child_transform(tr, ent), depth + 1, inherited_material(ent, inherited), &block)
            elsif ent.is_a?(Sketchup::ComponentInstance) && ent.definition
              walk_faces_all(ent.definition.entities, child_transform(tr, ent), depth + 1, inherited_material(ent, inherited), &block)
            end
          end
        end

        def add_module_slab!(defn, bb, name, viewer)
          return unless defn && bb
          thick_in = (bb.max.y - bb.min.y).to_f
          thick_mm = thick_in * 25.4
          thick_mm = GRAPHIC_MM if thick_mm < 0.4 || thick_mm > 8.0
          x0 = bb.min.x
          x1 = bb.max.x
          # Meet the next panel on the 800 mm module ends.
          x0 = 0.0 if (x0.to_f * 25.4).abs <= 2.0
          x1 = WIDTH_MM.mm if ((x1.to_f * 25.4) - WIDTH_MM).abs <= 2.0
          path = straight_graphic_path(x0, x1, bb.min.y)
          Geometry.add_continuous_slab_along!(
            defn.entities,
            path,
            z_bot: bb.min.z,
            z_top: bb.max.z,
            thickness_mm: thick_mm,
            name: name,
            color: Sketchup::Color.new(*sheet_rgb),
            front_biased: true,
            front_clearance_mm: 0
          )
          orient_module_slab!(defn, name, viewer)
          group = defn.entities.grep(Sketchup::Group).reverse.find { |item| item.valid? && item.name.to_s == name }
          finish_wave_graphic_group!(group) if group
        rescue StandardError
          nil
        end

        def straight_graphic_path(x0, x1, y)
          pts = []
          segs = 8
          (0..segs).each do |i|
            pts << Geom::Point3d.new(x0 + (x1 - x0) * i / segs.to_f, y, 0)
          end
          pts
        end

        def orient_module_slab!(defn, name, viewer)
          defn.entities.grep(Sketchup::Group).each do |group|
            next unless group.valid? && group.name.to_s == name
            group.entities.grep(Sketchup::Face).each do |face|
              next unless face.valid?
              normal = face.normal
              next if normal.z.abs >= 0.45
              if viewer == :rear
                face.reverse! if normal.y < 0
              else
                face.reverse! if normal.y > 0
              end
            end
          end
        rescue StandardError
          nil
        end

        # Same angle and plan. Only the sheet's height changes, so the modules
        # stay on the ends.
        def resize_link!(link, height_mm)
          return unless link && link.valid?
          height = sheet_span_mm(height_mm)
          return if height < 100
          angle = Attributes.get(link, Constants::KEY_FLEX, 0).to_f
          fixed = Attributes.get(link, KEY_FIXED)
          free = Attributes.get(link, KEY_FREE)
          remember_link_art!(link)
          isolate_link_sheet!(link)
          rebuild_link!(link.definition, angle, height)
          tag!(link, LINK, height, WIDTH_MM)
          Attributes.set(link, Constants::KEY_FLEX, angle)
          Attributes.set(link, KEY_FIXED, fixed) if fixed
          Attributes.set(link, KEY_FREE, free) if free
          restore_link_art!(link)
        end

        def links_touching(panel)
          return [] unless panel && panel.valid?
          pid = pid_of(panel).to_s
          panel.model.active_entities.grep(Sketchup::ComponentInstance).select do |ent|
            ent.valid? &&
              Attributes.get(ent, KEY_KIND).to_s == LINK &&
              (Attributes.get(ent, KEY_FIXED).to_s == pid || Attributes.get(ent, KEY_FREE).to_s == pid)
          end
        rescue StandardError
          []
        end

        def apply_link_flex!(link, angle, hinge_side, pin_point, pin_yaw, stick = nil)
          return unless link && link.valid?
          remember_link_art!(link)
          angle = quantize_angle(angle)
          height = Attributes.get(link, Constants::KEY_HEIGHT, AUTHORED_MM).to_f
          # Rebuild on this link's own definition. A shared angle definition
          # would put this slice onto the other FlexiLink.
          isolate_link_sheet!(link)
          rebuild_link!(link.definition, angle, height)
          if hinge_side.to_s == Constants::HINGE_RIGHT && pin_point && !pin_yaw.nil?
            pin_sheet_end!(link, angle, pin_point, pin_yaw)
          end
          Attributes.set(link, Constants::KEY_FLEX, angle)
          if stick
            stick_flex_sides!(link, angle, hinge_side, stick)
          else
            park_ends!(link)
          end
          restore_link_art!(link)
          finish_run_graphic!(link)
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
        # Inserting a sheet moves the module on its free end, and the run
        # already joined beyond that module. The module on the fixed end,
        # and the new sheet, stay where they are.
        def move_right_chain!(panel, new_tr, stops)
          return unless panel && panel.valid? && new_tr
          old = copy_transform(panel.transformation)
          return unless old
          delta = new_tr * old.inverse
          run = linked_run(panel, nil, stops)
          panel.transformation = new_tr
          reposition_fittings!(panel)
          run.each do |ent|
            next unless ent && ent.valid?
            next if ent.equal?(panel)
            ent.transformation = delta * ent.transformation
            reposition_fittings!(ent) if Attributes.get(ent, KEY_KIND).to_s == PANEL
          end
        end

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

        def linked_run(seed, skip, stops = nil)
          return [] unless seed && seed.valid?
          members = ripple_members(seed.model)
          seen = {}
          seen[skip.object_id] = true if skip
          Array(stops).each { |ent| seen[ent.object_id] = true if ent }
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

        def fitting_for(panel, kind, side = nil)
          return nil unless panel && panel.valid?
          pid = pid_of(panel)
          panel.model.active_entities.grep(Sketchup::ComponentInstance).find do |ent|
            next false unless ent.valid?
            next false unless Attributes.get(ent, KEY_HOST).to_s == pid
            next false unless Attributes.get(ent, KEY_ACC).to_s == kind.to_s
            next true if side.nil?
            fitting_side(ent) == side.to_s
          end
        end

        def remove_fitting!(panel, kind)
          ent = fitting_for(panel, kind)
          ent.erase! if ent && ent.valid?
        end

        def add_fitting!(panel, kind, side = 'front')
          defn = kind.to_s == ACC_SCREEN ? screen_definition(panel.model) : spotlight_definition(panel.model)
          raise "Could not prepare the #{kind}." unless live?(defn)
          height = Attributes.get(panel, Constants::KEY_HEIGHT, AUTHORED_MM).to_f
          local = kind.to_s == ACC_SCREEN ? screen_local : spotlight_local(height)
          local = side_local(panel, local, side)
          inst = panel.model.active_entities.add_instance(defn, panel.transformation * local)
          inst.name = kind.to_s == ACC_SCREEN ? 'ISOframe Ripple Media Screen' : 'ISOframe Ripple Spotlight'
          Attributes.set(inst, KEY_HOST, pid_of(panel))
          Attributes.set(inst, KEY_ACC, kind.to_s)
          Attributes.set(inst, KEY_SIDE, side.to_s)
          Attributes.set(inst, Constants::KEY_RANGE, PRODUCT_ID)
          inst
        end

        def reposition_fittings!(panel)
          return unless panel && panel.valid?
          height = Attributes.get(panel, Constants::KEY_HEIGHT, AUTHORED_MM).to_f
          panel.model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
            next unless ent.valid?
            next unless Attributes.get(ent, KEY_HOST).to_s == pid_of(panel)
            kind = Attributes.get(ent, KEY_ACC).to_s
            next unless [ACC_SPOT, ACC_SCREEN].include?(kind)
            local = kind == ACC_SCREEN ? screen_local : spotlight_local(height)
            local = side_local(panel, local, fitting_side(ent))
            ent.transformation = panel.transformation * local
          end
        end

        # Rear sits on the other side of the module. A 180 degree turn from
        # above faces the fitting the other way.
        def side_local(panel, local, side)
          return local unless side.to_s == 'rear'
          turn_local(panel) * local
        end

        def turn_local(panel)
          bb = panel.definition.bounds
          centre = Geom::Point3d.new((bb.min.x + bb.max.x) / 2.0, (bb.min.y + bb.max.y) / 2.0, 0)
          Geom::Transformation.rotation(centre, Geom::Vector3d.new(0, 0, 1), Math::PI)
        end

        def turn_fitting!(panel, ent, side)
          return unless ent && ent.valid?
          centre = panel.bounds.center
          pivot = Geom::Point3d.new(centre.x, centre.y, ent.transformation.origin.z)
          rot = Geom::Transformation.rotation(pivot, Geom::Vector3d.new(0, 0, 1), Math::PI)
          ent.transformation = rot * ent.transformation
          Attributes.set(ent, KEY_SIDE, side.to_s)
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

        def spotlight_local(height_mm = AUTHORED_MM)
          x, y, z = spotlight_origin_mm(height_mm)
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
          "ISOframe Ripple Link #{height_mm.to_i} a#{angle.to_f.round} v278"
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

        def load_panel(model, skp = SKP_NAME)
          @loaded_panels ||= {}
          hit = @loaded_panels[skp]
          return hit if hit.is_a?(Array) && live?(hit[0])
          path = MeshImport.model_path!(skp)
          root = model.definitions.load(path)
          raise "Could not load #{skp}" unless root && root.valid?
          found = find_panel(root.entities, Geom::Transformation.new)
          if found.nil? && (root.entities.grep(Sketchup::Face).any? || root.entities.size > 0)
            found = [root, Geom::Transformation.new]
          end
          raise "No Ripple panel in #{skp}" unless found && found[0] && found[0].valid?
          @loaded_panels[skp] = found
          found
        end

        # Our own definition. The loaded drawing is copied as exported,
        # including the Wave GraphicHint. A 2.0 m module is that drawing
        # scaled in height only. The graphic is not rebuilt.
        def panel_definition(model, height_mm = AUTHORED_MM)
          name = mini_height?(height_mm) ? MINI_DEF_NAME : PANEL_DEF_NAME
          existing = model.definitions[name]
          if live?(existing) && existing.entities.size > 0
            return existing
          end
          build_panel_definition(model, name, SKP_NAME, height_mm)
        end

        def build_panel_definition(model, name = PANEL_DEF_NAME, skp = SKP_NAME, height_mm = AUTHORED_MM)
          path = MeshImport.model_path!(skp)
          root = model.definitions.load(path)
          raise "Could not load #{skp}" unless root && root.valid?
          defn = model.definitions[name]
          defn = model.definitions.add(name) unless live?(defn)
          defn.entities.clear! if defn.entities.size > 0
          copy_exported_drawing!(defn, root)
          raise 'Could not copy the Ripple panel.' if defn.entities.size == 0
          unique_nested!(defn)
          scale_drawing_height!(defn, height_mm)
          defn
        end

        # Copy every exported group, including the Wave graphic. The inner
        # Ripple mesh alone would drop GraphicHint.
        def copy_exported_drawing!(defn, root)
          root.entities.each do |ent|
            next unless ent && ent.valid?
            next if floor_piece?(ent)
            next unless ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
            copy = defn.entities.add_instance(ent.definition, ent.transformation)
            copy.name = ent.name.to_s if copy && copy.respond_to?(:name=)
          end
          strip_floor!(defn.entities)
        end

        # 2.0 m is the 2.2 m drawing scaled in height about the sole.
        def scale_drawing_height!(defn, height_mm)
          return unless defn
          span = sheet_span_mm(height_mm)
          return if (span - AUTHORED_MM).abs < 0.5
          bb = defn.bounds
          return if bb.empty?
          factor = span / AUTHORED_MM
          pivot = Geom::Point3d.new(0, 0, bb.min.z)
          tr = Geom::Transformation.scaling(pivot, 1, 1, factor)
          defn.entities.transform_entities(tr, defn.entities.to_a)
        end

        # Richard's double-sided file, copied as exported, including both
        # Wave graphics. The owned definition has a new name so SketchUp
        # cannot reuse the single-sided module and drop the back graphic.
        def double_definition(model, height_mm = AUTHORED_MM)
          name = mini_height?(height_mm) ? DOUBLE_MINI_DEF_NAME : DOUBLE_DEF_NAME
          existing = model.definitions[name]
          if live?(existing) && existing.entities.size > 0
            return existing
          end
          build_double_definition(model, name, height_mm)
        end

        def build_double_definition(model, name = DOUBLE_DEF_NAME, height_mm = AUTHORED_MM)
          held = {}
          [PANEL_DEF_NAME, MINI_DEF_NAME].each do |held_name|
            held[held_name] = hold_definition_name!(model, held_name)
          end
          begin
            path = MeshImport.model_path!(DOUBLE_SKP)
            root = model.definitions.load(MeshImport.fresh_copy_path(path))
            raise "Could not load #{DOUBLE_SKP}" unless root && root.valid?
            defn = model.definitions[name]
            defn = model.definitions.add(name) unless live?(defn)
            defn.entities.clear! if defn.entities.size > 0
            copy_exported_drawing!(defn, root)
            raise 'Could not copy the double-sided Ripple module.' if defn.entities.size == 0
            unique_nested!(defn)
            scale_drawing_height!(defn, height_mm)
            rename_loaded_double_source!(root)
            defn
          ensure
            [PANEL_DEF_NAME, MINI_DEF_NAME].each do |held_name|
              leftover = model.definitions[held_name]
              held_defn = held[held_name]
              next unless leftover && live?(leftover)
              next if held_defn && leftover == held_defn
              rename_loaded_double_source!(leftover)
            end
            held.each do |held_name, held_defn|
              next unless held_defn && live?(held_defn)
              held_defn.name = held_name
            end
          end
        end

        def hold_definition_name!(model, name)
          defn = model.definitions[name]
          return nil unless defn && defn.valid?
          hold = "#{name} hold v219"
          n = 1
          while model.definitions[hold]
            n += 1
            hold = "#{name} hold v219 #{n}"
          end
          defn.name = hold
          defn
        rescue StandardError
          nil
        end

        def rename_loaded_double_source!(defn)
          return unless defn && live?(defn)
          return if defn.name.to_s == DOUBLE_DEF_NAME
          return unless [PANEL_DEF_NAME, MINI_DEF_NAME, DOUBLE_SOURCE_NAME].include?(defn.name.to_s) || defn.name.to_s =~ /Ripple Module/
          name = DOUBLE_SOURCE_NAME
          n = 1
          while defn.model.definitions[name] && defn.model.definitions[name] != defn
            n += 1
            name = "#{DOUBLE_SOURCE_NAME} #{n}"
          end
          defn.name = name
        rescue StandardError
          nil
        end

        # Keep the sole on the floor when the definition changes. The new
        # file is not scaled. A flex sheet on this module takes the same height.
        def apply_double_height!(panel, height_mm)
          return unless panel && panel.valid?
          height = accept_height(height_mm) || height_mm.to_f
          defn = double_definition(panel.model, height)
          old_shift, = fit_shift(panel.definition, Geom::Transformation.new)
          new_shift, = fit_shift(defn, Geom::Transformation.new)
          current = panel.transformation
          panel.definition = defn
          panel.transformation = current * old_shift.inverse * new_shift
          tag!(panel, DOUBLE, height, width_mm_of(panel))
        end

        def apply_height!(panel, height_mm)
          return unless panel && panel.valid?
          height = accept_height(height_mm) || height_mm.to_f
          defn = panel_definition(panel.model, height)
          old_shift, = fit_shift(panel.definition, Geom::Transformation.new)
          new_shift, = fit_shift(defn, Geom::Transformation.new)
          current = panel.transformation
          panel.definition = defn
          panel.transformation = current * old_shift.inverse * new_shift
          tag!(panel, PANEL, height, width_mm_of(panel))
          reposition_fittings!(panel)
          links_touching(panel).each { |link| resize_link!(link, height) }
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

        def double_panels(model)
          return [] unless model
          model.active_entities.grep(Sketchup::ComponentInstance).select do |ent|
            ent.valid? &&
              Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID &&
              Attributes.get(ent, KEY_KIND).to_s == DOUBLE
          end
        rescue StandardError
          []
        end

        def open_right_double(model)
          panels = double_panels(model)
          return nil if panels.empty?
          seed = selected(DOUBLE).first
          seed ||= panels.max_by { |panel| pid_of(panel).to_i }
          panel = seed
          seen = {}
          while panel && !seen[panel.object_id]
            seen[panel.object_id] = true
            nxt = double_on_right(panel)
            break unless nxt
            panel = nxt
          end
          return nil unless panel && double_on_right(panel).nil?
          panel
        end

        def double_on_right(panel)
          return nil unless panel && panel.valid?
          tip = end_point(panel)
          double_panels(panel.model).find do |other|
            other != panel && other.transformation.origin.distance(tip) < JOIN_MM.mm
          end
        rescue StandardError
          nil
        end

        def follow_on_double(anchor)
          straight_on_end(anchor.transformation, width_mm_of(anchor))
        end

        def double_run(seed)
          return [] unless seed && seed.valid? && double_instance?(seed)
          members = double_panels(seed.model)
          seen = { seed.object_id => true }
          out = []
          queue = [seed]
          until queue.empty?
            ent = queue.shift
            out << ent
            ends = [ent.transformation.origin, end_point(ent)]
            members.each do |other|
              next if seen[other.object_id]
              other_ends = [other.transformation.origin, end_point(other)]
              next unless ends.any? { |p| other_ends.any? { |q| p.distance(q) < JOIN_MM.mm } }
              seen[other.object_id] = true
              queue << other
            end
          end
          axis = seed.transformation.xaxis
          out.sort_by { |ent| run_axis_key(ent.transformation.origin, axis) }
        rescue StandardError
          [seed]
        end

        def double_wallpaper_members(selected)
          pool = {}
          Array(selected).each do |ent|
            next unless double_instance?(ent)
            double_run(ent).each { |member| pool[member.object_id] = member }
          end
          list = pool.values
          return list if list.size < 2
          axis = list.first.transformation.xaxis
          list.sort_by { |ent| run_axis_key(ent.transformation.origin, axis) }
        end

        # The free right end of the run being built. A FlexiLink is not an
        # end: the walk crosses it to the module on its other side.
        def open_right_panel(model)
          panels = ripple_panels(model)
          return nil if panels.empty?
          seed = selected(PANEL).first
          seed ||= panels.max_by { |panel| pid_of(panel).to_i }
          panel = seed
          seen = {}
          while panel && !seen[panel.object_id]
            seen[panel.object_id] = true
            nxt = panel_on_right(panel)
            break unless nxt
            panel = nxt
          end
          return nil unless panel && right_end_free?(panel)
          panel
        end

        def panel_on_right(panel)
          return nil unless panel && panel.valid?
          tip = end_point(panel)
          butt = ripple_panels(panel.model).find do |other|
            other != panel && other.transformation.origin.distance(tip) < JOIN_MM.mm
          end
          return butt if butt
          link = link_fixed_on(panel)
          return nil unless link
          free = find_pid(panel.model, Attributes.get(link, KEY_FREE))
          free if free && free.valid? && panel_instance?(free)
        rescue StandardError
          nil
        end

        def right_end_free?(panel)
          panel_on_right(panel).nil? && !link_fixed_on(panel)
        rescue StandardError
          false
        end

        def link_fixed_on(panel)
          pid = pid_of(panel)
          return nil if pid.empty?
          links_touching(panel).find { |link| Attributes.get(link, KEY_FIXED).to_s == pid }
        rescue StandardError
          nil
        end

        # True when the right-hand module's origin sits on the left module's
        # right end. A gap, or a graphic already between them, is not a meeting.
        def modules_meet?(left, right)
          return false unless left && right && left.valid? && right.valid?
          end_point(left).distance(right.transformation.origin) < JOIN_MM.mm
        rescue StandardError
          false
        end

        def link_between?(left, right)
          return false unless left && right
          fixed = pid_of(left)
          free = pid_of(right)
          return false if fixed.empty? || free.empty?
          left.model.active_entities.grep(Sketchup::ComponentInstance).any? do |ent|
            ent.valid? &&
              Attributes.get(ent, KEY_KIND).to_s == LINK &&
              Attributes.get(ent, KEY_FIXED).to_s == fixed &&
              Attributes.get(ent, KEY_FREE).to_s == free
          end
        rescue StandardError
          false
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

        # One picture split across the connected panels and flex sheets.
        # Two members never both receive the whole image.
        def artwork_windows(count)
          n = count.to_i
          n = 1 if n < 1
          step = 1.0 / n
          Array.new(n) { |i| [i * step, (i + 1) * step] }
        end

        def run_case!
          run_transport!('case')
        end

        def run_tube!
          run_transport!('tube')
        end

        def run_transport!(key)
          return false unless License.require_active!
          raise "Unknown Ripple counter: #{key}" unless COUNTERS.key?(key.to_s)
          Sketchup.active_model.select_tool(CounterTool.new(key.to_s))
          true
        rescue StandardError => e
          UI.messagebox("Ripple counter failed:\n#{e.message}")
          false
        end

        def counter_definition(model, key)
          spec = COUNTERS[key.to_s]
          raise "Unknown Ripple counter: #{key}" unless spec
          existing = model.definitions[spec[:defn]]
          if live?(existing) && existing.entities.size > 0
            Geometry.soften_definition_edges!(existing) if Geometry.respond_to?(:soften_definition_edges!)
            return existing
          end
          path = MeshImport.model_path!(spec[:skp])
          root = model.definitions.load(path)
          raise "Could not load #{spec[:skp]}" unless root && root.valid?
          defn = live?(existing) ? existing : model.definitions.add(spec[:defn])
          defn.entities.clear! if defn.entities.size > 0
          inst = defn.entities.add_instance(root, Geom::Transformation.new)
          inst.explode if inst
          strip_floor!(defn.entities)
          sit_definition!(defn)
          Geometry.soften_definition_edges!(defn) if Geometry.respond_to?(:soften_definition_edges!)
          defn
        end

        # The supplied files include an ISOframe floorspace. Remove that slab
        # only. The case or tube mesh is not scaled or rotated.
        def strip_floor!(entities, depth = 0)
          return if entities.nil? || depth > 6
          entities.to_a.each do |ent|
            next unless ent && ent.valid?
            if floor_piece?(ent)
              ent.erase!
            elsif ent.is_a?(Sketchup::Group)
              strip_floor!(ent.entities, depth + 1)
            end
          end
        end

        def floor_piece?(ent)
          return false unless ent && ent.valid?
          return true if defined?(Floorspace) && Floorspace.respond_to?(:floorspace_group?) && Floorspace.floorspace_group?(ent)
          label = ent.respond_to?(:name) ? ent.name.to_s : ''
          if ent.respond_to?(:definition) && ent.definition
            label = "#{label} #{ent.definition.name}"
          end
          type = Attributes.get(ent, Constants::KEY_TYPE).to_s
          type == Constants::TYPE_FLOORSPACE || !label.match(/floorspace/i).nil?
        rescue StandardError
          false
        end

        # Feet on Z = 0, centred on XY. Translation only.
        def sit_definition!(defn)
          bb = defn.bounds
          return if bb.nil? || (bb.respond_to?(:empty?) && bb.empty?)
          shift = Geom::Transformation.translation(
            Geom::Vector3d.new(
              -((bb.min.x + bb.max.x) / 2.0),
              -((bb.min.y + bb.max.y) / 2.0),
              -bb.min.z
            )
          )
          ents = defn.entities.to_a
          defn.entities.transform_entities(shift, ents) unless ents.empty?
        rescue StandardError
          nil
        end

        def sit_counter_instance!(defn, inst)
          return unless inst
          bb = defn.bounds
          return if bb.nil? || (bb.respond_to?(:empty?) && bb.empty?)
          shift = Geom::Transformation.translation(
            Geom::Vector3d.new(
              -((bb.min.x + bb.max.x) / 2.0),
              -((bb.min.y + bb.max.y) / 2.0),
              -bb.min.z
            )
          )
          inst.transformation = shift * inst.transformation
        rescue StandardError
          nil
        end

        def transport?(ent)
          return false unless ent && ent.valid?
          COUNTERS.key?(Attributes.get(ent, KEY_KIND).to_s) &&
            Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID
        rescue StandardError
          false
        end

        def sheet_or_panel?(ent)
          return false unless ent && ent.valid?
          kind = Attributes.get(ent, KEY_KIND).to_s
          Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID && (kind == PANEL || kind == LINK)
        rescue StandardError
          false
        end

        def run_artwork!
          return false unless License.require_active!
          model = Sketchup.active_model
          selected = model.selection.grep(Sketchup::ComponentInstance)
          piece = selected.find { |ent| transport?(ent) }
          if piece
            path = UI.openpanel('Choose counter artwork image', '', IMAGE_FILTER)
            return false if path.nil? || path.to_s.strip.empty?
            return apply_wrap!(piece, path)
          end
          doubles = double_wallpaper_members(selected)
          if doubles.any?
            path = UI.openpanel('Choose Ripple artwork image', '', IMAGE_FILTER)
            return false if path.nil? || path.to_s.strip.empty?
            return Artwork.apply_ripple_artwork!(doubles, path, :front)
          end
          members = wallpaper_members(selected)
          if members.empty?
            UI.messagebox('Select a Ripple panel, FlexiLink, Case to Counter, or Tube to Counter, then Apply Artwork.')
            return false
          end
          path = UI.openpanel('Choose Ripple artwork image', '', IMAGE_FILTER)
          return false if path.nil? || path.to_s.strip.empty?
          ok = Artwork.apply_ripple_artwork!(members, path, :front)
          finish_joined_run!(members) if ok
          ok
        rescue StandardError => e
          UI.messagebox("Ripple artwork failed:\n#{e.message}")
          false
        end

        # One finish for every panel in a joined Ripple run: the module
        # graphic material, the front face toward the viewer, and the same
        # softened edges. Artwork already on a face is left in place.
        def finish_joined_run!(members)
          Array(members).each do |ent|
            finish_run_graphic!(ent) if sheet_or_panel?(ent)
          end
        rescue StandardError
          nil
        end

        def finish_run_graphic!(inst)
          return unless inst && inst.valid? && inst.definition
          if link_instance?(inst)
            finish_link_graphic!(inst)
          elsif panel_instance?(inst)
            # The rigid module graphic stays as painted. The edges are
            # softened again so the run matches after artwork.
            Geometry.soften_placed!(inst.definition) if Geometry.respond_to?(:soften_placed!)
            finish_wave_graphics!(inst.definition)
          end
        rescue StandardError
          nil
        end

        def finish_link_graphic!(link)
          defn = link.definition
          return unless defn
          # The FlexiLink graphic is the module front graphic. Leave that
          # finish as the module left it. Artwork already pinned stays.
          art = Attributes.get(link, KEY_ART).to_s
          painted = !art.empty? && File.file?(art)
          clear_link_group_material!(defn) unless painted
        rescue StandardError
          nil
        end

        def clear_link_group_material!(defn)
          return unless defn
          defn.entities.each do |group|
            next unless group && group.valid?
            next unless group.respond_to?(:name) && group.name.to_s == Geometry::GROUP_GRAPHIC
            group.material = nil if group.respond_to?(:material=)
          end
        rescue StandardError
          nil
        end

        def finish_link_hint!(defn)
          return unless defn
          defn.entities.each do |group|
            next unless group && group.valid?
            next unless group.respond_to?(:name) && group.name.to_s == Geometry::GROUP_GRAPHIC
            finish_wave_graphic_group!(group) if group.respond_to?(:entities)
          end
        rescue StandardError
          nil
        end

        def run_artwork_rear!
          return false unless License.require_active!
          model = Sketchup.active_model
          selected = model.selection.grep(Sketchup::ComponentInstance)
          members = double_wallpaper_members(selected)
          if members.empty?
            UI.messagebox('Select a double-sided Ripple module, then Rear artwork.')
            return false
          end
          path = UI.openpanel('Choose Ripple rear artwork image', '', IMAGE_FILTER)
          return false if path.nil? || path.to_s.strip.empty?
          Artwork.apply_ripple_artwork!(members, path, :rear)
        rescue StandardError => e
          UI.messagebox("Ripple rear artwork failed:\n#{e.message}")
          false
        end

        def artwork_assembly(seed)
          members = linked_run(seed, nil)
          members = [seed] if members.nil? || members.empty?
          ordered = members.select { |ent| sheet_or_panel?(ent) }
          order_wallpaper(ordered)
        end

        # Every selected module and flex sheet, plus the run joined to them.
        # Left to right, so one picture is split into strips that meet.
        def wallpaper_members(selected)
          pool = {}
          Array(selected).each do |ent|
            next unless sheet_or_panel?(ent)
            pool[ent.object_id] = ent
            artwork_assembly(ent).each do |member|
              pool[member.object_id] = member if sheet_or_panel?(member)
            end
          end
          order_wallpaper(pool.values)
        end

        def order_wallpaper(members)
          list = Array(members).select { |ent| sheet_or_panel?(ent) }
          return list if list.size < 2
          axis = list.first.transformation.xaxis
          list.sort_by { |ent| run_axis_key(ent.transformation.origin, axis) }
        end

        # Live Ripple artwork uses the Wave continuous UV method: one full
        # picture, 0..1 pins, no crop and no grey slice material.
        def apply_continuous!(members, image_path)
          ok = Artwork.apply_ripple_artwork!(members, image_path, :front)
          finish_joined_run!(members) if ok
          ok
        end

        def ripple_slice_material!(model, ent, index, count, source, image_path, height_mm, side = nil)
          name = side.to_s == 'rear' ? "#{ART_PREFIX} rear #{ent.entityID} #{index}" : "#{ART_PREFIX} #{ent.entityID} #{index}"
          mat = model.materials[name] || model.materials.add(name)
          # White first. A grey material colour tints the picture and washes it out.
          begin
            mat.color = Sketchup::Color.new(255, 255, 255) if mat.respond_to?(:color=)
          rescue StandardError
            nil
          end
          rep = source.is_a?(Hash) ? source[:rep] : nil
          loaded = false
          if rep && Artwork.respond_to?(:crop_rep_for_bay)
            cropped = Artwork.crop_rep_for_bay(rep, index, count)
            if cropped
              begin
                mat.texture = cropped
                loaded = !mat.texture.nil?
              rescue StandardError
                loaded = false
              end
            end
          end
          unless loaded
            path = source.is_a?(Hash) ? source[:path] : image_path
            mat.texture = path if path && File.file?(path.to_s)
            loaded = mat.texture
          end
          raise "SketchUp could not load that image:\n#{image_path}" unless loaded
          Artwork.set_texture_size!(mat, WIDTH_MM, height_mm) if Artwork.respond_to?(:set_texture_size!)
          keep_artwork_colour!(mat)
          mat
        end

        # Keep the JPEG in full colour. Do not tint it with the plain sheet colour.
        def keep_artwork_colour!(mat)
          return unless mat
          begin
            mat.color = Sketchup::Color.new(255, 255, 255) if mat.respond_to?(:color=)
          rescue StandardError
            nil
          end
          begin
            if mat.respond_to?(:colorize_type=) && defined?(Sketchup::Material) &&
               Sketchup::Material.const_defined?(:COLORIZE_SHIFT)
              mat.colorize_type = Sketchup::Material::COLORIZE_SHIFT
            end
          rescue StandardError
            nil
          end
          begin
            mat.colorize_deltas = [0.0, 0.0, 0.0] if mat.respond_to?(:colorize_deltas=)
          rescue StandardError
            nil
          end
        end

        # One strip of the picture on the outward face of this module or flex sheet.
        def paint_wallpaper!(inst, mat, height_mm)
          return 0 unless inst && inst.valid? && mat
          if Attributes.get(inst, KEY_KIND).to_s == LINK
            paint_flex_wallpaper!(inst, mat, height_mm)
          else
            paint_module_wallpaper!(inst, mat, height_mm)
          end
        end

        def paint_module_wallpaper!(inst, mat, height_mm)
          picked = module_outward_records(inst.definition)
          return 0 if picked.empty?
          xs = picked.flat_map { |rec| world_points(rec[:face], rec[:tr]).map(&:x) }
          x0 = xs.min
          x1 = xs.max
          span = x1 - x0
          span = WIDTH_MM.mm if span < 1.mm
          u_of = lambda { |point| (point.x - x0) / span }
          paint_records!(picked, mat, height_mm, u_of, Geom::Vector3d.new(0, -1, 0))
        end

        def paint_module_rear_wallpaper!(inst, mat, height_mm)
          picked = module_rear_records(inst.definition)
          return 0 if picked.empty?
          xs = picked.flat_map { |rec| world_points(rec[:face], rec[:tr]).map(&:x) }
          x0 = xs.min
          x1 = xs.max
          span = x1 - x0
          span = WIDTH_MM.mm if span < 1.mm
          u_of = lambda { |point| (point.x - x0) / span }
          paint_records!(picked, mat, height_mm, u_of, Geom::Vector3d.new(0, 1, 0))
        end

        def apply_double_continuous!(members, image_path, side)
          Artwork.apply_ripple_artwork!(members, image_path, side)
        end

        def paint_flex_wallpaper!(inst, mat, height_mm)
          angle = Attributes.get(inst, Constants::KEY_FLEX, 0).to_f
          path = link_sheet_plan(angle)
          grouped = []
          every = []
          walk_faces(inst.definition.entities, Geom::Transformation.new, 0) do |face, tr, group, inherited|
            rec = vertical_record(face, tr, inherited, 0.45)
            next unless rec
            every << rec
            grouped << rec if group == GRAPHIC_GROUP
          end
          records = grouped.empty? ? every : grouped
          return 0 if records.empty?
          toward = records.select { |rec| outward_sheet_face?(rec[:normal], rec[:center], path) }
          if toward.empty?
            nearest = records.map { |rec| path_distance(rec[:center], path) }.min
            toward = records.select { |rec| path_distance(rec[:center], path) <= nearest + 1.2.mm }
          end
          return 0 if toward.empty?
          u_of = lambda { |point| path_parameter(point, path) }
          viewer = lambda { |point| sheet_viewer(point, path) }
          paint_records!(toward, mat, height_mm, u_of, viewer)
        end

        # Vertical faces that are not the frame metal. White, the old grey, and
        # a face with no colour all qualify. The 220 grey is not required.
        def module_outward_records(defn)
          records = module_vertical_records(defn)
          return [] if records.empty?
          plane = GRAPHIC_FRONT_FACE_MM.mm
          near = []
          [25.mm, 60.mm, 120.mm].each do |band|
            near = records.select { |rec| (rec[:center].y - plane).abs <= band }
            break unless near.empty?
          end
          near = records if near.empty?
          outward_layer(near)
        end

        # Back graphic of the double-sided module. Those faces sit further
        # back than the front sheet, on the nested group in the exported file.
        def module_rear_records(defn)
          records = module_vertical_records(defn)
          return [] if records.empty?
          back_y = records.map { |rec| rec[:center].y }.max
          near = records.select { |rec| (rec[:center].y - back_y).abs <= 25.mm }
          outward = near.select { |rec| rec[:normal].y > 0.2 }
          outward.empty? ? near : outward
        end

        def module_vertical_records(defn)
          records = []
          return records unless defn
          walk_faces(defn.entities, Geom::Transformation.new, 0) do |face, tr, _group, inherited|
            rec = vertical_record(face, tr, inherited, 0.55)
            records << rec if rec
          end
          records
        end

        def vertical_record(face, tr, inherited, max_nz)
          return nil if frame_rgb?(face_rgb(face, inherited))
          normal = transformed_normal(face, tr)
          return nil unless normal
          return nil if normal.z.abs >= max_nz
          center = transformed_center(face, tr)
          return nil unless center
          { face: face, tr: tr, normal: normal, center: center }
        end

        def outward_layer(records)
          return [] if records.nil? || records.empty?
          viewer = records.select { |rec| rec[:normal].y < -0.2 }
          return viewer unless viewer.empty?
          front_y = records.map { |rec| rec[:center].y }.min
          records.select { |rec| rec[:center].y <= front_y + 4.mm }
        end

        # The viewer side of the flex sheet. Thickness grows along this
        # direction, and that side's front normal points the same way.
        def thickness_dir(point, path)
          return Geom::Vector3d.new(0, 1, 0) if point.nil? || path.nil? || path.size < 2
          best = 1e9
          dir = Geom::Vector3d.new(0, 1, 0)
          path.each_cons(2) do |a, b|
            abx = b.x - a.x
            aby = b.y - a.y
            len2 = abx * abx + aby * aby
            next if len2 < 1e-18
            t = ((point.x - a.x) * abx + (point.y - a.y) * aby) / len2
            t = 0.0 if t < 0.0
            t = 1.0 if t > 1.0
            dx = point.x - (a.x + abx * t)
            dy = point.y - (a.y + aby * t)
            dist = dx * dx + dy * dy
            next if dist >= best
            best = dist
            dir = Geom::Vector3d.new(-aby, abx, 0)
          end
          dir
        end

        def outward_sheet_face?(normal, point, path)
          vec_dot(normal, thickness_dir(point, path)) > 0.25
        end

        # Opposite the sheet thickness. Straight +X run: the viewer is -Y.
        def sheet_viewer(point, path)
          _dist, along, = nearest_on_path(point, path)
          covered = 0.0
          path.each_cons(2) do |a, b|
            abx = b.x - a.x
            aby = b.y - a.y
            len = Math.sqrt(abx * abx + aby * aby)
            if covered + len >= along - 1e-9 || b.equal?(path.last)
              return Geom::Vector3d.new(aby, -abx, 0) if len > 1e-9
            end
            covered += len
          end
          Geom::Vector3d.new(0, -1, 0)
        end

        def paint_records!(records, mat, height_mm, u_of, viewer)
          tw, th = texture_span(mat, WIDTH_MM, height_mm)
          z_span = height_mm.to_f.mm
          z_span = 1.0.mm if z_span < 1e-6
          v_of = lambda { |point| point.z / z_span }
          count = 0
          records.each do |rec|
            dir = viewer.respond_to?(:call) ? viewer.call(rec[:center]) : viewer
            front = vec_dot(rec[:normal], dir) >= 0
            face = rec[:face]
            # A plain colour on the other side makes SketchUp drop the texture
            # and fall back to a quarter-turn fit. Both sides carry the picture.
            face.material = mat
            face.back_material = mat
            map_face_uv!(face, mat, front, rec[:tr], u_of, v_of, tw, th)
            count += 1
          end
          count
        end

        # across: 0 at the left of the bay, 1 at the right.
        # up: 0 at the bottom, 1 at the top.
        # The picture keeps its own orientation and is stretched to the bay.
        # It is not turned 90 degrees. The flex sheet is seen on the back of
        # its face, which mirrors left to right, so that side flips across.
        def picture_uv(across, up, front)
          a = unit_clamp(across)
          z = unit_clamp(up)
          u = front ? a : 1.0 - a
          [u, z]
        end

        # The flex rebuild replaces the sheet and wipes its material.
        # The picture path and UV slice stay on the module attributes, and
        # the continuous picture is drawn again after that rebuild.
        def remember_link_art!(link)
          return unless link && link.valid?
          path = Attributes.get(link, KEY_ART).to_s
          if path.empty? || !File.file?(path)
            artwork_assembly(link).each do |member|
              next unless member && member.valid?
              candidate = Attributes.get(member, KEY_ART).to_s
              next if candidate.empty? || !File.file?(candidate)
              path = candidate
              break
            end
          end
          return if path.empty?
          Attributes.set(link, KEY_ART, path)
          Attributes.set(link, Constants::KEY_ARTWORK_PATH, path)
          # Keep this link's own slice. Do not copy another panel's slice.
          store_link_art_slice!(link)
          lo = Attributes.get(link, 'artwork_u0', nil)
          hi = Attributes.get(link, 'artwork_u1', nil)
          if lo.nil? || hi.nil? || hi.to_f <= lo.to_f
            index, count = art_strip(link)
            Attributes.set(link, 'artwork_u0', index.to_f / count.to_f)
            Attributes.set(link, 'artwork_u1', (index + 1).to_f / count.to_f)
          end
        rescue StandardError
          nil
        end

        # The flex rebuild replaces GraphicHint and wipes the material.
        # The picture path and UV slice stay on the module attribute dictionary.
        def store_link_art_slice!(link)
          return unless link && link.valid?
          path = Attributes.get(link, KEY_ART).to_s
          path = Attributes.get(link, Constants::KEY_ARTWORK_PATH).to_s if path.empty?
          unless path.empty?
            Attributes.set(link, KEY_ART, path)
            Attributes.set(link, Constants::KEY_ARTWORK_PATH, path)
          end
          %w[artwork_u0 artwork_u1 artwork_v0 artwork_v1 artwork_panel_h_mm ripple_art_side artwork_mat_name].each do |key|
            value = Attributes.get(link, key, nil)
            next if value.nil?
            Attributes.set(link, key, value)
          end
        rescue StandardError
          nil
        end

        def restore_link_art!(link)
          return unless link && link.valid?
          remember_link_art!(link)
          path = Attributes.get(link, KEY_ART).to_s
          path = Attributes.get(link, Constants::KEY_ARTWORK_PATH).to_s if path.empty?
          if path.empty? || !File.file?(path)
            finish_run_graphic!(link)
            return
          end
          painted = 0
          lo = Attributes.get(link, 'artwork_u0', nil)
          hi = Attributes.get(link, 'artwork_u1', nil)
          if defined?(Artwork) && Artwork.respond_to?(:ripple_kit_draw!) && Artwork.respond_to?(:uv_material)
            if lo.nil? || hi.nil? || hi.to_f <= lo.to_f
              index, count = art_strip(link)
              lo = index.to_f / count.to_f
              hi = (index + 1).to_f / count.to_f
              Attributes.set(link, 'artwork_u0', lo)
              Attributes.set(link, 'artwork_u1', hi)
            end
            if !lo.nil? && !hi.nil? && hi.to_f > lo.to_f
              side = Attributes.get(link, 'ripple_art_side', 'front').to_s
              side = 'front' if side.empty?
              mat = Artwork.uv_material(link.model, path)
              # Rebuild the stored picture across the flexed panel.
              painted = Artwork.ripple_kit_draw!(link, mat, lo.to_f, hi.to_f, path, side).to_i
            end
          end
          # One picture across the flexed strip. Do not stamp the image on each face.
          angle = Attributes.get(link, Constants::KEY_FLEX, 0).to_f
          finish_flex_hint!(link.definition) if angle.abs > 0.01 && link.definition
          finish_run_graphic!(link)
          ArtworkRotate.reapply_reflect!(link) if defined?(ArtworkRotate) && ArtworkRotate.respond_to?(:reapply_reflect!)
          painted
        rescue StandardError => e
          puts "[ISOframe][Ripple] artwork after flex failed: #{e.message}"
          finish_run_graphic!(link)
          nil
        end

        def art_strip(link)
          index = nil
          count = nil
          begin
            members = artwork_assembly(link)
            if members && members.size > 1 && members.include?(link)
              index = members.index(link)
              count = members.size
            end
          rescue StandardError
            index = nil
          end
          if index.nil?
            index = Attributes.get(link, KEY_ART_INDEX, '0').to_i
            count = Attributes.get(link, KEY_ART_COUNT, '1').to_i
          end
          clamp_art_strip(index, count)
        end

        def clamp_art_strip(index, count)
          count = 1 if count.nil? || count.to_i < 1
          count = count.to_i
          index = index.to_i
          index = 0 if index < 0
          index = count - 1 if index >= count
          [index, count]
        end

        def map_face_uv!(face, mat, front, tr, u_of, v_of, tw, th)
          return unless face.respond_to?(:position_material)
          verts = face.respond_to?(:outer_loop) && face.outer_loop ? face.outer_loop.vertices.map(&:position) : []
          verts = face.vertices.map(&:position) if verts.size < 3 && face.respond_to?(:vertices)
          return if verts.size < 3
          samples = []
          verts.each do |point|
            world = point.respond_to?(:transform) ? point.transform(tr) : point
            across = u_of.call(world).to_f
            up = v_of.call(world).to_f
            u, v = picture_uv(across, up, front)
            samples << { local: point, u: u, v: v, across: across, up: up }
          end
          bl = samples.min_by { |sample| sample[:across] + sample[:up] }
          br = samples.max_by { |sample| sample[:across] - sample[:up] }
          tl = samples.max_by { |sample| sample[:up] - sample[:across] }
          picked = [bl, br, tl].uniq { |sample| sample[:local] }
          return if picked.size < 3
          return if tri_area(bl[:local], br[:local], tl[:local]) < 1e-8
          # 0..1 pins, the same form the Wave kit uses. Texture-size UVs are rejected.
          uv_of = lambda do |sample|
            Geom::Point3d.new(sample[:u], sample[:v], 0)
          end
          softened = harden_edges(face)
          begin
            face.position_material(
              mat,
              [bl[:local], uv_of.call(bl), br[:local], uv_of.call(br), tl[:local], uv_of.call(tl)],
              front
            )
          ensure
            restore_edges(softened)
          end
        rescue StandardError
          nil
        end

        def harden_edges(face)
          return [] unless face && face.respond_to?(:edges)
          face.edges.map do |edge|
            next unless edge && edge.valid?
            state = [edge, edge.soft?, edge.smooth?]
            edge.soft = false
            edge.smooth = false
            state
          end.compact
        rescue StandardError
          []
        end

        def restore_edges(states)
          Array(states).each do |edge, soft, smooth|
            next unless edge && edge.valid?
            edge.soft = soft
            edge.smooth = smooth
          end
        rescue StandardError
          nil
        end

        def texture_span(mat, width_mm, height_mm)
          tex = mat.respond_to?(:texture) ? mat.texture : nil
          if tex && tex.respond_to?(:width) && tex.width.to_f > 1e-6
            high = tex.respond_to?(:height) ? tex.height.to_f : height_mm.to_f.mm
            [tex.width.to_f, high]
          else
            [width_mm.to_f.mm, height_mm.to_f.mm]
          end
        rescue StandardError
          [width_mm.to_f.mm, height_mm.to_f.mm]
        end

        def unit_clamp(value)
          number = value.to_f
          return 0.0 if number < 0.0
          return 1.0 if number > 1.0
          number
        end

        def tri_area(a, b, c)
          abx = b.x - a.x
          aby = b.y - a.y
          abz = b.z - a.z
          acx = c.x - a.x
          acy = c.y - a.y
          acz = c.z - a.z
          cx = aby * acz - abz * acy
          cy = abz * acx - abx * acz
          cz = abx * acy - aby * acx
          Math.sqrt(cx * cx + cy * cy + cz * cz) * 0.5
        end

        def vec_dot(a, b)
          return 0.0 unless a && b
          a.x * b.x + a.y * b.y + a.z * b.z
        end

        def transformed_normal(face, tr)
          normal = face.normal
          normal = normal.transform(tr) if tr && normal.respond_to?(:transform)
          normal
        rescue StandardError
          face.normal
        end

        def world_points(face, tr)
          points = face.vertices.map(&:position)
          points.map { |point| tr && point.respond_to?(:transform) ? point.transform(tr) : point }
        rescue StandardError
          []
        end

        def transformed_center(face, tr)
          points = world_points(face, tr)
          return nil if points.empty?
          count = points.size.to_f
          Geom::Point3d.new(
            points.sum { |point| point.x } / count,
            points.sum { |point| point.y } / count,
            points.sum { |point| point.z } / count
          )
        rescue StandardError
          nil
        end

        def walk_faces(entities, tr, depth, group_name = nil, inherited = nil, &block)
          return if entities.nil? || depth > 8
          entities.each do |ent|
            next unless ent && (ent.respond_to?(:valid?) ? ent.valid? : true)
            if ent.is_a?(Sketchup::Face)
              next if ent.respond_to?(:hidden?) && ent.hidden?
              yield ent, tr, group_name, inherited
            elsif ent.is_a?(Sketchup::Group)
              inner = ent.name.to_s == GRAPHIC_GROUP ? GRAPHIC_GROUP : group_name
              walk_faces(ent.entities, child_transform(tr, ent), depth + 1, inner, inherited_material(ent, inherited), &block)
            elsif ent.is_a?(Sketchup::ComponentInstance) && ent.definition
              walk_faces(ent.definition.entities, child_transform(tr, ent), depth + 1, group_name, inherited_material(ent, inherited), &block)
            end
          end
        end

        def inherited_material(ent, inherited)
          return inherited unless ent.respond_to?(:material)
          mat = ent.material
          mat || inherited
        rescue StandardError
          inherited
        end

        def child_transform(parent, ent)
          extra = ent.respond_to?(:transformation) ? ent.transformation : Geom::Transformation.new
          parent * extra
        rescue StandardError
          parent
        end

        def face_rgb(face, inherited = nil)
          rgb_of(face.material) || rgb_of(face.back_material) || rgb_of(inherited)
        rescue StandardError
          nil
        end

        # True for white, the old file grey, or no colour at all.
        # False only for the frame metal. Artwork does not require 220, 220, 210.
        def graphic_colour?(rgb)
          !frame_rgb?(rgb)
        end

        def frame_rgb?(rgb)
          return false unless rgb && rgb.size >= 3
          frame = colour_distance(rgb, SRC_FRAME_RGB)
          white = colour_distance(rgb, PLAIN_GRAPHIC_RGB)
          grey = colour_distance(rgb, SRC_GRAPHIC_RGB)
          frame <= white && frame <= grey
        end

        def whiten_graphic!(defn)
          return unless defn
          mat = support_material(defn.model, 'ISOframe Ripple Module Graphic', sheet_rgb)
          return unless mat
          plane = GRAPHIC_FRONT_FACE_MM.mm
          records = module_vertical_records(defn)
          near = records.select { |rec| (rec[:center].y - plane).abs <= 25.mm }
          near = records.select { |rec| (rec[:center].y - plane).abs <= 60.mm } if near.empty?
          near.each do |rec|
            rec[:face].material = mat
            rec[:face].back_material = mat
          end
        rescue StandardError
          nil
        end

        def whiten_double_graphic!(defn)
          whiten_graphic!(defn)
          return unless defn
          mat = support_material(defn.model, 'ISOframe Ripple Module Graphic', sheet_rgb)
          return unless mat
          module_rear_records(defn).each do |rec|
            rec[:face].material = mat
            rec[:face].back_material = mat
          end
        rescue StandardError
          nil
        end

        def graphic_faces(defn)
          return [] unless defn
          named = []
          front = []
          collect_graphic_faces(defn.entities, nil, named, front, 0)
          named.empty? ? front : named
        end

        def collect_graphic_faces(entities, group_name, named, front, depth)
          return if entities.nil? || depth > 8
          entities.each do |ent|
            next unless ent && ent.valid?
            if ent.is_a?(Sketchup::Face)
              next if ent.respond_to?(:hidden?) && ent.hidden?
              if group_name == GRAPHIC_GROUP
                named << ent
              elsif front_graphic_face?(ent)
                front << ent
              end
            elsif ent.is_a?(Sketchup::Group)
              inner_name = ent.name.to_s == GRAPHIC_GROUP ? GRAPHIC_GROUP : group_name
              collect_graphic_faces(ent.entities, inner_name, named, front, depth + 1)
            elsif ent.is_a?(Sketchup::ComponentInstance) && ent.definition
              collect_graphic_faces(ent.definition.entities, group_name, named, front, depth + 1)
            end
          end
        end

        def front_graphic_face?(face)
          normal = face.normal
          return false if normal.z.abs >= 0.45
          return false unless normal.y > 0.45
          area = face.respond_to?(:area) ? face.area.to_f : 0.0
          area >= 4.0
        rescue StandardError
          false
        end

        def apply_wrap!(piece, image_path)
          model = piece.model
          model.start_operation('Ripple Counter Artwork', true)
          begin
            unique_instance!(piece)
            unique_nested!(piece.definition)
            painted = if defined?(Artwork) && Artwork.respond_to?(:apply_ripple_wrap!)
                        Artwork.apply_ripple_wrap!(piece, image_path)
                      else
                        0
                      end
            raise 'No Graphic wrap group on that counter. The case and hardware stay plain.' if painted.to_i <= 0
            Attributes.set(piece, KEY_ART, image_path.to_s)
            model.commit_operation
            Sketchup.status_text = "Ripple artwork on the Graphic wrap only (#{painted} faces)."
            true
          rescue StandardError => e
            model.abort_operation
            UI.messagebox("Ripple counter artwork failed:\n#{e.message}")
            false
          end
        end

        # Faces that belong to the Graphic wrap group, and nothing else.
        def wrap_faces(defn)
          faces = []
          collect_wrap_faces(defn.entities, false, faces, 0) if defn
          faces
        end

        def collect_wrap_faces(entities, inside, faces, depth)
          return if entities.nil? || depth > 8
          entities.each do |ent|
            next unless ent && ent.valid?
            if ent.is_a?(Sketchup::Face)
              faces << ent if inside
            elsif ent.is_a?(Sketchup::Group)
              now = inside || wrap_group_name?(ent.name)
              collect_wrap_faces(ent.entities, now, faces, depth + 1)
            elsif ent.is_a?(Sketchup::ComponentInstance) && ent.definition
              now = inside || wrap_group_name?(ent.name) || wrap_group_name?(ent.definition.name)
              collect_wrap_faces(ent.definition.entities, now, faces, depth + 1)
            end
          end
        end

        def wrap_group_name?(name)
          name.to_s.strip.casecmp(WRAP_GROUP).zero?
        end

        def run_clear_artwork!
          return false unless License.require_active!
          model = Sketchup.active_model
          members = model.selection.grep(Sketchup::ComponentInstance).select { |ent| ripple_clearable?(ent) }
          if members.empty?
            UI.messagebox('Select the Ripple modules with artwork, then Clear Artwork.')
            return false
          end
          model.start_operation('Clear Artwork', true)
          begin
            members.each { |ent| clear_art!(ent) }
            model.commit_operation
            Sketchup.status_text = "Clear Artwork: plain colour restored on #{members.size} #{members.size == 1 ? 'panel' : 'panels'}"
            true
          rescue StandardError => e
            model.abort_operation
            UI.messagebox("Clear Artwork failed:\n#{e.message}")
            false
          end
        end

        def ripple_clearable?(ent)
          return false unless ent && ent.valid?
          return true if sheet_or_panel?(ent) || double_instance?(ent) || transport?(ent)
          return false unless Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID
          collect_faces(ent.definition).any? { |face| ripple_art_material?(face.material) || ripple_art_material?(face.back_material) }
        rescue StandardError
          false
        end

        def clear_art!(inst)
          unique_instance!(inst)
          plain = support_material(inst.model, 'ISOframe Ripple Module Graphic', sheet_rgb)
          collect_faces(inst.definition).each do |face|
            next unless ripple_art_material?(face.material) || ripple_art_material?(face.back_material)
            face.material = plain if plain
            face.back_material = plain if plain
          end
          Attributes.set(inst, KEY_ART, '')
        end

        def ripple_art_material?(mat)
          return false unless mat && mat.respond_to?(:name)
          name = mat.name.to_s
          name.start_with?(ART_PREFIX) || name.start_with?(WRAP_PREFIX) ||
            name.start_with?('ISOframe Artwork') || name.start_with?('ISOframe Table Artwork')
        end

        def collect_faces(defn, out = [], seen = {}, depth = 0)
          return out unless defn && depth <= 8
          return out if seen[defn.object_id]
          seen[defn.object_id] = true
          ents = defn.respond_to?(:entities) ? defn.entities : nil
          return out unless ents
          ents.each do |ent|
            next unless ent && ent.valid?
            if ent.is_a?(Sketchup::Face)
              out << ent
            elsif ent.is_a?(Sketchup::Group)
              collect_faces(ent, out, seen, depth + 1) if ent.respond_to?(:entities)
              ent.entities.grep(Sketchup::Face).each { |face| out << face }
            elsif ent.is_a?(Sketchup::ComponentInstance) && ent.definition
              collect_faces(ent.definition, out, seen, depth + 1)
            end
          end
          out
        end

        # Each placed case or tube keeps its own definition, so artwork on
        # one counter is not copied onto the next one placed.
        def isolate_link_sheet!(link)
          return unless link && link.valid? && link.definition
          src = link.definition
          shared = src.respond_to?(:count_instances) && src.count_instances.to_i > 1
          already = link.get_attribute('ISOframe', 'ripple_link_own').to_s == '1'
          return link.definition if already && !shared
          copy = link.model.definitions.add("ISOframe Ripple Link own #{link.entityID} #{Time.now.to_f}")
          nested = copy.entities.add_instance(src, Geom::Transformation.new)
          nested.explode if nested
          link.definition = copy
          link.set_attribute('ISOframe', 'ripple_link_own', '1')
          finish_run_graphic!(link)
          copy
        rescue StandardError
          unique_instance!(link)
          nil
        end

        # Soften the FlexiLink edges the same way as a rigid module, without
        # painting over artwork that is already on the sheet.
        def soften_link_edges!(defn)
          return unless defn
          finish_wave_graphics!(defn)
        rescue StandardError
          nil
        end

        def isolate_counter!(inst)
          return unless inst && inst.valid? && inst.definition
          src = inst.definition
          model = inst.model
          copy = model.definitions.add("#{src.name} #{inst.entityID}")
          nested = copy.entities.add_instance(src, Geom::Transformation.new)
          nested.explode if nested
          inst.definition = copy
          unique_nested!(copy)
          copy
        rescue StandardError
          unique_instance!(inst)
          nil
        end

        def unique_instance!(inst)
          return unless inst && inst.respond_to?(:make_unique)
          count = inst.definition.respond_to?(:count_instances) ? inst.definition.count_instances.to_i : 1
          inst.make_unique if count > 1
        rescue StandardError
          nil
        end

        # A shared nested definition would put the same strip on every module.
        def unique_nested!(defn, seen = {})
          return unless defn && defn.respond_to?(:entities)
          return if seen[defn.object_id]
          seen[defn.object_id] = true
          defn.entities.to_a.each do |ent|
            next unless ent && ent.valid?
            next unless ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
            begin
              if ent.respond_to?(:make_unique) && ent.respond_to?(:definition)
                count = ent.definition.respond_to?(:count_instances) ? ent.definition.count_instances.to_i : 1
                ent.make_unique if count > 1
              end
            rescue StandardError
              nil
            end
            inner = ent.respond_to?(:definition) ? ent.definition : nil
            unique_nested!(inner, seen) if inner
          end
        rescue StandardError
          nil
        end

        class PlaceTool
          def initialize
          end

          def activate
            @ip = Sketchup::InputPoint.new
            Sketchup.status_text = place_status
          end

          def place_status
            height = Ripple.chosen_height
            label = height ? Ripple.height_label(height) : '2.0 m or 2.2 m'
            if Ripple.open_right_panel(Sketchup.active_model)
              "Ripple: click to add the next #{label} panel on the right. Esc cancels."
            else
              "Ripple: click the floor to place the first panel (#{label}). Esc cancels."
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

          def draw(view)
            return unless @ip && @ip.valid?
            view.draw_points([@ip.position], 8, 2, 'red')
          end

          def place_at(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            model.start_operation('Place Ripple', true)
            begin
              anchor = Ripple.open_right_panel(model)
              if anchor.nil?
                panels = Ripple.ripple_panels(model)
                anchor = panels.max_by { |panel| Ripple.pid_of(panel).to_i } unless panels.empty?
              end
              remembered = Ripple.remembered_height(model)
              if remembered
                height = remembered
                ask = false
              elsif anchor && anchor.valid?
                height = Ripple.accept_height(Attributes.get(anchor, Constants::KEY_HEIGHT)) || Ripple::AUTHORED_MM
                Ripple.remember_height!(height, model)
                ask = false
              else
                height = Ripple::AUTHORED_MM
                ask = true
              end
              defn = Ripple.panel_definition(model, height)
              raise 'Could not prepare the Ripple panel.' unless Ripple.live?(defn)
              if anchor && anchor.valid?
                tr = Ripple.follow_on_transform(anchor, height)
              else
                shift, = Ripple.fit_shift(defn, Geom::Transformation.new)
                origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
                world = Geom::Transformation.translation(Geom::Vector3d.new(origin.x, origin.y, origin.z))
                tr = world * shift
              end
              inst = model.active_entities.add_instance(defn, tr)
              inst.name = INSTANCE_PANEL
              Ripple.tag!(inst, PANEL, height, WIDTH_MM)
              Constraints.mark_floor_slide!(inst)
              Constraints.snap_floor_sitting_to_floor!(inst)
              model.selection.clear
              model.selection.add(inst)
              model.commit_operation
              schedule_height_ask(inst) if ask
              Sketchup.status_text = place_status
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Place Ripple failed:\n#{e.message}")
            end
          end

          def schedule_height_ask(inst)
            opener = proc { ask_height(inst) }
            if defined?(UI) && UI.respond_to?(:start_timer)
              UI.start_timer(0.0, false, &opener)
            else
              opener.call
            end
          rescue StandardError => e
            UI.messagebox("Ripple Height failed:\n#{e.message}") if defined?(UI)
          end

          # Cancel keeps the placed file and remembers it. A different answer
          # swaps this module onto that file. Later places do not ask again.
          def ask_height(inst)
            picked = Ripple.prompt_height(Ripple::AUTHORED_MM)
            if picked.nil?
              Ripple.remember_height!(Ripple::AUTHORED_MM, inst && inst.valid? ? inst.model : nil)
              return
            end
            Ripple.remember_height!(picked, inst && inst.valid? ? inst.model : nil)
            return if (picked - Ripple::AUTHORED_MM).abs < 1.0
            return unless inst && inst.valid?
            model = inst.model
            model.start_operation('Ripple Height', true)
            begin
              Ripple.apply_height!(inst, picked)
              model.commit_operation
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Ripple Height failed:\n#{e.message}")
            end
          end
        end

        class DoublePlaceTool
          def activate
            @ip = Sketchup::InputPoint.new
            Sketchup.status_text = place_status
          end

          def place_status
            if Ripple.open_right_double(Sketchup.active_model)
              'Ripple: click to add the next double-sided module on the right. Esc cancels.'
            else
              'Ripple: click the floor to place the first double-sided module. Esc cancels.'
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

          def draw(view)
            return unless @ip && @ip.valid?
            view.draw_points([@ip.position], 8, 2, 'red')
          end

          def place_at(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            model.start_operation('Place Ripple Double', true)
            begin
              anchor = Ripple.open_right_double(model)
              if anchor.nil?
                panels = Ripple.double_panels(model)
                anchor = panels.max_by { |panel| Ripple.pid_of(panel).to_i } unless panels.empty?
              end
              remembered = Ripple.remembered_height(model)
              if remembered
                height = remembered
                ask = false
              elsif anchor && anchor.valid?
                height = Ripple.accept_height(Attributes.get(anchor, Constants::KEY_HEIGHT)) || Ripple::AUTHORED_MM
                Ripple.remember_height!(height, model)
                ask = false
              else
                height = Ripple::AUTHORED_MM
                ask = true
              end
              defn = Ripple.double_definition(model, height)
              raise 'Could not prepare the double-sided Ripple module.' unless Ripple.live?(defn)
              if anchor && anchor.valid?
                tr = Ripple.follow_on_double(anchor)
              else
                shift, = Ripple.fit_shift(defn, Geom::Transformation.new)
                origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
                world = Geom::Transformation.translation(Geom::Vector3d.new(origin.x, origin.y, origin.z))
                tr = world * shift
              end
              inst = model.active_entities.add_instance(defn, tr)
              inst.name = Ripple::INSTANCE_DOUBLE
              Ripple.tag!(inst, Ripple::DOUBLE, height, Ripple::WIDTH_MM)
              Constraints.mark_floor_slide!(inst)
              Constraints.snap_floor_sitting_to_floor!(inst)
              model.selection.clear
              model.selection.add(inst)
              model.commit_operation
              schedule_height_ask(inst) if ask
              Sketchup.status_text = place_status
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Place Ripple double-sided failed:\n#{e.message}")
            end
          end

          def schedule_height_ask(inst)
            opener = proc { ask_height(inst) }
            if defined?(UI) && UI.respond_to?(:start_timer)
              UI.start_timer(0.0, false, &opener)
            else
              opener.call
            end
          rescue StandardError => e
            UI.messagebox("Ripple Height failed:\n#{e.message}") if defined?(UI)
          end

          # Same dialog as a single-sided module. Cancel keeps 2.2 m.
          # A different answer swaps this module onto the 2.0 m file.
          def ask_height(inst)
            picked = Ripple.prompt_height(Ripple::AUTHORED_MM)
            if picked.nil?
              Ripple.remember_height!(Ripple::AUTHORED_MM, inst && inst.valid? ? inst.model : nil)
              return
            end
            Ripple.remember_height!(picked, inst && inst.valid? ? inst.model : nil)
            return if (picked - Ripple::AUTHORED_MM).abs < 1.0
            return unless inst && inst.valid?
            model = inst.model
            model.start_operation('Ripple Height', true)
            begin
              Ripple.apply_double_height!(inst, picked)
              model.commit_operation
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Ripple Height failed:\n#{e.message}")
            end
          end
        end

        class CounterTool
          def initialize(key)
            @key = key.to_s
            @spec = Ripple::COUNTERS[@key]
          end

          def activate
            @ip = Sketchup::InputPoint.new
            Sketchup.status_text = "#{@spec[:label]}: click the floor to place. Esc cancels."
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

          def draw(view)
            return unless @ip && @ip.valid?
            view.draw_points([@ip.position], 8, 2, 'red')
          end

          def place_at(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            model.start_operation("Place #{@spec[:label]}", true)
            begin
              defn = Ripple.counter_definition(model, @key)
              origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
              inst = model.active_entities.add_instance(defn, Geom::Transformation.new(origin))
              Ripple.isolate_counter!(inst)
              inst.name = @spec[:label]
              Attributes.set_many(inst, {
                Constants::KEY_RANGE => Ripple::PRODUCT_ID,
                Ripple::KEY_KIND => @key,
                Constants::KEY_FLOOR_SLIDE => '1',
                Ripple::KEY_ART => ''
              })
              Constraints.ensure_freestanding_on_floor!(inst)
              model.selection.clear
              model.selection.add(inst)
              model.commit_operation
              Sketchup.status_text = "Placed #{@spec[:label]}. Apply Artwork wraps the sides. The top stays plain."
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Place #{@spec[:label]} failed:\n#{e.message}")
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
              Ripple.restore_link_art!(@link)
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
              Ripple.restore_link_art!(@link)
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
