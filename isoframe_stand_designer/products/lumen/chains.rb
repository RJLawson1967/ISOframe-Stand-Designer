# frozen_string_literal: true
# Lumen chains (v0.1.131). Products::Lumen only — reads Lumen modules / connectors.
#
# A "chain" (group) is every module reachable through existing Lumen joins:
#   - Straight: two modules whose tips touch on one line (no connector exists,
#     so this is read from the geometry),
#   - Internal 90: the connector post (tied to both modules by persistent id).
#
# Any move caused by a join moves the WHOLE connected group of the module being
# repositioned, rigidly: the corner itself is still posed by the locked
# pose_straight! / pose_internal_90! (through the locked join_walls!), then the
# very same rigid transform is applied to the rest of that group and to the
# connectors inside it. Nothing here edits geometry rules; it only decides
# WHICH group moves and carries it along. Callers own the undo operation, so a
# group move is one undo step.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module Chains
          module_function

          C = Products::Lumen::Constants
          G = Products::Lumen::Geometry

          OPP = { left: :right, right: :left }.freeze

          # ------------------------------------------------------------------
          # Error text for the caller (Join tool shows it)
          # ------------------------------------------------------------------
          def last_error
            @last_error
          end

          def failure_message
            @last_error.to_s.empty? ? 'Lumen Join failed.' : "Lumen Join failed:\n#{@last_error}"
          end

          def fail_with(msg)
            @last_error = msg
            false
          end

          # ------------------------------------------------------------------
          # Graph of joined modules
          # ------------------------------------------------------------------
          def same?(x, y)
            x && y && x.entityID == y.entityID
          end

          def plan_unit(vec)
            len = Math.hypot(vec.x, vec.y)
            len < 1e-12 ? [1.0, 0.0] : [vec.x / len, vec.y / len]
          end

          def parallel?(wall_x, wall_y)
            ax, ay = plan_unit(wall_x.transformation.xaxis)
            bx, by = plan_unit(wall_y.transformation.xaxis)
            (ax * bx + ay * by).abs > 0.9999
          end

          def nearest_end_plan(wall, point)
            dl = G.plan_distance(G.viewer_left_tip_world(wall), point)
            dr = G.plan_distance(G.viewer_right_tip_world(wall), point)
            dl < dr ? :left : :right
          end

          # { walls:, edges:, adj: { entityID => [edge, ...] } }
          # edge = { a:, ea:, b:, eb:, kind: :straight | :internal_90, join: }
          def build_graph(model, scene = nil)
            scene ||= G.snap_scene(model)
            walls = scene[:walls]
            tol = C::SNAP_OCCUPIED_TOL_MM.mm
            edges = []
            walls.combination(2) do |x, y|
              next unless parallel?(x, y)
              %i[left right].each do |ex|
                tx = G.tip_world_for_end(x, ex)
                %i[left right].each do |ey|
                  ty = G.tip_world_for_end(y, ey)
                  next unless G.plan_distance(tx, ty) <= tol
                  edges << { a: x, ea: ex, b: y, eb: ey, kind: :straight, join: nil }
                end
              end
            end
            by_pid = {}
            walls.each { |w| by_pid[G.persistent_id_str(w)] = w }
            scene[:joins].each do |j|
              wa = by_pid[Attributes.get(j, C::KEY_JOIN_WALL_A_PID, '').to_s]
              wb = by_pid[Attributes.get(j, C::KEY_JOIN_WALL_B_PID, '').to_s]
              next unless wa && wb && !same?(wa, wb)
              o = j.transformation.origin
              edges << { a: wa, ea: nearest_end_plan(wa, o), b: wb, eb: nearest_end_plan(wb, o),
                         kind: :internal_90, join: j }
            end
            adj = Hash.new { |h, k| h[k] = [] }
            edges.each do |e|
              adj[e[:a].entityID] << e
              adj[e[:b].entityID] << e
            end
            { walls: walls, edges: edges, adj: adj, joins: scene[:joins] }
          end

          def other_wall(edge, wall)
            same?(edge[:a], wall) ? edge[:b] : edge[:a]
          end

          def edges_between?(edge, wall_x, wall_y)
            (same?(edge[:a], wall_x) && same?(edge[:b], wall_y)) ||
              (same?(edge[:a], wall_y) && same?(edge[:b], wall_x))
          end

          def edge_between?(graph, wall_x, wall_y)
            graph[:adj][wall_x.entityID].any? { |e| edges_between?(e, wall_x, wall_y) }
          end

          # Every module reachable from `start`. `cut` = [x, y] ignores the edges
          # joining exactly those two modules (the join being replaced).
          def component(graph, start, cut = nil)
            seen = { start.entityID => start }
            queue = [start]
            until queue.empty?
              m = queue.shift
              graph[:adj][m.entityID].each do |e|
                next if cut && edges_between?(e, cut[0], cut[1])
                o = other_wall(e, m)
                next if seen.key?(o.entityID)
                seen[o.entityID] = o
                queue << o
              end
            end
            seen.values
          end

          def includes?(list, wall)
            list.any? { |w| same?(w, wall) }
          end

          # A module end is taken when an edge uses it, ignoring edges to `partner`.
          def end_taken?(graph, wall, end_sym, partner = nil)
            graph[:adj][wall.entityID].any? do |e|
              next false if partner && edges_between?(e, wall, partner)
              (same?(e[:a], wall) && e[:ea] == end_sym) || (same?(e[:b], wall) && e[:eb] == end_sym)
            end
          end

          def free_ends(graph, walls)
            out = []
            walls.each do |w|
              %i[left right].each do |e|
                out << [w, e] unless end_taken?(graph, w, e)
              end
            end
            out
          end

          # v0.1.132 (Richard): the group with the FEWEST modules moves, the bigger
          # one stays; a tie keeps the clicked order (second-clicked moves). A group
          # tied to a Wave wall never moves (Docking) - unless both are tied.
          def swap_roles?(model, group_a, group_b)
            da = defined?(Docking) ? Docking.docked?(model, group_a) : false
            db = defined?(Docking) ? Docking.docked?(model, group_b) : false
            return db && !da if da != db
            group_a.size < group_b.size
          end

          # End of `wall` that meets `partner`, from the join graph.
          def joined_end(graph, wall, partner)
            graph[:adj][wall.entityID].each do |e|
              next unless edges_between?(e, wall, partner)
              return same?(e[:a], wall) ? e[:ea] : e[:eb]
            end
            nil
          end

          # Internal 90: assembly is left to right, so the left-hand module stays
          # and the modules on the right of the join move. The left-hand module
          # is the one whose mating end is its viewer-right end.
          def left_static_pair(graph, wall_a, wall_b, end_a, adjacent)
            if adjacent
              ea = joined_end(graph, wall_a, wall_b) || end_a
              eb = joined_end(graph, wall_b, wall_a) || OPP[ea]
            else
              # The caller already chose the mating end. Two modules that are
              # still apart can have closer tips that are not that join.
              ea = end_a
              eb = OPP[ea]
            end
            ea = ea.to_sym == :left ? :left : :right
            eb = eb.to_sym == :left ? :left : :right
            return [wall_a, wall_b, :right] if ea == :right
            return [wall_b, wall_a, :right] if eb == :right
            [wall_a, wall_b, ea]
          end

          # v0.1.132 (Richard): attach to the FREE end of an end module. The clicked
          # end wins when it is free; when it is already joined (the click landed on
          # the joined side) the other, free, mating pair is used instead.
          def free_mating_end(graph, wall_a, wall_b, end_a)
            [end_a, OPP[end_a]].each do |ea|
              next if end_taken?(graph, wall_a, ea, wall_b)
              next if end_taken?(graph, wall_b, OPP[ea], wall_a)
              return ea
            end
            end_a
          end

          # ------------------------------------------------------------------
          # Join: static A + end, dynamic B. Moves B's WHOLE group rigidly.
          #   - Internal 90: the left-hand side stays and the right-hand side
          #     moves, whichever module was clicked first. Corner geometry is
          #     still the locked pose_internal_90!.
          #   - Straight, A and B already adjacent: B's side moves, A's side
          #     stays; refuses if it would break a loop.
          #   - Straight, otherwise: the group with the FEWEST modules moves and
          #     the bigger one stays; a tie keeps the clicked order. Attaches to
          #     the free end of an end module.
          # Always poses through the locked join_walls! (same corner geometry).
          # ------------------------------------------------------------------
          def join!(wall_a, wall_b, join_type: C::JOIN_TYPE_STRAIGHT, end_a: :right,
                    allow_swap: true)
            @last_error = nil
            unless G.entity_alive?(wall_a) && G.entity_alive?(wall_b)
              return fail_with('A module is no longer valid.')
            end
            return fail_with('Pick two different modules.') if same?(wall_a, wall_b)
            type = G.normalize_join_type(join_type)
            end_a = end_a.to_sym == :left ? :left : :right
            model = wall_a.model
            graph = build_graph(model)
            a = wall_a
            b = wall_b
            adjacent = edge_between?(graph, a, b)

            unless adjacent
              ga = component(graph, a)
              gb = component(graph, b)
              if includes?(ga, b)
                return fail_with('Those two modules are already in the same connected group. ' \
                                 'Pick two modules that sit next to each other to change their join.')
              end
              if type != C::JOIN_TYPE_INTERNAL_90 && allow_swap && swap_roles?(model, ga, gb)
                a, b = b, a
                end_a = OPP[end_a]
              end
            end

            if type == C::JOIN_TYPE_INTERNAL_90 && G.lumen_module?(a) && G.lumen_module?(b)
              a, b, end_a = left_static_pair(graph, a, b, end_a, adjacent)
            end

            moving = component(graph, b, [a, b])
            return fail_with('That would break a closed loop of modules.') if includes?(moving, a)
            if defined?(Docking) && Docking.docked?(model, moving)
              return fail_with(Docking::MOVE_REFUSAL)
            end
            end_a = free_mating_end(graph, a, b, end_a) unless adjacent
            if type == C::JOIN_TYPE_INTERNAL_90 && G.lumen_module?(a) && G.lumen_module?(b)
              a, b, end_a = left_static_pair(graph, a, b, end_a, adjacent)
              moving = component(graph, b, [a, b])
              return fail_with('That would break a closed loop of modules.') if includes?(moving, a)
              if defined?(Docking) && Docking.docked?(model, moving)
                return fail_with(Docking::MOVE_REFUSAL)
              end
            end
            end_b = OPP[end_a]
            if end_taken?(graph, a, end_a, b) || end_taken?(graph, b, end_b, a)
              return fail_with('That end is already joined to another module. ' \
                               'Join to a free end.')
            end

            moved_joins = connectors_inside(graph, moving)
            stash = stash_ties!(moved_joins, b)
            old_tr = b.transformation
            res = G.join_walls!(a, b, join_type: type, end_a: end_a)
            restore_ties!(stash)
            return fail_with('The join could not be made.') unless res

            carry!(moving, moved_joins, b, b.transformation * old_tr.inverse)
            res
          end

          # Connectors whose two modules are both in `moving`.
          def connectors_inside(graph, moving)
            ids = moving.map(&:entityID)
            graph[:edges].select do |e|
              e[:join] && ids.include?(e[:a].entityID) && ids.include?(e[:b].entityID)
            end.map { |e| e[:join] }.uniq(&:entityID)
          end

          # join_walls! erases connectors tied to the dynamic module. Those inside
          # the moving group must survive, so hide their ties while it runs.
          def stash_ties!(joins, dynamic)
            pid = G.persistent_id_str(dynamic)
            out = []
            joins.each do |j|
              a = Attributes.get(j, C::KEY_JOIN_WALL_A_PID, '').to_s
              b = Attributes.get(j, C::KEY_JOIN_WALL_B_PID, '').to_s
              next unless a == pid || b == pid
              out << [j, a, b]
              Attributes.set(j, C::KEY_JOIN_WALL_A_PID, '')
              Attributes.set(j, C::KEY_JOIN_WALL_B_PID, '')
            end
            out
          end

          def restore_ties!(stash)
            stash.each do |j, a, b|
              next unless G.entity_alive?(j)
              Attributes.set(j, C::KEY_JOIN_WALL_A_PID, a)
              Attributes.set(j, C::KEY_JOIN_WALL_B_PID, b)
            end
          end

          # Same rigid plan transform for everything else in the moving group.
          def carry!(moving, joins, posed, tr)
            moving.each do |m|
              next if same?(m, posed)
              m.transform!(tr) if G.entity_alive?(m)
            end
            joins.each { |j| j.transform!(tr) if G.entity_alive?(j) }
            true
          end

          # ------------------------------------------------------------------
          # Multi-select Straight join (3+ modules, or several chains)
          # ------------------------------------------------------------------
          def module_centre(wall)
            G.world_point_on_wall(wall, G.wall_width_mm(wall) / 2.0)
          end

          # Direction (unit, plan) the selected groups best line up along.
          def line_axis(walls)
            pts = walls.map { |w| module_centre(w) }
            n = pts.size.to_f
            mx = pts.sum(&:x) / n
            my = pts.sum(&:y) / n
            sxx = pts.sum { |p| (p.x - mx)**2 }
            syy = pts.sum { |p| (p.y - my)**2 }
            sxy = pts.sum { |p| (p.x - mx) * (p.y - my) }
            spread = Math.sqrt(sxx + syy)
            if spread < 1.0.mm
              return plan_unit(walls.first.transformation.xaxis)
            end
            ang = 0.5 * Math.atan2(2.0 * sxy, sxx - syy)
            [Math.cos(ang), Math.sin(ang)]
          end

          # Distinct connected groups holding the selected modules, in order of
          # position along the line axis.
          def ordered_units(graph, selected)
            units = []
            selected.each do |w|
              next if units.any? { |u| includes?(u, w) }
              units << component(graph, w)
            end
            ax, ay = line_axis(units.flatten)
            units.sort_by do |u|
              cs = u.map { |w| module_centre(w) }
              (cs.sum { |p| p.x * ax + p.y * ay }) / cs.size
            end
          end

          # Best (static module+end, moving module+end) to mate: ends facing,
          # same front side (moving end is the opposite label of the static end).
          def best_pair(graph, static_walls, moving_walls)
            best = nil
            best_d = nil
            sf = free_ends(graph, static_walls)
            mf = free_ends(graph, moving_walls)
            sf.each do |wa, ea|
              ta = G.tip_world_for_end(wa, ea)
              mf.each do |wb, eb|
                next unless eb == OPP[ea]
                d = G.plan_distance(ta, G.tip_world_for_end(wb, eb))
                next unless best_d.nil? || d < best_d
                best_d = d
                best = [wa, ea, wb, eb]
              end
            end
            best
          end

          # Join every selected group end to end in one straight line. The largest
          # group stays put (first largest in line order); the rest move rigidly.
          # Returns the number of groups joined, or false.
          def join_selected_straight!(model, selected)
            @last_error = nil
            selected = selected.select { |w| G.entity_alive?(w) && G.lumen_module?(w) }
            return fail_with('Select Lumen modules first.') if selected.size < 2
            graph = build_graph(model)
            units = ordered_units(graph, selected)
            if units.size < 2
              return fail_with('The selected modules are already one connected group.')
            end
            anchor = units.each_index.max_by { |i| [units[i].size, -i] }
            merged = units[anchor].dup
            order = ((anchor - 1).downto(0).to_a) + ((anchor + 1)...units.size).to_a
            joined = 0
            order.each do |i|
              graph = build_graph(model)
              pair = best_pair(graph, merged, units[i])
              unless pair
                return fail_with('Could not line these modules up: no free ends that match. ' \
                                 'A group may be closed into a loop.')
              end
              wa, ea, wb, = pair
              res = join!(wa, wb, join_type: C::JOIN_TYPE_STRAIGHT, end_a: ea, allow_swap: false)
              return false unless res
              merged.concat(units[i])
              joined += 1
            end
            joined
          end

          # Menu / panel entry for 3+ selected modules (Straight only).
          def run_multi_join!(walls)
            model = Sketchup.active_model
            model.start_operation("Lumen Join Straight (#{walls.size} modules)", true)
            begin
              n = join_selected_straight!(model, walls)
              unless n
                model.abort_operation
                UI.messagebox(failure_message)
                return false
              end
              Feet.refresh_all!(model)
              G.reapply_join_artwork!(model) if G.respond_to?(:reapply_join_artwork!)
              Sketchup.status_text =
                "Lumen Join: #{n + 1} groups snapped together Straight, in one line (undo = one step)."
              model.commit_operation
              true
            rescue StandardError => e
              begin
                model.abort_operation
              rescue StandardError
                nil
              end
              UI.messagebox("Lumen Join failed:\n#{e.message}")
              false
            end
          end
        end
      end
    end
  end
end
