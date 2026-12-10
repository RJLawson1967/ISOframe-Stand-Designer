# frozen_string_literal: true
# Wave Join (v0.1.141). Products::Wave only.
#
# Straight: separate modules or groups are seated end to end on the graphic-front
# right and linked into one wall, using the same post and axes Place Extension
# already uses. External 90: the right-hand module of an existing straight join
# swings about that shared 37 mm post until its run points along the graphic
# front (the outside of the corner). Straight puts that run back in line.
# Flex angle is not changed. geometry.rb, flex_tool.rb and wall_graph.rb are
# only called.

module ISOframe
  module StandDesigner
    module Products
      module Wave
        module Join
          module_function

          SD = ::ISOframe::StandDesigner::Constants
          WG = ::ISOframe::StandDesigner::WallGraph
          GEO = ::ISOframe::StandDesigner::Geometry

          def run!
            return false if defined?(License) && !License.require_active!
            model = Sketchup.active_model
            return false unless model
            if defined?(Products::Lumen::Docking)
              pair = Products::Lumen::Docking.selected_pair(model)
              return Products::Lumen.run_join! if pair
            end
            waves = selected_waves(model)
            if waves.size < 2
              UI.messagebox('Select Wave modules to join, or one Wave module and one Lumen module.')
              return false
            end
            parts = components(waves)
            if parts.size == 1 && waves.size == 2
              kind = prompt_corner!
              return false unless kind
              with_op(model, 'Wave Join') { pose_corner!(waves[0], waves[1], kind) }
            elsif parts.size == 1
              UI.messagebox(
                'These modules are already one wall. Select the two modules either side of a join, ' \
                'then choose Straight or External 90.'
              )
              false
            else
              with_op(model, 'Wave Join') { join_straight!(waves) }
            end
          end

          # Seat every separate group onto the one to its graphic-front left.
          # Returns the number of groups that moved, or false.
          def join_straight!(modules)
            parts = components(modules)
            return fail('Select two or more Wave modules that are not already one wall.') if parts.size < 2
            right = GEO.graphic_front_right_vector(parts.first.first)
            parts = parts.sort_by { |comp| GEO.plan_dot(centroid(comp), right) }
            moved = 0
            static = parts.shift
            parts.each do |moving|
              return false unless seat!(static, moving)
              static += moving
              moved += 1
            end
            status!("Wave Join: #{moved + 1} groups in one straight wall (undo = one step).")
            moved
          end

          # kind :straight keeps the run along the wall. :external turns the
          # right-hand module 90° about the shared post, toward the graphic front.
          def pose_corner!(mod_a, mod_b, kind)
            left, right = order_pair(mod_a, mod_b)
            return fail('Select the two Wave modules either side of the join.') unless left && right
            _d, lend, lpt, rend, rpt = closest_tips(left, right)
            far = other_end(rend)
            far_pt = tip_point(right, far)
            run = Geom::Vector3d.new(far_pt.x - lpt.x, far_pt.y - lpt.y, 0)
            return fail('Those two modules have no length to turn.') if run.length < 1.0.mm
            target = kind.to_sym == :external ? front_vector(left) : GEO.graphic_front_right_vector(left)
            delta = signed_deg(run, target)
            members = side_members(right, left)
            map = GEO.chain_rigid_map(rpt, lpt, delta)
            apply_map!(members, map)
            return fail('That end is already joined.') unless link_pair!(left, lend, right, rend)
            share_wall!(left, [left] + members)
            label = kind.to_sym == :external ? 'External 90' : 'Straight'
            status!("Wave Join: #{label}. The right-hand module uses the same post.")
            true
          end

          def prompt_corner!
            labels = ['Straight', 'External 90°']
            unless defined?(UI) && UI.respond_to?(:inputbox)
              return nil
            end
            input = UI.inputbox(['Join'], [labels.first], [labels.join('|')], 'Wave Join')
            return nil unless input && input[0]
            input[0].to_s.include?('External') ? :external : :straight
          rescue StandardError
            nil
          end

          def selected_waves(model)
            model.selection.grep(Sketchup::ComponentInstance).select { |e| wave?(e) }
          rescue StandardError
            []
          end

          def wave?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            type = Attributes.get(ent, SD::KEY_TYPE)
            return false unless type == SD::TYPE_STARTER || type == SD::TYPE_EXTENSION
            Attributes.get(ent, SD::KEY_RANGE) == SD::RANGE_WAVE
          end

          def neighbours?(a, b)
            touch?(a, b) || linked?(a, b)
          end

          def components(modules)
            pending = modules.select { |m| wave?(m) }.uniq
            out = []
            until pending.empty?
              seed = pending.shift
              group = [seed]
              guard = 0
              i = 0
              while i < group.size && guard < 500
                cur = group[i]
                i += 1
                guard += 1
                pending.dup.each do |other|
                  next unless neighbours?(cur, other)
                  group << other
                  pending.delete(other)
                end
              end
              out << group
            end
            out
          end

          def seat!(static_mods, moving)
            s_mod, s_end, s_pt = open_tip(static_mods, :right)
            m_mod, m_end, = open_tip(moving, :left)
            return fail('No open end to join. A wall may already be closed.') unless s_mod && m_mod
            xa, ya, za = axes_at(s_mod, s_end)
            local = local_point(m_mod, m_end)
            z = Floorspace.module_base_z(s_mod.model)
            origin = Geom::Point3d.new(
              s_pt.x - xa.x * local.x - ya.x * local.y,
              s_pt.y - xa.y * local.x - ya.y * local.y,
              z
            )
            target = Geom::Transformation.new(xa, ya, za, origin)
            delta = target * m_mod.transformation.inverse
            apply_map!(moving, delta)
            return fail('That end is already joined.') unless link_pair!(s_mod, s_end, m_mod, m_end)
            share_wall!(s_mod, static_mods + moving)
            true
          end

          def link_pair!(static_mod, static_end, moving_mod, moving_end)
            WG.ensure_module_identity!(static_mod)
            WG.ensure_module_identity!(moving_mod)
            skey = post_key(static_end)
            mkey = post_key(moving_end)
            sid = Attributes.get(static_mod, skey).to_s
            if sid.empty?
              sid = WG.new_id('post')
              Attributes.set(static_mod, skey, sid)
            end
            Attributes.set(moving_mod, mkey, sid)
            smid = Attributes.get(static_mod, SD::KEY_MODULE_ID).to_s
            mmid = Attributes.get(moving_mod, SD::KEY_MODULE_ID).to_s
            s_link = static_end == :hinge ? SD::KEY_PREV_ID : SD::KEY_NEXT_ID
            m_link = moving_end == :hinge ? SD::KEY_PREV_ID : SD::KEY_NEXT_ID
            return false unless set_link!(static_mod, s_link, mmid)
            return false unless set_link!(moving_mod, m_link, smid)
            true
          end

          def set_link!(mod, key, other_id)
            cur = Attributes.get(mod, key).to_s
            return true if cur == other_id
            return false unless cur.empty?
            Attributes.set(mod, key, other_id)
            true
          end

          def share_wall!(source, mods)
            wid = Attributes.get(source, SD::KEY_WALL).to_s
            if wid.empty?
              wid = WG.new_id('wall')
              Attributes.set(source, SD::KEY_WALL, wid)
            end
            mods.each { |m| Attributes.set(m, SD::KEY_WALL, wid) if wave?(m) }
            wid
          end

          def apply_map!(members, map)
            hosts = hosted_instances(members)
            (members + hosts).each do |ent|
              next unless ent && ent.valid?
              ent.transform!(map)
              if Constraints.respond_to?(:ensure_module_on_floor!)
                Constraints.ensure_module_on_floor!(ent)
              end
            end
            true
          end

          def hosted_instances(members)
            return [] if members.empty?
            ids = members.map { |m| Attributes.get(m, SD::KEY_MODULE_ID).to_s }.reject(&:empty?)
            model = members.first.model
            return [] unless model
            model.active_entities.grep(Sketchup::ComponentInstance).select do |e|
              next false if members.any? { |m| m.equal?(e) }
              host = Attributes.get(e, SD::KEY_TABLE_HOST, '').to_s
              host = Attributes.get(e, SD::KEY_SCREEN_HOST, '').to_s if host.empty?
              !host.empty? && ids.include?(host)
            end
          rescue StandardError
            []
          end

          # Modules that stick to `start`, not crossing `blocked` (the module that stays).
          def side_members(start, blocked)
            all = WG.wave_modules(start.model)
            out = [start]
            guard = 0
            i = 0
            while i < out.size && guard < 500
              cur = out[i]
              i += 1
              guard += 1
              all.each do |other|
                next if other.equal?(blocked) || out.any? { |m| m.equal?(other) }
                out << other if neighbours?(cur, other)
              end
            end
            out
          end

          def order_pair(a, b)
            right = GEO.graphic_front_right_vector(a)
            if GEO.plan_dot(midpoint(b), right) >= GEO.plan_dot(midpoint(a), right)
              [a, b]
            else
              [b, a]
            end
          end

          def open_tip(mods, which)
            tips = []
            mods.each do |m|
              %i[hinge free].each do |en|
                pt = tip_point(m, en)
                next if mods.any? { |o| !o.equal?(m) && near_module?(o, pt) }
                tips << [m, en, pt]
              end
            end
            return nil if tips.empty?
            right = GEO.graphic_front_right_vector(tips.first[0])
            pick = which == :right ? tips.max_by { |(_, _, pt)| GEO.plan_dot(pt, right) } : tips.min_by { |(_, _, pt)| GEO.plan_dot(pt, right) }
            pick
          end

          def closest_tips(a, b)
            best = nil
            %i[hinge free].each do |ea|
              pa = tip_point(a, ea)
              %i[hinge free].each do |eb|
                pb = tip_point(b, eb)
                d = pa.distance(pb)
                best = [d, ea, pa, eb, pb] if best.nil? || d < best[0]
              end
            end
            best
          end

          def other_end(en)
            en == :hinge ? :free : :hinge
          end

          def tip_point(mod, en)
            en == :hinge ? GEO.world_hinge_end(mod) : GEO.world_open_end(mod)
          end

          def local_point(mod, en)
            if en == :hinge
              GEO.hinge_center_local
            else
              GEO.end_post_center_local(Attributes.get(mod, SD::KEY_FLEX, 0.0).to_f)
            end
          end

          def axes_at(mod, en)
            tr = mod.transformation
            if en == :hinge
              [unit(tr.xaxis), unit(tr.yaxis), unit(tr.zaxis)]
            else
              flex = Attributes.get(mod, SD::KEY_FLEX, 0.0).to_f
              xl, yl, zl = GEO.outgoing_local_axes(flex)
              [unit(xl.transform(tr)), unit(yl.transform(tr)), unit(zl.transform(tr))]
            end
          end

          def front_vector(mod)
            ya = mod.transformation.yaxis
            unit(Geom::Vector3d.new(ya.x, ya.y, 0))
          end

          def midpoint(mod)
            h = GEO.world_hinge_end(mod)
            f = GEO.world_open_end(mod)
            Geom::Point3d.new((h.x + f.x) * 0.5, (h.y + f.y) * 0.5, 0)
          end

          def centroid(mods)
            pts = mods.map { |m| midpoint(m) }
            n = pts.size.to_f
            Geom::Point3d.new(pts.sum(&:x) / n, pts.sum(&:y) / n, 0)
          end

          def touch?(a, b)
            d, = closest_tips(a, b)
            d <= SD::POST_JOIN_TOL_MM.mm
          end

          def linked?(a, b)
            ia = Attributes.get(a, SD::KEY_MODULE_ID).to_s
            ib = Attributes.get(b, SD::KEY_MODULE_ID).to_s
            return false if ia.empty? || ib.empty?
            [SD::KEY_NEXT_ID, SD::KEY_PREV_ID].any? do |key|
              Attributes.get(a, key).to_s == ib || Attributes.get(b, key).to_s == ia
            end
          end

          def near_module?(mod, pt)
            %i[hinge free].any? { |en| tip_point(mod, en).distance(pt) <= SD::POST_JOIN_TOL_MM.mm }
          end

          def post_key(en)
            en == :hinge ? SD::KEY_POST_HINGE : SD::KEY_POST_FREE
          end

          def signed_deg(from_vec, to_vec)
            cross = from_vec.x * to_vec.y - from_vec.y * to_vec.x
            dot = from_vec.x * to_vec.x + from_vec.y * to_vec.y
            Math.atan2(cross, dot) * 180.0 / Math::PI
          end

          def unit(vec)
            g = Geom::Vector3d.new(vec.x, vec.y, vec.z)
            g.length = 1.0
            g
          end

          def with_op(model, name)
            if model.respond_to?(:start_operation)
              model.start_operation(name, true)
              begin
                ok = yield
                if ok
                  model.commit_operation if model.respond_to?(:commit_operation)
                elsif model.respond_to?(:abort_operation)
                  model.abort_operation
                end
                ok
              rescue StandardError => e
                model.abort_operation if model.respond_to?(:abort_operation)
                UI.messagebox("Wave Join failed:\n#{e.message}")
                false
              end
            else
              yield
            end
          end

          def status!(text)
            Sketchup.status_text = text if Sketchup.respond_to?(:status_text=)
          end

          def fail(msg)
            UI.messagebox(msg) if defined?(UI) && UI.respond_to?(:messagebox)
            false
          end
        end
      end
    end
  end
end
