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
        # v0.1.177 stepped follow-on pieces +457 mm on +Y. That was backwards
        # on green, so the 30° miss was twice 457. These offsets are from the
        # joint before that nudge. Forward is negative Y. Left is negative X.
        # 30° is one 457 forward and 33.3 left. The old +457 is not kept.
        THIRTY_LEFT_MM = 33.3
        THIRTY_GREEN_MM = -457.0
        # Straight, from the v0.1.177 place (+457 on Y and 33.3 left):
        # 966.3 mm further forward, and 11.4 mm further left.
        STRAIGHT_LEFT_MM = 33.3 + 11.4
        STRAIGHT_GREEN_MM = 457.0 - 966.3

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
        # and no shear, so an extension or an end cannot inherit the previous
        # module's axes. Starter to extension, extension to end, and starter
        # to end all use this same joint: the new left meets the previous right,
        # then the new module yaws about the vertical.
        def butt_transform(prev, new_defn, angle_deg, prev_inner = nil, new_inner = nil)
          prev_inner = Geom::Transformation.new if prev_inner.nil?
          new_inner = Geom::Transformation.new if new_inner.nil?
          rigid = rigid_of(prev.transformation, prev_inner)
          _right_min, prev_right = extent_x(prev.definition, prev_inner)
          new_left, _new_right = extent_x(new_defn, new_inner)
          ang = angle_deg.to_f * Math::PI / 180.0
          c = Math.cos(ang)
          s = Math.sin(ang)
          px = rigid.xaxis
          yawed = Geom::Vector3d.new(c * px.x - s * px.y, s * px.x + c * px.y, 0)
          nx, ny, nz = orthonormal_up(yawed)
          joint = Geom::Point3d.new(prev_right, 0, 0).transform(rigid)
          origin = Geom::Point3d.new(
            joint.x - nx.x * new_left,
            joint.y - nx.y * new_left,
            joint.z - nx.z * new_left
          )
          # A straight piece passes angle 0, so it does not add the 30° yaw.
          # The nudge is a translation. It does not scale the mesh.
          left_mm, green_mm = angle_deg.to_f.abs < 1e-6 ? [STRAIGHT_LEFT_MM, STRAIGHT_GREEN_MM] : [THIRTY_LEFT_MM, THIRTY_GREEN_MM]
          left = left_mm.mm
          green = green_mm.mm
          origin = Geom::Point3d.new(
            origin.x - nx.x * left + ny.x * green,
            origin.y - nx.y * left + ny.y * green,
            origin.z
          )
          Geom::Transformation.new(nx, ny, nz, origin)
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
          return unless bb && !bb.empty? && defined?(Floorspace)
          target = Floorspace.module_base_z(model)
          dz = target - bb.min.z
          return if dz.abs <= 0.001
          inst.transform!(Geom::Transformation.translation(Geom::Vector3d.new(0, 0, dz)))
        rescue StandardError
          nil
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
              rigid = ISObar.butt_transform(info[:tail], defn, @spec[:yaw], prev_inner, inner)
              inst = model.active_entities.add_instance(defn, rigid * inner)
              ISObar.soften!(inst)
              ISObar.remember_inner!(inst, inner)
              inst.name = "ISOframe ISObar #{@spec[:label]}"
              index = Attributes.get(info[:tail], ISObar::KEY_INDEX).to_i + 1
              ISObar.tag!(inst, @spec, info[:run], index)
              ISObar.sit_on_floor!(inst, model)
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
