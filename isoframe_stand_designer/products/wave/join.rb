# frozen_string_literal: true
# Wave joins (v0.1.142). Products::Wave only.
#
# A straight wall is built by Place Extension. This file does not snap a
# starter to an extension, or snap separated Wave modules into a line.
# External 90 turns two modules that are already in one wall: the shared
# 37 mm post stays, and looking from the front the graphic rotates backwards
# 90 degrees (away from the viewer). Modules beyond that module turn with it.
# Join to Lumen / Fabric calls the existing Lumen and Fabric docks.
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

          def run_external!
            return false if defined?(License) && !License.require_active!
            model = Sketchup.active_model
            return false unless model
            waves = selected_waves(model)
            unless waves.size == 2
              return fail(
                'Select the two Wave modules either side of a join. ' \
                'External 90 only. Place Extension already attaches a module to the wall.'
              )
            end
            with_op(model, 'Wave External 90') { pose_external!(waves[0], waves[1]) }
          end

          # One selected Wave module plus one Lumen or one Fabric module.
          # Lumen uses the Wave dock (18.5 mm strip, graphics in one plane).
          # Fabric uses its own Straight, Internal 90 and External 90 docks.
          def run_product_join!
            return false if defined?(License) && !License.require_active!
            model = Sketchup.active_model
            return false unless model
            sel = model.selection.grep(Sketchup::ComponentInstance)
            waves = sel.select { |e| wave?(e) }
            lumens = sel.select { |e| lumen_module?(e) }
            fabrics = sel.select { |e| fabric_wall?(e) }
            if waves.size == 1 && lumens.size == 1 && fabrics.empty?
              return true if dock_wave_lumen!(waves.first, lumens.first)
              return Products::Lumen.run_join!
            end
            if waves.size == 1 && fabrics.size == 1 && lumens.empty?
              return Products::Fabric.run_join!
            end
            fail('Select one Wave module and one Lumen module, or one Wave module and one Fabric module.')
          rescue StandardError => e
            fail("Join failed: #{e.message}")
          end

          # The posted end of the wall on the graphic-front right. He builds left to
          # right, so that is where the next module goes. An extension's other end
          # meets the previous bay; that joint is not this end.
          def wall_free_dock(wave)
            dock = Products::Lumen::Docking
            model = wave.model
            row = dock.wave_row(model, wave).select { |e| dock.wave_module?(e) }
            row = [wave] if row.empty?
            right = GEO.graphic_front_right_vector(wave)
            cands = []
            row.each do |mod|
              %i[right left].each do |en|
                next unless dock.end_has_post?(mod, en)
                next if dock.wave_end_taken?(model, mod, en)
                cands << [mod, en]
              end
            end
            return nil if cands.empty?
            cands.max_by { |mod, en| GEO.plan_dot(dock.tip_for_end(mod, en), right) }
          rescue StandardError
            nil
          end

          # The locked Lumen dock: 18.5 mm strip, bottom 10 mm up, graphics coplanar.
          # The Lumen moves to the free end of the Wave wall.
          def dock_wave_lumen!(wave, lumen)
            model = wave.model
            dock = wall_free_dock(wave)
            wave, wave_end = dock if dock
            model.start_operation('Join Wave to Lumen', true) if model.respond_to?(:start_operation)
            strip = Products::Lumen::Docking.join!(wave, wave_end, lumen)
            unless strip && strip.respond_to?(:valid?) && strip.valid?
              model.abort_operation if model.respond_to?(:abort_operation)
              return false
            end
            model.commit_operation if model.respond_to?(:commit_operation)
            status!('Wave joined to Lumen. The strip fills the outer half of the post.')
            true
          rescue StandardError => e
            begin
              model.abort_operation if model && model.respond_to?(:abort_operation)
            rescue StandardError
              nil
            end
            false
          end

          # Turn `mod_b` relative to `mod_a` when they already share a join.
          # The module on the graphic-front right swings about the shared post
          # until its run points backwards (opposite the graphic front).
          def pose_external!(mod_a, mod_b)
            unless neighbours?(mod_a, mod_b)
              return fail(
                'Those two modules are not already in one wall. ' \
                'Place Extension attaches a module. External 90 does not snap separated modules together.'
              )
            end
            left, right = order_pair(mod_a, mod_b)
            return fail('Select the two Wave modules either side of the join.') unless left && right
            _d, lend, lpt, rend, rpt = closest_tips(left, right)
            far = other_end(rend)
            far_pt = tip_point(right, far)
            run = Geom::Vector3d.new(far_pt.x - lpt.x, far_pt.y - lpt.y, 0)
            return fail('Those two modules have no length to turn.') if run.length < 1.0.mm
            # Already turned backwards: the same button puts the run straight
            # again, along the graphic-front right. He builds left to right, so
            # the right-hand module is the one that swings.
            target, label = turn_target(run, left)
            delta = signed_deg(run, target)
            members = side_members(right, left)
            map = GEO.chain_rigid_map(rpt, lpt, delta)
            apply_map!(members, map)
            return fail('That end is already joined to something else.') unless link_pair!(left, lend, right, rend)
            share_wall!(left, [left] + members)
            status!("Wave #{label}. The post stays. The right-hand module turned.")
            true
          end

          # [:backwards, 'External 90'] or the straight run. Closer angle wins,
          # so a second press on an External 90 straightens it.
          def turn_target(run, left)
            back = back_vector(left)
            straight = GEO.graphic_front_right_vector(left)
            if signed_deg(run, back).abs <= signed_deg(run, straight).abs
              [straight, 'Straight']
            else
              [back, 'External 90']
            end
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

          def lumen_module?(ent)
            return false unless ent && ent.valid? && defined?(Products::Lumen::Geometry)
            Products::Lumen::Geometry.lumen_module?(ent)
          rescue StandardError
            false
          end

          def fabric_wall?(ent)
            return false unless ent && ent.valid?
            Attributes.get(ent, SD::KEY_TYPE).to_s == SD::TYPE_FABRIC_WALL
          rescue StandardError
            false
          end

          def neighbours?(a, b)
            return false unless wave?(a) && wave?(b) && !a.equal?(b)
            touch?(a, b) || linked?(a, b)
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

          def front_vector(mod)
            ya = mod.transformation.yaxis
            unit(Geom::Vector3d.new(ya.x, ya.y, 0))
          end

          # Away from the viewer who is looking at the graphic.
          def back_vector(mod)
            front = front_vector(mod)
            Geom::Vector3d.new(-front.x, -front.y, 0)
          end

          def midpoint(mod)
            h = GEO.world_hinge_end(mod)
            f = GEO.world_open_end(mod)
            Geom::Point3d.new((h.x + f.x) * 0.5, (h.y + f.y) * 0.5, 0)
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
                UI.messagebox("Wave External 90 failed:\n#{e.message}")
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
