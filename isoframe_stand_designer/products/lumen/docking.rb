# frozen_string_literal: true
# Lumen <-> Wave docking (v0.1.132). Lives in Products::Lumen; it only READS Wave
# geometry/attributes (hinge/open end points, flex, height) and never edits Wave code.
#
# A Wave graphic stops at the centre line of its end post, so the outer half of
# that post (18.5 mm) shows no graphic. When a Lumen module is joined to a Wave
# end, this adds a plain graphic strip (18.5 mm wide, full Wave graphic height)
# filling exactly that half, so the Lumen aluminium meets the post face:
#
#   Wave graphic | strip 18.5 mm | Lumen module     (plan, along the wall)
#
# The Lumen module sits exactly one strip width out from the Wave end tip, with its
# graphic face flush with the Wave graphic face (centre line 18.5 mm behind the
# Wave centre line). Straight only, same front side, floor lock kept.
#
# Wave ends use the viewer's view like Lumen: :right = hinge end (graphic-front
# right), :left = open/free end. Mating rule is the Lumen one: Wave :right <-> Lumen
# :left, Wave :left <-> Lumen :right.
#
# The Wave side never moves unless the Lumen row is already docked elsewhere;
# then the other Wave row (its connected Wave modules + their tables/screens)
# is moved rigidly instead. A row that is docked on both sides cannot be moved.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module Docking
          module_function

          C = Products::Lumen::Constants
          G = Products::Lumen::Geometry
          SD = ::ISOframe::StandDesigner::Constants
          OPP = { left: :right, right: :left }.freeze

          MOVE_REFUSAL = 'That module row is already joined to a Wave wall and cannot move. ' \
                         'Join the other module to it instead.'

          def wave_geometry
            ::ISOframe::StandDesigner::Geometry
          end

          # ------------------------------------------------------------------
          # Identification (read-only)
          # ------------------------------------------------------------------
          def wave_module?(ent)
            return false unless G.entity_alive?(ent) && ent.is_a?(Sketchup::ComponentInstance)
            type = Attributes.get(ent, SD::KEY_TYPE)
            return false unless type == SD::TYPE_STARTER || type == SD::TYPE_EXTENSION
            Attributes.get(ent, SD::KEY_RANGE) == SD::RANGE_WAVE
          end

          def joinable?(ent)
            G.lumen_module?(ent) || wave_module?(ent)
          end

          def wave_instances(model)
            model.active_entities.grep(Sketchup::ComponentInstance).select { |e| wave_module?(e) }
          end

          def wave_flex(wave)
            Attributes.get(wave, SD::KEY_FLEX, 0.0).to_f
          end

          def wave_height_key(wave)
            key = Attributes.get(wave, SD::KEY_HEIGHT, SD::DEFAULT_HEIGHT).to_s.downcase
            SD::HEIGHTS_MM.key?(key) ? key : SD::DEFAULT_HEIGHT
          end

          # Only the starter has its own post at the open (viewer-left) end.
          def end_has_post?(wave, end_sym)
            return true if end_sym == :right
            Attributes.get(wave, SD::KEY_TYPE) == SD::TYPE_STARTER
          end

          # ------------------------------------------------------------------
          # Wave end frames
          # ------------------------------------------------------------------
          def unit(vec)
            v = Geom::Vector3d.new(vec.x, vec.y, vec.z)
            v.length = 1
            v
          end

          # { tip:, xa:, ya:, za:, frame: } at the post centre of a Wave end. The
          # frame axes run along the Wave graphic at that end (the open end follows
          # its flex yaw); z is the floor-sitting base height.
          def end_frame(wave, end_sym)
            wg = wave_geometry
            tr = wave.transformation
            if end_sym == :right
              xa = unit(tr.xaxis)
              ya = unit(tr.yaxis)
              za = unit(tr.zaxis)
              raw = wg.world_hinge_end(wave)
            else
              xl, yl, zl = wg.outgoing_local_axes(wave_flex(wave))
              xa = unit(xl.transform(tr))
              ya = unit(yl.transform(tr))
              za = unit(zl.transform(tr))
              raw = wg.world_open_end(wave)
            end
            z = Floorspace.module_base_z(wave.model)
            tip = Geom::Point3d.new(raw.x, raw.y, z)
            { tip: tip, xa: xa, ya: ya, za: za,
              frame: Geom::Transformation.new(xa, ya, za, tip) }
          end

          def tip_for_end(wall, end_sym)
            return G.tip_world_for_end(wall, end_sym) unless wave_module?(wall)
            end_frame(wall, end_sym.to_sym == :left ? :left : :right)[:tip]
          end

          def nearest_end(wall, point)
            return G.nearest_end_at_point(wall, point) unless wave_module?(wall)
            return :right unless point
            dl = tip_for_end(wall, :left).distance(point)
            dr = tip_for_end(wall, :right).distance(point)
            dl <= dr ? :left : :right
          rescue StandardError
            :right
          end

          def best_mating_ends(wall_a, wall_b)
            best = [:right, :right]
            best_d = 1.0e12
            %i[left right].each do |ea|
              pa = tip_for_end(wall_a, ea)
              %i[left right].each do |eb|
                d = pa.distance(tip_for_end(wall_b, eb))
                next unless d < best_d
                best_d = d
                best = [ea, eb]
              end
            end
            best
          rescue StandardError
            [:right, :right]
          end

          def mixed?(wall_a, wall_b)
            (wave_module?(wall_a) && G.lumen_module?(wall_b)) ||
              (G.lumen_module?(wall_a) && wave_module?(wall_b))
          end

          # Exactly one Wave module + one Lumen module selected -> [wave, lumen].
          def selected_pair(model)
            sel = model.selection.grep(Sketchup::ComponentInstance)
            waves = sel.select { |e| wave_module?(e) }
            lumens = sel.select { |e| G.lumen_module?(e) }
            return nil unless waves.size == 1 && lumens.size == 1
            [waves.first, lumens.first]
          end

          # ------------------------------------------------------------------
          # Poses
          # ------------------------------------------------------------------
          def strip_width
            C::WAVE_STRIP_WIDTH_MM
          end

          # Lumen pose = Wave end frame * rel (translation in frame axes).
          def lumen_rel(end_sym, lumen_width_mm)
            x = end_sym == :right ? -(strip_width + lumen_width_mm.to_f) : strip_width
            Geom::Transformation.translation(
              Geom::Vector3d.new(x.mm, -C::WAVE_FRONT_SHIFT_MM.mm, 0)
            )
          end

          def lumen_target(wave, end_sym, lumen)
            end_frame(wave, end_sym)[:frame] * lumen_rel(end_sym, G.wall_width_mm(lumen))
          end

          def strip_pose(wave, end_sym)
            x = end_sym == :right ? -strip_width : 0.0
            end_frame(wave, end_sym)[:frame] *
              Geom::Transformation.translation(Geom::Vector3d.new(x.mm, 0, 0))
          end

          def pose_close?(a, b)
            return false unless a.origin.distance(b.origin) <= C::WAVE_TIP_TOL_MM.mm
            dx = a.xaxis.x * b.xaxis.x + a.xaxis.y * b.xaxis.y + a.xaxis.z * b.xaxis.z
            dy = a.yaxis.x * b.yaxis.x + a.yaxis.y * b.yaxis.y + a.yaxis.z * b.yaxis.z
            dx > 0.9999 && dy > 0.9999
          end

          # ------------------------------------------------------------------
          # Strips
          # ------------------------------------------------------------------
          def strip?(ent)
            G.entity_alive?(ent) && ent.is_a?(Sketchup::ComponentInstance) &&
              Attributes.get(ent, SD::KEY_TYPE).to_s == C::TYPE_WAVE_STRIP
          end

          def strips(model)
            model.active_entities.grep(Sketchup::ComponentInstance).select { |e| strip?(e) }
          end

          def strip_wave_pid(strip)
            Attributes.get(strip, C::KEY_STRIP_WAVE_PID, '').to_s
          end

          def strip_lumen_pid(strip)
            Attributes.get(strip, C::KEY_STRIP_LUMEN_PID, '').to_s
          end

          def strip_wave_end(strip)
            Attributes.get(strip, C::KEY_STRIP_WAVE_END, 'right').to_s == 'left' ? :left : :right
          end

          # The strip's bottom edge sits at the Wave graphic bottom (GRAPHIC_Z_BOT_MM above the
          # module base). Its origin is the module base, so it is NOT a floor-sitter: the
          # floor clamp (lowest point on the floor) would lower it by that amount.
          def strip_bottom_mm
            wave_geometry::GRAPHIC_Z_BOT_MM
          end

          def strip_definition_name(height_key)
            h = SD::HEIGHTS_MM[height_key]
            # Width is part of the name so a model that already cached the 20 mm
            # mesh builds the 18.5 mm one instead of reusing the old definition.
            w = (strip_width * 10).round
            "#{C::WAVE_STRIP_DEFN_PREFIX} #{height_key} h#{h.round} z#{strip_bottom_mm.round} w#{w}"
          end

          def strip_definition!(model, height_key)
            wg = wave_geometry
            h = SD::HEIGHTS_MM[height_key]
            name = strip_definition_name(height_key)
            defn = model.definitions[name]
            defn = model.definitions.add(name) if defn.nil? || defn.image?
            if defn.entities.size == 0
              y0 = SD::HALF_POST_MM + wg::GRAPHIC_FRONT_CLEARANCE_MM
              y1 = y0 + wg::GRAPHIC_THICKNESS_MM
              z0 = strip_bottom_mm
              G.add_box!(
                defn.entities,
                Geom::Point3d.new(0, y0.mm, z0.mm),
                Geom::Point3d.new(strip_width.mm, y1.mm, (z0 + h).mm),
                Sketchup::Color.new(*wg::GRAPHIC_PLAIN_RGB),
                C::GROUP_WAVE_STRIP
              )
            end
            defn
          end

          def erase_strip!(strip)
            strip.erase! if G.entity_alive?(strip)
          end

          def strip_for_wave_end(model, wave, end_sym, list = nil)
            pid = G.persistent_id_str(wave)
            (list || strips(model)).find do |s|
              strip_wave_pid(s) == pid && strip_wave_end(s) == end_sym
            end
          end

          def strip_for_lumen_end(model, lumen, end_sym, list = nil)
            pid = G.persistent_id_str(lumen)
            (list || strips(model)).find do |s|
              strip_lumen_pid(s) == pid &&
                Attributes.get(s, C::KEY_STRIP_LUMEN_END, '').to_s == end_sym.to_s
            end
          end

          def build_strip!(model, wave, end_sym, lumen)
            hkey = wave_height_key(wave)
            defn = strip_definition!(model, hkey)
            inst = model.active_entities.add_instance(defn, strip_pose(wave, end_sym))
            return nil unless G.entity_alive?(inst)
            inst.name = C::WAVE_STRIP_INSTANCE_NAME
            Attributes.set_many(inst, {
              SD::KEY_RANGE => C::RANGE_LUMEN,
              SD::KEY_TYPE => C::TYPE_WAVE_STRIP,
              SD::KEY_HEIGHT => hkey,
              C::KEY_STRIP_WAVE_PID => G.persistent_id_str(wave),
              C::KEY_STRIP_LUMEN_PID => G.persistent_id_str(lumen),
              C::KEY_STRIP_WAVE_END => end_sym.to_s,
              C::KEY_STRIP_LUMEN_END => OPP[end_sym].to_s,
              C::KEY_STRIP_HEIGHT_MM => SD::HEIGHTS_MM[hkey].to_s
            })
            inst
          end

          # State of one strip against the current model:
          #   :ok       matches an exact Wave + Lumen pair and is posed / built as expected
          #   :refresh  pair matches but the strip itself needs re-posing / rebuilding / unflagging
          #   :orphan   its Wave or Lumen module is gone, or they no longer sit on the dock pose,
          #             or it duplicates another strip of the same pair
          def strip_state(model, strip, wave_by_pid, seen = nil)
            wave = wave_by_pid[strip_wave_pid(strip)]
            lumen = G.find_module_by_pid(model, strip_lumen_pid(strip))
            return :orphan unless wave && lumen && docked_pose_ok?(wave, strip_wave_end(strip), lumen)
            if seen
              key = [strip_wave_pid(strip), strip_wave_end(strip), strip_lumen_pid(strip)]
              return :orphan if seen[key]
              seen[key] = true
            end
            strip_current?(model, strip, wave) ? :ok : :refresh
          end

          def strip_current?(model, strip, wave)
            hkey = wave_height_key(wave)
            return false unless Attributes.get(strip, SD::KEY_HEIGHT, '').to_s == hkey
            return false unless strip.definition.name == strip_definition_name(hkey)
            return false unless Attributes.get(strip, SD::KEY_FLOOR_SLIDE, '').to_s.empty?
            want = strip_pose(wave, strip_wave_end(strip))
            pose_close?(strip.transformation, want) &&
              strip.transformation.origin.distance(want.origin) < 0.01.mm
          end

          def wave_by_pid_map(model)
            map = {}
            wave_instances(model).each { |w| map[G.persistent_id_str(w)] = w }
            map
          end

          # True when any strip is orphaned, duplicated, legacy (floor-flagged / old
          # height) or off its pose. Read-only; used to decide whether a clean-up runs.
          def strips_stale?(model)
            list = strips(model)
            return false if list.empty?
            map = wave_by_pid_map(model)
            seen = {}
            list.any? { |s| strip_state(model, s, map, seen) != :ok }
          rescue StandardError
            false
          end

          # Keep every strip that still matches an exact Wave + Lumen pair (re-posed,
          # rebuilt to the current design if needed); erase the rest (a module moved
          # away, deleted, resized, re-joined elsewhere, duplicate). erase: false only
          # re-poses (used during a live drag, when poses are transient).
          # Returns the number of strips erased.
          def sync!(model, erase: true)
            erased = 0
            map = wave_by_pid_map(model)
            seen = {}
            strips(model).each do |s|
              case strip_state(model, s, map, seen)
              when :ok
                next
              when :refresh
                refresh_strip!(model, s, map[strip_wave_pid(s)])
              else
                next unless erase
                erase_strip!(s)
                erased += 1
              end
            end
            erased
          rescue StandardError => e
            puts "[ISOframe][Lumen] strip sync failed: #{e.message}"
            0
          end

          def docked_pose_ok?(wave, end_sym, lumen)
            return false unless end_has_post?(wave, end_sym)
            pose_close?(lumen.transformation, lumen_target(wave, end_sym, lumen))
          end

          def refresh_strip!(model, strip, wave)
            end_sym = strip_wave_end(strip)
            hkey = wave_height_key(wave)
            defn = strip_definition!(model, hkey)
            strip.definition = defn unless strip.definition.equal?(defn)
            Attributes.set(strip, SD::KEY_HEIGHT, hkey) if Attributes.get(strip, SD::KEY_HEIGHT, '').to_s != hkey
            Attributes.set(strip, C::KEY_STRIP_HEIGHT_MM, SD::HEIGHTS_MM[hkey].to_s)
            # v0.1.133 and earlier flagged strips as floor-sitters: the floor clamp then
            # dropped them by their bottom edge to the floor (10 mm below the Wave graphic).
            unless Attributes.get(strip, SD::KEY_FLOOR_SLIDE, '').to_s.empty?
              Attributes.set(strip, SD::KEY_FLOOR_SLIDE, '')
            end
            want = strip_pose(wave, end_sym)
            exact = pose_close?(strip.transformation, want) &&
                    strip.transformation.origin.distance(want.origin) < 0.01.mm
            strip.transformation = want unless exact
          end

          # ------------------------------------------------------------------
          # Docked rows
          # ------------------------------------------------------------------
          # True when a strip ties any of these modules (Lumen or Wave) to the other
          # product. `ignore` = a strip being replaced.
          def docked?(model, walls, ignore = nil)
            pids = walls.map { |w| G.persistent_id_str(w) }
            strips(model).any? do |s|
              next false if ignore && ignore.entityID == s.entityID
              pids.include?(strip_wave_pid(s)) || pids.include?(strip_lumen_pid(s))
            end
          end

          def wave_tips(wave)
            %i[left right].map { |e| tip_for_end(wave, e) }
          end

          def wave_end_taken?(model, wave, end_sym)
            tip = tip_for_end(wave, end_sym)
            tol = SD::POST_JOIN_TOL_MM.mm
            wave_instances(model).any? do |o|
              next false if o.entityID == wave.entityID
              wave_tips(o).any? { |t| t.distance(tip) <= tol }
            end
          end

          # Connected Wave modules (tips within the post join tolerance) + the
          # tables / screens hosted on them.
          def wave_row(model, wave)
            all = wave_instances(model)
            tol = SD::POST_JOIN_TOL_MM.mm
            row = { wave.entityID => wave }
            queue = [wave]
            until queue.empty?
              m = queue.shift
              mt = wave_tips(m)
              all.each do |o|
                next if row.key?(o.entityID)
                next unless wave_tips(o).any? { |t| mt.any? { |q| q.distance(t) <= tol } }
                row[o.entityID] = o
                queue << o
              end
            end
            mods = row.values
            ids = mods.map { |m| Attributes.get(m, SD::KEY_MODULE_ID, '').to_s }.reject(&:empty?)
            extras = model.active_entities.grep(Sketchup::ComponentInstance).select do |e|
              next false if row.key?(e.entityID)
              host = Attributes.get(e, SD::KEY_TABLE_HOST, '').to_s
              host = Attributes.get(e, SD::KEY_SCREEN_HOST, '').to_s if host.empty?
              !host.empty? && ids.include?(host)
            end
            mods + extras
          end

          # ------------------------------------------------------------------
          # Join: Wave end + Lumen module (Straight, same front)
          # Returns the strip instance, or false (Chains.last_error holds why).
          # ------------------------------------------------------------------
          def join!(wave, wave_end, lumen)
            Chains.fail_with(nil)
            unless wave_module?(wave) && G.lumen_module?(lumen)
              return Chains.fail_with('Pick one Wave module and one Lumen module.')
            end
            end_sym = wave_end.to_sym == :left ? :left : :right
            lumen_end = OPP[end_sym]
            model = lumen.model
            unless end_has_post?(wave, end_sym)
              return Chains.fail_with('That end of the Wave module continues into the next Wave ' \
                                      'module. Pick the end of the Wave wall.')
            end
            if wave_end_taken?(model, wave, end_sym)
              return Chains.fail_with('That Wave end is already joined to another Wave module. ' \
                                      'Pick the open end of the Wave wall.')
            end
            all = strips(model)
            at_wave_end = strip_for_wave_end(model, wave, end_sym, all)
            same = at_wave_end && strip_lumen_pid(at_wave_end) == G.persistent_id_str(lumen) ? at_wave_end : nil
            if at_wave_end && !same
              return Chains.fail_with('That Wave end already has a Lumen module joined. ' \
                                      'Use the other end, or move that module away first.')
            end
            other_lumen = strip_for_lumen_end(model, lumen, lumen_end, all)
            if other_lumen && !same
              return Chains.fail_with('That end of the Lumen module is already joined to a Wave ' \
                                      'wall. Join its other end, or pick another module.')
            end
            graph = Chains.build_graph(model)
            if Chains.end_taken?(graph, lumen, lumen_end)
              return Chains.fail_with('That end of the Lumen module is already joined to another ' \
                                      'Lumen module. Join to a free end.')
            end

            target = lumen_target(wave, end_sym, lumen)
            unless pose_close?(lumen.transformation, target)
              group = Chains.component(graph, lumen)
              if !docked?(model, group, same)
                move_lumen_group!(graph, group, lumen, target)
              else
                row = wave_row(model, wave)
                if docked?(model, row, same)
                  return Chains.fail_with('Both rows are already joined to other products and ' \
                                          'cannot move. Move one of them by hand first.')
                end
                move_wave_row!(row, wave, end_sym, lumen)
              end
            end

            erase_strip!(same) if same
            strip = build_strip!(model, wave, end_sym, lumen)
            return Chains.fail_with('The strip could not be made.') unless strip
            sync!(model)
            if defined?(Follow)
              Follow.snapshot!(model)
              Follow.watch_waves!(model)
            end
            strip
          end

          def move_lumen_group!(graph, group, lumen, target)
            joins = Chains.connectors_inside(graph, group)
            old = lumen.transformation
            lumen.transformation = target
            Constraints.snap_floor_sitting_to_floor!(lumen)
            tr = lumen.transformation * old.inverse
            Chains.carry!(group, joins, lumen, tr)
          end

          # The Lumen row is fixed: place the Wave row so its end frame sits where
          # the Lumen target pose says (frame' = lumen_pose * rel^-1).
          def move_wave_row!(row, wave, end_sym, lumen)
            frame = end_frame(wave, end_sym)[:frame]
            want = lumen.transformation * lumen_rel(end_sym, G.wall_width_mm(lumen)).inverse
            tr = want * frame.inverse
            row.each { |m| m.transform!(tr) if G.entity_alive?(m) }
            true
          end

          # JoinTool entry: any order of clicks. The Wave end is the one clicked on
          # the Wave module; the Lumen end is its mate.
          def join_pair!(wall_a, end_a, wall_b, end_b)
            if wave_module?(wall_a) && G.lumen_module?(wall_b)
              join!(wall_a, end_a, wall_b)
            elsif G.lumen_module?(wall_a) && wave_module?(wall_b)
              join!(wall_b, end_b, wall_a)
            else
              Chains.fail_with('Pick one Wave module and one Lumen module.')
            end
          end
        end
      end
    end
  end
end
