# frozen_string_literal: true
# Procedural Fabric wall (v0.1.107) — 37mm Al frame + 12.5mm round braces, fabric cover.
# Join types match plan PNGs (90 internal / 180 straight / 270 external); RH never mirror.
# Join geometry locked — lifecycle only: pose-before-erase; soft quadrant edges.
# v0.1.107: first-join path; rear back-face from front; SoftQuadrant soft/hide edges.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module Geometry
          module_function

          C = Products::Fabric::Constants

          def height_mm(height_key)
            C::HEIGHTS_MM[height_key.to_s] || C::HEIGHTS_MM[C::DEFAULT_HEIGHT]
          end

          # Post tip slightly below fabric top so fabric covers the Al tip.
          def post_tip_mm(height_key)
            g = height_mm(height_key)
            g - C::GRAPHIC_TOP_ABOVE_POST_MM
          end

          # Width = 900 mm starter, then the nearest extension made from
          # 250, 500, 750, and 1000 mm pieces. Never snap the 900 starter
          # via (w/250).round (that turns 900 into 1000 because 900/250 = 3.6 → 4).
          def snap_width_mm(raw_mm)
            w = raw_mm.to_f
            base = C::STARTER_WIDTH_MM
            w = base if w < base
            extra = nearest_extension_mm(w - base)
            snapped = base + extra
            snapped = 50_000.0 if snapped > 50_000.0
            snapped.to_f
          end

          # Nearest total that can be built from 250, 500, 750, and 1000 mm.
          # Those pieces are all multiples of 250, so the nearest pack is the
          # nearest 250 mm step.
          def nearest_extension_mm(extra_mm)
            extra = extra_mm.to_f
            return 0.0 if extra <= 0.0
            step = C::WIDTH_STEP_MM
            steps = (extra / step).round
            steps = 0 if steps < 0
            (steps * step).to_f
          end

          def snap_height_key(raw_mm)
            h = raw_mm.to_f
            best = C::DEFAULT_HEIGHT
            best_d = 1.0e12
            C::HEIGHT_SNAP_ORDER.each do |key|
              d = (C::HEIGHTS_MM[key] - h).abs
              if d < best_d
                best_d = d
                best = key
              end
            end
            best
          end

          # 900 + greedy pack of 1000/750/500/250 covering (width − 900).
          def decompose_width_mm(total_mm)
            total = snap_width_mm(total_mm)
            rem = (total - C::STARTER_WIDTH_MM).round
            segs = [C::STARTER_WIDTH_MM]
            C::EXTENSION_WIDTHS_MM.each do |piece|
              piece_i = piece.round
              while rem >= piece_i
                segs << piece
                rem -= piece_i
              end
            end
            segs
          end

          def placement_transform(origin)
            # Same RH ψ=180° as Wave: graphic +Y → world −Y (faces floorspace).
            # Local +X → world −X = viewer LEFT; local 0 tip = viewer RIGHT.
            # Frame Size widen shifts origin so growth appears on viewer RIGHT.
            Geom::Transformation.new(
              Geom::Vector3d.new(-1, 0, 0),
              Geom::Vector3d.new(0, -1, 0),
              Geom::Vector3d.new(0, 0, 1),
              origin
            )
          end

          # Place used to put the wall origin on the click. A click on the floor
          # edge left the back of the 37 mm frame hanging past the floor.
          # The back face (local −Y, 18.5 mm from the origin; world +Y after
          # the default 180° place) now sits on that floor edge.
          def snap_back_to_floor_edge!(model, point)
            return point unless model && point
            return point unless defined?(Floorspace) && Floorspace.defined?(model)
            depth_mm = Attributes.get(model, ::ISOframe::StandDesigner::Constants::KEY_FLOOR_D).to_f
            width_mm = Attributes.get(model, ::ISOframe::StandDesigner::Constants::KEY_FLOOR_W).to_f
            return point if depth_mm <= 0 || width_mm <= 0
            depth = depth_mm.mm
            back = C::HALF_POST_MM.mm
            y = point.y.to_f
            # Default place faces −Y, so the back of the wall is toward +Y.
            back_y = y + back
            if back_y > depth || (y - depth).abs <= 2.mm
              y = depth - back
            end
            Geom::Point3d.new(point.x, y, point.z)
          rescue StandardError
            point
          end

          # World point of local (x_mm, 0, 0) on the wall instance (plan Z ignored).
          def world_point_on_wall(wall, x_mm)
            tr = wall.transformation
            local = Geom::Point3d.new(x_mm.to_f.mm, 0, 0)
            local.transform(tr)
          end

          # Viewer-RIGHT tip (local x=0 outer) under ψ=180° Place.
          def viewer_right_tip_world(wall)
            world_point_on_wall(wall, 0.0)
          end

          # Viewer-LEFT tip (local x=width outer) under ψ=180° Place.
          def viewer_left_tip_world(wall)
            w = wall_local_width_mm(wall)
            world_point_on_wall(wall, w)
          end

          # Fabric walls and storage rooms both join. A room uses its own ends.
          def join_member_tip_world(ent, end_sym)
            if defined?(StorageRoom) && StorageRoom.room?(ent)
              tip = StorageRoom.viewer_end_geometry(ent, end_sym)[0]
              return tip if tip
            end
            tip_world_for_end(ent, end_sym)
          end

          def join_member?(ent)
            return false unless ent && ent.valid?
            return true if defined?(StorageRoom) && StorageRoom.room?(ent)
            type = Attributes.get(
              ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE
            ).to_s
            type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL
          rescue StandardError
            false
          end

          # :left / :right tip in world (viewer sense under ψ=180°).
          def tip_world_for_end(wall, end_sym)
            if end_sym.to_sym == :left
              viewer_left_tip_world(wall)
            else
              viewer_right_tip_world(wall)
            end
          end

          # Nearest viewer end of wall to a world point (:left or :right).
          def nearest_end_at_point(wall, point)
            if defined?(StorageRoom) && StorageRoom.room?(wall)
              return StorageRoom.nearest_join_end(wall, point)
            end
            return :right unless wall && wall.valid? && point
            pl = viewer_left_tip_world(wall)
            pr = viewer_right_tip_world(wall)
            dl = pl.distance(point)
            dr = pr.distance(point)
            dl <= dr ? :left : :right
          rescue StandardError
            :right
          end

          # Closest tip-pair between two walls — used by group-select Join.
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

          # After rebuild to a new width: keep viewer-LEFT (starter side) fixed in
          # world; shift instance so added length appears on viewer-RIGHT.
          def shift_for_widen_right!(wall, old_width_mm, new_width_mm)
            return unless wall && wall.valid?
            delta = new_width_mm.to_f - old_width_mm.to_f
            return if delta.abs < 0.5
            xaxis = wall.transformation.xaxis
            # Translate opposite local +X by delta → origin (viewer-right tip) moves
            # viewer-right; viewer-left tip stays put.
            shift = Geom::Vector3d.new(
              -xaxis.x * delta.mm,
              -xaxis.y * delta.mm,
              0.0
            )
            wall.transform!(Geom::Transformation.translation(shift))
            Constraints.snap_floor_sitting_to_floor!(wall)
          end

          # A resized wall keeps its joins. Any wall that met a tip that moved
          # slides by that same amount, and walls joined on beyond it follow.
          # The join stays. Nothing is joined again.
          def follow_connected_walls!(wall, old_tips)
            return [] unless wall && wall.valid? && old_tips
            moved = []
            seen = { wall.entityID => true }
            queue = [[wall, old_tips]]
            until queue.empty?
              current, tips = queue.shift
              next unless current && current.valid? && tips
              new_tips = {
                left: join_member_tip_world(current, :left),
                right: join_member_tip_world(current, :right)
              }
              fabric_joins_for_wall(current).each do |join|
                next unless join && join.valid?
                partner_walls_for_join(join, current).each do |partner|
                  next unless partner && partner.valid?
                  # The storage room follow moves the room, then the wall
                  # joined on its other side.
                  next if defined?(StorageRoom) && StorageRoom.room?(partner)
                  next if seen[partner.entityID]
                  mate = nearest_old_tip(partner, tips)
                  next unless mate
                  old = tips[mate]
                  fresh = new_tips[mate]
                  dx = fresh.x - old.x
                  dy = fresh.y - old.y
                  next if dx.abs < 0.05.mm && dy.abs < 0.05.mm
                  partner_tips = {
                    left: join_member_tip_world(partner, :left),
                    right: join_member_tip_world(partner, :right)
                  }
                  if defined?(StorageRoom) && StorageRoom.respond_to?(:follow_wall_shift!)
                    StorageRoom.follow_wall_shift!(partner, dx, dy)
                  end
                  shift = Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, 0))
                  partner.transform!(shift)
                  # A join may step off the floorspace. Keep the join, and
                  # only put the feet back on the floor plane.
                  Constraints.snap_floor_sitting_to_floor!(partner)
                  join.transform!(shift) if join.valid?
                  Constraints.snap_floor_sitting_to_floor!(join) if join.valid?
                  seen[partner.entityID] = true
                  moved << partner
                  queue << [partner, partner_tips]
                end
              end
            end
            moved
          rescue StandardError => e
            puts "[ISOframe][Fabric] connected wall follow failed: #{e.message}"
            []
          end

          def nearest_old_tip(partner, tips)
            return nil unless partner && tips
            left = join_member_tip_world(partner, :left)
            right = join_member_tip_world(partner, :right)
            limit = (C::POST_MM * 1.6).mm
            best = nil
            best_d = limit
            %i[left right].each do |end_sym|
              tip = tips[end_sym]
              next unless tip
              dist = [plan_distance(left, tip), plan_distance(right, tip)].min
              if dist <= best_d
                best_d = dist
                best = end_sym
              end
            end
            best
          rescue StandardError
            nil
          end

          def join_post_definition!(model, tip_mm)
            tip = tip_mm.to_f
            tip = 100.0 if tip < 100.0
            name = "#{C::JOIN_DEFN_PREFIX} h#{tip.round}"
            defn = model.definitions[name]
            if defn.nil? || defn.image?
              defn = model.definitions.add(name)
            end
            defn.entities.clear! if defn.entities.size > 0
            half = C::HALF_POST_MM.mm
            # Wall posts sit on the 10 mm feet. The corner joining post is
            # 10 mm longer so it reaches the floor the stand sits on. The top
            # stays at the post tip, below the stand top.
            sole = C::GRAPHIC_Z_BOT_MM.mm
            add_box!(
              defn.entities,
              Geom::Point3d.new(-half, -half, 0),
              Geom::Point3d.new(half, half, tip.mm + sole),
              Sketchup::Color.new(*C::POST_RGB),
              C::GROUP_POST
            )
            defn
          end

          # External 90 optional connector: quadrant profile with two 37mm legs.
          # Local plan: corner at (0,0), radial edges along +X/+Y length=POST,
          # quarter-arc from (POST,0) to (0,POST), extruded to tip height.
          # Soft/smooth/hide edges (same pattern as lights / Oval Counter).
          def join_quadrant_definition!(model, tip_mm)
            tip = tip_mm.to_f
            tip = 100.0 if tip < 100.0
            name = "#{C::JOIN_DEFN_PREFIX} SoftQuadrantFloor h#{tip.round}"
            defn = model.definitions[name]
            if defn.nil? || defn.image?
              defn = model.definitions.add(name)
            end
            defn.entities.clear! if defn.entities.size > 0
            post = C::POST_MM.mm
            sole = C::GRAPHIC_Z_BOT_MM.mm
            segs = 20
            # Same extra 10 mm as the square joining post: the quadrant starts
            # on the floor. The top stays at the post tip, below the stand top.
            pts = [Geom::Point3d.new(0, 0, 0), Geom::Point3d.new(post, 0, 0)]
            (1...segs).each do |i|
              ang = (Math::PI / 2.0) * (i.to_f / segs.to_f)
              x = post * Math.cos(ang)
              y = post * Math.sin(ang)
              pts << Geom::Point3d.new(x, y, 0)
            end
            pts << Geom::Point3d.new(0, post, 0)
            face = defn.entities.add_face(pts)
            face.reverse! if face && face.normal.z < 0
            face.pushpull(tip.mm + sole) if face
            color = Sketchup::Color.new(*C::POST_RGB)
            defn.entities.grep(Sketchup::Face).each do |f|
              f.material = color
              f.back_material = color
            end
            ::ISOframe::StandDesigner::Geometry.soften_definition_edges!(defn)
            defn
          rescue StandardError => e
            puts "[ISOframe][Fabric] join_quadrant_definition! failed: #{e.message}"
            join_post_definition!(model, tip_mm)
          end

          # True when the 3×3 of (xaxis,yaxis,zaxis) is right-handed (det > 0).
          def right_handed_axes?(xaxis, yaxis, zaxis)
            # det = x · (y × z) with column axes — use x · (y × z) wait: det[x y z] = x·(y×z)
            # We want det[x y z] > 0 i.e. x · (y × z) > 0, equiv. z · (x × y) > 0.
            cross = Geom::Vector3d.new(
              xaxis.y * yaxis.z - xaxis.z * yaxis.y,
              xaxis.z * yaxis.x - xaxis.x * yaxis.z,
              xaxis.x * yaxis.y - xaxis.y * yaxis.x
            )
            (cross.x * zaxis.x + cross.y * zaxis.y + cross.z * zaxis.z) > 0.0
          end

          # RH axes for a wall run along +xb (plan); graphic = Z × xb. Never mirrors.
          def rh_wall_axes_along(along_vec)
            xb = Geom::Vector3d.new(along_vec.x, along_vec.y, 0)
            zb = Geom::Vector3d.new(0, 0, 1)
            begin
              xb.length = 1.0
            rescue StandardError
              xb = Geom::Vector3d.new(0, -1, 0)
            end
            # Y = Z × X  → right-handed, det = +1, no reflection.
            yb = Geom::Vector3d.new(
              zb.y * xb.z - zb.z * xb.y,
              zb.z * xb.x - zb.x * xb.z,
              zb.x * xb.y - zb.y * xb.x
            )
            begin
              yb.length = 1.0
            rescue StandardError
              yb = Geom::Vector3d.new(-1, 0, 0)
            end
            [xb, yb, zb]
          end

          # Choose RH wall axes for the requested run direction, then optionally
          # yaw 180° (by flipping X/Y together) so fabric faces target_dir.
          # This preserves handedness (det +1) and avoids post-placement spin
          # that can pull the mated end off the connector face.
          def rh_wall_axes_for_graphic(along_vec, target_dir = nil)
            xb, yb, zb = rh_wall_axes_along(along_vec)
            return [xb, yb, zb] unless target_dir
            dot = yb.x * target_dir.x + yb.y * target_dir.y
            if dot < 0.0
              xb = Geom::Vector3d.new(-xb.x, -xb.y, 0)
              yb = Geom::Vector3d.new(-yb.x, -yb.y, 0)
            end
            [xb, yb, zb]
          end

          # Normalize dialog / API join type symbols.
          def normalize_join_type(raw)
            case raw.to_s.strip.downcase.tr(' ', '_')
            when 'internal_90', '90', 'internal', 'internal90'
              C::JOIN_TYPE_INTERNAL_90
            when 'straight_180', '180', 'straight', 'straight180'
              C::JOIN_TYPE_STRAIGHT_180
            when 'external_270', '270', 'external', 'external270'
              C::JOIN_TYPE_EXTERNAL_270
            when 'fabric_external', 'fabricexternal'
              C::JOIN_TYPE_FABRIC_EXTERNAL
            else
              C::JOIN_TYPE_INTERNAL_90
            end
          end

          def normalize_join_variant(raw)
            case raw.to_s.strip.downcase.tr(' ', '_')
            when 'quadrant', 'quadrant_profile', 'external_quadrant'
              C::JOIN_VARIANT_QUADRANT
            else
              C::JOIN_VARIANT_SQUARE_POST
            end
          end

          # Mating frame at A's tip: tip, outward, into_a, ya, xa (unit plan).
          def join_frame_at_end(wall_a, end_a)
            if defined?(StorageRoom) && StorageRoom.room?(wall_a)
              frame = StorageRoom.join_frame(wall_a, end_a)
              return frame if frame
            end
            end_a = end_a.to_sym == :left ? :left : :right
            tip = tip_world_for_end(wall_a, end_a)
            z = Floorspace.module_base_z(wall_a.model)
            tip = Geom::Point3d.new(tip.x, tip.y, z)
            xa = wall_a.transformation.xaxis
            ya = wall_a.transformation.yaxis
            begin
              xa.length = 1.0
              ya.length = 1.0
            rescue StandardError
              xa = Geom::Vector3d.new(-1, 0, 0)
              ya = Geom::Vector3d.new(0, -1, 0)
            end
            if end_a == :right
              outward = Geom::Vector3d.new(-xa.x, -xa.y, 0)
              into_a = Geom::Vector3d.new(xa.x, xa.y, 0)
            else
              outward = Geom::Vector3d.new(xa.x, xa.y, 0)
              into_a = Geom::Vector3d.new(-xa.x, -xa.y, 0)
            end
            {
              tip: tip,
              z: z,
              xa: xa,
              ya: ya,
              outward: outward,
              into_a: into_a,
              end_a: end_a
            }
          end

          # Plan dirs for each live join type (matches media/fabric/join-*-plan.png).
          # Returns [along_b, graphic_target_b] unit-ish vectors.
          # Straight 180 uses pose_straight_180_dynamic! (not these dirs) so Dynamic
          # always butts the opposite face of the single post from Static.
          def join_type_dirs(frame, join_type)
            ya = frame[:ya]
            into_a = frame[:into_a]
            outward = frame[:outward]
            case normalize_join_type(join_type)
            when C::JOIN_TYPE_STRAIGHT_180
              # Collinear: Dynamic continues past post; both graphics on +ya.
              [outward, ya]
            when C::JOIN_TYPE_EXTERNAL_270
              # External: B along −ya; post in re-entrant; graphics on outside
              # (A +ya + B outward wrap exterior corner of post).
              [
                Geom::Vector3d.new(-ya.x, -ya.y, 0),
                outward
              ]
            else
              # Internal 90: B along +ya; post outer corner; graphics inside (into_a).
              [ya, into_a]
            end
          end

          # Erase existing Fabric join instances near a world point (plan XY).
          # Square post origin ≈ join_centre; quadrant origin ≈ tip − ya×half —
          # callers pass tip + centre (+ corner) so Internal↔External and
          # square↔quadrant swaps replace rather than stack.
          def erase_fabric_joins_near!(model, centre, radius_mm: C::POST_MM * 1.5)
            return 0 unless model && centre
            r = radius_mm.to_f.mm
            removed = 0
            model.active_entities.grep(Sketchup::ComponentInstance).to_a.each do |ent|
              begin
                next unless ent && ent.valid?
                type = Attributes.get(
                  ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE
                ).to_s
                next unless type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN
                next unless ent.valid?
                origin = ent.transformation.origin
                dx = origin.x - centre.x
                dy = origin.y - centre.y
                next if Math.sqrt(dx * dx + dy * dy) > r
                next unless ent.valid?
                ent.erase!
                removed += 1
              rescue StandardError
                next
              end
            end
            removed
          rescue StandardError => e
            puts "[ISOframe][Fabric] erase_fabric_joins_near! failed: #{e.message}"
            0
          end

          # Drop the connector that belongs to this pair, even if a length change
          # has carried the corner away from where that post was placed.
          def erase_pair_joins!(model, wall_a, wall_b)
            return 0 unless model
            pa = persistent_id_str(wall_a)
            pb = persistent_id_str(wall_b)
            return 0 if pa.empty? || pb.empty?
            removed = 0
            model.active_entities.grep(Sketchup::ComponentInstance).to_a.each do |ent|
              begin
                next unless ent && ent.valid?
                type = Attributes.get(
                  ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE
                ).to_s
                next unless type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN
                a_pid = Attributes.get(ent, C::KEY_JOIN_WALL_A_PID, '').to_s
                b_pid = Attributes.get(ent, C::KEY_JOIN_WALL_B_PID, '').to_s
                next unless (a_pid == pa && b_pid == pb) || (a_pid == pb && b_pid == pa)
                ent.erase!
                removed += 1
              rescue StandardError
                next
              end
            end
            removed
          rescue StandardError
            0
          end

          # Clear every Fabric connector at this junction (tip / centre / optional
          # quadrant corner) before placing the replacement. One connector only.
          def replace_fabric_joins_at_junction!(model, *points)
            return 0 unless model
            total = 0
            points.compact.each do |pt|
              total += erase_fabric_joins_near!(model, pt)
            end
            total
          rescue StandardError => e
            puts "[ISOframe][Fabric] replace_fabric_joins_at_junction! failed: #{e.message}"
            0
          end

          # Straight 180: erase ALL Fabric joins tied to either wall (by PID) and
          # any join near either tip of either wall. Catches a stray connector
          # left on the far Midi tip (~900 mm from the real junction).
          # A selected connector cannot be erased inside the join operation:
          # SketchUp aborts the operation and the tool reports Fabric Join failed.
          def drop_selected_fabric_joins!(model)
            return 0 unless model && model.respond_to?(:selection)
            sel = model.selection
            return 0 unless sel && sel.respond_to?(:to_a) && sel.respond_to?(:remove)
            n = 0
            sel.to_a.each do |ent|
              next unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
              type = Attributes.get(
                ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE
              ).to_s
              next unless type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN
              sel.remove(ent)
              n += 1
            end
            n
          rescue StandardError
            0
          end

          def erase_straight_join_strays!(model, wall_a, wall_b, *extra_points)
            return 0 unless model
            total = 0
            drop_selected_fabric_joins!(model)
            wall_ids = []
            wall_ids << wall_a.entityID if wall_a && wall_a.respond_to?(:entityID)
            wall_ids << wall_b.entityID if wall_b && wall_b.respond_to?(:entityID)
            pids = []
            begin
              pids << persistent_id_str(wall_a) if wall_a && wall_a.valid?
              pids << persistent_id_str(wall_b) if wall_b && wall_b.valid?
            rescue StandardError
              pids = []
            end
            pids = pids.reject(&:empty?)
            model.active_entities.grep(Sketchup::ComponentInstance).to_a.each do |ent|
              begin
                next unless ent && ent.valid?
                type = Attributes.get(
                  ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE
                ).to_s
                next unless type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN
                next if wall_ids.include?(ent.entityID)
                a_pid = Attributes.get(ent, C::KEY_JOIN_WALL_A_PID, '').to_s
                b_pid = Attributes.get(ent, C::KEY_JOIN_WALL_B_PID, '').to_s
                linked = pids.any? { |p| p == a_pid || p == b_pid }
                next unless linked
                next unless ent.valid?
                drop_selected_fabric_joins!(model)
                ent.erase!
                total += 1
              rescue StandardError
                next
              end
            end
            tips = []
            [wall_a, wall_b].each do |w|
              begin
                next unless w && w.valid?
                tips << viewer_left_tip_world(w)
                tips << viewer_right_tip_world(w)
              rescue StandardError
                next
              end
            end
            tips.concat(extra_points.compact)
            tips.each do |pt|
              total += erase_fabric_joins_near!(model, pt, radius_mm: C::POST_MM * 1.5)
            end
            total
          rescue StandardError => e
            puts "[ISOframe][Fabric] erase_straight_join_strays! failed: #{e.message}"
            0
          end

          def entity_alive?(ent)
            ent && ent.respond_to?(:valid?) && ent.valid?
          rescue StandardError
            false
          end

          # Snapshot plan tip + axes so later erase cannot leave live SU refs.
          def snapshot_join_frame(frame)
            return nil unless frame && frame[:tip]
            tip = frame[:tip]
            xa = frame[:xa]
            ya = frame[:ya]
            outward = frame[:outward]
            {
              tip: Geom::Point3d.new(tip.x, tip.y, tip.z),
              z: tip.z,
              xa: Geom::Vector3d.new(xa.x, xa.y, 0),
              ya: Geom::Vector3d.new(ya.x, ya.y, 0),
              outward: Geom::Vector3d.new(outward.x, outward.y, 0)
            }
          rescue StandardError
            nil
          end

          # Shorter module's height key. Midi to Maxi uses Midi.
          # Super Maxi to Ultra Maxi uses Super Maxi.
          def join_min_height_key(wall_a, wall_b)
            ha = join_height_key(wall_a)
            hb = join_height_key(wall_b)
            post_tip_mm(ha) <= post_tip_mm(hb) ? ha : hb
          end

          def join_height_key(ent)
            if defined?(StorageRoom) && StorageRoom.room?(ent)
              key = Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, '').to_s
              return key if C::HEIGHTS_MM.key?(key)
              ret = StorageRoom.nested_return(ent) if StorageRoom.respond_to?(:nested_return)
              if ret && ret.valid? && defined?(LeftReturn)
                key = LeftReturn.height_key(ret).to_s
                return key if C::HEIGHTS_MM.key?(key)
              end
            end
            key = wall_height_key(ent)
            C::HEIGHTS_MM.key?(key) ? key : C::DEFAULT_HEIGHT
          rescue StandardError
            C::DEFAULT_HEIGHT
          end

          def persistent_id_str(ent)
            return '' unless ent && ent.valid?
            if ent.respond_to?(:persistent_id)
              ent.persistent_id.to_s
            else
              ent.entityID.to_s
            end
          rescue StandardError
            ent.respond_to?(:entityID) ? ent.entityID.to_s : ''
          end

          def find_fabric_wall_by_pid(model, pid_str)
            return nil if model.nil? || pid_str.nil? || pid_str.to_s.empty?
            want = pid_str.to_s
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent && ent.valid?
              next unless join_member?(ent)
              return ent if persistent_id_str(ent) == want
            end
            nil
          rescue StandardError
            nil
          end

          def fabric_join_kind(join)
            kind = Attributes.get(join, C::KEY_JOIN_KIND, '').to_s
            return C::JOIN_VARIANT_QUADRANT if kind == C::JOIN_VARIANT_QUADRANT.to_s ||
                                              kind == 'quadrant_profile'
            return C::JOIN_VARIANT_SQUARE_POST if kind == C::JOIN_VARIANT_SQUARE_POST.to_s ||
                                                 kind == 'square_post'
            name = join.definition.name.to_s
            return C::JOIN_VARIANT_QUADRANT if name.include?('Quadrant')
            C::JOIN_VARIANT_SQUARE_POST
          end

          def plan_distance(a, b)
            Math.hypot(a.x - b.x, a.y - b.y)
          end

          # Joins linked by stored wall PID or sitting near either tip of wall.
          def fabric_joins_for_wall(wall)
            return [] unless wall && wall.valid?
            model = wall.model
            pid = persistent_id_str(wall)
            tips = [join_member_tip_world(wall, :left), join_member_tip_world(wall, :right)]
            r = (C::POST_MM * 1.5).mm
            out = []
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent && ent.valid?
              type = Attributes.get(
                ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE
              ).to_s
              next unless type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN
              a_pid = Attributes.get(ent, C::KEY_JOIN_WALL_A_PID, '').to_s
              b_pid = Attributes.get(ent, C::KEY_JOIN_WALL_B_PID, '').to_s
              if !pid.empty? && (a_pid == pid || b_pid == pid)
                out << ent
                next
              end
              origin = ent.transformation.origin
              near = tips.any? { |t| plan_distance(origin, t) <= r }
              out << ent if near
            end
            out.uniq
          rescue StandardError => e
            puts "[ISOframe][Fabric] fabric_joins_for_wall failed: #{e.message}"
            []
          end

          # Resolve the other wall(s) at a join (stored PIDs, else proximity).
          def partner_walls_for_join(join, known_wall = nil)
            return [] unless join && join.valid?
            model = join.model
            walls = []
            [C::KEY_JOIN_WALL_A_PID, C::KEY_JOIN_WALL_B_PID].each do |key|
              w = find_fabric_wall_by_pid(model, Attributes.get(join, key, ''))
              walls << w if w && w.valid?
            end
            if walls.size < 2
              origin = join.transformation.origin
              r = (C::POST_MM * 2.0).mm
              model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
                next unless ent && ent.valid?
                next unless join_member?(ent)
                next if known_wall && ent.entityID == known_wall.entityID && walls.include?(known_wall)
                left = join_member_tip_world(ent, :left)
                right = join_member_tip_world(ent, :right)
                next unless left && right
                next unless plan_distance(origin, left) <= r || plan_distance(origin, right) <= r
                walls << ent unless walls.any? { |w| w.entityID == ent.entityID }
              end
            end
            walls.uniq
          rescue StandardError
            []
          end

          # Swap join definition to tip height for min_key; keep transform / kind.
          def resize_fabric_join_height!(join, min_key)
            return false unless join && join.valid?
            key = min_key.to_s
            key = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(key)
            tip_h = post_tip_mm(key)
            model = join.model
            kind = fabric_join_kind(join)
            defn = if kind == C::JOIN_VARIANT_QUADRANT
                     join_quadrant_definition!(model, tip_h)
                   else
                     join_post_definition!(model, tip_h)
                   end
            join.definition = defn
            Attributes.set(
              join, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, key
            )
            Attributes.set(join, C::KEY_JOIN_KIND, kind.to_s)
            Constraints.snap_floor_sitting_to_floor!(join)
            true
          rescue StandardError => e
            puts "[ISOframe][Fabric] resize_fabric_join_height! failed: #{e.message}"
            false
          end

          # After Frame Size / Height Width: every join on this wall → min tip.
          def sync_joins_for_wall_height!(wall)
            return 0 unless wall && wall.valid?
            n = 0
            fabric_joins_for_wall(wall).each do |join|
              partners = partner_walls_for_join(join, wall)
              partners << wall unless partners.any? { |w| w.entityID == wall.entityID }
              next if partners.empty?
              if partners.size >= 2
                min_key = join_min_height_key(partners[0], partners[1])
              else
                min_key = join_height_key(partners[0])
              end
              cur = Attributes.get(
                join, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, ''
              ).to_s
              # Always resize so definition tip matches even if KEY_HEIGHT was stale.
              want_tip = post_tip_mm(min_key).round
              def_name = join.definition.name.to_s
              floor_ok = kind != C::JOIN_VARIANT_QUADRANT || def_name.include?('SoftQuadrantFloor')
              already = (cur == min_key.to_s && def_name =~ /h#{want_tip}\b/ && floor_ok)
              next if already
              n += 1 if resize_fabric_join_height!(join, min_key)
            end
            n
          rescue StandardError => e
            puts "[ISOframe][Fabric] sync_joins_for_wall_height! failed: #{e.message}"
            0
          end

          # Origin so one local tip sits on mate_face and body mid is on +outward.
          # Prefers end_dynamic when that candidate is on the outward side.
          def origin_for_straight_opposite_face(mate_face, xb, width_len, outward, end_dynamic)
            z = mate_face.z
            origin_right = Geom::Point3d.new(mate_face.x, mate_face.y, z)
            mid_right = Geom::Point3d.new(
              origin_right.x + xb.x * (width_len * 0.5),
              origin_right.y + xb.y * (width_len * 0.5),
              z
            )
            side_right = (mid_right.x - mate_face.x) * outward.x +
                         (mid_right.y - mate_face.y) * outward.y

            origin_left = Geom::Point3d.new(
              mate_face.x - xb.x * width_len,
              mate_face.y - xb.y * width_len,
              z
            )
            mid_left = Geom::Point3d.new(
              origin_left.x + xb.x * (width_len * 0.5),
              origin_left.y + xb.y * (width_len * 0.5),
              z
            )
            side_left = (mid_left.x - mate_face.x) * outward.x +
                        (mid_left.y - mate_face.y) * outward.y

            prefer_right = end_dynamic.to_sym != :left
            if prefer_right
              return origin_right if side_right >= 0.0
              return origin_left if side_left >= 0.0
              origin_right
            else
              return origin_left if side_left >= 0.0
              return origin_right if side_right >= 0.0
              origin_left
            end
          end

          # Straight 180 only: Static stays; Dynamic translates/rotates (RH) so its
          # mating tip butts the Static tip. No 37 mm post and no gap.
          # v0.1.139 (Richard): Fabric Straight and Lumen Straight both use this.
          # The 37 mm post is Internal 90 and External 90 only.
          # Fabric size unchanged; graphic same side (+ya); never mirror.
          def pose_straight_180_dynamic!(static_wall, dynamic_wall,
                                         end_static: :right, end_dynamic: :right)
            return nil unless static_wall && static_wall.valid?
            return nil unless dynamic_wall && dynamic_wall.valid?
            return nil if static_wall.entityID == dynamic_wall.entityID

            end_static = end_static.to_sym == :left ? :left : :right
            end_dynamic = end_dynamic.to_sym == :left ? :left : :right
            frame = join_frame_at_end(static_wall, end_static)
            outward = Geom::Vector3d.new(frame[:outward].x, frame[:outward].y, 0)
            ya = Geom::Vector3d.new(frame[:ya].x, frame[:ya].y, 0)
            begin
              outward.length = 1.0
              ya.length = 1.0
            rescue StandardError
              outward = Geom::Vector3d.new(1, 0, 0)
              ya = Geom::Vector3d.new(0, -1, 0)
            end

            wb = wall_local_width_mm(dynamic_wall)
            tip = frame[:tip]
            z = frame[:z]

            # Frames meet. The mating face is the Static tip itself.
            mate_face = Geom::Point3d.new(tip.x, tip.y, z)

            xb, yb, zb = rh_wall_axes_for_graphic(outward, ya)
            return nil unless right_handed_axes?(xb, yb, zb)

            origin_b = origin_for_straight_opposite_face(
              mate_face, xb, wb.mm, outward, end_dynamic
            )
            dynamic_wall.transformation = Geom::Transformation.new(
              xb, yb, zb, origin_b
            )
            Constraints.snap_floor_sitting_to_floor!(dynamic_wall)

            # Nudge if mating tip drifted off the Static tip (Z snap only).
            left = viewer_left_tip_world(dynamic_wall)
            right = viewer_right_tip_world(dynamic_wall)
            d_left = Math.hypot(left.x - mate_face.x, left.y - mate_face.y)
            d_right = Math.hypot(right.x - mate_face.x, right.y - mate_face.y)
            mate_tip = d_left <= d_right ? left : right
            dx = mate_face.x - mate_tip.x
            dy = mate_face.y - mate_tip.y
            if Math.hypot(dx, dy) > 0.5.mm
              dynamic_wall.transform!(
                Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, 0))
              )
              Constraints.snap_floor_sitting_to_floor!(dynamic_wall)
            end

            mate_face
          end

          # Yaw 180° about vertical plan centre if graphic faces away from target.
          # Rotation only (det +1) — never scale −1 / mirror the Al frame.
          def ensure_graphic_faces_direction!(wall_b, target_dir)
            return false unless wall_b && wall_b.valid? && target_dir
            yb = wall_b.transformation.yaxis
            dot = yb.x * target_dir.x + yb.y * target_dir.y
            return false if dot >= 0.0

            left = viewer_left_tip_world(wall_b)
            right = viewer_right_tip_world(wall_b)
            cz = wall_b.transformation.origin.z
            centre = Geom::Point3d.new(
              (left.x + right.x) * 0.5,
              (left.y + right.y) * 0.5,
              cz
            )
            rot = Geom::Transformation.rotation(
              centre,
              Geom::Vector3d.new(0, 0, 1),
              Math::PI
            )
            wall_b.transform!(rot)
            Constraints.snap_floor_sitting_to_floor!(wall_b)
            true
          rescue StandardError => e
            puts "[ISOframe][Fabric] graphic yaw failed: #{e.message}"
            false
          end

          def ensure_graphic_faces_into_corner!(wall_b, into_a)
            ensure_graphic_faces_direction!(wall_b, into_a)
          end

          def standard_fabric_wall?(wall)
            return false unless wall && wall.valid? && wall.is_a?(Sketchup::ComponentInstance)
            return false if defined?(FixedFrame) && FixedFrame.fixed?(wall)
            return false if defined?(UniversalDoor) && UniversalDoor.door?(wall)
            return false if defined?(LeftReturn) && LeftReturn.return_module?(wall)
            type = Attributes.get(
              wall, ::ISOframe::StandDesigner::Constants::KEY_TYPE
            ).to_s
            type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL
          rescue StandardError
            false
          end

          def fabric_external_refusal(wall_a, wall_b)
            unless standard_fabric_wall?(wall_a) && standard_fabric_wall?(wall_b)
              return 'Fabric External is for standard fabric walls only.'
            end
            if rear_graphic_enabled?(wall_a) || rear_graphic_enabled?(wall_b)
              return 'Fabric External needs graphics on one side only.'
            end
            nil
          end

          # External corner of two standard fabric walls. Frames meet. No post.
          # Graphics stay on the outside faces and run on so they meet.
          def pose_fabric_external_dynamic!(wall_a, wall_b, end_a: :right, end_b: :right, storage_corner: false)
            return nil unless wall_a && wall_a.valid? && wall_b && wall_b.valid?
            return nil if wall_a.entityID == wall_b.entityID
            if storage_corner
              return nil if rear_graphic_enabled?(wall_a) || rear_graphic_enabled?(wall_b)
            else
              return nil if fabric_external_refusal(wall_a, wall_b)
            end

            end_a = end_a.to_sym == :left ? :left : :right
            end_b = end_b.to_sym == :left ? :left : :right
            frame = join_frame_at_end(wall_a, end_a)
            along, graphic_target = join_type_dirs(frame, C::JOIN_TYPE_EXTERNAL_270)
            begin
              along.length = 1.0
            rescue StandardError
              along = Geom::Vector3d.new(-frame[:ya].x, -frame[:ya].y, 0)
            end

            wb = wall_local_width_mm(wall_b)
            xb, yb, zb = rh_wall_axes_for_graphic(along, graphic_target)
            return nil unless right_handed_axes?(xb, yb, zb)

            mate_face = Geom::Point3d.new(frame[:tip].x, frame[:tip].y, frame[:z])
            origin_b = if end_b == :right
                         mate_face
                       else
                         Geom::Point3d.new(
                           mate_face.x - xb.x * wb.mm,
                           mate_face.y - xb.y * wb.mm,
                           frame[:z]
                         )
                       end
            mid = Geom::Point3d.new(
              origin_b.x + xb.x * (wb.mm * 0.5),
              origin_b.y + xb.y * (wb.mm * 0.5),
              frame[:z]
            )
            side = (mid.x - mate_face.x) * along.x + (mid.y - mate_face.y) * along.y
            if side < 0.0
              origin_b = if end_b == :right
                           Geom::Point3d.new(
                             mate_face.x - xb.x * wb.mm,
                             mate_face.y - xb.y * wb.mm,
                             frame[:z]
                           )
                         else
                           mate_face
                         end
            end

            wall_b.transformation = Geom::Transformation.new(xb, yb, zb, origin_b)
            Constraints.snap_floor_sitting_to_floor!(wall_b)

            left = viewer_left_tip_world(wall_b)
            right = viewer_right_tip_world(wall_b)
            d_left = Math.hypot(left.x - mate_face.x, left.y - mate_face.y)
            d_right = Math.hypot(right.x - mate_face.x, right.y - mate_face.y)
            mate_tip = d_left <= d_right ? left : right
            dx = mate_face.x - mate_tip.x
            dy = mate_face.y - mate_tip.y
            if Math.hypot(dx, dy) > 0.5.mm
              wall_b.transform!(
                Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, 0))
              )
              Constraints.snap_floor_sitting_to_floor!(wall_b)
            end

            # The two 37 mm corner posts must occupy the same square.
            # Looking at the secondary wall's front graphic: 18.5 mm left
            # (local +X) and 18.5 mm backwards (local −Y).
            half = C::HALF_POST_MM.mm
            left_dir = wall_b.transformation.xaxis
            back_dir = wall_b.transformation.yaxis
            begin
              left_dir.length = 1.0
              back_dir.length = 1.0
            rescue StandardError
              left_dir = Geom::Vector3d.new(1, 0, 0)
              back_dir = Geom::Vector3d.new(0, 1, 0)
            end
            wall_b.transform!(
              Geom::Transformation.translation(
                Geom::Vector3d.new(
                  left_dir.x * half - back_dir.x * half,
                  left_dir.y * half - back_dir.y * half,
                  0
                )
              )
            )
            Constraints.snap_floor_sitting_to_floor!(wall_b)
            mate_face
          end

          def mark_fabric_external_end!(wall, end_sym)
            return unless wall && wall.valid?
            key = end_sym.to_sym == :left ? C::KEY_FABRIC_EXT_LEFT : C::KEY_FABRIC_EXT_RIGHT
            Attributes.set(wall, key, '1')
          end

          def fabric_external_end?(wall, end_sym)
            return false unless wall && wall.valid?
            key = end_sym.to_sym == :left ? C::KEY_FABRIC_EXT_LEFT : C::KEY_FABRIC_EXT_RIGHT
            Attributes.get(wall, key, '').to_s == '1'
          end

          # Fabric External corners form one height. Square post, quadrant,
          # straight, and internal 90 junctions are not included.
          def fabric_external_connected_walls(wall)
            return [] unless wall && wall.valid?
            out = []
            seen = {}
            queue = [wall]
            until queue.empty?
              cur = queue.shift
              next unless cur && cur.valid?
              next if seen[cur.entityID]
              seen[cur.entityID] = true
              out << cur
              fabric_external_partners(cur).each { |partner| queue << partner }
            end
            out
          rescue StandardError => e
            puts "[ISOframe][Fabric] fabric external chain failed: #{e.message}"
            wall && wall.valid? ? [wall] : []
          end

          def fabric_external_partners(wall)
            return [] unless wall && wall.valid?
            model = wall.model
            return [] unless model
            out = []
            [:left, :right].each do |end_sym|
              next unless fabric_external_end?(wall, end_sym)
              tip = tip_world_for_end(wall, end_sym)
              next unless tip
              partner = nearest_fabric_external_wall(model, wall, tip)
              out << partner if partner
            end
            out.uniq { |ent| ent.entityID }
          end

          def nearest_fabric_external_wall(model, wall, tip)
            best = nil
            best_d = 50.mm
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless standard_fabric_wall?(ent)
              next if ent.entityID == wall.entityID
              [:left, :right].each do |end_sym|
                next unless fabric_external_end?(ent, end_sym)
                other = tip_world_for_end(ent, end_sym)
                next unless other
                d = plan_distance(tip, other)
                next if d > best_d
                best = ent
                best_d = d
              end
            end
            best
          end

          # After a rebuild the sheet is frame-sized again. Stretch the joined
          # ends so the outside graphics still meet.
          def reapply_fabric_external_graphics!(wall)
            return false unless wall && wall.valid?
            left = fabric_external_end?(wall, :left)
            right = fabric_external_end?(wall, :right)
            return false unless left || right
            wall.make_unique if wall.respond_to?(:make_unique)
            defn = wall.definition
            return false unless defn && defn.valid?
            width = wall_local_width_mm(wall)
            sheet = C::GRAPHIC_FRONT_CLEARANCE_MM + C::GRAPHIC_THICKNESS_MM
            x0 = right ? -sheet : 0.0
            x1 = left ? width + sheet : width
            front = find_front_graphic_group(defn)
            z_bot = C::GRAPHIC_Z_BOT_MM.mm
            z_top = (post_tip_mm(wall_height_key(wall)) + C::GRAPHIC_Z_BOT_MM).mm
            if front && front.bounds && !front.bounds.empty?
              z_bot = front.bounds.min.z
              z_top = front.bounds.max.z
            end
            remove_named_groups!(defn.entities, C::GROUP_GRAPHIC)
            add_graphic_panel!(defn.entities, x0.mm, x1.mm, z_bot, z_top, C::GROUP_GRAPHIC)
            true
          rescue StandardError => e
            puts "[ISOframe][Fabric] fabric external graphic failed: #{e.message}"
            false
          end

          # Pose Dynamic wall for a join type (no post). Returns join_centre or nil.
          # Static = wall_a (fixed). Dynamic = wall_b (moves).
          # Straight 180 → pose_straight_180_dynamic! (opposite-face rule).
          # Internal / External 90 paths unchanged: mate face from original `along`
          # so graphic flip cannot bury the connector under fabric.
          def pose_wall_for_join_type!(wall_a, wall_b, join_type, end_a: :right, end_b: :right)
            return nil unless wall_a && wall_a.valid? && wall_b && wall_b.valid?
            return nil if wall_a.entityID == wall_b.entityID
            type = normalize_join_type(join_type)
            if type == C::JOIN_TYPE_FABRIC_EXTERNAL
              return pose_fabric_external_dynamic!(
                wall_a, wall_b, end_a: end_a, end_b: end_b
              )
            end

            end_a = end_a.to_sym == :left ? :left : :right
            end_b = end_b.to_sym == :left ? :left : :right
            if defined?(StorageRoom) && StorageRoom.room?(wall_b)
              frame = join_frame_at_end(wall_a, end_a)
              return StorageRoom.pose_for_join!(wall_b, frame, type, end_b)
            end

            # Straight-only path — do not share Internal/External mate logic.
            if type == C::JOIN_TYPE_STRAIGHT_180
              return pose_straight_180_dynamic!(
                wall_a, wall_b, end_static: end_a, end_dynamic: end_b
              )
            end

            frame = join_frame_at_end(wall_a, end_a)
            half = C::HALF_POST_MM
            wb = wall_local_width_mm(wall_b)
            along, graphic_target = join_type_dirs(frame, type)
            begin
              along.length = 1.0
            rescue StandardError
              along = Geom::Vector3d.new(frame[:ya].x, frame[:ya].y, 0)
            end

            join_centre = Geom::Point3d.new(
              frame[:tip].x + frame[:outward].x * half.mm,
              frame[:tip].y + frame[:outward].y * half.mm,
              frame[:z]
            )

            xb, yb, zb = rh_wall_axes_for_graphic(along, graphic_target)
            return nil unless right_handed_axes?(xb, yb, zb)

            # Mate against the post face in the ORIGINAL along direction — never
            # the possibly-flipped xb (that buried the connector under fabric).
            mate_face = Geom::Point3d.new(
              join_centre.x + along.x * half.mm,
              join_centre.y + along.y * half.mm,
              frame[:z]
            )
            origin_b = if end_b == :right
                         mate_face
                       else
                         Geom::Point3d.new(
                           mate_face.x - xb.x * wb.mm,
                           mate_face.y - xb.y * wb.mm,
                           frame[:z]
                         )
                       end

            # If graphic flip reversed xb, selected-end placement can put the
            # body through the post. Keep graphic axes; swap which local end
            # sits on mate_face so the body stays on the +along side.
            mid = Geom::Point3d.new(
              origin_b.x + xb.x * (wb.mm * 0.5),
              origin_b.y + xb.y * (wb.mm * 0.5),
              frame[:z]
            )
            side = (mid.x - mate_face.x) * along.x + (mid.y - mate_face.y) * along.y
            if side < 0.0
              origin_b = if end_b == :right
                           Geom::Point3d.new(
                             mate_face.x - xb.x * wb.mm,
                             mate_face.y - xb.y * wb.mm,
                             frame[:z]
                           )
                         else
                           mate_face
                         end
            end

            wall_b.transformation = Geom::Transformation.new(xb, yb, zb, origin_b)
            Constraints.snap_floor_sitting_to_floor!(wall_b)
            join_centre
          end

          # Commit join of chosen type with 37mm square post.
          # Static = wall_a (fixed). Dynamic = wall_b (posed). One join instance.
          # Geometry locked — pose FIRST, then erase using Point3d snapshots only
          # (erase-before-pose / stale refs caused first-attempt join fail).
          def join_walls_at_type!(wall_a, wall_b, join_type: C::JOIN_TYPE_INTERNAL_90,
                                  end_a: :right, end_b: :right,
                                  join_variant: C::JOIN_VARIANT_SQUARE_POST)
            type = normalize_join_type(join_type)
            variant = normalize_join_variant(join_variant)
            return false unless entity_alive?(wall_a) && entity_alive?(wall_b)
            return false if wall_a.entityID == wall_b.entityID
            end_a = end_a.to_sym == :left ? :left : :right
            end_b = end_b.to_sym == :left ? :left : :right
            model = wall_a.model
            if defined?(StorageRoom) && (StorageRoom.room?(wall_a) || StorageRoom.room?(wall_b))
              unless type == C::JOIN_TYPE_STRAIGHT_180 || type == C::JOIN_TYPE_INTERNAL_90
                UI.messagebox('A storage room joins with a straight connection or an internal 90 only.')
                return false
              end
            end
            if type == C::JOIN_TYPE_FABRIC_EXTERNAL
              refusal = fabric_external_refusal(wall_a, wall_b)
              if refusal
                UI.messagebox(refusal)
                return false
              end
            end

            begin
              # Snapshot Static tip/axes as pure Point3d/Vector3d BEFORE pose/erase.
              frame = snapshot_join_frame(join_frame_at_end(wall_a, end_a))
              return false unless frame
              half_mm = C::HALF_POST_MM.mm
              tip = frame[:tip]
              quadrant_corner = Geom::Point3d.new(
                tip.x - frame[:ya].x * half_mm,
                tip.y - frame[:ya].y * half_mm,
                tip.z
              )
              opposite = Geom::Point3d.new(
                tip.x + frame[:outward].x * C::POST_MM.mm,
                tip.y + frame[:outward].y * C::POST_MM.mm,
                tip.z
              )

              # Pose Dynamic first — never erase before pose (first-attempt path).
              join_centre = pose_wall_for_join_type!(
                wall_a, wall_b, type, end_a: end_a, end_b: end_b
              )
              return false unless join_centre
              return false unless entity_alive?(wall_a) && entity_alive?(wall_b)
              join_centre = Geom::Point3d.new(
                join_centre.x, join_centre.y, join_centre.z
              )
              # Internal 90, external 90, and a straight butt leave no base
              # support in the junction. One that was already there is removed.
              clear_junction_supports!(wall_a, end_a)
              clear_junction_supports!(wall_b, end_b)

              # Re-read Static axes after pose for placement (live, not stale).
              place = snapshot_join_frame(join_frame_at_end(wall_a, end_a))
              place ||= frame

              # Erase AFTER pose, using Point3d snapshots only (no live tip refs).
              if type == C::JOIN_TYPE_FABRIC_EXTERNAL
                erase_straight_join_strays!(
                  model, wall_a, wall_b, join_centre, opposite, tip
                )
                mark_fabric_external_end!(wall_a, end_a)
                mark_fabric_external_end!(wall_b, end_b)
                reapply_fabric_external_graphics!(wall_a)
                reapply_fabric_external_graphics!(wall_b)
                if defined?(FrameSize)
                  FrameSize.sync_fabric_external_height!(wall_a, wall_height_key(wall_a))
                end
                return wall_b
              elsif type == C::JOIN_TYPE_STRAIGHT_180
                erase_straight_join_strays!(
                  model, wall_a, wall_b, join_centre, opposite, tip
                )
                # The moving wall is the result. A false reading from a just-erased
                # connector must not abort the butt that was just posed.
                return wall_b
              else
                erase_pair_joins!(model, wall_a, wall_b)
                replace_fabric_joins_at_junction!(
                  model, tip, join_centre, quadrant_corner
                )
              end
              return false unless entity_alive?(wall_a) && entity_alive?(wall_b)

              # Internal 90 and External 90 still place the 37 mm post (or the quadrant).

              min_key = join_min_height_key(wall_a, wall_b)
              tip_h = post_tip_mm(min_key)
              zb = Geom::Vector3d.new(0, 0, 1)
              use_quadrant = (type == C::JOIN_TYPE_EXTERNAL_270 &&
                              variant == C::JOIN_VARIANT_QUADRANT)
              if use_quadrant
                defn = join_quadrant_definition!(model, tip_h)
                # Placement math locked — only lifecycle/validation above.
                xq = Geom::Vector3d.new(place[:ya].x, place[:ya].y, 0)
                yq = Geom::Vector3d.new(place[:outward].x, place[:outward].y, 0)
                tr_j = Geom::Transformation.new(xq, yq, zb, quadrant_corner)
              else
                defn = join_post_definition!(model, tip_h)
                tr_j = Geom::Transformation.new(
                  place[:xa], place[:ya], zb, join_centre
                )
              end
              join = model.active_entities.add_instance(defn, tr_j)
              return false unless entity_alive?(join)
              join.name = C::JOIN_INSTANCE_NAME
              join_kind = use_quadrant ? C::JOIN_VARIANT_QUADRANT : C::JOIN_VARIANT_SQUARE_POST
              pid_a = entity_alive?(wall_a) ? persistent_id_str(wall_a) : ''
              pid_b = entity_alive?(wall_b) ? persistent_id_str(wall_b) : ''
              Attributes.set_many(join, {
                ::ISOframe::StandDesigner::Constants::KEY_RANGE =>
                  ::ISOframe::StandDesigner::Constants::RANGE_FABRIC,
                ::ISOframe::StandDesigner::Constants::KEY_TYPE =>
                  ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN,
                ::ISOframe::StandDesigner::Constants::KEY_HEIGHT => min_key.to_s,
                ::ISOframe::StandDesigner::Constants::KEY_FLOOR_SLIDE => '1',
                C::KEY_JOIN_WALL_A_PID => pid_a,
                C::KEY_JOIN_WALL_B_PID => pid_b,
                C::KEY_JOIN_KIND => join_kind.to_s
              })
              begin
                Constraints.mark_floor_slide!(join) if entity_alive?(join)
                Constraints.snap_floor_sitting_to_floor!(join) if entity_alive?(join)
              rescue StandardError
                nil
              end
              entity_alive?(join) ? join : false
            rescue StandardError => e
              puts "[ISOframe][Fabric] join_walls_at_type! failed: #{e.message}"
              false
            end
          end

          # Side feet and mid feet that sit on a joined end. The join itself
          # does not add one. Missing foot code must not fail the join.
          def clear_junction_supports!(wall, side)
            return unless wall && wall.valid?
            if defined?(SideFeet) && SideFeet.respond_to?(:remove_existing!)
              SideFeet.remove_existing!(wall.model, wall, side)
            end
            if defined?(MidFeet) && MidFeet.respond_to?(:remove_at_end!)
              MidFeet.remove_at_end!(wall, side)
            end
          rescue StandardError
            nil
          end

          # Back-compat wrappers.
          def join_walls_at_angle!(wall_a, wall_b, angle_deg: 90, end_a: :right, end_b: :right)
            type = case angle_deg.to_i
                   when 180 then C::JOIN_TYPE_STRAIGHT_180
                   when 270 then C::JOIN_TYPE_EXTERNAL_270
                   else C::JOIN_TYPE_INTERNAL_90
                   end
            join_walls_at_type!(
              wall_a, wall_b, join_type: type, end_a: end_a, end_b: end_b
            )
          end

          def join_walls_at_right_angle!(wall_a, wall_b, end_a: :right, end_b: :right)
            join_walls_at_type!(
              wall_a, wall_b,
              join_type: C::JOIN_TYPE_INTERNAL_90,
              end_a: end_a, end_b: end_b
            )
          end

          # Kept for older tests: snap raw deg to nearest live angle.
          def snap_join_angle_deg(raw_deg)
            a = raw_deg.to_f % 360.0
            a += 360.0 if a < 0.0
            best = 90
            best_d = 1.0e12
            C::JOIN_ANGLES_DEG.each do |cand|
              d = (a - cand).abs
              d = [d, 360.0 - d].min
              if d < best_d
                best_d = d
                best = cand
              end
            end
            best
          end

          def definition_name(width_mm, height_key)
            "#{C::DEFN_PREFIX} #{height_key} w#{width_mm.round}"
          end

          # Always rebuild — Frame Size make_unique can leave a def named w900
          # with a wider body; Place must never reuse that stale geometry.
          def definition_for!(model, width_mm, height_key)
            width = snap_width_mm(width_mm)
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            name = definition_name(width, hkey)
            defn = model.definitions[name]
            if defn.nil? || defn.image?
              defn = model.definitions.add(name)
            end
            rebuild!(defn, width, hkey)
            ensure_definition_name!(defn, width, hkey)
            defn
          end

          def ensure_definition_name!(defn, width_mm, height_key)
            return unless defn && defn.valid?
            want = definition_name(snap_width_mm(width_mm), height_key)
            defn.name = want if defn.name.to_s != want
          rescue StandardError => e
            puts "[ISOframe][Fabric] rename def failed: #{e.message}"
          end

          # Drop unused Fabric defs so a deleted resized wall cannot poison Place.
          def purge_unused_fabric_defs!(model)
            return unless model
            model.definitions.purge_unused
          rescue StandardError => e
            puts "[ISOframe][Fabric] purge_unused failed: #{e.message}"
          end

          # Post centres (mm): outer faces at 0 and width (true edge-to-edge).
          # Starter bay packs at viewer-LEFT (local width); extensions toward
          # viewer-RIGHT (local 0). First extension post is 900 mm from left edge.
          def post_centres_mm(width_mm)
            width = snap_width_mm(width_mm)
            segs = decompose_width_mm(width)
            half = C::HALF_POST_MM
            # Walk from left outer (local width) down to right outer (local 0).
            edges = [width.to_f]
            segs.each { |s| edges << (edges.last - s.to_f) }
            centres = []
            edges.each_with_index do |e, i|
              if i.zero?
                centres << (width - half)
              elsif i == edges.size - 1
                centres << half
              else
                centres << e
              end
            end
            centres.reverse # ascending local X for rebuild loops
          end

          def brace_z_list(height_key)
            C::BRACE_Z_MM[height_key.to_s] || C::BRACE_Z_MM[C::DEFAULT_HEIGHT]
          end

          def rebuild!(defn, width_mm, height_key)
            defn.entities.clear! if defn.entities.size > 0
            width = snap_width_mm(width_mm)
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            build_frame!(defn, width, hkey, post_centres_mm(width))
            drop_extra_super_maxi_braces!(defn, hkey)
            ensure_definition_name!(defn, width, hkey)
            ::ISOframe::StandDesigner::Geometry.soften_placed!(defn)
            defn
          end

          # Super Maxi keeps the 900 mm brace and the 2100 mm brace.
          # A brace sitting just below the upper brace is removed.
          def drop_extra_super_maxi_braces!(defn, height_key)
            return unless defn && height_key.to_s == 'super_maxi'
            return unless defined?(StorageDrawing) && StorageDrawing.respond_to?(:drop_unlisted_braces!)
            StorageDrawing.drop_unlisted_braces!(defn.entities, brace_z_list('super_maxi'))
          rescue StandardError => e
            puts "[ISOframe][Fabric] Super Maxi wall brace failed: #{e.message}"
            nil
          end

          # Same posts, rails, braces, feet, and fabric sheet as a fabric wall.
          # The width is the width he chose. It is not snapped up to 900 mm.
          def fixed_definition_name(width_mm, height_key)
            w = width_mm.to_f
            label = ((w - w.round).abs < 0.05) ? w.round.to_s : format('%.1f', w)
            "ISOframe Fixed Frame #{height_key} w#{label}"
          end

          def fixed_post_centres_mm(width_mm)
            width = width_mm.to_f
            half = C::HALF_POST_MM
            [half, width - half]
          end

          def definition_for_fixed!(model, width_mm, height_key)
            width = width_mm.to_f
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            name = fixed_definition_name(width, hkey)
            defn = model.definitions[name]
            defn = model.definitions.add(name) if defn.nil? || defn.image?
            rebuild_fixed!(defn, width, hkey)
            defn
          end

          def rebuild_fixed!(defn, width_mm, height_key)
            defn.entities.clear! if defn.entities.size > 0
            width = width_mm.to_f
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            build_frame!(defn, width, hkey, fixed_post_centres_mm(width))
            want = fixed_definition_name(width, hkey)
            defn.name = want if defn.name.to_s != want
            ::ISOframe::StandDesigner::Geometry.soften_placed!(defn)
            defn
          end

          def build_frame!(defn, width, hkey, centres)
            sole = C::GRAPHIC_Z_BOT_MM
            tip = post_tip_mm(hkey) + sole
            g_h = height_mm(hkey)
            z_bot = sole.mm
            # Same height as the metal frame: sole up to the post tip.
            z_top = tip.mm

            # Posts and the bottom rail sit on the round feet (sole = foot height).
            centres.each_with_index do |x_mm, i|
              add_post!(defn.entities, x_mm.mm, tip, "#{C::GROUP_POST}_#{i}")
            end
            x_left = centres.first
            x_right = centres.last
            add_top_rail!(defn.entities, x_left.mm, x_right.mm, tip, C::GROUP_RAIL_TOP)
            add_bottom_rail!(defn.entities, x_left.mm, x_right.mm, C::GROUP_RAIL_BOT)
            foot_centres_mm(width).each_with_index do |x_mm, i|
              add_foot!(defn.entities, x_mm, "#{C::GROUP_FOOT}_#{i}")
            end

            # Round braces between consecutive posts (length = centre span = bay−37).
            zs = brace_z_list(hkey)
            (0...(centres.size - 1)).each do |i|
              x0 = centres[i]
              x1 = centres[i + 1]
              zs.each_with_index do |z_mm, zi|
                next if z_mm >= tip
                add_brace!(
                  defn.entities,
                  x0.mm,
                  x1.mm,
                  z_mm,
                  "#{C::GROUP_BRACE}_#{i}_#{zi}"
                )
              end
            end

            # Fabric covers the metal frame: outer-to-outer (0 … width) and
            # sole up to the post tip. Thickness stays 2 mm, 1 mm off the frame.
            add_graphic_panel!(
              defn.entities,
              0.0,
              width.mm,
              z_bot,
              z_top,
              C::GROUP_GRAPHIC
            )
            defn
          end

          def add_post!(ents, x, tip_mm, name)
            half = C::HALF_POST_MM.mm
            sole = C::GRAPHIC_Z_BOT_MM.mm
            tip = tip_mm.mm
            add_box!(
              ents,
              Geom::Point3d.new(x - half, -half, sole),
              Geom::Point3d.new(x + half, half, tip),
              Sketchup::Color.new(*C::POST_RGB),
              name
            )
          end

          def add_top_rail!(ents, x_c0, x_c1, tip_mm, name)
            half = C::HALF_POST_MM.mm
            tip = tip_mm.mm
            rail = C::POST_MM.mm
            z0 = tip - rail
            z0 = 0 if z0 < 0
            add_box!(
              ents,
              Geom::Point3d.new(x_c0 - half, -half, z0),
              Geom::Point3d.new(x_c1 + half, half, tip),
              Sketchup::Color.new(*C::POST_RGB),
              name
            )
          end

          def add_bottom_rail!(ents, x_c0, x_c1, name)
            half = C::HALF_POST_MM.mm
            rail = C::POST_MM.mm
            sole = C::GRAPHIC_Z_BOT_MM.mm
            add_box!(
              ents,
              Geom::Point3d.new(x_c0 - half, -half, sole),
              Geom::Point3d.new(x_c1 + half, half, sole + rail),
              Sketchup::Color.new(*C::POST_RGB),
              name
            )
          end

          # Centres along the bottom-rail centreline. The first disc is 250 mm
          # from local x=0, then every 500 mm, and only while the disc stays
          # fully under the profile.
          def foot_centres_mm(width_mm)
            width = width_mm.to_f
            radius = C::FOOT_DIAMETER_MM / 2.0
            x = C::FOOT_START_MM.to_f
            pitch = C::FOOT_PITCH_MM.to_f
            xs = []
            while x <= width - radius + 0.5
              xs << x if x >= radius - 0.5
              x += pitch
            end
            xs
          end

          # 20 mm diameter, 10 mm tall, axis on the bottom-profile centreline (Y=0).
          # Local Z 0..foot height is the space under the lifted profile.
          def add_foot!(ents, x_mm, name)
            r = (C::FOOT_DIAMETER_MM / 2.0).mm
            z1 = C::FOOT_HEIGHT_MM.mm
            x = x_mm.to_f.mm
            n = C::FOOT_SEGMENTS
            ring0 = []
            ring1 = []
            n.times do |i|
              ang = (2.0 * Math::PI * i) / n
              dx = r * Math.cos(ang)
              dy = r * Math.sin(ang)
              ring0 << Geom::Point3d.new(x + dx, dy, 0.0)
              ring1 << Geom::Point3d.new(x + dx, dy, z1)
            end
            group = ents.add_group
            group.name = name
            color = Sketchup::Color.new(*C::POST_RGB)
            group.entities.add_face(ring0)
            group.entities.add_face(ring1.reverse)
            n.times do |i|
              j = (i + 1) % n
              group.entities.add_face(ring0[i], ring0[j], ring1[j], ring1[i])
            end
            group.entities.grep(Sketchup::Face).each do |f|
              f.material = color
              f.back_material = color
            end
            group
          rescue StandardError => e
            puts "[ISOframe][Fabric] add_foot! failed: #{e.message}"
            nil
          end

          # 12.5 mm round Al brace along +X at Z=z_mm, Y=0 (post plane centre).
          # Length = x1 − x0 (= module/bay width − 37 mm between end-post centres).
          def add_brace!(ents, x0, x1, z_mm, name)
            return if x1 <= x0
            r = (C::BRACE_DIAMETER_MM / 2.0).mm
            z = z_mm.to_f.mm
            y = 0.0
            n = C::BRACE_SEGMENTS
            ring0 = []
            ring1 = []
            n.times do |i|
              ang = (2.0 * Math::PI * i) / n
              dy = r * Math.cos(ang)
              dz = r * Math.sin(ang)
              ring0 << Geom::Point3d.new(x0, y + dy, z + dz)
              ring1 << Geom::Point3d.new(x1, y + dy, z + dz)
            end
            group = ents.add_group
            group.name = name
            color = Sketchup::Color.new(*C::BRACE_RGB)
            group.entities.add_face(ring0)
            group.entities.add_face(ring1.reverse)
            n.times do |i|
              j = (i + 1) % n
              group.entities.add_face(ring0[i], ring0[j], ring1[j], ring1[i])
            end
            group.entities.grep(Sketchup::Face).each do |f|
              f.material = color
              f.back_material = color
            end
            group
          rescue StandardError => e
            puts "[ISOframe][Fabric] add_brace! failed: #{e.message}"
            nil
          end

          def add_graphic_panel!(ents, x0, x1, z_bot, z_top, name)
            return if x1 <= x0 || z_top <= z_bot
            y0 = C::HALF_POST_MM.mm + C::GRAPHIC_FRONT_CLEARANCE_MM.mm
            y1 = y0 + C::GRAPHIC_THICKNESS_MM.mm
            add_box!(
              ents,
              Geom::Point3d.new(x0, y0, z_bot),
              Geom::Point3d.new(x1, y1, z_top),
              Sketchup::Color.new(*C::GRAPHIC_RGB),
              name
            )
          rescue StandardError => e
            puts "[ISOframe][Fabric] add_graphic_panel! failed: #{e.message}"
          end

          # Rear sheet fallback: same X/Z span as front; on local −Y back face.
          def add_rear_graphic_panel!(ents, x0, x1, z_bot, z_top, name = C::GROUP_GRAPHIC_REAR)
            return if x1 <= x0 || z_top <= z_bot
            y_inner = -(C::HALF_POST_MM.mm + C::GRAPHIC_FRONT_CLEARANCE_MM.mm)
            y_outer = y_inner - C::GRAPHIC_THICKNESS_MM.mm
            add_box!(
              ents,
              Geom::Point3d.new(x0, y_outer, z_bot),
              Geom::Point3d.new(x1, y_inner, z_top),
              Sketchup::Color.new(*C::GRAPHIC_RGB),
              name
            )
          rescue StandardError => e
            puts "[ISOframe][Fabric] add_rear_graphic_panel! failed: #{e.message}"
          end

          def remove_named_groups!(ents, name)
            return unless ents
            ents.grep(Sketchup::Group).to_a.each do |g|
              next unless g && g.valid?
              g.erase! if g.name.to_s == name.to_s
            end
          rescue StandardError => e
            puts "[ISOframe][Fabric] remove_named_groups! failed: #{e.message}"
          end

          def rear_graphic_enabled?(wall)
            return false unless wall && wall.valid?
            v = Attributes.get(wall, C::KEY_FABRIC_REAR_GRAPHIC, '').to_s
            v == '1' || v.downcase == 'true'
          end

          # Find front graphic group in definition entities (local +Y face).
          def find_front_graphic_group(defn)
            return nil unless defn && defn.valid?
            defn.entities.grep(Sketchup::Group).find do |g|
              g && g.valid? && g.name.to_s == C::GROUP_GRAPHIC.to_s
            end
          rescue StandardError
            nil
          end

          # Place rear as exact Y-mirror of front bounds across local XZ (Y=0).
          # Forces rear onto wall back face every time (fixes intermittent 90°).
          def add_rear_from_front_bounds!(ents, front)
            return false unless ents && front && front.valid?
            bb = front.bounds
            return false if bb.empty?
            # Mirror Y: front [ymin,ymax] → rear [-ymax,-ymin] (back face).
            add_box!(
              ents,
              Geom::Point3d.new(bb.min.x, -bb.max.y, bb.min.z),
              Geom::Point3d.new(bb.max.x, -bb.min.y, bb.max.z),
              Sketchup::Color.new(*C::GRAPHIC_RGB),
              C::GROUP_GRAPHIC_REAR
            )
            true
          rescue StandardError => e
            puts "[ISOframe][Fabric] add_rear_from_front_bounds! failed: #{e.message}"
            false
          end

          def ensure_rear_graphic_on_definition!(defn, width_mm, height_key)
            return false unless defn && defn.valid?
            if defined?(LeftReturn) && defn.name.to_s.start_with?(LeftReturn::DEFN_PREFIX)
              return false
            end
            # A fixed frame keeps the width it was placed at. A fabric wall still snaps.
            width = if defn.name.to_s.start_with?('ISOframe Fixed Frame')
                      width_mm.to_f
                    else
                      snap_width_mm(width_mm)
                    end
            hkey = height_key.to_s
            hkey = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(hkey)
            sole = C::GRAPHIC_Z_BOT_MM
            z_bot = sole.mm
            z_top = (post_tip_mm(hkey) + sole).mm
            remove_named_groups!(defn.entities, C::GROUP_GRAPHIC_REAR)
            front = find_front_graphic_group(defn)
            ok = if front
                   add_rear_from_front_bounds!(defn.entities, front)
                 else
                   false
                 end
            unless ok
              add_rear_graphic_panel!(
                defn.entities, 0.0, width.mm, z_bot, z_top, C::GROUP_GRAPHIC_REAR
              )
            end
            true
          rescue StandardError => e
            puts "[ISOframe][Fabric] ensure_rear_graphic_on_definition! failed: #{e.message}"
            false
          end

          # Select wall → add/replace one rear graphic (same size as front). Front unchanged.
          def place_rear_graphic!(wall)
            return false unless wall && wall.valid?
            if defined?(LeftReturn) && LeftReturn.return_module?(wall)
              return false
            end
            wall.make_unique if wall.respond_to?(:make_unique)
            # Re-fetch definition after make_unique (shared-def race → wrong axes).
            defn = wall.definition
            return false unless defn && defn.valid?
            width = wall_local_width_mm(wall)
            hkey = wall_height_key(wall)
            ok = ensure_rear_graphic_on_definition!(defn, width, hkey)
            return false unless ok
            Attributes.set(wall, C::KEY_FABRIC_REAR_GRAPHIC, '1')
            Attributes.set(
              wall,
              ::ISOframe::StandDesigner::Constants::KEY_TYPE,
              ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL
            )
            Attributes.set(
              wall,
              ::ISOframe::StandDesigner::Constants::KEY_RANGE,
              ::ISOframe::StandDesigner::Constants::RANGE_FABRIC
            )
            true
          rescue StandardError => e
            puts "[ISOframe][Fabric] place_rear_graphic! failed: #{e.message}"
            false
          end

          # Remove rear sheet and clear flag (toggle off).
          def remove_rear_graphic!(wall)
            return false unless wall && wall.valid?
            wall.make_unique if wall.respond_to?(:make_unique)
            defn = wall.definition
            return false unless defn && defn.valid?
            remove_named_groups!(defn.entities, C::GROUP_GRAPHIC_REAR)
            Attributes.set(wall, C::KEY_FABRIC_REAR_GRAPHIC, '0')
            true
          rescue StandardError => e
            puts "[ISOframe][Fabric] remove_rear_graphic! failed: #{e.message}"
            false
          end

          # Toggle: has rear → remove; else → place same-size rear.
          def toggle_rear_graphic!(wall)
            return false unless wall && wall.valid?
            if defined?(LeftReturn) && LeftReturn.return_module?(wall)
              return false
            end
            if rear_graphic_enabled?(wall)
              remove_rear_graphic!(wall)
            else
              place_rear_graphic!(wall)
            end
          end

          def add_box!(ents, pmin, pmax, color, name)
            group = ents.add_group
            group.name = name
            x0, y0, z0 = pmin.x, pmin.y, pmin.z
            x1, y1, z1 = pmax.x, pmax.y, pmax.z
            z0 = 0 if z0 < 0
            z1 = 0 if z1 < 0
            return group if z1 <= z0
            bot = [
              Geom::Point3d.new(x0, y0, z0),
              Geom::Point3d.new(x1, y0, z0),
              Geom::Point3d.new(x1, y1, z0),
              Geom::Point3d.new(x0, y1, z0)
            ]
            top = [
              Geom::Point3d.new(x0, y0, z1),
              Geom::Point3d.new(x1, y0, z1),
              Geom::Point3d.new(x1, y1, z1),
              Geom::Point3d.new(x0, y1, z1)
            ]
            faces = []
            faces << group.entities.add_face(bot[0], bot[1], bot[2], bot[3])
            faces << group.entities.add_face(top[0], top[3], top[2], top[1])
            4.times do |i|
              j = (i + 1) % 4
              faces << group.entities.add_face(bot[i], bot[j], top[j], top[i])
            end
            faces.compact.each do |f|
              next unless f
              f.material = color
              f.back_material = color
            end
            group
          rescue StandardError => e
            puts "[ISOframe][Fabric] add_box! failed: #{e.message}"
            group
          end

          def wall_local_width_mm(inst)
            Attributes.get(inst, ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM, C::STARTER_WIDTH_MM).to_f
          end

          def wall_height_key(inst)
            Attributes.get(inst, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, C::DEFAULT_HEIGHT).to_s
          end
        end
      end
    end
  end
end
