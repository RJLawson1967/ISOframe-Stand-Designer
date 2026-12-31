# frozen_string_literal: true
# Lumen base supports (v0.1.129 folding, v0.1.130 one narrow foot, independent pivots).
# Products::Lumen only.
#
# Each module has 4 separate, identical base supports: front-right, front-left,
# rear-right, rear-left ("right"/"left" = viewer side, local X=0 / X=width).
# The foot is the Wave front foot narrowed to 37 mm; rear feet are the same foot
# turned 180 deg. Each pivots independently about a vertical axis 18.5 mm in from
# its frame face (pivots 37 mm apart, 75 mm in from the module edge) and folds
# toward the module centre underneath.
#
# Fold angles are 0 (deployed), 45 (Internal 90 corner clearance, automatic)
# and 90 (tucked under, set with Feet…). Angles are baked into cached module
# definitions named by a 4-char code (0 / 4 / 9 per foot), so a fold change is a
# definition swap exactly like Frame Size. Nothing is rebuilt per click.
#
# Stored per module: KEY_FEET = the user's choice (only 0 / 9). The 45 deg
# corner fold is derived from the Internal 90 connectors each time, so
# re-joining Straight automatically restores the corner feet.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module Feet
          module_function

          C = Products::Lumen::Constants

          DEPLOYED = '0000'
          REAR_FOLDED = '0099'
          ALL_FOLDED = '9999'
          CODE_DEG = { '0' => 0.0, '4' => 45.0, '9' => 90.0 }.freeze

          CHOICES = [
            ['deployed', 'Deployed', DEPLOYED],
            ['rear_folded', 'Rear folded (tight to wall)', REAR_FOLDED],
            ['all_folded', 'All folded (transport)', ALL_FOLDED]
          ].freeze

          EPS = 1e-9

          # ------------------------------------------------------------------
          # Codes
          # ------------------------------------------------------------------
          def normalize_code(raw)
            s = raw.to_s
            return DEPLOYED unless s.length == 4
            s.chars.map { |ch| CODE_DEG.key?(ch) ? ch : '0' }.join
          end

          def angle_deg(code, index)
            CODE_DEG[normalize_code(code)[index]] || 0.0
          end

          # Arm index at a module end: 0 = right tip (local X=0), 1 = left tip.
          # Front arms are 0..1, rear arms 2..3.
          def front_index_for_end(end_sym)
            end_sym.to_sym == :left ? 1 : 0
          end

          def user_code(inst)
            normalize_code(Attributes.get(inst, C::KEY_FEET, DEPLOYED))
          end

          def set_user_code!(inst, code)
            norm = normalize_code(code).tr('4', '0')
            Attributes.set(inst, C::KEY_FEET, norm)
            norm
          end

          def choice_for_code(code)
            c = normalize_code(code).tr('4', '0')
            CHOICES.find { |_, _, cc| cc == c } || ['custom', 'custom feet', c]
          end

          # ------------------------------------------------------------------
          # Corner rule: front arm at a module end that touches an Internal 90
          # connector folds 45 deg (stays 90 if the user already folded it).
          # ------------------------------------------------------------------
          def corner_ends(inst, joins)
            ends = []
            pid = Geometry.persistent_id_str(inst)
            return ends if pid.empty?
            joins.each do |j|
              next unless Geometry.entity_alive?(j)
              a = Attributes.get(j, C::KEY_JOIN_WALL_A_PID, '').to_s
              b = Attributes.get(j, C::KEY_JOIN_WALL_B_PID, '').to_s
              next unless a == pid || b == pid
              o = j.transformation.origin
              dl = plan_dist(o, Geometry.viewer_left_tip_world(inst))
              dr = plan_dist(o, Geometry.viewer_right_tip_world(inst))
              ends << (dl < dr ? :left : :right)
            end
            ends.uniq
          end

          def plan_dist(p, q)
            Math.hypot(p.x - q.x, p.y - q.y)
          end

          def effective_code(inst, joins)
            chars = user_code(inst).chars
            corner_ends(inst, joins).each do |e|
              i = front_index_for_end(e)
              chars[i] = '4' if chars[i] == '0'
            end
            chars.join
          end

          # Swap the module onto the definition for its effective fold code.
          # Returns true when the definition changed.
          def refresh_one!(inst, joins)
            return false unless Geometry.entity_alive?(inst) && Geometry.lumen_module?(inst)
            code = effective_code(inst, joins)
            want = Geometry.definition_for!(
              inst.model, Geometry.wall_width_mm(inst), Geometry.wall_height_key(inst),
              front: Geometry.front_graphic?(inst), rear: Geometry.rear_graphic?(inst),
              feet: code
            )
            return false if inst.definition.equal?(want) || inst.definition.name == want.name
            inst.definition = want
            true
          end

          # All modules in the model (cheap: one scan of the top level).
          def refresh_all!(model)
            scene = Geometry.snap_scene(model)
            n = 0
            scene[:walls].each do |w|
              n += 1 if refresh_one!(w, scene[:joins])
            end
            n
          rescue StandardError => e
            puts "[ISOframe][Lumen] refresh_all! feet failed: #{e.message}"
            0
          end

          # ------------------------------------------------------------------
          # Geometry
          # ------------------------------------------------------------------
          # Foot i (0 front-right, 1 front-left, 2 rear-right, 3 rear-left) as a
          # transform inside the module definition. The foot definition has its
          # pivot at the origin, so: rotate about the origin (rear feet start
          # turned 180 deg, then the fold angle toward the module centre), then
          # move the pivot to its place on the base.
          def arm_spec(index, width_mm, angle_deg)
            front = index < 2
            right = index.even?
            x = right ? C::FOOT_INSET_MM : width_mm.to_f - C::FOOT_INSET_MM
            pivot_y = front ? C::ARM_PIVOT_FRONT_Y_MM : C::ARM_PIVOT_REAR_Y_MM
            toward_centre = right ? 1.0 : -1.0
            sign = front ? -toward_centre : toward_centre
            base = front ? 0.0 : 180.0
            { x: x, pivot_y: pivot_y, front: front, angle_deg: angle_deg.to_f,
              rot_deg: base + sign * angle_deg.to_f }
          end

          def arm_transform(spec)
            move = Geom::Transformation.translation(
              Geom::Vector3d.new(spec[:x].mm, spec[:pivot_y].mm, 0)
            )
            return move if spec[:rot_deg].abs < EPS
            rot = Geom::Transformation.rotation(
              Geom::Point3d.new(0, 0, 0), Geom::Vector3d.new(0, 0, 1),
              spec[:rot_deg] * Math::PI / 180.0
            )
            move * rot
          end

          def add_feet!(defn, width_mm, code)
            code = normalize_code(code)
            foot = foot_definition!(defn.model)
            return unless foot
            4.times do |i|
              spec = arm_spec(i, width_mm, angle_deg(code, i))
              inst = defn.entities.add_instance(foot, arm_transform(spec))
              inst.name = "#{C::GROUP_FOOT}_#{i}" if inst
            end
          end

          # ------------------------------------------------------------------
          # The one foot definition (cached): Wave front foot, narrowed to
          # FOOT_WIDTH_MM, starting at its pivot (origin), pointing +Y.
          # ------------------------------------------------------------------
          def foot_definition!(model)
            name = C::DEFN_FOOT
            defn = model.definitions[name]
            return defn if defn && !defn.image? && defn.entities.size > 0
            defn = model.definitions.add(name) if defn.nil? || defn.image?
            color = Sketchup::Color.new(*C::FOOT_RGB)
            built = false
            begin
              polys = read_obj_polys(MeshImport.model_path!(C::OBJ_FOOT))
              built = build_foot_from_polys!(defn, polys, color)
            rescue StandardError => e
              puts "[ISOframe][Lumen] foot OBJ failed (#{e.message}); using outline"
            end
            build_foot_from_outline!(defn, color) unless built
            defn
          end

          def read_obj_polys(path)
            verts = []
            polys = []
            File.foreach(path) do |line|
              parts = line.strip.split
              next if parts.empty?
              if parts[0] == 'v'
                verts << [parts[1].to_f, parts[2].to_f, parts[3].to_f]
              elsif parts[0] == 'f'
                pts = parts[1..-1].map { |t| verts[t.split('/').first.to_i - 1] }
                next if pts.size < 3 || pts.any?(&:nil?)
                (1...(pts.size - 1)).each { |k| polys << [pts[0], pts[k], pts[k + 1]] }
              end
            end
            polys
          end

          def cut_y
            C::FOOT_MESH_CUT_Y_MM
          end

          def inside_half?(pt)
            pt[1] >= cut_y
          end

          # Sutherland-Hodgman against the plane Y = cut_y (keep the front side).
          # Points are [x, y, z] mm.
          def clip_poly(poly)
            split = cut_y
            out = []
            n = poly.size
            n.times do |i|
              a = poly[i]
              b = poly[(i + 1) % n]
              ina = inside_half?(a)
              inb = inside_half?(b)
              out << a if ina
              next unless ina != inb
              t = (split - a[1]) / (b[1] - a[1])
              out << [a[0] + t * (b[0] - a[0]), split, a[2] + t * (b[2] - a[2])]
            end
            dedupe_ring(out)
          end

          def dedupe_ring(pts)
            res = []
            pts.each do |p|
              last = res.last
              next if last && same_pt?(last, p)
              res << p
            end
            res.pop while res.size > 1 && same_pt?(res.first, res.last)
            res
          end

          def same_pt?(p, q)
            (p[0] - q[0]).abs < 1e-7 && (p[1] - q[1]).abs < 1e-7 && (p[2] - q[2]).abs < 1e-7
          end

          # -> [kept polygons, closed cap loops on the cut plane]
          def cut_polys(polys)
            kept = []
            segs = []
            split = cut_y
            polys.each do |poly|
              c = clip_poly(poly)
              next if c.size < 3
              kept << c
              c.size.times do |i|
                p = c[i]
                q = c[(i + 1) % c.size]
                next unless (p[1] - split).abs < 1e-7 && (q[1] - split).abs < 1e-7
                segs << [p, q] unless same_pt?(p, q)
              end
            end
            [kept, cap_loops(segs)]
          end

          # Narrow so the widest part of the kept foot is FOOT_WIDTH_MM (X only) and
          # move the pivot to the origin.
          def foot_scale(points)
            half = points.map { |p| p[0].abs }.max.to_f
            half > 0 ? C::FOOT_WIDTH_MM / (2.0 * half) : 1.0
          end

          def fit_pt(p, scale)
            [p[0] * scale, p[1] - cut_y, p[2]]
          end

          def pt_key(p)
            [p[0].round(3), p[2].round(3)]
          end

          # Chain cut segments into closed loops (empty when the cut is not watertight).
          def cap_loops(segs)
            adj = Hash.new { |h, k| h[k] = [] }
            pos = {}
            segs.each_with_index do |(p, q), i|
              kp = pt_key(p)
              kq = pt_key(q)
              pos[kp] = p
              pos[kq] = q
              adj[kp] << [kq, i]
              adj[kq] << [kp, i]
            end
            used = {}
            loops = []
            segs.each_with_index do |(p, _q), i|
              next if used[i]
              start = pt_key(p)
              loop_pts = [start]
              cur = start
              closed = false
              guard = 0
              while guard < segs.size + 2
                guard += 1
                step = adj[cur].find { |_k, si| !used[si] }
                break unless step
                nxt, si = step
                used[si] = true
                if nxt == start
                  closed = true
                  break
                end
                loop_pts << nxt
                cur = nxt
              end
              loops << loop_pts.map { |k| pos[k] } if closed && loop_pts.size >= 3
            end
            loops
          end

          def build_foot_from_polys!(defn, polys, color)
            kept, loops = cut_polys(polys)
            return false if kept.empty?
            scale = foot_scale(kept.flatten(1))
            ents = defn.entities
            faces = []
            (kept + loops).each do |poly|
              pts = poly.map do |q|
                x, y, z = fit_pt(q, scale)
                Geom::Point3d.new(x.mm, y.mm, z.mm)
              end
              faces << safe_face(ents, pts)
            end
            faces.compact.each do |f|
              f.material = color
              f.back_material = color
            end
            ents.size > 0
          end

          def safe_face(ents, pts)
            ents.add_face(pts)
          rescue StandardError
            nil
          end

          # Plan outline of the narrowed foot, pivot at the origin: [[x, y, 0], ...]
          def outline_poly
            ring = C::FOOT_OUTLINE_MM.map { |x, y| [x.to_f, y.to_f, 0.0] }
            clipped = clip_poly(ring)
            scale = foot_scale(clipped)
            clipped.map { |q| fit_pt(q, scale) }
          end

          # Fallback: the outline extruded 10 mm.
          def build_foot_from_outline!(defn, color)
            poly = outline_poly
            return defn if poly.size < 3
            defn.entities.clear! if defn.entities.size > 0
            pts = poly.map { |x, y, _z| Geom::Point3d.new(x.mm, y.mm, 0) }
            face = defn.entities.add_face(pts)
            return defn unless face
            face.reverse! if face.normal.z < 0
            face.pushpull(C::FOOT_THICKNESS_MM.mm)
            defn.entities.grep(Sketchup::Face).each do |f|
              f.material = color
              f.back_material = color
            end
            defn
          end

          # ------------------------------------------------------------------
          # Feet… dialog
          # ------------------------------------------------------------------
          # Dialog rows in reading order (as seen from the front) → arm index
          # (0 front-right, 1 front-left, 2 rear-right, 3 rear-left).
          FOOT_ROWS = [
            ['Front left', 1], ['Front right', 0], ['Rear left', 3], ['Rear right', 2]
          ].freeze
          STATE_LABELS = %w[Deployed Folded].freeze
          PRESET_CUSTOM = 'Custom (use the four feet below)'
          PRESETS = [
            ['Deployed', DEPLOYED],
            ['Rear folded (tight to wall)', REAR_FOLDED],
            ['All folded (transport)', ALL_FOLDED]
          ].freeze

          def code_from_states(states)
            chars = DEPLOYED.chars
            FOOT_ROWS.each_with_index do |(_lab, idx), row|
              chars[idx] = '9' if states[row].to_s == 'Folded'
            end
            chars.join
          end

          def states_from_code(code)
            c = normalize_code(code)
            FOOT_ROWS.map { |_lab, idx| c[idx] == '9' ? 'Folded' : 'Deployed' }
          end

          def prompt_selected!
            return false unless License.require_active!
            model = Sketchup.active_model
            walls = FrameSize.lumen_walls_in_selection(model)
            if walls.empty?
              UI.messagebox('Select one or more Lumen modules, then Feet.')
              return false
            end
            cur = states_from_code(user_code(walls.first))
            prompts = ['Preset'] + FOOT_ROWS.map { |lab, _| lab }
            defaults = [PRESET_CUSTOM] + cur
            lists = [([PRESET_CUSTOM] + PRESETS.map(&:first)).join('|')] +
                    FOOT_ROWS.map { STATE_LABELS.join('|') }
            title = walls.size == 1 ? 'Lumen Feet' : "Lumen Feet (#{walls.size} modules)"
            input = UI.inputbox(prompts, defaults, lists, title)
            return false unless input
            preset = PRESETS.find { |lab, _| lab == input[0].to_s }
            code = preset ? preset[1] : code_from_states(input[1..4])
            apply!(walls, code)
          end

          def apply!(walls, code)
            walls = walls.select { |w| Geometry.entity_alive?(w) }
            return false if walls.empty?
            model = walls.first.model
            model.start_operation('Lumen Feet', true)
            begin
              walls.each { |w| set_user_code!(w, code) }
              refresh_all!(model)
              # The foot change swaps the module onto a plain definition.
              # Put the stored picture back, the same way a join does.
              Geometry.reapply_join_artwork!(model) if Geometry.respond_to?(:reapply_join_artwork!)
              label = choice_for_code(code)[1]
              Sketchup.status_text =
                "Lumen Feet → #{label} (#{walls.size} module#{walls.size == 1 ? '' : 's'}); " \
                'corner feet at Internal 90 joins stay folded 45°'
              model.commit_operation
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Lumen Feet failed:\n#{e.message}")
              false
            end
          end
        end
      end
    end
  end
end
