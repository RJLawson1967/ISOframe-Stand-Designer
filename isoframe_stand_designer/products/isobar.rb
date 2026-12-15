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

        THIRTY = [
          { role: 'starter', file: 'ISObar-30-starter.skp', code: 'ISOBAR-30-STARTER', label: '30° Starter' },
          { role: 'extension', file: 'ISObar-30-extension.skp', code: 'ISOBAR-30-EXTENSION', label: '30° Extension' },
          { role: 'end', file: 'ISObar-30-end.skp', code: 'ISOBAR-30-END', label: '30° End' }
        ].freeze

        # Named so Richard knows what to upload. These files are not invented.
        STRAIGHT = [
          { role: 'starter', file: 'ISObar-straight-starter.skp', code: 'ISOBAR-STRAIGHT-STARTER', label: 'Straight Starter' },
          { role: 'extension', file: 'ISObar-straight-extension.skp', code: 'ISOBAR-STRAIGHT-EXTENSION', label: 'Straight Extension' },
          { role: 'end', file: 'ISObar-straight-end.skp', code: 'ISOBAR-STRAIGHT-END', label: 'Straight End' }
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
          UI.messagebox(coming_soon_message)
          false
        end

        def run_place!(role)
          return false unless License.require_active!
          spec = spec_for('30', role)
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

        # Next module frame. The new module's left (min X) meets the previous
        # module's right (max X). A 30 degree module then yaws 30 degrees
        # about the vertical at that joint. The mesh itself is not edited.
        def butt_transform(prev, new_defn, angle_deg)
          prev_bb = prev.definition.bounds
          new_bb = new_defn.bounds
          raise 'ISObar module has no size to clip.' if prev_bb.nil? || prev_bb.empty? || new_bb.nil? || new_bb.empty?
          ang = angle_deg.to_f * Math::PI / 180.0
          c = Math.cos(ang)
          s = Math.sin(ang)
          px = prev.transformation.xaxis
          py = prev.transformation.yaxis
          pz = prev.transformation.zaxis
          nx = Geom::Vector3d.new(c * px.x - s * px.y, s * px.x + c * px.y, px.z)
          ny = Geom::Vector3d.new(c * py.x - s * py.y, s * py.x + c * py.y, py.z)
          joint = Geom::Point3d.new(prev_bb.max.x, 0, 0).transform(prev.transformation)
          left = new_bb.min.x.to_f
          origin = Geom::Point3d.new(
            joint.x - nx.x * left,
            joint.y - nx.y * left,
            joint.z - nx.z * left
          )
          Geom::Transformation.new(nx, ny, pz, origin)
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
          Attributes.set(inst, KEY_ANGLE, '30')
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
              Sketchup.status_text = 'ISObar: click the floor to place the 30° starter. Esc cancels.'
            else
              Sketchup.status_text = "ISObar: click to add the 30° #{@spec[:role]} on the right. Esc cancels."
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
              ISObar.tag!(inst, @spec, "run-#{Time.now.to_i}", 1)
              ISObar.sit_on_floor!(inst, model)
              model.selection.clear
              model.selection.add(inst)
              model.commit_operation
              Sketchup.status_text = 'ISObar 30° starter placed. Add extensions, then the end, on the right.'
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("ISObar starter failed:\n#{e.message}")
            end
          end

          def place_follow!(model)
            info = ISObar.open_tail(model)
            unless info && info[:tail] && info[:tail].valid?
              UI.messagebox('Place a 30° starter first. Extensions and the end clip onto that run.')
              return
            end
            if ISObar.run_closed?(info[:members])
              UI.messagebox('That run already has an end. Place a new 30° starter to start another counter.')
              return
            end
            unless ISObar.run_has_starter?(info[:members])
              UI.messagebox('A finished ISObar counter needs a starter before an extension or an end.')
              return
            end
            model.start_operation('Place ISObar', true)
            begin
              defn, _inner = ISObar.load_piece(model, @spec)
              tr = ISObar.butt_transform(info[:tail], defn, ISObar::ANGLE)
              inst = model.active_entities.add_instance(defn, tr)
              inst.name = "ISOframe ISObar #{@spec[:label]}"
              index = Attributes.get(info[:tail], ISObar::KEY_INDEX).to_i + 1
              ISObar.tag!(inst, @spec, info[:run], index)
              ISObar.sit_on_floor!(inst, model)
              model.selection.clear
              model.selection.add(inst)
              model.commit_operation
              done = @spec[:role] == 'end' ? ' The run is closed.' : ''
              Sketchup.status_text = "ISObar 30° #{@spec[:role]} clipped on the right.#{done}"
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
