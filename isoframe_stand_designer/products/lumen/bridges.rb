# frozen_string_literal: true
# Lumen ↔ Fabric and Fabric ↔ Wave (v0.1.139). Products::Lumen only.
#
# Lumen to Fabric uses the Fabric-to-Fabric join. Straight has no post: the
# frames meet. Internal 90 keeps the 37 mm post. External 90 is not offered.
# An 18.5 mm shift after that pose puts the 74 mm Lumen front on the 37 mm
# Fabric front so the sheets share one plane.
#   Either free end. First click stays, second click moves, as Fabric to Fabric
#   does. A Lumen chain stays one piece when that Lumen is the wall that moves.
# Fabric to Wave: Straight, Internal 90 and External 90. The Wave post keeps the
#   same 18.5 mm graphic strip as a Lumen dock (bottom 10 mm up, Wave graphic
#   plane) on every one of those. The Fabric aluminium meets that post face
#   (clearance zero). The strip goes when either module goes. The Fabric row
#   follows a Wave flex, including an external corner, because the pose is
#   rebuilt from the Wave end frame (that frame already includes the flex yaw).
#
# External 90 uses the same directions Fabric already publishes for its own
# external corner (the moving wall runs along −front, its graphic faces
# outward). v0.1.139 edits two Fabric functions, and only for Straight:
# pose_straight_180_dynamic! (frames meet) and join_walls_at_type! (no post
# on Straight). Wave flex, chains, feet and the Lumen Internal 90 functions
# are not edited.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module Bridges
          module_function

          G = Products::Lumen::Geometry
          D = Products::Lumen::Docking
          CH = Products::Lumen::Chains
          C = Products::Lumen::Constants
          FC = Products::Fabric::Constants
          SD = ::ISOframe::StandDesigner::Constants

          STRAIGHT = :straight
          INTERNAL = :internal_90
          EXTERNAL = :external_90

          TYPE_STRIP = 'bridge_wave_strip'
          KEY_WAVE = 'bridge_wave_pid'
          KEY_FABRIC = 'bridge_fabric_pid'
          KEY_WAVE_END = 'bridge_wave_end'
          KEY_FABRIC_END = 'bridge_fabric_end'
          KEY_KIND = 'bridge_kind'
          # One link per end, on both the Lumen module and the Fabric wall.
          # Value: "pid|their_end|kind"
          KEY_LUMEN_LEFT = 'bridge_lumen_left'
          KEY_LUMEN_RIGHT = 'bridge_lumen_right'
          KEY_FABRIC_LEFT = 'bridge_fabric_left'
          KEY_FABRIC_RIGHT = 'bridge_fabric_right'

          def frames
            @frames ||= {}
          end

          def poses
            @poses ||= {}
          end

          # ------------------------------------------------------------------
          # What is what
          # ------------------------------------------------------------------
          def fabric_wall?(ent)
            G.entity_alive?(ent) && ent.is_a?(Sketchup::ComponentInstance) &&
              Attributes.get(ent, SD::KEY_TYPE).to_s == SD::TYPE_FABRIC_WALL
          end

          def lumen?(ent)
            G.lumen_module?(ent)
          end

          def wave?(ent)
            D.wave_module?(ent)
          end

          def cross?(a, b)
            (fabric_wall?(a) && (lumen?(b) || wave?(b))) ||
              (fabric_wall?(b) && (lumen?(a) || wave?(a)))
          end

          def fabric_width_mm(wall)
            Attributes.get(wall, SD::KEY_FABRIC_WIDTH_MM, FC::STARTER_WIDTH_MM).to_f
          end

          def alu_half_mm(wall)
            fabric_wall?(wall) ? FC::HALF_POST_MM : C::HALF_DEPTH_MM
          end

          def pid(ent)
            G.persistent_id_str(ent)
          end

          def find_pid(model, pid_str)
            return nil if model.nil? || pid_str.to_s.empty?
            model.active_entities.grep(Sketchup::ComponentInstance).find do |e|
              G.entity_alive?(e) && pid(e) == pid_str.to_s
            end
          end

          def instances(model)
            model.active_entities.grep(Sketchup::ComponentInstance)
          end

          # ------------------------------------------------------------------
          # Join type. Lumen↔Fabric has no External 90. Fabric↔Wave has all three.
          # ------------------------------------------------------------------
          def kind_for(pair, raw)
            s = raw.to_s.strip.downcase.tr(' ', '_')
            external = s.include?('external') || s.include?('270')
            internal = !external && (s.include?('internal') || s == '90')
            straight = s.include?('straight') || s.include?('180')
            if pair == :lumen_fabric
              return nil if external
              return INTERNAL if internal
              STRAIGHT
            end
            return EXTERNAL if external
            return STRAIGHT if straight
            INTERNAL
          end

          # ------------------------------------------------------------------
          # Ends and frames
          # ------------------------------------------------------------------
          def neg(v)
            Geom::Vector3d.new(-v.x, -v.y, -v.z)
          end

          def add(pt, v1, mm1, v2 = nil, mm2 = 0.0)
            x = pt.x + v1.x * mm1.to_f.mm
            y = pt.y + v1.y * mm1.to_f.mm
            if v2
              x += v2.x * mm2.to_f.mm
              y += v2.y * mm2.to_f.mm
            end
            Geom::Point3d.new(x, y, pt.z)
          end

          def tip_of(wall, end_sym)
            return D.tip_for_end(wall, end_sym) if wave?(wall) || lumen?(wall)
            fabric_tip(wall, end_sym)
          end

          def fabric_tip(wall, end_sym)
            x = end_sym.to_sym == :left ? fabric_width_mm(wall) : 0.0
            wall.transformation.apply(Geom::Point3d.new(x.mm, 0, 0))
          end

          def fabric_nearest_end(wall, point)
            return :right unless wall && point
            dl = fabric_tip(wall, :left).distance(point)
            dr = fabric_tip(wall, :right).distance(point)
            dl <= dr ? :left : :right
          rescue StandardError
            :right
          end

          # Fabric tip frame: origin on the outer face (centre line), axes = the
          # wall axes. :right outward is −X; :left outward is +X (same as Fabric).
          def fabric_frame(wall, end_sym)
            end_sym = end_sym.to_sym == :left ? :left : :right
            tr = wall.transformation
            xa = D.unit(tr.xaxis)
            ya = D.unit(tr.yaxis)
            za = D.unit(tr.zaxis)
            raw = fabric_tip(wall, end_sym)
            z = Floorspace.module_base_z(wall.model)
            tip = Geom::Point3d.new(raw.x, raw.y, z)
            outward = end_sym == :right ? neg(xa) : xa
            {
              tip: tip, xa: xa, ya: ya, za: za, outward: outward, into: neg(outward),
              frame: Geom::Transformation.new(xa, ya, za, tip)
            }
          end

          # RH axes, local +X along `along`, then a 180° yaw (flip X and Y, still
          # right-handed) so local +Y faces `graphic`. Same construction Fabric
          # uses; not a call into the locked join.
          def axes_for(along, graphic)
            xb = D.unit(Geom::Vector3d.new(along.x, along.y, 0))
            zb = Geom::Vector3d.new(0, 0, 1)
            yb = zb.cross(xb)
            yb = D.unit(yb)
            if yb.x * graphic.x + yb.y * graphic.y < 0.0
              xb = Geom::Vector3d.new(-xb.x, -xb.y, 0)
              yb = Geom::Vector3d.new(-yb.x, -yb.y, 0)
            end
            [xb, yb, zb]
          end

          # Put `end_sym` on `mate` and keep the body on the +along side.
          def place_wall(width_mm, end_sym, mate, along, graphic)
            xb, yb, zb = axes_for(along, graphic)
            w = width_mm.to_f.mm
            right = end_sym.to_sym != :left
            origin = if right
                       mate
                     else
                       Geom::Point3d.new(mate.x - xb.x * w, mate.y - xb.y * w, mate.z)
                     end
            mid = Geom::Point3d.new(origin.x + xb.x * w * 0.5, origin.y + xb.y * w * 0.5, mate.z)
            side = (mid.x - mate.x) * along.x + (mid.y - mate.y) * along.y
            if side < 0.0
              origin = if right
                         Geom::Point3d.new(mate.x - xb.x * w, mate.y - xb.y * w, mate.z)
                       else
                         mate
                       end
            end
            Geom::Transformation.new(xb, yb, zb, origin)
          end

          # Fabric pose from a Wave end frame. Straight continues out. Internal
          # runs along the graphic front and faces back into the wall. External
          # runs along −front and faces outward. The mating face is the Wave
          # post face (half a post, 18.5 mm) so the aluminium clearance is zero.
          def fabric_from_wave(wave, wave_end, fabric, fabric_end, kind)
            fr = D.end_frame(wave, wave_end)
            outward = wave_end.to_sym == :right ? neg(fr[:xa]) : fr[:xa]
            ya = fr[:ya]
            along, graphic = case kind
                             when INTERNAL then [ya, neg(outward)]
                             when EXTERNAL then [neg(ya), outward]
                             else [outward, ya]
                             end
            mate = add(fr[:tip], along, FC::HALF_POST_MM)
            place_wall(fabric_width_mm(fabric), fabric_end, mate, along, graphic)
          end

          # Lumen pose from a Fabric end frame. Straight: tips meet, centre line
          # shifted so both sheets and both aluminium faces land on each other.
          # Internal 90: Lumen runs along the Fabric front, its end face on the
          # Fabric post face, its own post face on the Fabric end. No strip.
          def lumen_from_fabric(fabric, fabric_end, lumen, lumen_end, kind)
            fr = fabric_frame(fabric, fabric_end)
            if kind == INTERNAL
              mate = add(fr[:tip], fr[:outward], alu_half_mm(lumen), fr[:ya], alu_half_mm(fabric))
              along = fr[:ya]
              graphic = fr[:into]
            else
              shift = alu_half_mm(lumen) - alu_half_mm(fabric)
              mate = add(fr[:tip], fr[:ya], -shift)
              along = fr[:outward]
              graphic = fr[:ya]
            end
            place_wall(G.wall_width_mm(lumen), lumen_end, mate, along, graphic)
          end

          # ------------------------------------------------------------------
          # Rows
          # ------------------------------------------------------------------
          def fabric_walls(model)
            instances(model).select { |e| fabric_wall?(e) }
          end

          def fabric_row(model, wall)
            tol = SD::POST_JOIN_TOL_MM.mm
            row = [wall]
            changed = true
            while changed
              changed = false
              fabric_walls(model).each do |other|
                next if row.any? { |r| r.entityID == other.entityID }
                hit = row.any? do |r|
                  %i[left right].any? do |ea|
                    ta = fabric_tip(r, ea)
                    %i[left right].any? { |eb| fabric_tip(other, eb).distance(ta) <= tol }
                  end
                end
                next unless hit
                row << other
                changed = true
              end
            end
            pids = row.map { |w| pid(w) }
            instances(model).each do |ent|
              next unless G.entity_alive?(ent)
              next unless Attributes.get(ent, SD::KEY_TYPE).to_s == SD::TYPE_FABRIC_JOIN
              a = Attributes.get(ent, FC::KEY_JOIN_WALL_A_PID, '').to_s
              b = Attributes.get(ent, FC::KEY_JOIN_WALL_B_PID, '').to_s
              row << ent if pids.include?(a) || pids.include?(b)
            end
            row
          rescue StandardError
            [wall]
          end

          def move_members!(members, leader, target)
            old = leader.transformation
            leader.transformation = target
            begin
              Constraints.snap_floor_sitting_to_floor!(leader)
            rescue StandardError
              nil
            end
            delta = leader.transformation * old.inverse
            members.each do |m|
              next if !G.entity_alive?(m) || m.equal?(leader)
              m.transform!(delta)
            end
            true
          end

          def move_lumen!(model, lumen, target)
            graph = CH.build_graph(model)
            group = CH.component(graph, lumen)
            D.move_lumen_group!(graph, group, lumen, target)
            group
          end

          def move_wave_frame!(model, wave, wave_end, desired_frame)
            current = D.end_frame(wave, wave_end)[:frame]
            delta = desired_frame * current.inverse
            D.wave_row(model, wave).each { |m| m.transform!(delta) if G.entity_alive?(m) }
            true
          end

          # Frame origin is the tip. :right tip is the instance origin; :left tip
          # is one width along +X.
          def fabric_transform_for_frame(fabric, fabric_end, desired_frame)
            return desired_frame unless fabric_end.to_sym == :left
            w = fabric_width_mm(fabric).mm
            desired_frame * Geom::Transformation.translation(Geom::Vector3d.new(-w, 0, 0))
          end

          # ------------------------------------------------------------------
          # Strips (Fabric ↔ Wave only). Separate type so the Lumen strip
          # clean-up does not treat a Fabric partner as a missing Lumen.
          # ------------------------------------------------------------------
          def strip?(ent)
            G.entity_alive?(ent) && ent.is_a?(Sketchup::ComponentInstance) &&
              Attributes.get(ent, SD::KEY_TYPE).to_s == TYPE_STRIP
          end

          def strips(model)
            instances(model).select { |e| strip?(e) }
          end

          def strip_wave_end(strip)
            Attributes.get(strip, KEY_WAVE_END, 'right').to_s == 'left' ? :left : :right
          end

          def strip_fabric_end(strip)
            Attributes.get(strip, KEY_FABRIC_END, 'right').to_s == 'left' ? :left : :right
          end

          def strip_kind(strip)
            k = Attributes.get(strip, KEY_KIND, STRAIGHT.to_s).to_s
            return EXTERNAL if k == EXTERNAL.to_s
            return INTERNAL if k == INTERNAL.to_s
            STRAIGHT
          end

          def erase_strip!(strip)
            strip.erase! if G.entity_alive?(strip)
          rescue StandardError
            nil
          end

          def build_strip!(model, wave, wave_end, fabric, fabric_end, kind)
            strips(model).each do |s|
              wave_hit = Attributes.get(s, KEY_WAVE, '').to_s == pid(wave) &&
                         strip_wave_end(s) == wave_end
              fab_hit = Attributes.get(s, KEY_FABRIC, '').to_s == pid(fabric)
              erase_strip!(s) if wave_hit || fab_hit
            end
            defn = D.strip_definition!(model, D.wave_height_key(wave))
            inst = model.active_entities.add_instance(defn, D.strip_pose(wave, wave_end))
            inst.name = C::WAVE_STRIP_INSTANCE_NAME
            Attributes.set_many(inst, {
              SD::KEY_RANGE => C::RANGE_LUMEN,
              SD::KEY_TYPE => TYPE_STRIP,
              SD::KEY_HEIGHT => D.wave_height_key(wave).to_s,
              KEY_WAVE => pid(wave),
              KEY_FABRIC => pid(fabric),
              KEY_WAVE_END => wave_end.to_s,
              KEY_FABRIC_END => fabric_end.to_s,
              KEY_KIND => kind.to_s
            })
            inst
          end

          def refresh_strip!(strip, wave, wave_end)
            defn = D.strip_definition!(wave.model, D.wave_height_key(wave))
            strip.definition = defn unless strip.definition.equal?(defn)
            want = D.strip_pose(wave, wave_end)
            strip.transformation = want unless D.pose_close?(strip.transformation, want) &&
                                              strip.transformation.origin.distance(want.origin) < 0.01.mm
          end

          def strip_state(model, strip)
            wave = find_pid(model, Attributes.get(strip, KEY_WAVE, ''))
            fabric = find_pid(model, Attributes.get(strip, KEY_FABRIC, ''))
            return :orphan unless wave?(wave) && fabric_wall?(fabric)
            wend = strip_wave_end(strip)
            target = fabric_from_wave(wave, wend, fabric, strip_fabric_end(strip), strip_kind(strip))
            return :orphan unless D.pose_close?(fabric.transformation, target)
            want = D.strip_pose(wave, wend)
            defn = D.strip_definition_name(D.wave_height_key(wave))
            current = D.pose_close?(strip.transformation, want) && strip.definition.name.to_s == defn
            current ? :ok : :refresh
          rescue StandardError
            :orphan
          end

          def sync!(model, erase: true)
            strips(model).each do |s|
              case strip_state(model, s)
              when :refresh
                wave = find_pid(model, Attributes.get(s, KEY_WAVE, ''))
                refresh_strip!(s, wave, strip_wave_end(s)) if wave
              when :orphan
                erase_strip!(s) if erase
              end
            end
            true
          end

          # ------------------------------------------------------------------
          # Lumen ↔ Fabric links (attributes, no geometry)
          # ------------------------------------------------------------------
          def link_key(side, end_sym)
            left = end_sym.to_sym == :left
            if side == :lumen
              left ? KEY_LUMEN_LEFT : KEY_LUMEN_RIGHT
            else
              left ? KEY_FABRIC_LEFT : KEY_FABRIC_RIGHT
            end
          end

          def write_link!(ent, side, end_sym, other_pid, other_end, kind)
            Attributes.set(ent, link_key(side, end_sym), "#{other_pid}|#{other_end}|#{kind}")
          end

          def read_link(ent, end_sym, side)
            raw = Attributes.get(ent, link_key(side, end_sym), '').to_s
            return nil if raw.empty?
            pid_s, other_end, kind = raw.split('|')
            return nil if pid_s.to_s.empty?
            k = kind.to_s == INTERNAL.to_s ? INTERNAL : STRAIGHT
            { pid: pid_s, end: other_end.to_s == 'left' ? :left : :right, kind: k }
          end

          def lumen_links(model)
            out = []
            instances(model).each do |lum|
              next unless lumen?(lum)
              %i[left right].each do |en|
                info = read_link(lum, en, :lumen)
                next unless info
                fab = find_pid(model, info[:pid])
                next unless fabric_wall?(fab)
                out << { lumen: lum, lumen_end: en, fabric: fab, fabric_end: info[:end], kind: info[:kind] }
              end
            end
            out
          end

          def clear_link!(ent, side, end_sym)
            Attributes.set(ent, link_key(side, end_sym), '')
          rescue StandardError
            nil
          end

          # ------------------------------------------------------------------
          # Join
          # ------------------------------------------------------------------
          def end_busy?(model, wall, end_sym, ignore)
            tip = tip_of(wall, end_sym)
            tol = SD::POST_JOIN_TOL_MM.mm
            instances(model).any? do |other|
              next false if !G.entity_alive?(other) || other.equal?(wall)
              next false if ignore && other.equal?(ignore)
              next false unless fabric_wall?(other) || lumen?(other) || wave?(other)
              %i[left right].any? do |e|
                tip_of(other, e).distance(tip) <= tol
              end
            end
          rescue StandardError
            false
          end

          def resolve_end(model, wall, end_sym, ignore)
            end_sym = end_sym.to_sym == :left ? :left : :right
            return end_sym unless end_busy?(model, wall, end_sym, ignore)
            other = end_sym == :left ? :right : :left
            return other unless end_busy?(model, wall, other, ignore)
            nil
          end

          def linked_fabric_row?(model, wall)
            fabric_row(model, wall).any? do |ent|
              fabric_wall?(ent) && (%i[left right].any? { |e| read_link(ent, e, :fabric) } ||
                strips(model).any? { |s| Attributes.get(s, KEY_FABRIC, '').to_s == pid(ent) })
            end
          end

          def linked_lumen?(model, lumen)
            graph = CH.build_graph(model)
            CH.component(graph, lumen).any? { |m| %i[left right].any? { |e| read_link(m, e, :lumen) } }
          end

          def join_pair!(wall_a, end_a, wall_b, end_b, raw_kind = nil)
            JoinGuard.activate { join_pair_now!(wall_a, end_a, wall_b, end_b, raw_kind) }
          end

          def join_pair_now!(wall_a, end_a, wall_b, end_b, raw_kind)
            a_fab = fabric_wall?(wall_a)
            b_fab = fabric_wall?(wall_b)
            if (a_fab && wave?(wall_b)) || (b_fab && wave?(wall_a))
              fabric, fend = a_fab ? [wall_a, end_a] : [wall_b, end_b]
              wave, wend = a_fab ? [wall_b, end_b] : [wall_a, end_a]
              kind = kind_for(:fabric_wave, raw_kind)
              return join_fabric_wave!(wave, wend, fabric, fend, kind, wall_b)
            end
            if (a_fab && lumen?(wall_b)) || (b_fab && lumen?(wall_a))
              kind = kind_for(:lumen_fabric, raw_kind)
              if kind.nil?
                picked = prompt_lumen_fabric_type!
                kind = kind_for(:lumen_fabric, picked) if picked
              end
              return CH.fail_with('Lumen to Fabric is Straight or Internal 90 only.') if kind.nil?
              return join_lumen_fabric!(wall_a, end_a, wall_b, end_b, kind)
            end
            CH.fail_with('Pick a Fabric wall and a Lumen module, or a Fabric wall and a Wave module.')
          rescue StandardError => e
            puts "[ISOframe][Lumen] fabric bridge join failed: #{e.message}"
            CH.fail_with('Join failed.')
          end

          def join_fabric_wave!(wave, wave_end, fabric, fabric_end, kind, second)
            model = wave.model
            wave_end = resolve_end(model, wave, wave_end, fabric)
            fabric_end = resolve_end(model, fabric, fabric_end, wave)
            return CH.fail_with('That end is already joined.') if wave_end.nil? || fabric_end.nil?
            return CH.fail_with('That Wave end has no post to join to.') unless D.end_has_post?(wave, wave_end)
            row = fabric_row(model, fabric)
            wrow = D.wave_row(model, wave)
            fabric_fixed = linked_fabric_row?(model, fabric)
            wave_fixed = D.docked?(model, wrow) || strips(model).any? { |s| wrow.any? { |w| pid(w) == Attributes.get(s, KEY_WAVE, '').to_s } }
            if fabric_fixed && wave_fixed
              return CH.fail_with('Both sides are already joined, so neither row can move.')
            end
            if fabric_fixed
              target = fabric.transformation
              # Place a stand-in relation from the current wave, then move the wave
              # so that relation lands on the fabric that is staying put.
              would = fabric_from_wave(wave, wave_end, fabric, fabric_end, kind)
              frame = D.end_frame(wave, wave_end)[:frame]
              desired = target * (frame.inverse * would).inverse
              move_wave_frame!(model, wave, wave_end, desired)
            else
              move_members!(row, fabric, fabric_from_wave(wave, wave_end, fabric, fabric_end, kind))
            end
            strip = build_strip!(model, wave, wave_end, fabric, fabric_end, kind)
            Follow.snapshot!(model)
            snapshot!(model)
            Follow.watch_waves!(model) if Follow.respond_to?(:watch_waves!)
            strip
          end

          # Same call Fabric-to-Fabric uses. First click stays, second click moves.
          # External 90 never reaches this (kind is Straight or Internal only).
          # Straight returns the moving wall (no post). Internal returns the post.
          # The Lumen is 74 mm deep and a Fabric post is 37 mm, so after that pose
          # the dynamic wall (and the post, when there is one and the Fabric moved)
          # is shifted 18.5 mm along the Lumen graphic normal. A Lumen chain moves
          # with the module the Fabric join moved.
          CORNER_MSG = 'That Lumen corner is already joined. Attach to a free end of the run.'

          # A run of two or more Lumens only offers its outer ends. An Internal 90
          # (or any end already mated) is not one of them. Returns [lumen, end]
          # or nil when the run has no free end.
          def free_lumen_mate(model, lumen, lumen_end, incoming, incoming_end)
            graph = CH.build_graph(model)
            group = CH.component(graph, lumen)
            lumen_end = lumen_end.to_sym == :left ? :left : :right
            return [lumen, lumen_end] if group.size < 2
            if lumen_end_open?(model, graph, lumen, lumen_end)
              return [lumen, lumen_end]
            end
            frees = []
            group.each do |w|
              %i[left right].each do |en|
                frees << [w, en] if lumen_end_open?(model, graph, w, en)
              end
            end
            return nil if frees.empty?
            tip = tip_of(incoming, incoming_end)
            frees.min_by { |w, en| tip_of(w, en).distance(tip) }
          rescue StandardError
            [lumen, lumen_end]
          end

          def wave_strip_for?(model, wall)
            id = pid(wall)
            D.strips(model).any? { |s| D.strip_lumen_pid(s) == id || D.strip_wave_pid(s) == id }
          rescue StandardError
            false
          end

          def lumen_end_open?(model, graph, lumen, end_sym)
            return false if CH.end_taken?(graph, lumen, end_sym)
            return false if read_link(lumen, end_sym, :lumen)
            strip = D.strip_for_lumen_end(model, lumen, end_sym)
            strip.nil?
          rescue StandardError
            true
          end

          # Already attached to something other than `partner`. A link that only
          # ties these two together does not freeze them: length follow re-poses
          # that same pair. A Lumen run, a Wave dock, or another Fabric does.
          def line_member?(model, wall, partner = nil)
            return false unless wall && G.entity_alive?(wall)
            if lumen?(wall)
              graph = CH.build_graph(model)
              return true if CH.component(graph, wall).size >= 2
              return true if wave_strip_for?(model, wall)
              %i[left right].each do |en|
                info = read_link(wall, en, :lumen)
                next unless info
                next if partner && info[:pid] == pid(partner)
                return true
              end
            elsif wave?(wall)
              waves = D.wave_row(model, wall).select { |e| wave?(e) }
              return true if waves.size >= 2
              return true if wave_strip_for?(model, wall)
            elsif fabric_wall?(wall)
              return true if fabric_row(model, wall).count { |e| fabric_wall?(e) } >= 2
              %i[left right].each do |en|
                info = read_link(wall, en, :fabric)
                next unless info
                next if partner && info[:pid] == pid(partner)
                return true
              end
              return true if strips(model).any? { |s| Attributes.get(s, KEY_FABRIC, '').to_s == pid(wall) }
            end
            false
          rescue StandardError
            false
          end

          def join_lumen_fabric!(wall_a, end_a, wall_b, end_b, kind)
            model = wall_a.model
            end_a = resolve_end(model, wall_a, end_a, wall_b)
            end_b = resolve_end(model, wall_b, end_b, wall_a)
            return CH.fail_with('That end is already joined.') if end_a.nil? || end_b.nil?
            if lumen?(wall_a)
              lumen, lumen_end, other, other_end = wall_a, end_a, wall_b, end_b
            else
              lumen, lumen_end, other, other_end = wall_b, end_b, wall_a, end_a
            end
            mate = free_lumen_mate(model, lumen, lumen_end, other, other_end)
            return CH.fail_with(CORNER_MSG) unless mate
            lumen, lumen_end = mate
            lumen_fixed = line_member?(model, lumen, other)
            other_fixed = line_member?(model, other, lumen)
            if lumen_fixed && other_fixed
              return CH.fail_with('Both sides are already in a line, so neither can move.')
            end
            if lumen_fixed && !other_fixed
              static, static_end = lumen, lumen_end
              moving, moving_end = other, other_end
            elsif other_fixed && !lumen_fixed
              static, static_end = other, other_end
              moving, moving_end = lumen, lumen_end
            elsif lumen.equal?(wall_a)
              static, static_end = lumen, lumen_end
              moving, moving_end = other, other_end
            else
              static, static_end = other, other_end
              moving, moving_end = lumen, lumen_end
            end
            Attributes.set(lumen, SD::KEY_FABRIC_WIDTH_MM, G.wall_width_mm(lumen))
            chain = nil
            old_moving = moving.transformation
            if lumen?(moving)
              graph = CH.build_graph(model)
              chain = [graph, CH.component(graph, moving)]
            end
            fabric_members = fabric_wall?(moving) ? fabric_row(model, moving) : nil
            type = kind == INTERNAL ? FC::JOIN_TYPE_INTERNAL_90 : FC::JOIN_TYPE_STRAIGHT_180
            join = Products::Fabric::Geometry.join_walls_at_type!(
              static, moving,
              join_type: type, end_a: static_end, end_b: moving_end,
              join_variant: FC::JOIN_VARIANT_SQUARE_POST
            )
            unless join && join.respond_to?(:valid?) && join.valid?
              return CH.fail_with('Join failed.')
            end
            post = fabric_join_post?(join) ? join : nil
            align_graphic_planes!(lumen, moving, post)
            if chain
              delta = moving.transformation * old_moving.inverse
              graph, group = chain
              CH.carry!(group, CH.connectors_inside(graph, group), moving, delta)
            elsif fabric_members && fabric_members.size > 1
              delta = moving.transformation * old_moving.inverse
              fabric_members.each do |m|
                next if m.equal?(moving) || !G.entity_alive?(m)
                m.transform!(delta)
              end
            end
            fabric = fabric_wall?(static) ? static : moving
            fabric_end = fabric.equal?(static) ? static_end : moving_end
            used_lumen_end = lumen.equal?(static) ? static_end : moving_end
            write_link!(lumen, :lumen, used_lumen_end, pid(fabric), fabric_end, kind)
            write_link!(fabric, :fabric, fabric_end, pid(lumen), used_lumen_end, kind)
            Follow.snapshot!(model)
            snapshot!(model)
            post || moving
          end

          def fabric_join_post?(ent)
            G.entity_alive?(ent) && ent.is_a?(Sketchup::ComponentInstance) &&
              Attributes.get(ent, SD::KEY_TYPE).to_s == SD::TYPE_FABRIC_JOIN
          end

          # Lumen front is HALF_DEPTH from its centre; Fabric front is HALF_POST.
          # Shift along the Lumen graphic normal so those two faces land together.
          def align_graphic_planes!(lumen, dynamic, join)
            ya = lumen.transformation.yaxis
            sign = lumen.equal?(dynamic) ? -1.0 : 1.0
            vec = Geom::Vector3d.new(ya.x * sign, ya.y * sign, 0.0)
            vec.length = (C::HALF_DEPTH_MM - FC::HALF_POST_MM).mm
            tr = Geom::Transformation.translation(vec)
            dynamic.transform!(tr) if G.entity_alive?(dynamic)
            if fabric_join_post?(join) && !lumen.equal?(dynamic) && !join.equal?(dynamic)
              join.transform!(tr)
            end
            true
          rescue StandardError => e
            puts "[ISOframe][Lumen] graphic plane align failed: #{e.message}"
            false
          end

          # Dropdown for a Lumen↔Fabric join. External 90 is not in the list.
          def prompt_lumen_fabric_type!
            return nil unless defined?(UI) && UI.respond_to?(:inputbox)
            labels = ['Internal 90°', 'Straight 180°']
            keys = [FC::JOIN_TYPE_INTERNAL_90, FC::JOIN_TYPE_STRAIGHT_180]
            input = UI.inputbox(['Join type'], [labels.first], [labels.join('|')], 'Lumen to Fabric')
            return nil unless input && input[0]
            i = labels.index(input[0].to_s) || 0
            keys[i]
          rescue StandardError
            nil
          end

          def prompt_lumen_fabric_config!
            type = prompt_lumen_fabric_type!
            return nil unless type
            [type, FC::JOIN_VARIANT_SQUARE_POST]
          end

          # Fabric grows to the viewer-right (:right, local x=0). A Lumen on that
          # end moves with the new tip and keeps the pose it was joined with.
          # A Lumen on the left is left where it is.
          def follow_fabric_length!(fabric)
            return false unless fabric_wall?(fabric)
            info = read_link(fabric, :right, :fabric)
            return false unless info
            lumen = find_pid(fabric.model, info[:pid])
            return false unless lumen?(lumen)
            with_merged_op(fabric.model, 'Lumen follows Fabric length') do
              join_lumen_fabric!(fabric, :right, lumen, info[:end], info[:kind])
            end
            true
          rescue StandardError => e
            puts "[ISOframe][Lumen] fabric length follow failed: #{e.message}"
            false
          end

          # Height or width change. The Fabric wall stays where it is, including
          # every module already joined to it. The Lumen is posed back onto the
          # same Fabric end it was joined to, so it stays on that side.
          # A fresh join still uses join_lumen_fabric!, which may move a free wall.
          def follow_lumen_width!(lumen)
            return false unless lumen?(lumen)
            moved = false
            %i[left right].each do |en|
              info = read_link(lumen, en, :lumen)
              next unless info
              fabric = find_pid(lumen.model, info[:pid])
              next unless fabric_wall?(fabric)
              with_merged_op(lumen.model, 'Lumen stays on Fabric') do
                reseat_lumen_on_fabric!(lumen, en, fabric, info[:end], info[:kind])
              end
              moved = true
            end
            moved
          rescue StandardError => e
            puts "[ISOframe][Lumen] lumen width follow failed: #{e.message}"
            false
          end

          def right_tip_point(wall)
            return nil unless wall && wall.valid?
            G.viewer_right_tip_world(wall)
          rescue StandardError
            nil
          end

          # Modules joined on the viewer-right of this module, captured before
          # the width change moves the right tip away from them.
          def right_run_snapshot(wall)
            return [] unless wall && wall.valid?
            graph = CH.build_graph(wall.model)
            seed = right_neighbors(graph, wall)
            seen = { wall.entityID => true }
            queue = seed.dup
            out = []
            until queue.empty?
              cur = queue.shift
              next unless cur && cur.valid? && !seen[cur.entityID]
              seen[cur.entityID] = true
              out << cur
              Array(graph[:adj][cur.entityID]).each do |edge|
                other = CH.other_wall(edge, cur)
                queue << other if other && !seen[other.entityID]
              end
            end
            out.map { |mod| [mod, mod.transformation.origin] }
          rescue StandardError
            []
          end

          def right_neighbors(graph, wall)
            found = []
            Array(graph[:adj][wall.entityID]).each do |edge|
              end_sym = CH.same?(edge[:a], wall) ? edge[:ea] : edge[:eb]
              found << CH.other_wall(edge, wall) if end_sym == :right
            end
            return found unless found.empty?
            tip = G.viewer_right_tip_world(wall)
            tol = C::SNAP_OCCUPIED_TOL_MM.mm
            graph[:walls].each do |other|
              next if CH.same?(other, wall)
              %i[left right].each do |en|
                if G.plan_distance(tip, G.tip_world_for_end(other, en)) <= tol
                  found << other
                  break
                end
              end
            end
            found
          end

          # After a width change the left edge stays put and the right tip
          # moves by the width difference. Everything joined on the right
          # moves by that same amount.
          def shift_right_run!(wall, old_tip, snapshot)
            return false unless wall && wall.valid? && old_tip && snapshot && !snapshot.empty?
            new_tip = G.viewer_right_tip_world(wall)
            delta = new_tip - old_tip
            return false if delta.length < 0.2.mm
            snapshot.each do |mod, old_origin|
              next unless mod && mod.valid? && old_origin
              already = mod.transformation.origin - old_origin
              remain = delta - already
              next if remain.length < 0.2.mm
              mod.transform!(Geom::Transformation.translation(remain))
            end
            shift_right_joins!(wall, snapshot.map(&:first), delta)
            true
          rescue StandardError => e
            puts "[ISOframe][Lumen] right run width follow failed: #{e.message}"
            false
          end

          def shift_right_joins!(wall, right_mods, delta)
            ids = right_mods.map { |mod| G.persistent_id_str(mod) }
            ids << G.persistent_id_str(wall)
            G.lumen_instances(wall.model).each do |ent|
              next unless G.lumen_join?(ent)
              a = Attributes.get(ent, C::KEY_JOIN_WALL_A_PID, '').to_s
              b = Attributes.get(ent, C::KEY_JOIN_WALL_B_PID, '').to_s
              next unless ids.include?(a) && ids.include?(b)
              next unless right_mods.any? { |mod| [a, b].include?(G.persistent_id_str(mod)) }
              ent.transform!(Geom::Transformation.translation(delta))
            end
          rescue StandardError
            nil
          end

          # Pose only. Do not resolve ends, and do not run the join erase pass:
          # that pass removes a Fabric corner post beside the joined module.
          def reseat_lumen_on_fabric!(lumen, lumen_end, fabric, fabric_end, kind)
            return false unless lumen?(lumen) && fabric_wall?(fabric)
            lumen_end = lumen_end.to_sym == :left ? :left : :right
            fabric_end = fabric_end.to_sym == :left ? :left : :right
            model = lumen.model
            Attributes.set(lumen, SD::KEY_FABRIC_WIDTH_MM, G.wall_width_mm(lumen))
            graph = CH.build_graph(model)
            group = CH.component(graph, lumen)
            old = lumen.transformation
            type = kind == INTERNAL ? FC::JOIN_TYPE_INTERNAL_90 : FC::JOIN_TYPE_STRAIGHT_180
            posed = Products::Fabric::Geometry.pose_wall_for_join_type!(
              fabric, lumen, type, end_a: fabric_end, end_b: lumen_end
            )
            return false unless posed
            align_graphic_planes!(lumen, lumen, nil)
            if group.size > 1
              delta = lumen.transformation * old.inverse
              CH.carry!(group, CH.connectors_inside(graph, group), lumen, delta)
            end
            write_link!(lumen, :lumen, lumen_end, pid(fabric), fabric_end, kind)
            write_link!(fabric, :fabric, fabric_end, pid(lumen), lumen_end, kind)
            Follow.snapshot!(model)
            snapshot!(model)
            true
          rescue StandardError => e
            puts "[ISOframe][Lumen] lumen reseat failed: #{e.message}"
            false
          end

          def with_merged_op(model, name)
            return yield unless model && model.respond_to?(:start_operation)
            model.start_operation(name, true, false, true)
            yield
            model.commit_operation if model.respond_to?(:commit_operation)
          rescue StandardError
            model.abort_operation if model && model.respond_to?(:abort_operation)
            raise
          end

          def lumen_in_selection?(model)
            return false unless model && model.respond_to?(:selection)
            model.selection.grep(Sketchup::ComponentInstance).any? { |e| lumen?(e) }
          rescue StandardError
            false
          end

          def selected_cross(model)
            return nil unless model
            sel = model.selection.grep(Sketchup::ComponentInstance)
            fabs = sel.select { |e| fabric_wall?(e) }
            others = sel.select { |e| lumen?(e) || wave?(e) }
            return nil unless fabs.size == 1 && others.size == 1
            [fabs.first, others.first]
          rescue StandardError
            nil
          end

          # ------------------------------------------------------------------
          # Follow
          # ------------------------------------------------------------------
          def snapshot!(model)
            @frames = {}
            @poses = {}
            return unless model
            (fabric_walls(model) + instances(model).select { |e| lumen?(e) } + join_posts(model)).each do |e|
              @poses[e.entityID] = e.transformation
            end
            strips(model).each do |s|
              wave = find_pid(model, Attributes.get(s, KEY_WAVE, ''))
              next unless wave
              @frames[[:wave, pid(wave), strip_wave_end(s)]] = D.end_frame(wave, strip_wave_end(s))[:frame]
            end
            true
          end

          def moved?(ent)
            old = poses[ent.entityID]
            old && !Follow.same_pose?(old, ent.transformation)
          end

          def frame_moved?(key, frame)
            old = frames[key]
            old && frame && !Follow.same_pose?(old, frame)
          end

          def remember!(list)
            list.each { |m| poses[m.entityID] = m.transformation if G.entity_alive?(m) }
          end

          # A joining post is its own instance. When the modules either side of
          # it both move by the same motion, the post moves with them. One side
          # moving does not drag the post; that is still the follow / re-join rule.
          def carry_join_posts!(model)
            join_posts(model).each do |post|
              a, b = post_partners(model, post)
              next unless a && b
              oa = poses[a.entityID]
              ob = poses[b.entityID]
              op = poses[post.entityID]
              next unless oa && ob && op
              next unless moved?(a) && moved?(b)
              da = a.transformation * oa.inverse
              db = b.transformation * ob.inverse
              next unless same_motion?(da, db)
              want = da * op
              next if Follow.same_pose?(post.transformation, want)
              post.transformation = want
            end
            true
          rescue StandardError => e
            puts "[ISOframe][Lumen] join post carry failed: #{e.message}"
            false
          end

          def join_posts(model)
            instances(model).select { |e| fabric_join_post?(e) || lumen_join_post?(e) }
          end

          def lumen_join_post?(ent)
            G.entity_alive?(ent) && ent.is_a?(Sketchup::ComponentInstance) &&
              Attributes.get(ent, SD::KEY_TYPE).to_s == C::TYPE_JOIN
          end

          def post_partners(model, post)
            keys = if lumen_join_post?(post)
                     [C::KEY_JOIN_WALL_A_PID, C::KEY_JOIN_WALL_B_PID]
                   else
                     [FC::KEY_JOIN_WALL_A_PID, FC::KEY_JOIN_WALL_B_PID]
                   end
            keys.map { |key| find_pid(model, Attributes.get(post, key, '')) }
          end

          def same_motion?(da, db)
            return false unless da && db
            return false if da.origin.distance(db.origin) > 2.mm
            ax = da.xaxis.x * db.xaxis.x + da.xaxis.y * db.xaxis.y + da.xaxis.z * db.xaxis.z
            ay = da.yaxis.x * db.yaxis.x + da.yaxis.y * db.yaxis.y + da.yaxis.z * db.yaxis.z
            ax > 0.9999 && ay > 0.9999
          end

          def follow!(model, live: false)
            return 0 unless model
            carry_join_posts!(model)
            moved_ids = {}
            (fabric_walls(model) + instances(model).select { |e| lumen?(e) }).each do |e|
              moved_ids[e.entityID] = true if moved?(e)
            end
            done = {}
            n = 0
            12.times do
              progress = false
              strips(model).each do |s|
                wave = find_pid(model, Attributes.get(s, KEY_WAVE, ''))
                fabric = find_pid(model, Attributes.get(s, KEY_FABRIC, ''))
                next unless wave && fabric
                wend = strip_wave_end(s)
                fend = strip_fabric_end(s)
                target = fabric_from_wave(wave, wend, fabric, fend, strip_kind(s))
                next if Follow.exact_close?(fabric.transformation, target)
                row = fabric_row(model, fabric)
                key = [:wave, pid(wave), wend]
                frame = D.end_frame(wave, wend)[:frame]
                busy = row.any? { |m| done[m.entityID] }
                self_moved = row.any? { |m| moved_ids[m.entityID] }
                if frame_moved?(key, frame) && !busy && !self_moved
                  move_members!(row, fabric, target)
                  row.each { |m| done[m.entityID] = true }
                  remember!(row)
                  n += 1
                  progress = true
                elsif busy
                  wrow = D.wave_row(model, wave)
                  next if wrow.any? { |m| done[m.entityID] }
                  would = target
                  rel = frame.inverse * would
                  move_wave_frame!(model, wave, wend, fabric.transformation * rel.inverse)
                  wrow.each { |m| done[m.entityID] = true }
                  n += 1
                  progress = true
                end
              end
              break unless progress
            end
            # A Fabric on a Lumen stays straight and rides that Lumen. Only the
            # Fabric moves. Length changes still re-seat through the resize path.
            n += follow_fabric_with_lumen!(model, moved_ids, done)
            if live
              sync!(model, erase: false) if n.positive?
            else
              sync!(model, erase: true)
              drop_dead_links!(model)
              snapshot!(model)
            end
            n
          rescue StandardError => e
            puts "[ISOframe][Lumen] fabric bridge follow failed: #{e.message}"
            0
          end

          def drop_dead_links!(model)
            instances(model).each do |ent|
              if lumen?(ent)
                %i[left right].each do |en|
                  info = read_link(ent, en, :lumen)
                  next unless info
                  clear_link!(ent, :lumen, en) unless fabric_wall?(find_pid(model, info[:pid]))
                end
              elsif fabric_wall?(ent)
                %i[left right].each do |en|
                  info = read_link(ent, en, :fabric)
                  next unless info
                  clear_link!(ent, :fabric, en) unless lumen?(find_pid(model, info[:pid]))
                end
              end
            end
          end

          def pending?(model)
            return false unless model
            strips(model).any? { |s| strip_state(model, s) != :ok }
          rescue StandardError
            false
          end

          def needs_live?(model)
            wave_moved = strips(model).any? do |s|
              wave = find_pid(model, Attributes.get(s, KEY_WAVE, ''))
              fabric = find_pid(model, Attributes.get(s, KEY_FABRIC, ''))
              next false unless wave && fabric
              wend = strip_wave_end(s)
              frame = D.end_frame(wave, wend)[:frame]
              key = [:wave, pid(wave), wend]
              target = fabric_from_wave(wave, wend, fabric, strip_fabric_end(s), strip_kind(s))
              frame_moved?(key, frame) && !Follow.exact_close?(fabric.transformation, target)
            end
            wave_moved || fabric_lumen_needs?(model)
          rescue StandardError
            false
          end

          # The Fabric is a rigid instance. It takes the same motion as the
          # Lumen it is joined to, and only when that Lumen moved and the
          # Fabric did not (a drag of the Fabric itself is left alone).
          def follow_fabric_with_lumen!(model, moved_ids, done)
            n = 0
            groups = {}
            lumen_links(model).each do |link|
              id = link[:lumen].entityID
              (groups[id] ||= { lumen: link[:lumen], links: [] })[:links] << link
            end
            groups.each_value do |pack|
              lumen = pack[:lumen]
              next unless moved_ids[lumen.entityID]
              old_l = poses[lumen.entityID]
              next unless old_l
              delta = lumen.transformation * old_l.inverse
              ready = true
              pack[:links].each do |link|
                fabric = link[:fabric]
                next unless fabric && G.entity_alive?(fabric)
                next if done[fabric.entityID] || moved_ids[fabric.entityID]
                old_f = poses[fabric.entityID]
                unless old_f
                  ready = false
                  next
                end
                target = delta * old_f
                next if Follow.exact_close?(fabric.transformation, target)
                row = fabric_row(model, fabric)
                next if row.any? { |m| fabric_wall?(m) && m.entityID != fabric.entityID && moved_ids[m.entityID] }
                move_members!(row, fabric, target)
                remember!(row)
                row.each { |m| done[m.entityID] = true }
                n += 1
              end
              remember!([lumen]) if ready
            end
            n
          rescue StandardError => e
            puts "[ISOframe][Lumen] fabric on lumen follow failed: #{e.message}"
            0
          end

          def fabric_lumen_needs?(model)
            lumen_links(model).any? do |link|
              lumen = link[:lumen]
              fabric = link[:fabric]
              next false unless lumen && fabric && moved?(lumen) && !moved?(fabric)
              old_l = poses[lumen.entityID]
              old_f = poses[fabric.entityID]
              next false unless old_l && old_f
              target = (lumen.transformation * old_l.inverse) * old_f
              !Follow.exact_close?(fabric.transformation, target)
            end
          rescue StandardError
            false
          end

          # Called when the locked live poll has nothing of its own to do
          # (a Fabric dock is not a Lumen strip). One engine, no second timer.
          def live_tick!(trigger)
            lv = FollowLive
            owned = false
            return false unless lv.enabled? && lv.triggers.include?(trigger)
            return false if lv.instance_variable_get(:@busy)
            model = lv.current_model
            return false unless model && needs_live?(model)
            if lv::SYNC_TRIGGERS.include?(trigger) && lv.gate_select? && lv.select_tool_active?(model)
              return false
            end
            lv.instance_variable_set(:@busy, true)
            owned = true
            Follow.run!(model, live: true).positive?
          ensure
            lv.instance_variable_set(:@busy, false) if owned && lv
          end

          def pick_any(view, x, y)
            ph = view.pick_helper
            ph.do_pick(x, y)
            ph.count.times do |i|
              path = ph.path_at(i)
              next unless path
              path.reverse_each do |ent|
                return ent if D.joinable?(ent)
              end
            end
            nil
          rescue StandardError
            nil
          end

          # Fabric Join already has an operation open when it calls this.
          def finish_in_tool(tool)
            model = Sketchup.active_model
            a = tool.instance_variable_get(:@wall_a)
            b = tool.instance_variable_get(:@wall_b)
            ea = tool.instance_variable_get(:@end_a)
            eb = tool.instance_variable_get(:@end_b)
            kind = tool.instance_variable_get(:@join_type)
            model.start_operation('Join', true)
            res = join_pair!(a, ea, b, eb, kind)
            unless res && res.respond_to?(:valid?) && res.valid?
              model.abort_operation
              UI.messagebox(CH.last_error.to_s.empty? ? 'Join failed.' : CH.last_error.to_s)
              return
            end
            model.selection.clear
            model.selection.add(a) if a && a.valid?
            model.selection.add(b) if b && b.valid?
            model.selection.add(res) if res.valid? && res.entityID != a.entityID && res.entityID != b.entityID
            model.commit_operation
            tool.instance_variable_set(:@wall_a, nil)
            tool.instance_variable_set(:@wall_b, nil)
            tool.instance_variable_set(:@end_a, nil)
            tool.instance_variable_set(:@end_b, nil)
            Sketchup.active_model.select_tool(nil)
          rescue StandardError => e
            begin
              model.abort_operation
            rescue StandardError
              nil
            end
            UI.messagebox("Join failed:\n#{e.message}")
          end

          # ------------------------------------------------------------------
          # Hooks. Aliases, so the locked files stay byte-for-byte.
          # ------------------------------------------------------------------
          def install!
            install_docking!
            install_follow!
            install_resize!
            install_tools!
          end

          # Frame Size stays in its own file. After it commits, reseat the partner.
          def install_resize!
            return if @resize_hooked
            @resize_hooked = true
            class << G
              alias_method :apply_size_without_fabric!, :apply_size!
              def apply_size!(inst, width_mm, height_key, front: nil, rear: nil)
                right_tip = Bridges.right_tip_point(inst)
                right_run = Bridges.right_run_snapshot(inst)
                ok = apply_size_without_fabric!(inst, width_mm, height_key, front: front, rear: rear)
                Bridges.follow_lumen_width!(inst) if ok
                Bridges.shift_right_run!(inst, right_tip, right_run) if ok
                # Width change swaps the definition. Put the stored picture back.
                # The right-run push above is unchanged.
                Products::SheetArtwork.reapply_lumen_run!(inst) if ok && defined?(Products::SheetArtwork)
                ok
              end
            end
            return unless defined?(Products::Fabric::FrameSize)
            class << Products::Fabric::FrameSize
              alias_method :apply_without_lumen!, :apply!
              def apply!(wall, height_key, width_mm)
                ok = apply_without_lumen!(wall, height_key, width_mm)
                Bridges.follow_fabric_length!(wall) if ok
                ok
              end
            end
          end

          def install_docking!
            return if @dock_hooked
            @dock_hooked = true
            class << D
              alias_method :joinable_without_fabric?, :joinable?
              def joinable?(ent)
                joinable_without_fabric?(ent) || Bridges.fabric_wall?(ent)
              end

              alias_method :nearest_end_without_fabric, :nearest_end
              def nearest_end(wall, point)
                return Bridges.fabric_nearest_end(wall, point) if Bridges.fabric_wall?(wall)
                nearest_end_without_fabric(wall, point)
              end

              alias_method :tip_for_end_without_fabric, :tip_for_end
              def tip_for_end(wall, end_sym)
                return Bridges.fabric_tip(wall, end_sym) if Bridges.fabric_wall?(wall)
                tip_for_end_without_fabric(wall, end_sym)
              end

              alias_method :docked_without_fabric?, :docked?
              def docked?(model, walls, ignore = nil)
                docked_without_fabric?(model, walls, ignore) ||
                  walls.any? { |w| Bridges.fabric_wall?(w) ? false : Bridges.read_link(w, :left, :lumen) || Bridges.read_link(w, :right, :lumen) }
              end
            end
          end

          def install_follow!
            return if @follow_hooked
            @follow_hooked = true
            class << Follow
              alias_method :run_without_bridges!, :run!
              def run!(model, live: false)
                n = run_without_bridges!(model, live: live)
                return n if JoinGuard.active?
                n + Bridges.follow!(model, live: live)
              end

              alias_method :pending_without_bridges?, :pending?
              def pending?(model)
                pending_without_bridges?(model) || Bridges.pending?(model)
              end
            end
            class << FollowLive
              alias_method :poll_before_bridges!, :poll!
              def poll!(trigger, hint = nil)
                ran = poll_before_bridges!(trigger, hint)
                return ran if ran
                return false if JoinGuard.active?
                Bridges.live_tick!(trigger)
              end
            end
            class << Follow
              alias_method :attach_without_bridge_snapshot!, :attach!
              def attach!(model)
                attach_without_bridge_snapshot!(model)
                Bridges.snapshot!(model)
              end
            end
            if defined?(Sketchup) && Sketchup.respond_to?(:active_model) && Sketchup.active_model
              Bridges.snapshot!(Sketchup.active_model)
            end
          end

          def install_tools!
            if defined?(JoinTool) && !@lumen_tool_hooked
              @lumen_tool_hooked = true
              JoinTool.prepend(LumenBridgeHooks)
            end
            install_fabric_prompt!
            return unless defined?(Products::Fabric::JoinTool) && !@fabric_tool_hooked
            @fabric_tool_hooked = true
            Products::Fabric::JoinTool.prepend(Products::Fabric::FabricBridgeHooks)
          end

          # Fabric's dropdown still offers External 90 for Fabric-to-Fabric.
          # When a Lumen is already selected, that option is not shown.
          def install_fabric_prompt!
            return if @fabric_prompt_hooked
            return unless defined?(Products::Fabric) && Products::Fabric.respond_to?(:prompt_join_config!)
            @fabric_prompt_hooked = true
            class << Products::Fabric
              alias_method :prompt_join_config_with_external!, :prompt_join_config!
              def prompt_join_config!
                if Lumen::Bridges.lumen_in_selection?(Sketchup.active_model)
                  Lumen::Bridges.prompt_lumen_fabric_config!
                else
                  prompt_join_config_with_external!
                end
              end
            end
          end
        end

        # Lumen Join: a Fabric wall is an extra pick. Straight / Internal 90 come
        # from the dialog this tool already shows. External 90 is refused.
        module LumenBridgeHooks
          def run_join
            if Bridges.cross?(@wall_a, @wall_b)
              return Bridges.join_pair!(@wall_a, @end_a, @wall_b, @end_b, @join_type)
            end
            super
          end

          def try_preload_from_selection!
            walls = @preset_walls
            if walls && walls.size >= 2
              wave = walls.find { |e| Bridges.wave?(e) }
              lumen = walls.find { |e| Bridges.lumen?(e) }
              if wave && lumen && walls.none? { |e| Bridges.fabric_wall?(e) }
                dock = Products::Wave::Join.wall_free_dock(wave) rescue nil
                if dock
                  @wall_a = dock[0]
                  @wall_b = lumen
                  @end_a = dock[1]
                  @end_b = dock[1] == :right ? :left : :right
                  UI.start_timer(0.0, false) do
                    next unless @wall_a && @wall_a.valid? && @wall_b && @wall_b.valid?
                    finish_join!
                  end
                  return
                end
              end
            end
            pair = Bridges.selected_cross(Sketchup.active_model) rescue nil
            if pair
              other = pair.find { |e| !Bridges.fabric_wall?(e) }
              fab = pair.find { |e| Bridges.fabric_wall?(e) }
              if fab && other && Bridges.lumen?(other)
                @wall_a = fab
                @wall_b = other
                @end_a, @end_b = Docking.best_mating_ends(@wall_a, @wall_b)
                UI.start_timer(0.0, false) do
                  next unless @wall_a && @wall_a.valid? && @wall_b && @wall_b.valid?
                  finish_join!
                end
                return
              end
            end
            super
          end
        end
      end

      # Fabric Join keeps its own Straight / Internal 90 / External 90 dialog.
      # A Lumen or Wave pick is handled here; two Fabric walls still use the
      # locked join. The Fabric file itself is not edited.
      module Fabric
        module FabricBridgeHooks
          def onLButtonDown(_flags, x, y, view)
            @ip.pick(view, x, y) if @ip
            wall = Lumen::Bridges.pick_any(view, x, y)
            fabric_click = wall && Lumen::Bridges.fabric_wall?(wall)
            anchor_fabric = @wall_a.nil? || !@wall_a.valid? || Lumen::Bridges.fabric_wall?(@wall_a)
            if fabric_click && anchor_fabric
              super
              return
            end
            unless wall && wall.valid?
              super
              return
            end
            point = @ip && @ip.valid? ? @ip.position : wall.transformation.origin
            which = Lumen::Docking.nearest_end(wall, point)
            if @wall_a.nil? || !@wall_a.valid?
              @wall_a = wall
              @end_a = which
              update_status
              view.invalidate
              return
            end
            if wall.entityID == @wall_a.entityID
              @end_a = which
              update_status
              view.invalidate
              return
            end
            @wall_b = wall
            @end_b = which
            finish_join!
            view.invalidate
          end

          def finish_join!
            if @wall_a && @wall_b && Lumen::Bridges.cross?(@wall_a, @wall_b)
              Lumen::Bridges.finish_in_tool(self)
            else
              super
            end
          end

          def try_preload_from_selection!
            pair = Lumen::Bridges.selected_cross(Sketchup.active_model) rescue nil
            if pair
              @wall_a, @wall_b = pair
              @end_a, @end_b = Lumen::Docking.best_mating_ends(@wall_a, @wall_b)
              UI.start_timer(0.0, false) do
                next unless @wall_a && @wall_a.valid? && @wall_b && @wall_b.valid?
                finish_join!
              end
              return
            end
            super
          end
        end
      end

      Lumen::Bridges.install!
    end
  end
end
