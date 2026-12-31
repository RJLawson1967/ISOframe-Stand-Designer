# frozen_string_literal: true
# Procedural Lumen module (v0.1.127). Products::Lumen only — no Wave / Fabric code.
#
# Local frame of a module (same convention as Fabric):
#   X = along the wall, 0 .. width.  Local X=0 is the viewer-RIGHT tip once the
#       module is placed (RH yaw 180°, like Fabric); X=width is viewer-LEFT.
#   Y = depth, centred (-37 .. +37). +Y = "front" face.
#   Z = up. Z=0 is the floorspace top. Base supports 0..10, frame above them.
#
# Definitions are cached by (width, height, front, rear, feet) so Place / Frame Size
# are a definition swap, never a rebuild, and nothing scans faces.
#
# Joins: Straight = modules butt edge to edge (no post, no gap).
# Internal 90 = one 37 mm square post tucked in the elbow, B's inner face flush
# with A's end plane, graphics inside the corner. RH transforms only (no mirror).

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module Geometry
          module_function

          C = Products::Lumen::Constants
          SD = ::ISOframe::StandDesigner::Constants

          # ------------------------------------------------------------------
          # Sizes
          # ------------------------------------------------------------------
          def normalize_height_key(raw)
            k = raw.to_s
            C::HEIGHTS_MM.key?(k) ? k : C::DEFAULT_HEIGHT
          end

          def height_mm(height_key)
            C::HEIGHTS_MM[normalize_height_key(height_key)]
          end

          # Z (mm above floor top) of the top of the frame.
          def top_z_mm(height_key)
            C::FRAME_BOTTOM_Z_MM + height_mm(height_key)
          end

          # Nearest allowed width (800 / 900 / 1000 only).
          def snap_width_mm(raw_mm)
            w = raw_mm.to_f
            C::WIDTHS_MM.min_by { |c| (c - w).abs }
          end

          def wall_width_mm(inst)
            snap_width_mm(Attributes.get(inst, C::KEY_WIDTH_MM, C::DEFAULT_WIDTH_MM).to_f)
          end

          def wall_height_key(inst)
            normalize_height_key(Attributes.get(inst, SD::KEY_HEIGHT, C::DEFAULT_HEIGHT))
          end

          # nil / missing → default (both on). Stored as '1' / '0'.
          def flag_value(inst, key, default)
            raw = Attributes.get(inst, key, nil)
            return default if raw.nil? || raw.to_s.empty?
            s = raw.to_s.downcase
            s == '1' || s == 'true'
          end

          def front_graphic?(inst)
            flag_value(inst, C::KEY_FRONT_GRAPHIC, C::DEFAULT_FRONT_GRAPHIC)
          end

          def rear_graphic?(inst)
            flag_value(inst, C::KEY_REAR_GRAPHIC, C::DEFAULT_REAR_GRAPHIC)
          end

          def lumen_module?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            Attributes.get(ent, SD::KEY_TYPE).to_s == C::TYPE_MODULE
          end

          def lumen_join?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            Attributes.get(ent, SD::KEY_TYPE).to_s == C::TYPE_JOIN
          end

          # ------------------------------------------------------------------
          # Placement / frame math (same conventions as Fabric)
          # ------------------------------------------------------------------
          def placement_transform(origin)
            Geom::Transformation.new(
              Geom::Vector3d.new(-1, 0, 0),
              Geom::Vector3d.new(0, -1, 0),
              Geom::Vector3d.new(0, 0, 1),
              origin
            )
          end

          def world_point_on_wall(wall, x_mm)
            local = Geom::Point3d.new(x_mm.to_f.mm, 0, 0)
            local.transform(wall.transformation)
          end

          def viewer_right_tip_world(wall)
            world_point_on_wall(wall, 0.0)
          end

          def viewer_left_tip_world(wall)
            world_point_on_wall(wall, wall_width_mm(wall))
          end

          def tip_world_for_end(wall, end_sym)
            end_sym.to_sym == :left ? viewer_left_tip_world(wall) : viewer_right_tip_world(wall)
          end

          def nearest_end_at_point(wall, point)
            return :right unless wall && wall.valid? && point
            dl = viewer_left_tip_world(wall).distance(point)
            dr = viewer_right_tip_world(wall).distance(point)
            dl <= dr ? :left : :right
          rescue StandardError
            :right
          end

          def best_mating_ends(wall_a, wall_b)
            best = [:right, :right]
            best_d = 1.0e12
            %i[left right].each do |ea|
              pa = tip_world_for_end(wall_a, ea)
              %i[left right].each do |eb|
                d = pa.distance(tip_world_for_end(wall_b, eb))
                if d < best_d
                  best_d = d
                  best = [ea, eb]
                end
              end
            end
            best
          rescue StandardError
            [:right, :right]
          end

          # Keep viewer-LEFT fixed after a width change (widen/narrow on the right).
          def shift_for_widen_right!(wall, old_width_mm, new_width_mm)
            return unless wall && wall.valid?
            delta = new_width_mm.to_f - old_width_mm.to_f
            return if delta.abs < 0.5
            xaxis = wall.transformation.xaxis
            shift = Geom::Vector3d.new(-xaxis.x * delta.mm, -xaxis.y * delta.mm, 0.0)
            wall.transform!(Geom::Transformation.translation(shift))
            Constraints.snap_floor_sitting_to_floor!(wall)
          end

          def flat_unit(vec, fallback_x, fallback_y)
            len = Math.hypot(vec.x, vec.y)
            if len < 1.0e-9
              Geom::Vector3d.new(fallback_x, fallback_y, 0)
            else
              Geom::Vector3d.new(vec.x / len, vec.y / len, 0)
            end
          end

          # Point `mm` along unit plan vector `vec` from `pt` (Z kept).
          def offset(pt, vec, mm)
            Geom::Point3d.new(pt.x + vec.x * mm.mm, pt.y + vec.y * mm.mm, pt.z)
          end

          def right_handed_axes?(xaxis, yaxis, zaxis)
            cross = Geom::Vector3d.new(
              xaxis.y * yaxis.z - xaxis.z * yaxis.y,
              xaxis.z * yaxis.x - xaxis.x * yaxis.z,
              xaxis.x * yaxis.y - xaxis.y * yaxis.x
            )
            (cross.x * zaxis.x + cross.y * zaxis.y + cross.z * zaxis.z) > 0.0
          end

          # RH axes with local X along `along_vec`; local Y = Z × X. Never mirrors.
          def rh_wall_axes_along(along_vec)
            xb = flat_unit(along_vec, 0, -1)
            zb = Geom::Vector3d.new(0, 0, 1)
            yb = Geom::Vector3d.new(
              zb.y * xb.z - zb.z * xb.y,
              zb.z * xb.x - zb.x * xb.z,
              zb.x * xb.y - zb.y * xb.x
            )
            [xb, flat_unit(yb, -1, 0), zb]
          end

          # Same, then yaw 180° (flip X and Y together, still det +1) when the
          # front (+Y) faces away from target_dir.
          def rh_wall_axes_for_graphic(along_vec, target_dir = nil)
            xb, yb, zb = rh_wall_axes_along(along_vec)
            return [xb, yb, zb] unless target_dir
            if yb.x * target_dir.x + yb.y * target_dir.y < 0.0
              xb = Geom::Vector3d.new(-xb.x, -xb.y, 0)
              yb = Geom::Vector3d.new(-yb.x, -yb.y, 0)
            end
            [xb, yb, zb]
          end

          # Mating frame at wall A's tip (plan unit vectors, Point3d on floor top).
          def join_frame_at_end(wall_a, end_a)
            end_a = end_a.to_sym == :left ? :left : :right
            z = Floorspace.module_base_z(wall_a.model)
            raw = tip_world_for_end(wall_a, end_a)
            tip = Geom::Point3d.new(raw.x, raw.y, z)
            tr = wall_a.transformation
            xa = flat_unit(tr.xaxis, -1, 0)
            ya = flat_unit(tr.yaxis, 0, -1)
            if end_a == :right
              outward = Geom::Vector3d.new(-xa.x, -xa.y, 0)
              into_a = Geom::Vector3d.new(xa.x, xa.y, 0)
            else
              outward = Geom::Vector3d.new(xa.x, xa.y, 0)
              into_a = Geom::Vector3d.new(-xa.x, -xa.y, 0)
            end
            { tip: tip, z: z, xa: xa, ya: ya, outward: outward, into_a: into_a, end_a: end_a }
          end

          # ------------------------------------------------------------------
          # Join: pose the Dynamic wall (RH only), returns the connector centre
          # (Internal 90) or the shared tip (Straight); nil on failure.
          # ------------------------------------------------------------------
          def normalize_join_type(raw)
            case raw.to_s.strip.downcase.tr(' ', '_')
            when 'internal_90', '90', 'internal', 'internal90'
              C::JOIN_TYPE_INTERNAL_90
            else
              C::JOIN_TYPE_STRAIGHT
            end
          end

          # Straight: Dynamic continues A's line from A's tip, same front side,
          # tips touching (no post, no gap).
          def pose_straight!(static_wall, dynamic_wall, end_a)
            frame = join_frame_at_end(static_wall, end_a)
            tip = frame[:tip]
            outward = frame[:outward]
            wb = wall_width_mm(dynamic_wall)
            xb, yb, zb = rh_wall_axes_for_graphic(outward, frame[:ya])
            return nil unless right_handed_axes?(xb, yb, zb)
            # Body must extend along `outward`; exactly one local end can mate.
            origin = if xb.x * outward.x + xb.y * outward.y > 0.0
                       tip
                     else
                       Geom::Point3d.new(tip.x - xb.x * wb.mm, tip.y - xb.y * wb.mm, tip.z)
                     end
            dynamic_wall.transformation = Geom::Transformation.new(xb, yb, zb, origin)
            Constraints.snap_floor_sitting_to_floor!(dynamic_wall)
            tip
          end

          # Internal 90 (plan, A along the page, its tip at 0):
          #   B runs from A's front plane (+ya), its inner face flush with A's tip
          #   plane, so B spans 0..74 outward. Graphics face the inside of the L.
          #   Connector: 37 mm square post in the elbow (0..37 outward, 0..37 ya)
          #   touching A's end face and B's end face.
          def pose_internal_90!(static_wall, dynamic_wall, end_a)
            frame = join_frame_at_end(static_wall, end_a)
            tip = frame[:tip]
            ya = frame[:ya]
            outward = frame[:outward]
            wb = wall_width_mm(dynamic_wall)
            half = C::HALF_DEPTH_MM

            centre_b = offset(tip, outward, half)
            mate = offset(centre_b, ya, half)
            xb, yb, zb = rh_wall_axes_for_graphic(ya, frame[:into_a])
            return nil unless right_handed_axes?(xb, yb, zb)
            origin = if xb.x * ya.x + xb.y * ya.y > 0.0
                       mate
                     else
                       Geom::Point3d.new(mate.x - xb.x * wb.mm, mate.y - xb.y * wb.mm, mate.z)
                     end
            dynamic_wall.transformation = Geom::Transformation.new(xb, yb, zb, origin)
            Constraints.snap_floor_sitting_to_floor!(dynamic_wall)

            post_c = offset(offset(tip, outward, C::HALF_POST_MM), ya, C::HALF_POST_MM)
            post_c
          end

          # ------------------------------------------------------------------
          # Auto-snap (v0.1.128): placement near a free module end → Straight.
          # Reads module/connector positions only; the move itself is the same
          # join_walls!(… :straight …) used by the Join button, so Join can
          # always correct it. pose_straight! / pose_internal_90! are untouched.
          # ------------------------------------------------------------------
          def plan_distance(a, b)
            Math.hypot(a.x - b.x, a.y - b.y)
          end

          # One scan of the top-level entities (modules + connectors). Cache it
          # in a tool and rebuild after each place; entries are re-checked alive.
          def snap_scene(model)
            insts = lumen_instances(model).select { |e| entity_alive?(e) }
            {
              walls: insts.select { |e| lumen_module?(e) },
              joins: insts.select { |e| lumen_join?(e) }
            }
          end

          # No other module tip on this tip and no connector next to it.
          def snap_end_free?(scene, wall_a, tip, exclude)
            tol = C::SNAP_OCCUPIED_TOL_MM.mm
            r = (C::POST_MM * 1.5).mm
            scene[:walls].each do |w|
              next unless entity_alive?(w)
              next if w.entityID == wall_a.entityID
              next if exclude && entity_alive?(exclude) && w.entityID == exclude.entityID
              [viewer_left_tip_world(w), viewer_right_tip_world(w)].each do |t|
                return false if plan_distance(t, tip) <= tol
              end
            end
            scene[:joins].each do |j|
              next unless entity_alive?(j)
              return false if plan_distance(j.transformation.origin, tip) <= r
            end
            true
          end

          # Nearest free module end within SNAP_DISTANCE_MM of the new module.
          #   tips    : the new module's two tip points (Point3d)
          #   centre  : its body centre (must lie on the open side of the end)
          #   pointer : optional click point — also counts, no side test (the
          #             module is then re-seated outward from that end)
          # Returns [wall_a, end_sym, dist_mm] or nil.
          def find_snap_target(scene, tips:, centre:, pointer: nil, exclude: nil,
                               max_mm: C::SNAP_DISTANCE_MM)
            max_in = max_mm.mm
            best = nil
            best_d = nil
            scene[:walls].each do |wall_a|
              next unless entity_alive?(wall_a)
              next if exclude && entity_alive?(exclude) && wall_a.entityID == exclude.entityID
              %i[left right].each do |end_a|
                tip = tip_world_for_end(wall_a, end_a)
                d = nil
                d = plan_distance(pointer, tip) if pointer
                fr = join_frame_at_end(wall_a, end_a)
                side = (centre.x - tip.x) * fr[:outward].x + (centre.y - tip.y) * fr[:outward].y
                if side > 0.0
                  df = tips.map { |t| plan_distance(t, tip) }.min
                  d = df if d.nil? || df < d
                end
                next if d.nil? || d > max_in
                next unless snap_end_free?(scene, wall_a, tip, exclude)
                if best_d.nil? || d < best_d
                  best_d = d
                  best = [wall_a, end_a]
                end
              end
            end
            best ? [best[0], best[1], best_d * 25.4] : nil
          end

          # World transform the Straight pose gives a module of width `wb_mm`
          # mated to wall_a's end (pure maths, mirrors pose_straight!).
          def straight_snap_transform(wall_a, end_a, wb_mm)
            fr = join_frame_at_end(wall_a, end_a)
            tip = fr[:tip]
            outward = fr[:outward]
            xb, yb, zb = rh_wall_axes_for_graphic(outward, fr[:ya])
            origin = if xb.x * outward.x + xb.y * outward.y > 0.0
                       tip
                     else
                       Geom::Point3d.new(tip.x - xb.x * wb_mm.mm, tip.y - xb.y * wb_mm.mm, tip.z)
                     end
            Geom::Transformation.new(xb, yb, zb, origin)
          end

          # Tips + centre of a default module as Place would drop it at `pointer`.
          def default_place_shape(pointer, base_z)
            w = C::DEFAULT_WIDTH_MM
            tr = placement_transform(Geom::Point3d.new(pointer.x, pointer.y, base_z))
            {
              tips: [tr.apply(Geom::Point3d.new(0, 0, 0)), tr.apply(Geom::Point3d.new(w.mm, 0, 0))],
              centre: tr.apply(Geom::Point3d.new((w / 2.0).mm, 0, 0))
            }
          end

          # Hover preview for the Place tool: where a module dropped at `pointer`
          # would snap to (footprint corners in world, plan), or nil.
          def snap_preview(scene, pointer, base_z)
            shape = default_place_shape(pointer, base_z)
            hit = find_snap_target(
              scene, tips: shape[:tips], centre: shape[:centre], pointer: pointer
            )
            return nil unless hit
            wall_a, end_a, dist = hit
            tr = straight_snap_transform(wall_a, end_a, C::DEFAULT_WIDTH_MM)
            w = C::DEFAULT_WIDTH_MM
            h = C::HALF_DEPTH_MM
            corners = [[0, -h], [w, -h], [w, h], [0, h]].map do |lx, ly|
              tr.apply(Geom::Point3d.new(lx.mm, ly.mm, 0))
            end
            { wall: wall_a, end: end_a, dist_mm: dist,
              tip: tip_world_for_end(wall_a, end_a), corners: corners }
          rescue StandardError
            nil
          end

          # Snap a placed module to the nearest free end (Straight). Returns the
          # wall it snapped to, or nil when nothing is in range.
          def snap_module!(model, inst, pointer: nil, scene: nil)
            return nil unless entity_alive?(inst) && lumen_module?(inst)
            scene ||= snap_scene(model)
            w = wall_width_mm(inst)
            tips = [viewer_left_tip_world(inst), viewer_right_tip_world(inst)]
            centre = inst.transformation.apply(Geom::Point3d.new((w / 2.0).mm, 0, 0))
            hit = find_snap_target(
              scene, tips: tips, centre: centre, pointer: pointer, exclude: inst
            )
            return nil unless hit
            wall_a, end_a, _dist = hit
            res = join_walls_with_feet!(
              wall_a, inst, join_type: C::JOIN_TYPE_STRAIGHT, end_a: end_a
            )
            res ? wall_a : nil
          rescue StandardError => e
            puts "[ISOframe][Lumen] snap_module! failed: #{e.message}"
            nil
          end

          def entity_alive?(ent)
            ent && ent.respond_to?(:valid?) && ent.valid?
          rescue StandardError
            false
          end

          def persistent_id_str(ent)
            return '' unless entity_alive?(ent)
            ent.respond_to?(:persistent_id) ? ent.persistent_id.to_s : ent.entityID.to_s
          rescue StandardError
            ''
          end

          def lumen_instances(model)
            model.active_entities.grep(Sketchup::ComponentInstance).to_a
          end

          def find_module_by_pid(model, pid_str)
            return nil if model.nil? || pid_str.to_s.empty?
            lumen_instances(model).find do |ent|
              entity_alive?(ent) && lumen_module?(ent) && persistent_id_str(ent) == pid_str.to_s
            end
          rescue StandardError
            nil
          end

          # Erase connectors near a plan point (one connector per junction) and
          # any connector tied to `moving_wall` (it is about to be moved away).
          def erase_stale_joins!(model, near_points, moving_wall)
            r = (C::POST_MM * 1.5).mm
            pid = persistent_id_str(moving_wall)
            lumen_instances(model).each do |ent|
              next unless entity_alive?(ent) && lumen_join?(ent)
              a = Attributes.get(ent, C::KEY_JOIN_WALL_A_PID, '').to_s
              b = Attributes.get(ent, C::KEY_JOIN_WALL_B_PID, '').to_s
              tied = !pid.empty? && (a == pid || b == pid)
              o = ent.transformation.origin
              near = near_points.any? { |pt| Math.hypot(o.x - pt.x, o.y - pt.y) <= r }
              ent.erase! if (tied || near) && entity_alive?(ent)
            end
            true
          rescue StandardError => e
            puts "[ISOframe][Lumen] erase_stale_joins! failed: #{e.message}"
            false
          end

          # Static = wall_a (fixed). Dynamic = wall_b (moves). end_a = Static end.
          # Straight → no connector (returns the Dynamic wall).
          # Internal 90 → one post (returns the join instance).
          def join_walls!(wall_a, wall_b, join_type: C::JOIN_TYPE_STRAIGHT, end_a: :right)
            type = normalize_join_type(join_type)
            return false unless entity_alive?(wall_a) && entity_alive?(wall_b)
            return false if wall_a.entityID == wall_b.entityID
            model = wall_a.model
            end_a = end_a.to_sym == :left ? :left : :right
            tip0 = join_frame_at_end(wall_a, end_a)[:tip]

            centre = if type == C::JOIN_TYPE_INTERNAL_90
                       pose_internal_90!(wall_a, wall_b, end_a)
                     else
                       pose_straight!(wall_a, wall_b, end_a)
                     end
            return false unless centre
            return false unless entity_alive?(wall_a) && entity_alive?(wall_b)

            snap_centre = Geom::Point3d.new(centre.x, centre.y, centre.z)
            erase_stale_joins!(model, [tip0, snap_centre], wall_b)
            return false unless entity_alive?(wall_a) && entity_alive?(wall_b)
            return wall_b unless type == C::JOIN_TYPE_INTERNAL_90

            min_key = join_min_height_key(wall_a, wall_b)
            defn = join_post_definition!(model, top_z_mm(min_key))
            frame = join_frame_at_end(wall_a, end_a)
            zb = Geom::Vector3d.new(0, 0, 1)
            tr = Geom::Transformation.new(frame[:xa], frame[:ya], zb, snap_centre)
            join = model.active_entities.add_instance(defn, tr)
            return false unless entity_alive?(join)
            join.name = C::JOIN_INSTANCE_NAME
            Attributes.set_many(join, {
              SD::KEY_RANGE => C::RANGE_LUMEN,
              SD::KEY_TYPE => C::TYPE_JOIN,
              SD::KEY_HEIGHT => min_key.to_s,
              SD::KEY_FLOOR_SLIDE => '1',
              C::KEY_JOIN_WALL_A_PID => persistent_id_str(wall_a),
              C::KEY_JOIN_WALL_B_PID => persistent_id_str(wall_b)
            })
            Constraints.mark_floor_slide!(join)
            Constraints.snap_floor_sitting_to_floor!(join)
            join
          rescue StandardError => e
            puts "[ISOframe][Lumen] join_walls! failed: #{e.message}"
            false
          end

          # Chain-aware join (the whole connected group of the repositioned module
          # moves rigidly, see Chains) + re-derive every module's feet (45 deg corner
          # feet follow the Internal 90 connectors; Straight / re-join restores them).
          def join_walls_with_feet!(wall_a, wall_b, join_type: C::JOIN_TYPE_STRAIGHT, end_a: :right)
            res = Chains.join!(wall_a, wall_b, join_type: join_type, end_a: end_a)
            if res && entity_alive?(wall_a)
              begin
                Feet.refresh_all!(wall_a.model)
              rescue StandardError => e
                puts "[ISOframe][Lumen] feet refresh after join failed: #{e.message}"
              end
              Docking.sync!(wall_a.model) if defined?(Docking)
              # A join change can swap the module onto a plain foot definition.
              # The stored picture is drawn again across the joined run.
              reapply_join_artwork!(wall_a.model)
            end
            res
          end

          def reapply_join_artwork!(model)
            return unless model && defined?(Products::SheetArtwork)
            seen = {}
            model.active_entities.grep(Sketchup::ComponentInstance).each do |inst|
              next unless lumen_module?(inst)
              next if seen[inst.entityID]
              path = Attributes.get(inst, SD::KEY_ARTWORK_PATH).to_s
              next if path.empty?
              run = Products::SheetArtwork.expand_lumen_run(model, [inst])
              run.each { |mod| seen[mod.entityID] = true if mod && mod.respond_to?(:entityID) }
              Products::SheetArtwork.reapply_lumen_run!(inst)
            end
          rescue StandardError => e
            puts "[ISOframe][Lumen] artwork after join failed: #{e.message}"
            nil
          end

          # Connector height = shorter of the two modules.
          def join_min_height_key(wall_a, wall_b)
            ha = wall_height_key(wall_a)
            hb = wall_height_key(wall_b)
            top_z_mm(ha) <= top_z_mm(hb) ? ha : hb
          end

          def resize_join_height!(join, min_key)
            return false unless entity_alive?(join)
            key = normalize_height_key(min_key)
            join.definition = join_post_definition!(join.model, top_z_mm(key))
            Attributes.set(join, SD::KEY_HEIGHT, key)
            Constraints.snap_floor_sitting_to_floor!(join)
            true
          rescue StandardError => e
            puts "[ISOframe][Lumen] resize_join_height! failed: #{e.message}"
            false
          end

          # After a module's height changes: every connector tied to it → min of
          # the two modules it joins.
          def sync_joins_for_wall_height!(wall)
            return 0 unless entity_alive?(wall)
            model = wall.model
            pid = persistent_id_str(wall)
            return 0 if pid.empty?
            n = 0
            lumen_instances(model).each do |ent|
              next unless entity_alive?(ent) && lumen_join?(ent)
              a = Attributes.get(ent, C::KEY_JOIN_WALL_A_PID, '').to_s
              b = Attributes.get(ent, C::KEY_JOIN_WALL_B_PID, '').to_s
              next unless a == pid || b == pid
              partners = [find_module_by_pid(model, a), find_module_by_pid(model, b)].compact
              partners << wall unless partners.any? { |w| w.entityID == wall.entityID }
              key = partners.map { |w| wall_height_key(w) }.min_by { |k| top_z_mm(k) }
              cur = Attributes.get(ent, SD::KEY_HEIGHT, '').to_s
              next if cur == key.to_s
              n += 1 if resize_join_height!(ent, key)
            end
            n
          rescue StandardError => e
            puts "[ISOframe][Lumen] sync_joins_for_wall_height! failed: #{e.message}"
            0
          end

          # ------------------------------------------------------------------
          # Definitions (cached) + build
          # ------------------------------------------------------------------
          def definition_name(width_mm, height_key, front, rear, feet = Feet::DEPLOYED)
            "#{C::DEFN_PREFIX} #{normalize_height_key(height_key)} " \
              "w#{snap_width_mm(width_mm).round} f#{front ? 1 : 0}r#{rear ? 1 : 0} " \
              "ft#{Feet.normalize_code(feet)}"
          end

          def definition_for!(model, width_mm, height_key, front: C::DEFAULT_FRONT_GRAPHIC,
                              rear: C::DEFAULT_REAR_GRAPHIC, feet: Feet::DEPLOYED)
            width = snap_width_mm(width_mm)
            hkey = normalize_height_key(height_key)
            feet = Feet.normalize_code(feet)
            name = definition_name(width, hkey, front, rear, feet)
            defn = model.definitions[name]
            defn = model.definitions.add(name) if defn.nil? || defn.image?
            build!(defn, width, hkey, front, rear, feet) if defn.entities.size == 0
            defn
          end

          def place_module!(model, point, width_mm = nil, height_key = nil)
            width = snap_width_mm(width_mm.nil? ? C::DEFAULT_WIDTH_MM : width_mm)
            hkey = normalize_height_key(height_key.nil? ? C::DEFAULT_HEIGHT : height_key)
            defn = definition_for!(model, width, hkey)
            origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
            inst = model.active_entities.add_instance(defn, placement_transform(origin))
            inst.name = C::INSTANCE_NAME
            write_attrs!(inst, width, hkey, C::DEFAULT_FRONT_GRAPHIC, C::DEFAULT_REAR_GRAPHIC)
            Attributes.set(inst, C::KEY_FEET, Feet::DEPLOYED)
            Constraints.mark_floor_slide!(inst)
            Constraints.snap_floor_sitting_to_floor!(inst)
            inst
          end

          def write_attrs!(inst, width, hkey, front, rear)
            Attributes.set_many(inst, {
              SD::KEY_RANGE => C::RANGE_LUMEN,
              SD::KEY_TYPE => C::TYPE_MODULE,
              SD::KEY_HEIGHT => hkey.to_s,
              SD::KEY_FLOOR_SLIDE => '1',
              SD::KEY_FLEX => 0.0,
              C::KEY_WIDTH_MM => width.to_f,
              C::KEY_FRONT_GRAPHIC => front ? '1' : '0',
              C::KEY_REAR_GRAPHIC => rear ? '1' : '0'
            })
          end

          # Swap an existing module to another size / graphic set (no rebuild when cached).
          def apply_size!(inst, width_mm, height_key, front: nil, rear: nil)
            return false unless entity_alive?(inst)
            model = inst.model
            old_w = wall_width_mm(inst)
            width = snap_width_mm(width_mm)
            hkey = normalize_height_key(height_key)
            front = front_graphic?(inst) if front.nil?
            rear = rear_graphic?(inst) if rear.nil?
            feet = Feet.effective_code(inst, snap_scene(model)[:joins])
            inst.definition = definition_for!(
              model, width, hkey, front: front, rear: rear, feet: feet
            )
            write_attrs!(inst, width, hkey, front, rear)
            shift_for_widen_right!(inst, old_w, width)
            Constraints.mark_floor_slide!(inst)
            Constraints.snap_floor_sitting_to_floor!(inst)
            sync_joins_for_wall_height!(inst)
            true
          end

          # Per-module graphic option (data model only; no UI button yet).
          def set_graphics!(inst, front:, rear:)
            apply_size!(inst, wall_width_mm(inst), wall_height_key(inst), front: front, rear: rear)
          end

          def build!(defn, width_mm, height_key, front, rear, feet = Feet::DEPLOYED)
            ents = defn.entities
            w = width_mm.to_f
            z0 = C::FRAME_BOTTOM_Z_MM
            z1 = top_z_mm(height_key)
            add_frame!(ents, w, z0, z1)
            add_graphic!(ents, w, z0, z1, :front) if front
            add_graphic!(ents, w, z0, z1, :rear) if rear
            Feet.add_feet!(defn, w, feet)
            defn
          end

          # Four mitred bars (45° joints) in the X-Z plane, extruded over the depth.
          def add_frame!(ents, w, z0, z1)
            t = C::FRAME_THICK_MM
            y0 = -C::HALF_DEPTH_MM
            y1 = C::HALF_DEPTH_MM
            color = Sketchup::Color.new(*C::FRAME_RGB)
            bars = {
              'Bottom' => [[0, z0], [w, z0], [w - t, z0 + t], [t, z0 + t]],
              'Top' => [[0, z1], [t, z1 - t], [w - t, z1 - t], [w, z1]],
              'Left' => [[0, z0], [t, z0 + t], [t, z1 - t], [0, z1]],
              'Right' => [[w, z0], [w, z1], [w - t, z1 - t], [w - t, z0 + t]]
            }
            bars.each do |label, poly|
              add_prism!(ents, poly, y0, y1, color, "#{C::GROUP_FRAME}_#{label}")
            end
          end

          # Same flat Wave graphic face, stretched across the Lumen panel.
          # The group names stay, so artwork and joins still find the sheet.
          # Front grows toward +Y. Rear grows toward -Y. No flex.
          def add_graphic!(ents, w, z0, z1, side)
            inset = C::GRAPHIC_INSET_MM
            x0 = inset
            x1 = w - inset
            zb = z0 + inset
            zt = z1 - inset
            return if x1 <= x0 || zt <= zb
            front = side != :rear
            y = (front ? C::HALF_DEPTH_MM : -C::HALF_DEPTH_MM).mm
            path = if front
                     [Geom::Point3d.new(x0.mm, y, 0), Geom::Point3d.new(x1.mm, y, 0)]
                   else
                     [Geom::Point3d.new(x1.mm, y, 0), Geom::Point3d.new(x0.mm, y, 0)]
                   end
            name = front ? C::GROUP_GRAPHIC_FRONT : C::GROUP_GRAPHIC_REAR
            ::ISOframe::StandDesigner::Geometry.add_continuous_slab_along!(
              ents,
              path,
              z_bot: zb.mm,
              z_top: zt.mm,
              thickness_mm: C::GRAPHIC_THICKNESS_MM,
              name: name,
              color: Sketchup::Color.new(*C::GRAPHIC_RGB),
              front_biased: true,
              front_clearance_mm: C::GRAPHIC_CLEARANCE_MM
            )
          end

          def join_post_definition!(model, tip_mm)
            tip = [tip_mm.to_f, 100.0].max
            name = "#{C::JOIN_DEFN_PREFIX} h#{tip.round}"
            defn = model.definitions[name]
            defn = model.definitions.add(name) if defn.nil? || defn.image?
            if defn.entities.size == 0
              half = C::HALF_POST_MM.mm
              add_box!(
                defn.entities,
                Geom::Point3d.new(-half, -half, 0),
                Geom::Point3d.new(half, half, tip.mm),
                Sketchup::Color.new(*C::POST_RGB),
                C::GROUP_POST
              )
            end
            defn
          end

          # ------------------------------------------------------------------
          # Primitives (explicit faces — never pushpull, nothing below Z=0)
          # ------------------------------------------------------------------
          # poly = [[x_mm, z_mm], …] in the X-Z plane, extruded from y0 to y1 (mm).
          def add_prism!(ents, poly, y0, y1, color, name)
            group = ents.add_group
            group.name = name
            ge = group.entities
            front = poly.map { |x, z| Geom::Point3d.new(x.mm, y0.mm, z.mm) }
            back = poly.map { |x, z| Geom::Point3d.new(x.mm, y1.mm, z.mm) }
            faces = [ge.add_face(front), ge.add_face(back)]
            n = poly.size
            n.times do |i|
              j = (i + 1) % n
              faces << ge.add_face(front[i], front[j], back[j], back[i])
            end
            paint_faces!(faces, color)
            group
          end

          def add_box!(ents, pmin, pmax, color, name)
            group = ents.add_group
            group.name = name
            ge = group.entities
            x0, y0, z0 = pmin.x, pmin.y, pmin.z
            x1, y1, z1 = pmax.x, pmax.y, pmax.z
            bot = [
              Geom::Point3d.new(x0, y0, z0), Geom::Point3d.new(x1, y0, z0),
              Geom::Point3d.new(x1, y1, z0), Geom::Point3d.new(x0, y1, z0)
            ]
            top = [
              Geom::Point3d.new(x0, y0, z1), Geom::Point3d.new(x1, y0, z1),
              Geom::Point3d.new(x1, y1, z1), Geom::Point3d.new(x0, y1, z1)
            ]
            faces = [ge.add_face(bot), ge.add_face(top)]
            4.times do |i|
              j = (i + 1) % 4
              faces << ge.add_face(bot[i], bot[j], top[j], top[i])
            end
            paint_faces!(faces, color)
            group
          end

          def paint_faces!(faces, color)
            faces.compact.each do |f|
              f.material = color
              f.back_material = color
            end
          end
        end
      end
    end
  end
end
