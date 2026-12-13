# frozen_string_literal: true
# Ripple. The 2200 mm panel SKP is placed as exported. Nothing in that mesh
# is rebuilt. 2000 mm is the same panel scaled in height only.
#
# A straight join butts two rigid panels. The graphic link between them is
# 2.2 mm, 800 mm wide, with no aluminium and no flexi-link. Its curve is the
# Wave face_path bend. Wave's own flex tool is not used and not changed.

module ISOframe
  module StandDesigner
    module Products
      module Ripple
        module_function

        PRODUCT_ID = 'ripple'
        SKP_NAME = 'Ripple with Graphic 2200mm.skp'
        AUTHORED_MM = 2200.0
        WIDTH_MM = 800.0
        GRAPHIC_MM = 2.2
        FRAME_RGB = [178, 178, 178].freeze
        # Authored colours in the SKP. Graphic is repainted to the Wave sheet.
        SRC_FRAME_RGB = [168, 172, 176].freeze
        SRC_GRAPHIC_RGB = [220, 220, 210].freeze

        KEY_WIDTH = 'ripple_width_mm'
        KEY_KIND = 'ripple_kind'
        KEY_FIXED = 'ripple_fixed_pid'
        KEY_FREE = 'ripple_free_pid'
        PANEL = 'panel'
        LINK = 'link'
        INSTANCE_PANEL = 'ISOframe Ripple'
        INSTANCE_LINK = 'ISOframe Ripple Link'

        def ready?
          true
        end

        def coming_soon_message
          Products.coming_soon_message(PRODUCT_ID)
        end

        def graphic_rgb
          Geometry::GRAPHIC_PLAIN_RGB
        end

        def z_scale_for(height_mm, authored_mm = AUTHORED_MM)
          height_mm.to_f / authored_mm.to_f
        end

        def accept_height(raw)
          n = raw.to_s.strip
          return nil unless %w[2000 2200].include?(n)
          n.to_f
        end

        def quantize_angle(degrees)
          a = [[degrees.to_f, Constants::FLEX_MIN_DEG].max, Constants::FLEX_MAX_DEG].min
          a = a.round(0)
          Constants::FLEX_SNAP_DEG.each do |snap|
            return snap.to_f if (a - snap).abs <= Constants::FLEX_SNAP_TOLERANCE_DEG
          end
          a.to_f
        end

        # Wave bend, shifted so a straight sheet runs from local x = 0 to 800 mm.
        # The shift is one translation. The curve is face_path unchanged.
        def link_plan(angle)
          hinge = Geometry.hinge_center_local
          free = Geometry.end_post_center_local(angle)
          path = Geometry.face_path(hinge, free, angle, 0)
          dx = -hinge.x
          dy = -hinge.y
          path.map { |p| Geom::Point3d.new(p.x + dx, p.y + dy, 0) }
        end

        def sheet_end_local(angle)
          pts = link_plan(angle)
          last = pts[-1]
          prev = pts[-2] || pts[0]
          tx = last.x - prev.x
          ty = last.y - prev.y
          len = Math.hypot(tx, ty)
          len = 1.0 if len < 1e-9
          tx /= len
          ty /= len
          Geom::Transformation.new(
            Geom::Vector3d.new(tx, ty, 0),
            Geom::Vector3d.new(-ty, tx, 0),
            Geom::Vector3d.new(0, 0, 1),
            last
          )
        end

        def straight_on_end(panel_tr, width_mm)
          tip = Geom::Point3d.new(width_mm.to_f.mm, 0, 0).transform(panel_tr)
          Geom::Transformation.new(panel_tr.xaxis, panel_tr.yaxis, panel_tr.zaxis, tip)
        end

        def run_place!(height_mm = AUTHORED_MM)
          return false unless License.require_active!
          mm = accept_height(height_mm) || AUTHORED_MM
          Sketchup.active_model.select_tool(PlaceTool.new(mm))
          true
        rescue StandardError => e
          UI.messagebox("Ripple place failed:\n#{e.message}")
          false
        end

        def prompt_place!
          input = UI.inputbox(
            ['Height'],
            ['2200'],
            ['2200|2000'],
            'Ripple Height'
          )
          return false unless input
          mm = accept_height(input[0])
          unless mm
            UI.messagebox('Height is 2000 or 2200.')
            return false
          end
          run_place!(mm)
        end

        def run_straight!
          return false unless License.require_active!
          panels = selected(PANEL)
          unless panels.size == 2
            UI.messagebox('Select two Ripple panels, then Straight Join.')
            return false
          end
          join_straight!(panels[0], panels[1])
        end

        def run_link!
          return false unless License.require_active!
          panels = selected(PANEL)
          unless panels.size == 2
            UI.messagebox('Select two Ripple panels, then place the graphic link.')
            return false
          end
          place_link!(panels[0], panels[1])
        end

        def run_flex!
          link = selected(LINK).first
          unless link
            UI.messagebox('Select the Ripple graphic link, then Flex.')
            return false
          end
          Sketchup.active_model.select_tool(FlexTool.new(link))
          true
        rescue StandardError => e
          UI.messagebox("Ripple Flex failed:\n#{e.message}")
          false
        end

        def selected(kind)
          model = Sketchup.active_model
          return [] unless model
          model.selection.grep(Sketchup::ComponentInstance).select do |ent|
            next false unless ent.valid?
            Attributes.get(ent, Constants::KEY_RANGE).to_s == PRODUCT_ID &&
              Attributes.get(ent, KEY_KIND).to_s == kind.to_s
          end
        end

        def join_straight!(panel_a, panel_b)
          model = panel_a.model
          width = width_mm_of(panel_a)
          model.start_operation('Ripple Straight Join', true)
          begin
            panel_b.transformation = straight_on_end(panel_a.transformation, width)
            Constraints.snap_floor_sitting_to_floor!(panel_b) if defined?(Constraints)
            model.commit_operation
            true
          rescue StandardError => e
            model.abort_operation
            UI.messagebox("Ripple Straight Join failed:\n#{e.message}")
            false
          end
        end

        def place_link!(panel_a, panel_b)
          model = panel_a.model
          height = Attributes.get(panel_a, Constants::KEY_HEIGHT, AUTHORED_MM).to_f
          height = AUTHORED_MM if height < 100
          width = width_mm_of(panel_a)
          model.start_operation('Ripple Graphic Link', true)
          begin
            defn = definition_named(model, link_definition_name(height, 0))
            rebuild_link!(defn, 0, height)
            link_tr = straight_on_end(panel_a.transformation, width)
            link = model.active_entities.add_instance(defn, link_tr)
            link.name = INSTANCE_LINK
            panel_b.transformation = link_tr * sheet_end_local(0)
            tag!(panel_a, PANEL, height, width)
            tag!(panel_b, PANEL, Attributes.get(panel_b, Constants::KEY_HEIGHT, height).to_f, width_mm_of(panel_b))
            tag!(link, LINK, height, WIDTH_MM)
            Attributes.set(link, Constants::KEY_FLEX, 0.0)
            Attributes.set(link, KEY_FIXED, pid_of(panel_a))
            Attributes.set(link, KEY_FREE, pid_of(panel_b))
            Constraints.mark_floor_slide!(link) if defined?(Constraints)
            model.selection.clear
            model.selection.add(link)
            model.commit_operation
            true
          rescue StandardError => e
            model.abort_operation
            UI.messagebox("Ripple graphic link failed:\n#{e.message}")
            false
          end
        end

        def rebuild_link!(defn, angle, height_mm)
          defn.entities.clear! if defn.entities.size > 0
          Geometry.add_continuous_slab_along!(
            defn.entities,
            link_plan(angle),
            z_bot: 0,
            z_top: height_mm.to_f.mm,
            thickness_mm: GRAPHIC_MM,
            name: 'RippleGraphic',
            color: Sketchup::Color.new(*graphic_rgb),
            front_biased: true,
            front_clearance_mm: 0
          )
          Geometry.soften_definition_edges!(defn) if Geometry.respond_to?(:soften_definition_edges!)
          defn
        end

        def apply_link_flex!(link, angle, hinge_side, pin_point, pin_yaw)
          return unless link && link.valid?
          angle = quantize_angle(angle)
          height = Attributes.get(link, Constants::KEY_HEIGHT, AUTHORED_MM).to_f
          defn = definition_named(link.model, link_definition_name(height, angle))
          link.definition = defn if link.definition != defn
          rebuild_link!(defn, angle, height)
          if hinge_side.to_s == Constants::HINGE_RIGHT && pin_point && !pin_yaw.nil?
            pin_sheet_end!(link, angle, pin_point, pin_yaw)
          end
          Attributes.set(link, Constants::KEY_FLEX, angle)
          park_ends!(link)
          link
        end

        def pin_sheet_end!(link, angle, pin_point, pin_yaw)
          yaw_inst = pin_yaw.to_f - angle.to_f
          xaxis, yaxis, zaxis = Geometry.axes_from_yaw_deg(yaw_inst)
          local_end = sheet_end_local(angle).origin
          z = defined?(Floorspace) ? Floorspace.module_base_z(link.model) : pin_point.z
          origin = Geom::Point3d.new(
            pin_point.x - local_end.x * xaxis.x - local_end.y * yaxis.x,
            pin_point.y - local_end.x * xaxis.y - local_end.y * yaxis.y,
            z
          )
          link.transformation = Geom::Transformation.new(xaxis, yaxis, zaxis, origin)
        end

        def park_ends!(link)
          return unless link && link.valid?
          fixed = find_pid(link.model, Attributes.get(link, KEY_FIXED))
          free = find_pid(link.model, Attributes.get(link, KEY_FREE))
          angle = Attributes.get(link, Constants::KEY_FLEX, 0).to_f
          if fixed && fixed.valid?
            width = width_mm_of(fixed)
            tip = Geom::Point3d.new(0, 0, 0).transform(link.transformation)
            x = link.transformation.xaxis
            origin = Geom::Point3d.new(
              tip.x - x.x * width.mm,
              tip.y - x.y * width.mm,
              link.transformation.origin.z
            )
            fixed.transformation = Geom::Transformation.new(
              link.transformation.xaxis,
              link.transformation.yaxis,
              link.transformation.zaxis,
              origin
            )
          end
          if free && free.valid?
            free.transformation = link.transformation * sheet_end_local(angle)
          end
        end

        def width_mm_of(inst)
          n = Attributes.get(inst, KEY_WIDTH, WIDTH_MM).to_f
          n = WIDTH_MM if n < 10
          n
        end

        def definition_named(model, name)
          existing = model.definitions[name]
          return existing if existing && existing.valid? && !existing.image?
          model.definitions.add(name)
        end

        def link_definition_name(height_mm, angle)
          "ISOframe Ripple Link #{height_mm.to_i} a#{angle.to_f.round}"
        end

        def tag!(inst, kind, height_mm, width_mm)
          Attributes.set_many(inst, {
            Constants::KEY_RANGE => PRODUCT_ID,
            Constants::KEY_TYPE => "ripple_#{kind}",
            KEY_KIND => kind.to_s,
            Constants::KEY_HEIGHT => height_mm.to_i.to_s,
            KEY_WIDTH => width_mm.to_f,
            Constants::KEY_FLOOR_SLIDE => '1'
          })
        end

        def load_panel(model)
          @loaded ||= nil
          return @loaded if @loaded
          path = MeshImport.model_path!(SKP_NAME)
          root = model.definitions.load(path)
          raise "Could not load #{SKP_NAME}" unless root
          found = find_panel(root.entities, Geom::Transformation.new)
          raise "No Ripple panel in #{SKP_NAME}" unless found
          @loaded = found
          found
        end

        def find_panel(entities, parent_tr, depth = 0)
          return nil if entities.nil? || depth > 8
          entities.each do |ent|
            next unless ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
            label = "#{ent.respond_to?(:name) ? ent.name : ''} #{ent.respond_to?(:definition) && ent.definition ? ent.definition.name : ''}"
            child = parent_tr * ent.transformation
            text = label.downcase
            return [ent.definition, child] if text =~ /ripple/ && text !~ /floor/
            inner = if ent.respond_to?(:definition) && ent.definition
                      ent.definition.entities
                    elsif ent.respond_to?(:entities)
                      ent.entities
                    end
            found = find_panel(inner, child, depth + 1)
            return found if found
          end
          nil
        end

        def fit_shift(defn, src_tr)
          bb = Geom::BoundingBox.new
          points_of(defn, src_tr).each { |p| bb.add(Geom::Point3d.new(*p)) }
          return [Geom::Transformation.new, AUTHORED_MM] if bb.empty?
          span = (bb.max.z - bb.min.z) / 1.mm
          span = AUTHORED_MM if span < 10
          shift = Geom::Transformation.translation(Geom::Vector3d.new(-bb.min.x, -((bb.min.y + bb.max.y) / 2.0), -bb.min.z))
          [shift, span]
        rescue StandardError
          [Geom::Transformation.new, AUTHORED_MM]
        end

        def points_of(defn, src_tr)
          out = []
          walk_points(defn.entities, src_tr, out, 0)
          out
        end

        def walk_points(entities, tr, out, depth)
          return if entities.nil? || depth > 8
          entities.each do |ent|
            if ent.is_a?(Sketchup::Face)
              ent.vertices.each do |vertex|
                p = vertex.position.transform(tr)
                out << [p.x.to_f, p.y.to_f, p.z.to_f]
              end
            elsif ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
              nxt = tr * ent.transformation
              inner = ent.respond_to?(:definition) && ent.definition ? ent.definition.entities : ent.entities
              walk_points(inner, nxt, out, depth + 1)
            end
          end
        end

        def paint_panel!(defn)
          frame = support_material(defn.model, 'ISOframe Ripple Frame', FRAME_RGB)
          sheet = support_material(defn.model, 'ISOframe Ripple Graphic', graphic_rgb)
          return unless frame && sheet
          paint_entities!(defn.entities, frame, sheet, {})
        rescue StandardError
          nil
        end

        def support_material(model, name, rgb)
          return nil unless model && model.respond_to?(:materials)
          mat = model.materials[name] || model.materials.add(name)
          mat.color = Sketchup::Color.new(*rgb)
          mat.alpha = 1.0 if mat.respond_to?(:alpha=)
          mat
        rescue StandardError
          nil
        end

        def paint_entities!(ents, frame, sheet, seen)
          return unless ents
          ents.each do |ent|
            next unless ent
            if ent.is_a?(Sketchup::Face)
              mat = face_role(ent) == :frame ? frame : sheet
              ent.material = mat
              ent.back_material = mat
            elsif ent.is_a?(Sketchup::ComponentInstance) && ent.definition
              next if seen[ent.definition.object_id]
              seen[ent.definition.object_id] = true
              paint_entities!(ent.definition.entities, frame, sheet, seen)
            elsif ent.is_a?(Sketchup::Group)
              paint_entities!(ent.entities, frame, sheet, seen)
            end
          end
        end

        def face_role(face)
          rgb = rgb_of(face.material) || rgb_of(face.back_material)
          return :graphic unless rgb
          df = colour_distance(rgb, SRC_FRAME_RGB)
          dg = colour_distance(rgb, SRC_GRAPHIC_RGB)
          df <= dg ? :frame : :graphic
        end

        def rgb_of(mat)
          return nil unless mat && mat.respond_to?(:color) && mat.color
          c = mat.color
          if c.respond_to?(:red)
            [c.red.to_i, c.green.to_i, c.blue.to_i]
          elsif c.respond_to?(:rgb)
            c.rgb.to_a[0, 3].map(&:to_i)
          end
        rescue StandardError
          nil
        end

        def colour_distance(a, b)
          (a[0] - b[0])**2 + (a[1] - b[1])**2 + (a[2] - b[2])**2
        end

        def pid_of(ent)
          return '' unless ent
          ent.respond_to?(:persistent_id) ? ent.persistent_id.to_s : ent.entityID.to_s
        rescue StandardError
          ''
        end

        def find_pid(model, pid)
          want = pid.to_s
          return nil if want.empty?
          model.active_entities.grep(Sketchup::ComponentInstance).find do |ent|
            ent.valid? && pid_of(ent) == want
          end
        end

        class PlaceTool
          def initialize(height_mm)
            @height = height_mm.to_f
          end

          def activate
            @ip = Sketchup::InputPoint.new
            Sketchup.status_text = "Ripple: click the floor to place a #{@height.to_i} mm panel. Esc cancels."
          end

          def deactivate(view)
            view.invalidate if view
          end

          def onMouseMove(_flags, x, y, view)
            @ip.pick(view, x, y) if @ip
            view.invalidate
          end

          def onLButtonDown(_flags, x, y, view)
            @ip.pick(view, x, y) if @ip
            return unless @ip && @ip.valid?
            place_at(@ip.position)
          end

          def onCancel(_reason, view)
            view.invalidate if view
          end

          def place_at(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            model.start_operation('Place Ripple', true)
            begin
              defn, src = Ripple.load_panel(model)
              shift, authored = Ripple.fit_shift(defn, src)
              Ripple.paint_panel!(defn)
              Geometry.soften_definition_edges!(defn) if Geometry.respond_to?(:soften_definition_edges!)
              scale = Ripple.z_scale_for(@height, authored)
              zlift = Geom::Transformation.scaling(Geom::Point3d.new(0, 0, 0), 1, 1, scale)
              origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
              world = Geom::Transformation.translation(Geom::Vector3d.new(origin.x, origin.y, origin.z))
              inst = model.active_entities.add_instance(defn, world * zlift * shift * src)
              inst.name = INSTANCE_PANEL
              Ripple.tag!(inst, PANEL, @height, WIDTH_MM)
              Constraints.mark_floor_slide!(inst)
              Constraints.snap_floor_sitting_to_floor!(inst)
              model.selection.clear
              model.selection.add(inst)
              model.commit_operation
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Place Ripple failed:\n#{e.message}")
            end
          end
        end

        class FlexTool
          def initialize(link)
            @link = link
          end

          def activate
            unless @link && @link.valid?
              UI.messagebox('Select the Ripple graphic link, then Flex.')
              Sketchup.active_model.select_tool(nil)
              return
            end
            @hinge = Constants::HINGE_LEFT
            @angle = Attributes.get(@link, Constants::KEY_FLEX, 0).to_f
            @drag = @angle
            @pivoting = false
            @open = false
            Sketchup.status_text = 'Ripple Flex: drag to bend the graphic. L locks the left end, R the right. Esc cancels.'
          end

          def deactivate(view)
            abort_open!
            view.invalidate if view
          end

          def onCancel(_reason, view)
            abort_open!
            @pivoting = false
            view.invalidate if view
          end

          def onKeyDown(key, _repeat, _flags, view)
            return if @pivoting
            @hinge = Constants::HINGE_RIGHT if key == 82 || key == 114
            @hinge = Constants::HINGE_LEFT if key == 76 || key == 108
            view.invalidate if view
          end

          def onLButtonDown(_flags, x, _y, view)
            return unless @link && @link.valid?
            abort_open!
            @pivoting = true
            @down_x = x
            @angle = Attributes.get(@link, Constants::KEY_FLEX, 0).to_f
            @drag = @angle
            end_local = Ripple.sheet_end_local(@angle)
            tip = end_local.origin.transform(@link.transformation)
            @pin = Geom::Point3d.new(tip.x, tip.y, tip.z)
            @pin_yaw = Geometry.transformation_yaw_deg(@link.transformation) + @angle
            @link.model.start_operation('Flex Ripple Link', true)
            @open = true
            view.invalidate if view
          end

          def onMouseMove(_flags, x, _y, view)
            return unless @pivoting && @open && @link && @link.valid?
            @drag = Ripple.quantize_angle(@angle + (x - @down_x) * 0.5)
            Ripple.apply_link_flex!(@link, @drag, @hinge, @pin, @pin_yaw)
            view.invalidate if view
          end

          def onLButtonUp(_flags, _x, _y, view)
            return unless @pivoting
            @pivoting = false
            if @open && @link && @link.valid?
              Ripple.apply_link_flex!(@link, @drag, @hinge, @pin, @pin_yaw)
              @link.model.commit_operation
              @open = false
              @angle = @drag
            end
            view.invalidate if view
          end

          def abort_open!
            return unless @open
            Sketchup.active_model.abort_operation
            @open = false
          rescue StandardError
            @open = false
          end
        end
      end
    end
  end
end
