# frozen_string_literal: true
# ISObar counters. The 30 degree files are placed as uploaded.
# The mesh is not rebuilt. Straight files are not in the plugin yet.

module ISOframe
  module StandDesigner
    module Products
      module ISObar
        module_function

        PRODUCT_ID = 'isobar'
        ANGLE = 30.0
        KEY_ANGLE = 'isobar_angle'
        KEY_ROLE = 'isobar_role'
        KEY_RUN = 'isobar_run'
        KEY_INDEX = 'isobar_index'
        KEY_INNER = 'isobar_inner'

        # Joint frame: +X is red (to the right), +Y is that frame's green.
        # Straight-to-straight stays at this v0.1.178 joint. Do not change it.
        # Every other joint seats on the previous free mating face.
        STRAIGHT_LEFT_MM = 44.7
        STRAIGHT_GREEN_MM = -509.3
        # World-axis shift from the v0.1.186 place of a measured point
        # (2.7645, 2.1122, 0.0450) m to (0.7917, 0.5396, 0.0350) m.
        # Straight onto straight does not use this.
        FOLLOW_RED_MM = -1972.8
        FOLLOW_GREEN_MM = -1572.6
        FOLLOW_BLUE_MM = -10.0

        THIRTY = [
          { role: 'starter', file: 'ISObar-30-starter.skp', code: 'ISOBAR-30-STARTER', label: '30° Starter', yaw: 30.0, angle: '30' },
          { role: 'extension', file: 'ISObar-30-extension.skp', code: 'ISOBAR-30-EXTENSION', label: '30° Extension', yaw: 30.0, angle: '30' },
          { role: 'end', file: 'ISObar-30-end.skp', code: 'ISOBAR-30-END', label: '30° End', yaw: 30.0, angle: '30' }
        ].freeze

        # Uploaded names, including the capital S on the extension. Not remodelled.
        STRAIGHT = [
          { role: 'starter', file: 'ISObar-straight-starter.skp', code: 'ISOBAR-STRAIGHT-STARTER', label: 'Straight Starter', yaw: 0.0, angle: 'straight' },
          { role: 'extension', file: 'ISObar-Straight-extension.skp', code: 'ISOBAR-STRAIGHT-EXTENSION', label: 'Straight Extension', yaw: 0.0, angle: 'straight' },
          { role: 'end', file: 'ISObar-straight-end.skp', code: 'ISOBAR-STRAIGHT-END', label: 'Straight End', yaw: 0.0, angle: 'straight' }
        ].freeze

        def ready?
          THIRTY.all? { |row| file_ready?(row[:file]) }
        end

        def coming_soon_message
          "ISObar straight modules are not uploaded yet.\n\n#{missing_straight_message}"
        end

        def missing_straight_message
          names = STRAIGHT.map { |row| row[:file] }
          "Upload these files, used as-is:\n#{names.join("\n")}\n\n" \
            'Put them in the plugin models folder. Straight geometry is not invented.'
        end

        def file_ready?(name)
          hit = MeshImport.find_model_file(name)
          !!(hit && File.file?(hit))
        rescue StandardError
          false
        end

        def spec_for(angle, role)
          list = angle.to_s == 'straight' ? STRAIGHT : THIRTY
          list.find { |row| row[:role] == role.to_s }
        end

        def run_straight!(role = 'starter')
          run_place!(role, 'straight')
        end

        def run_place!(role, angle = '30')
          return false unless License.require_active!
          spec = spec_for(angle, role)
          unless spec && file_ready?(spec[:file])
            UI.messagebox("ISObar #{role} is missing #{spec && spec[:file]}.")
            return false
          end
          Sketchup.active_model.select_tool(PlaceTool.new(spec))
          true
        rescue StandardError => e
          UI.messagebox("ISObar place failed:\n#{e.message}")
          false
        end

        def modules_in(model)
          return [] unless model
          model.active_entities.grep(Sketchup::ComponentInstance).select do |ent|
            ent.valid? && Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID
          end
        rescue StandardError
          []
        end

        def run_members(model, run_id)
          modules_in(model).select { |ent| Attributes.get(ent, KEY_RUN).to_s == run_id.to_s }
        end

        def run_closed?(members)
          members.any? { |ent| Attributes.get(ent, KEY_ROLE).to_s == 'end' }
        end

        def run_has_starter?(members)
          members.any? { |ent| Attributes.get(ent, KEY_ROLE).to_s == 'starter' }
        end

        # An extension or an end clips onto the open right end. The end does
        # not wait for an extension: starter then end is a short counter.
        # An end already on the run closes it.
        def follow_gate(roles)
          list = Array(roles).map(&:to_s)
          return :need_starter unless list.include?('starter')
          return :closed if list.include?('end')
          :ok
        end

        # The module at the open right end of a run that still needs pieces.
        def open_tail(model)
          selected = modules_in(model).find { |ent| model.selection.include?(ent) } if model.selection
          run_id = selected && Attributes.get(selected, KEY_RUN).to_s
          if run_id.nil? || run_id.empty?
            groups = modules_in(model).group_by { |ent| Attributes.get(ent, KEY_RUN).to_s }
            groups.delete('')
            open = groups.reject { |_id, members| run_closed?(members) }
            run_id = open.keys.max
            return nil if run_id.nil? || run_id.empty?
          end
          members = run_members(model, run_id)
          return nil if members.empty?
          tail = members.max_by { |ent| Attributes.get(ent, KEY_INDEX).to_i }
          { run: run_id, tail: tail, members: members }
        end

        # The placed mesh is the file's own component transform, then a rigid
        # move. The rigid move is a translation and a yaw. It has no scale
        # and no shear. From above, the previous module's right face mates
        # to the next module's left face. Those faces are the same shape,
        # mirrored. A curve after a straight sits square on that right face.
        # A straight after a curve follows it. A curve after a curve turns
        # 30°, then seats. That pose then steps by the measured world delta.
        # Straight onto straight keeps the locked v0.1.178 joint and does
        # not take the delta.
        def butt_transform(prev, new_defn, angle_deg, prev_inner = nil, new_inner = nil, prev_angle = nil)
          prev_inner = Geom::Transformation.new if prev_inner.nil?
          new_inner = Geom::Transformation.new if new_inner.nil?
          locked = straight_locked_transform(prev, new_defn, prev_inner, new_inner)
          if straight_to_straight?(angle_deg, prev_angle)
            snapped = seat_on_free_face(prev, new_defn, prev_inner, new_inner, 0.0)
            return locked if snapped.nil? || !same_pose?(snapped, locked)
            return snapped
          end
          extra = curve_after_curve?(angle_deg, prev_angle) ? ANGLE : 0.0
          seated = seat_on_free_face(prev, new_defn, prev_inner, new_inner, extra) ||
            plan_butt(prev, new_defn, extra, prev_inner, new_inner)
          follow_shift(seated)
        end

        # Red, green, and blue are world axes. The move does not yaw or scale.
        def follow_shift(tr)
          origin = tr.origin
          Geom::Transformation.new(
            tr.xaxis, tr.yaxis, tr.zaxis,
            Geom::Point3d.new(
              origin.x + FOLLOW_RED_MM.mm,
              origin.y + FOLLOW_GREEN_MM.mm,
              origin.z + FOLLOW_BLUE_MM.mm
            )
          )
        end

        # A 30° module adds a 30° twist only when the piece it joins is also
        # a 30° module. On a straight face it sits square.
        def curve_after_curve?(angle_deg, prev_angle)
          angle_deg.to_f.abs > 1e-6 && prev_angle.to_s == '30'
        end

        def straight_to_straight?(angle_deg, prev_angle)
          return false unless angle_deg.to_f.abs < 1e-6
          prev_angle.to_s != '30'
        end

        def straight_locked_transform(prev, new_defn, prev_inner, new_inner)
          heading_butt(prev, new_defn, 0.0, prev_inner, new_inner, STRAIGHT_LEFT_MM, STRAIGHT_GREEN_MM)
        end

        # Yaw about the previous heading, then translate. left is millimetres
        # toward local -X. green is millimetres along local +Y. No scale.
        def heading_butt(prev, new_defn, angle_deg, prev_inner, new_inner, left_mm, green_mm)
          rigid = rigid_of(prev.transformation, prev_inner)
          _right_min, prev_right = extent_x(prev.definition, prev_inner)
          new_left, _new_right = extent_x(new_defn, new_inner)
          nx, ny, nz = yawed_axes(rigid.xaxis, angle_deg)
          joint = Geom::Point3d.new(prev_right, 0, 0).transform(rigid)
          origin = Geom::Point3d.new(
            joint.x - nx.x * new_left,
            joint.y - nx.y * new_left,
            joint.z - nx.z * new_left
          )
          left = left_mm.to_f.mm
          green = green_mm.to_f.mm
          origin = Geom::Point3d.new(
            origin.x - nx.x * left + ny.x * green,
            origin.y - nx.y * left + ny.y * green,
            origin.z
          )
          Geom::Transformation.new(nx, ny, nz, origin)
        end

        def yawed_axes(prev_x, angle_deg)
          ang = angle_deg.to_f * Math::PI / 180.0
          c = Math.cos(ang)
          s = Math.sin(ang)
          yawed = Geom::Vector3d.new(c * prev_x.x - s * prev_x.y, s * prev_x.x + c * prev_x.y, 0)
          orthonormal_up(yawed)
        end

        # From above: stick the next module's left face on the previous
        # module's right face. extra_deg is 30 only when a curve joins a
        # curve; otherwise the new face sits square on that right face.
        # Height stays on the previous plane.
        def seat_on_free_face(prev, new_defn, prev_inner, new_inner, extra_deg)
          prev_caps = end_caps(prev.definition, prev_inner)
          new_caps = end_caps(new_defn, new_inner)
          return nil unless prev_caps && new_caps
          prev_right = prev_caps[1]
          new_left = new_caps[0]
          rigid = rigid_of(prev.transformation, prev_inner)
          if extra_deg.to_f.abs > 1e-6
            phi = Math.atan2(rigid.xaxis.y, rigid.xaxis.x) + extra_deg.to_f * Math::PI / 180.0
          else
            datum = horizontal_unit(prev_right.normal.transform(rigid))
            entry = horizontal_unit(new_left.normal)
            return nil unless datum && entry
            phi = Math.atan2(-datum.y, -datum.x) - Math.atan2(entry.y, entry.x)
          end
          pose_at(phi, new_left.point, prev_right.point.transform(rigid), rigid.origin.z)
        rescue StandardError
          nil
        end

        # Same right-to-left mate from the bounding plan, used when the faces
        # cannot be read. No scale.
        def plan_butt(prev, new_defn, angle_deg, prev_inner, new_inner)
          rigid = rigid_of(prev.transformation, prev_inner)
          _prev_left, prev_right = extent_x(prev.definition, prev_inner)
          new_left, _new_right = extent_x(new_defn, new_inner)
          phi = Math.atan2(rigid.xaxis.y, rigid.xaxis.x) + angle_deg.to_f * Math::PI / 180.0
          pose_at(phi, Geom::Point3d.new(new_left, 0, 0), Geom::Point3d.new(prev_right, 0, 0).transform(rigid), rigid.origin.z)
        end

        def horizontal_unit(vector)
          return nil unless vector
          flat = Geom::Vector3d.new(vector.x.to_f, vector.y.to_f, 0)
          len = Math.sqrt(flat.x * flat.x + flat.y * flat.y)
          return nil if len < 1e-9
          Geom::Vector3d.new(flat.x / len, flat.y / len, 0)
        end

        # Yaw about Z by phi, then put the left-face point on the right-face
        # point in plan. Z is the previous module's plane.
        def pose_at(phi, local_point, world_target, origin_z)
          c = Math.cos(phi)
          s = Math.sin(phi)
          nx = Geom::Vector3d.new(c, s, 0)
          ny = Geom::Vector3d.new(-s, c, 0)
          nz = Geom::Vector3d.new(0, 0, 1)
          origin = Geom::Point3d.new(
            world_target.x - (c * local_point.x - s * local_point.y),
            world_target.y - (s * local_point.x + c * local_point.y),
            origin_z
          )
          Geom::Transformation.new(nx, ny, nz, origin)
        end

        def same_pose?(a, b)
          return false unless a && b
          dx = a.origin.x - b.origin.x
          dy = a.origin.y - b.origin.y
          dz = a.origin.z - b.origin.z
          return false if Math.sqrt(dx * dx + dy * dy + dz * dz) > 1.mm
          dot = a.xaxis.x * b.xaxis.x + a.xaxis.y * b.xaxis.y + a.xaxis.z * b.xaxis.z
          dot > 0.999
        end

        Cap = Struct.new(:point, :normal, :area)

        # [left, right] end faces in the space the rigid transform acts on.
        def end_caps(defn, inner)
          return nil unless defn && defn.respond_to?(:entities)
          clusters = {}
          each_mesh_face(defn.entities, inner) do |face, tr|
            pts = face_points(face).map { |pt| pt.transform(tr) }
            next if pts.size < 3
            normal = face_normal(face, tr)
            next unless normal
            area = polygon_area(pts)
            next if area <= 1e-8
            cx = pts.sum { |pt| pt.x } / pts.size
            cy = pts.sum { |pt| pt.y } / pts.size
            cz = pts.sum { |pt| pt.z } / pts.size
            plane = normal.x * cx + normal.y * cy + normal.z * cz
            key = [
              (normal.x * 40).round, (normal.y * 40).round, (normal.z * 40).round,
              (plane / 2.mm).round
            ]
            bucket = clusters[key] ||= { area: 0.0, sx: 0.0, sy: 0.0, sz: 0.0, normal: normal }
            bucket[:area] += area
            bucket[:sx] += cx * area
            bucket[:sy] += cy * area
            bucket[:sz] += cz * area
          end
          caps = clusters.values.map do |bucket|
            next if bucket[:area] <= 0
            Cap.new(
              Geom::Point3d.new(bucket[:sx] / bucket[:area], bucket[:sy] / bucket[:area], bucket[:sz] / bucket[:area]),
              bucket[:normal],
              bucket[:area]
            )
          end.compact
          vertical = caps.select { |cap| cap.normal.z.abs < 0.45 }
          return nil if vertical.size < 2
          biggest = vertical.map(&:area).max
          vertical.select! { |cap| cap.area >= biggest * 0.08 }
          pair = nil
          best = -1.0
          vertical.combination(2) do |a, b|
            ratio = [a.area, b.area].min / [a.area, b.area].max
            next if ratio < 0.55
            sep = a.point.distance(b.point)
            next if sep <= best
            best = sep
            pair = [a, b]
          end
          return nil unless pair
          pair[0], pair[1] = pair[1], pair[0] if pair[0].point.x > pair[1].point.x
          aim_outward!(pair)
          pair
        rescue StandardError
          nil
        end

        # Point each cap away from the module so the free face heads outward.
        def aim_outward!(pair)
          mid_x = (pair[0].point.x + pair[1].point.x) * 0.5
          mid_y = (pair[0].point.y + pair[1].point.y) * 0.5
          mid_z = (pair[0].point.z + pair[1].point.z) * 0.5
          pair.each do |cap|
            vx = cap.point.x - mid_x
            vy = cap.point.y - mid_y
            vz = cap.point.z - mid_z
            next if cap.normal.x * vx + cap.normal.y * vy + cap.normal.z * vz >= 0
            cap.normal = Geom::Vector3d.new(-cap.normal.x, -cap.normal.y, -cap.normal.z)
          end
        end

        def each_mesh_face(entities, tr, &block)
          return unless entities
          entities.each do |ent|
            next unless ent
            if ent.is_a?(Sketchup::Face)
              yield ent, tr
            elsif ent.is_a?(Sketchup::Group) && ent.respond_to?(:entities)
              sub = tr
              sub *= ent.transformation if ent.respond_to?(:transformation) && ent.transformation
              each_mesh_face(ent.entities, sub, &block)
            elsif ent.is_a?(Sketchup::ComponentInstance) && ent.respond_to?(:definition)
              each_mesh_face(ent.definition.entities, tr * ent.transformation, &block)
            end
          end
        end

        def face_points(face)
          if face.respond_to?(:vertices) && face.vertices
            face.vertices.map { |vertex| vertex.respond_to?(:position) ? vertex.position : vertex }
          elsif face.respond_to?(:pts)
            face.pts
          else
            []
          end
        end

        def face_normal(face, tr)
          return nil unless face.respond_to?(:normal) && face.normal
          normal = face.normal.transform(tr)
          len = Math.sqrt(normal.x * normal.x + normal.y * normal.y + normal.z * normal.z)
          return nil if len < 1e-9
          Geom::Vector3d.new(normal.x / len, normal.y / len, normal.z / len)
        end

        def polygon_area(pts)
          return 0.0 if pts.size < 3
          origin = pts[0]
          area = 0.0
          (1...(pts.size - 1)).each do |i|
            ax = pts[i].x - origin.x
            ay = pts[i].y - origin.y
            az = pts[i].z - origin.z
            bx = pts[i + 1].x - origin.x
            by = pts[i + 1].y - origin.y
            bz = pts[i + 1].z - origin.z
            cx = ay * bz - az * by
            cy = az * bx - ax * bz
            cz = ax * by - ay * bx
            area += Math.sqrt(cx * cx + cy * cy + cz * cz)
          end
          area * 0.5
        end

        # Drop scale and shear. Z stays vertical. Y is rebuilt from X so the
        # axes are unit length and perpendicular.
        def orthonormal_up(x_axis)
          flat = Geom::Vector3d.new(x_axis.x.to_f, x_axis.y.to_f, 0)
          nx = unit_vec(flat)
          ny = Geom::Vector3d.new(-nx.y, nx.x, 0)
          nz = Geom::Vector3d.new(0, 0, 1)
          [nx, ny, nz]
        end

        def unit_vec(v)
          len = Math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
          raise 'ISObar module has no direction to clip along.' if len < 1e-9
          Geom::Vector3d.new(v.x / len, v.y / len, v.z / len)
        end

        # The rigid frame that was applied outside the file's own transform.
        def rigid_of(placed, inner)
          recovered = placed * inner.inverse
          nx, ny, nz = orthonormal_up(recovered.xaxis)
          Geom::Transformation.new(nx, ny, nz, recovered.origin)
        end

        def extent_x(defn, inner)
          bb = defn.bounds
          raise 'ISObar module has no size to clip.' if bb.nil? || bb.empty?
          xs = box_corners(bb).map { |point| point.transform(inner).x }
          [xs.min, xs.max]
        end

        def box_corners(bb)
          [bb.min.x, bb.max.x].product([bb.min.y, bb.max.y], [bb.min.z, bb.max.z]).map do |x, y, z|
            Geom::Point3d.new(x, y, z)
          end
        end

        def remember_inner!(inst, inner)
          nums = pose_numbers(inner)
          Attributes.set(inst, KEY_INNER, nums.join(','))
        end

        def stored_inner(inst)
          raw = Attributes.get(inst, KEY_INNER).to_s
          return nil if raw.empty?
          Geom::Transformation.new(raw.split(',').map(&:to_f))
        rescue StandardError
          nil
        end

        def pose_numbers(tr)
          x = tr.xaxis
          y = tr.yaxis
          z = tr.zaxis
          o = tr.origin
          [x.x, x.y, x.z, 0, y.x, y.y, y.z, 0, z.x, z.y, z.z, 0, o.x, o.y, o.z, 1]
        end

        def inner_of(inst, model)
          stored_inner(inst) || inner_for_role(model, Attributes.get(inst, KEY_ROLE), Attributes.get(inst, KEY_ANGLE))
        end

        def inner_for_role(model, role, angle = '30')
          spec = spec_for(angle, role)
          return Geom::Transformation.new unless spec
          _defn, inner = load_piece(model, spec)
          inner || Geom::Transformation.new
        rescue StandardError
          Geom::Transformation.new
        end

        # Soft, smooth, and hidden. The uploaded mesh is not edited.
        def soften!(inst)
          Geometry.soften_placed!(inst) if defined?(Geometry)
        rescue StandardError
          nil
        end

        def sit_on_floor!(inst, model)
          bb = inst.bounds
          return false unless bb && !bb.empty? && defined?(Floorspace)
          target = Floorspace.module_base_z(model)
          dz = target - bb.min.z
          return false if dz.abs <= 0.001
          inst.transform!(Geom::Transformation.translation(Geom::Vector3d.new(0, 0, dz)))
          true
        rescue StandardError
          false
        end

        def tag!(inst, spec, run_id, index)
          Attributes.set(inst, Constants::KEY_RANGE, PRODUCT_ID)
          Attributes.set(inst, Constants::KEY_TYPE, 'isobar_module')
          Attributes.set(inst, KEY_ANGLE, spec[:angle].to_s)
          Attributes.set(inst, KEY_ROLE, spec[:role])
          Attributes.set(inst, KEY_RUN, run_id)
          Attributes.set(inst, KEY_INDEX, index.to_i)
          Attributes.set(inst, Constants::KEY_FLOOR_SLIDE, '1')
        end

        class PlaceTool
          def initialize(spec)
            @spec = spec
          end

          def activate
            @ip = Sketchup::InputPoint.new
            if @spec[:role] == 'starter'
              Sketchup.status_text = "ISObar: click the floor to place the #{@spec[:label]}. Esc cancels."
            else
              Sketchup.status_text = "ISObar: click to add the #{@spec[:label]} on the right. Esc cancels."
            end
          end

          def deactivate(view)
            view.invalidate if view
          end

          def onMouseMove(_flags, x, y, view)
            @ip.pick(view, x, y) if @ip
            view.invalidate
          end

          def onCancel(_reason, view)
            view.invalidate if view
          end

          def onLButtonDown(_flags, x, y, view)
            @ip.pick(view, x, y) if @ip
            place!(@ip && @ip.valid? ? @ip.position : nil)
          end

          def place!(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            if @spec[:role] == 'starter'
              return unless point
              place_starter!(model, point)
            else
              place_follow!(model)
            end
          end

          def place_starter!(model, point)
            model.start_operation('Place ISObar', true)
            begin
              defn, inner = ISObar.load_piece(model, @spec)
              origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
              world = Geom::Transformation.translation(Geom::Vector3d.new(origin.x, origin.y, origin.z))
              inst = model.active_entities.add_instance(defn, world * inner)
              inst.name = "ISOframe ISObar #{@spec[:label]}"
              ISObar.soften!(inst)
              ISObar.remember_inner!(inst, inner)
              ISObar.tag!(inst, @spec, "run-#{Time.now.to_i}", 1)
              ISObar.sit_on_floor!(inst, model)
              model.selection.clear
              model.selection.add(inst)
              model.commit_operation
              Sketchup.status_text = "ISObar #{@spec[:label]} placed. Add an extension or the end on the right."
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("ISObar starter failed:\n#{e.message}")
            end
          end

          def place_follow!(model)
            info = ISObar.open_tail(model)
            unless info && info[:tail] && info[:tail].valid?
              UI.messagebox('Place a starter first. An extension or the end clips onto that run.')
              return
            end
            roles = info[:members].map { |ent| Attributes.get(ent, ISObar::KEY_ROLE).to_s }
            case ISObar.follow_gate(roles)
            when :need_starter
              UI.messagebox('Place a starter first. An extension or the end clips onto that starter.')
              return
            when :closed
              UI.messagebox('That run already has an end. Place a new starter to start another counter.')
              return
            end
            model.start_operation('Place ISObar', true)
            begin
              defn, inner = ISObar.load_piece(model, @spec)
              prev_inner = ISObar.inner_of(info[:tail], model)
              prev_angle = Attributes.get(info[:tail], ISObar::KEY_ANGLE)
              rigid = ISObar.butt_transform(info[:tail], defn, @spec[:yaw], prev_inner, inner, prev_angle)
              inst = model.active_entities.add_instance(defn, rigid * inner)
              ISObar.soften!(inst)
              ISObar.remember_inner!(inst, inner)
              inst.name = "ISOframe ISObar #{@spec[:label]}"
              index = Attributes.get(info[:tail], ISObar::KEY_INDEX).to_i + 1
              ISObar.tag!(inst, @spec, info[:run], index)
              sat = ISObar.sit_on_floor!(inst, model)
              # The floor sit puts the base back on the plane and undoes the
              # 10 mm already in the joint. Put that drop back inside this place.
              if sat && !ISObar.straight_to_straight?(@spec[:yaw], prev_angle)
                drop = Geom::Transformation.translation(
                  Geom::Vector3d.new(0, 0, ISObar::FOLLOW_BLUE_MM.mm)
                )
                inst.transform!(drop)
              end
              model.selection.clear
              model.selection.add(inst)
              model.commit_operation
              done = @spec[:role] == 'end' ? ' The run is closed.' : ''
              Sketchup.status_text = "ISObar #{@spec[:label]} clipped on the right.#{done}"
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("ISObar #{@spec[:role]} failed:\n#{e.message}")
            end
          end
        end

        # The uploaded component, not the floorspace drawn beside it.
        def load_piece(model, spec)
          path = MeshImport.model_path!(spec[:file])
          root = model.definitions.load(path)
          raise "Failed to load #{spec[:file]}" unless root
          pick_module(root)
        end

        def pick_module(root)
          ents = root.respond_to?(:entities) ? root.entities : []
          insts = ents.select { |ent| ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group) }
          chosen = insts.find { |ent| piece_name(ent) !~ /floorspace/i && piece_name(ent) =~ /isobar|stl/i }
          chosen ||= insts.find { |ent| piece_name(ent) !~ /floorspace/i }
          if chosen && chosen.respond_to?(:definition)
            [chosen.definition, chosen.transformation]
          else
            [root, Geom::Transformation.new]
          end
        end

        def piece_name(ent)
          defn = ent.respond_to?(:definition) ? ent.definition : nil
          "#{ent.respond_to?(:name) ? ent.name : ''} #{defn ? defn.name : ''}"
        end
      end
    end
  end
end
