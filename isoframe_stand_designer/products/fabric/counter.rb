# frozen_string_literal: true
# Fabric counters. Products::Fabric only.
#
# Small is 500 mm, Medium 800 mm, Large 1000 mm. All are 1000 mm tall and
# 500 mm deep. The panel offers those three sizes. Place then asks for a
# shelf, and only if he wants one, a lockable door. There is no enclosed
# counter and no door without a shelf.
#
# The SketchUp files are placed as exported: centred on XY, feet at Z = 0,
# no scale and no turn. Edges are softened on our copy. The file on disk
# is not rewritten.

require 'json'

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module Counter
          module_function

          TYPE_FABRIC_COUNTER = 'fabric_counter'
          KEY_SIZE = 'fabric_counter_size'
          KEY_VARIANT = 'fabric_counter_variant'

          DEFN_VERSION = 'v233'
          DEFAULT_SIZE = 'medium'
          DEFAULT_VARIANT = 'plain'

          SIZES = {
            'small' => {
              label: 'Small', width_mm: 500.0, depth_mm: 500.0, height_mm: 1000.0,
              front_rot_z_deg: 0.0
            },
            'medium' => {
              label: 'Medium', width_mm: 800.0, depth_mm: 500.0, height_mm: 1000.0,
              front_rot_z_deg: 0.0
            },
            'large' => {
              label: 'Large', width_mm: 1000.0, depth_mm: 500.0, height_mm: 1000.0,
              front_rot_z_deg: 0.0
            }
          }.freeze
          SIZE_ORDER = %w[small medium large].freeze

          # File names are the supplied SketchUp names, including the 500 mm
          # "self" spelling. No enclosed file, and no door without a shelf.
          VARIANTS = {
            'plain' => {
              label: 'No shelf',
              skp: {
                'small' => '500mm counter without shelf.skp',
                'medium' => '800mm counter without shelf.skp',
                'large' => '1000mm counter without shelf.skp'
              }
            },
            'shelf' => {
              label: 'Shelf',
              skp: {
                'small' => '500mm counter with self.skp',
                'medium' => '800mm counter with shelf.skp',
                'large' => '1000mm counter with shelf.skp'
              }
            },
            'shelf_door' => {
              label: 'Shelf and door',
              skp: {
                'small' => '500mm counter with door and shelf.skp',
                'medium' => '800mm counter with shelf and door.skp',
                'large' => '1000mm counter with shelf and door.skp'
              }
            }
          }.freeze
          VARIANT_ORDER = %w[plain shelf shelf_door].freeze

          SCENE_CLUTTER_RE = /floorspace|\bsree\b|scale\s*figure|\bwave\b/i

          # If the SKP already matches the real size this close, never rotate/scale.
          ORIENT_TOL = 0.05
          SCALE_TOL = 0.03
          SCALE_FIT_TOL = 0.08

          def size_entry!(size)
            e = SIZES[size.to_s]
            raise ArgumentError, "Unknown Fabric counter size: #{size}" unless e
            e
          end

          def variant_skp(size, variant)
            v = VARIANTS[variant.to_s]
            v && v[:skp][size.to_s]
          end

          def skp_present?(filename)
            return false if filename.nil? || filename.to_s.empty?
            MeshImport.models_dir_candidates.any? { |d| File.file?(File.join(d, filename)) }
          rescue StandardError
            false
          end

          def variant_available?(size, variant)
            skp_present?(variant_skp(size, variant))
          end

          def defn_name(size, variant)
            "ISOframe Fabric Counter #{size.to_s.capitalize} #{variant.to_s.split('_').map(&:capitalize).join('')} #{DEFN_VERSION}"
          end

          def size_available?(size)
            VARIANT_ORDER.any? { |v| variant_available?(size, v) }
          end

          def dims_text(entry)
            dims = [entry[:width_mm], entry[:depth_mm], entry[:height_mm]]
            return nil if dims.any?(&:nil?)
            dims.map(&:to_i).join(' × ')
          end

          # Data for the panel (JSON). Buttons stay disabled until their SKP exists.
          def panel_state
            { 'sizes' => SIZE_ORDER.map { |id| size_panel_row(id) } }
          end

          def size_panel_row(id)
            variants = VARIANT_ORDER.map do |v|
              {
                'id' => v,
                'label' => VARIANTS[v][:label],
                'available' => variant_available?(id, v)
              }
            end
            {
              'id' => id,
              'label' => SIZES[id][:label],
              'dims' => dims_text(SIZES[id]),
              'available' => size_available?(id),
              'variants' => variants
            }
          end

          def panel_state_json
            JSON.generate(panel_state)
          end

          # Shelf first. A lockable door is only offered when the shelf is yes,
          # because there is no door-only file.
          def prompt_options!
            shelf = UI.inputbox(['Shelf'], ['No'], ['Yes|No'], 'Fabric Counter')
            return nil unless shelf && shelf[0]
            return 'plain' unless shelf[0].to_s.strip.casecmp('yes').zero?
            door = UI.inputbox(['Lockable door'], ['No'], ['Yes|No'], 'Fabric Counter')
            return nil unless door && door[0]
            door[0].to_s.strip.casecmp('yes').zero? ? 'shelf_door' : 'shelf'
          end

          def option_variant(shelf, door)
            return 'plain' unless shelf
            door ? 'shelf_door' : 'shelf'
          end

          def run_size!(size)
            run!(JSON.generate('size' => size.to_s))
          end

          # Menu / panel entry: place one size + variant.
          def run_variant!(size = DEFAULT_SIZE, variant = DEFAULT_VARIANT)
            return unless License.require_active!
            size = size.to_s
            variant = variant.to_s
            unless SIZES.key?(size) && VARIANTS.key?(variant)
              UI.messagebox("Unknown counter: #{size} #{variant}")
              return false
            end
            unless variant_available?(size, variant)
              UI.messagebox(
                "#{SIZES[size][:label]} #{VARIANTS[variant][:label]} is coming soon."
              )
              return false
            end
            Sketchup.active_model.select_tool(CounterPlaceTool.new(size, variant))
            true
          end

          # payload: JSON {"size":"medium"} asks shelf, then door.
          # A payload that already names the variant places that file.
          def run!(payload = nil)
            size = DEFAULT_SIZE
            variant = nil
            if payload && !payload.to_s.strip.empty?
              begin
                h = JSON.parse(payload.to_s)
                size = h['size'].to_s unless h['size'].to_s.empty?
                variant = h['variant'].to_s unless h['variant'].to_s.empty?
              rescue StandardError
                nil
              end
            end
            if variant.nil? || variant.empty?
              variant = prompt_options!
              return false unless variant
            end
            run_variant!(size, variant)
          end

          # Cached per model by name — Place after the first bake is instant.
          def definition_for!(model, size, variant)
            entry = size_entry!(size)
            skp = variant_skp(size, variant)
            raise "No SKP for Fabric counter #{size}/#{variant} yet" unless skp
            name = defn_name(size, variant)
            existing = model.definitions[name]
            if existing && existing.valid? && !existing.image? && existing.entities.size > 0
              soften_placed!(existing)
              return existing
            end

            path = MeshImport.model_path!(skp)
            root = model.definitions.load(path)
            raise "Failed to load #{File.basename(path)}" unless root

            parts = counter_parts(root)
            defn = existing || model.definitions.add(name)
            defn.entities.clear! if defn.entities.size > 0
            if parts.empty?
              bb = root.bounds
              final = bake_transform(bb, entry)
              defn.entities.add_instance(root, final)
            else
              bb = Geom::BoundingBox.new
              parts.each { |e| bb.add(e.bounds) }
              final = bake_transform(bb, entry)
              parts.map { |e| part_source(e) }.each do |src, tr|
                defn.entities.add_instance(src, final * tr)
              end
            end
            db = defn.bounds
            puts "[ISOframe] Fabric counter bake #{name} skp=#{skp} parts=#{parts.size} " \
                 "size_mm=#{(db.width / 1.mm).round(1)}x#{(db.depth / 1.mm).round(1)}x#{(db.height / 1.mm).round(1)} " \
                 "minZ_mm=#{(db.min.z / 1.mm).round(2)}"
            soften_placed!(defn)
            defn
          end

          # Soft, smooth, and hidden edges on the placed mesh and its nested
          # parts. The SKP file on disk is not rewritten.
          def soften_placed!(defn)
            geo = ::ISOframe::StandDesigner::Geometry
            return unless defn && geo.respond_to?(:soften_definition_edges!)
            geo.soften_definition_edges!(defn)
          rescue StandardError
            nil
          end

          # Top-level groups/components of the loaded SKP minus floorspace/scene
          # clutter. Only the root's immediate children are touched.
          def counter_parts(root)
            root.entities.to_a.select do |e|
              next false unless e && e.valid?
              next false unless e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance)
              next false if e.hidden?
              !scene_clutter?(e)
            end
          end

          def scene_clutter?(ent)
            return true if Floorspace.floorspace_group?(ent)
            type = Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s
            return true if type == ::ISOframe::StandDesigner::Constants::TYPE_FLOORSPACE
            label = "#{ent.name} #{ent.definition.name}"
            !(label =~ SCENE_CLUTTER_RE).nil?
          rescue StandardError
            false
          end

          # [definition, transformation] for one top-level part. A Group is
          # promoted to a component first (inside the loaded SKP only) so its
          # definition can be instanced; its transform is read before that.
          def part_source(ent)
            tr = ent.transformation
            if ent.is_a?(Sketchup::Group)
              begin
                comp = ent.to_component
                return [comp.definition, tr] if comp && comp.valid?
              rescue StandardError
                nil
              end
            end
            [ent.definition, tr]
          end

          ROT_AXES = {
            x: [1, 0, 0], y: [0, 1, 0], z: [0, 0, 1]
          }.freeze

          def rotation(axis, deg)
            a = ROT_AXES[axis]
            Geom::Transformation.rotation(
              Geom::Point3d.new(0, 0, 0), Geom::Vector3d.new(*a), deg * Math::PI / 180.0
            )
          end

          # Identity first (strict improvement needed), then axis swaps so the
          # SKP's W/D/H land on X/Y/Z.
          def rotation_candidates
            [
              ['identity', Geom::Transformation.new],
              ['x+90', rotation(:x, 90)],
              ['x-90', rotation(:x, -90)],
              ['y+90', rotation(:y, 90)],
              ['y-90', rotation(:y, -90)],
              ['z+90', rotation(:z, 90)],
              ['x+90,z+90', rotation(:z, 90) * rotation(:x, 90)],
              ['x-90,z+90', rotation(:z, 90) * rotation(:x, -90)],
              ['z+90,x+90', rotation(:x, 90) * rotation(:z, 90)],
              ['z+90,x-90', rotation(:x, -90) * rotation(:z, 90)]
            ]
          end

          def extents_after(bb, tr)
            pts = (0..7).map { |i| bb.corner(i).transform(tr) }
            xs = pts.map(&:x)
            ys = pts.map(&:y)
            zs = pts.map(&:z)
            [xs.min, xs.max, ys.min, ys.max, zs.min, zs.max]
          end

          def orientation_error(ext, target)
            dims = [ext[1] - ext[0], ext[3] - ext[2], ext[5] - ext[4]]
            dims.each_with_index.sum { |d, i| (d - target[i]).abs / target[i] }
          end

          # Centre on XY, feet at Z = 0. The file is not turned or scaled.
          def centre_only_transform(bb, _entry)
            ext = extents_after(bb, Geom::Transformation.new)
            lift = Geom::Transformation.translation(
              Geom::Vector3d.new(-(ext[0] + ext[1]) * 0.5, -(ext[2] + ext[3]) * 0.5, -ext[4])
            )
            puts '[ISOframe] Fabric counter orient=identity (SKP as-is; feet on the floor)'
            lift
          end

          # These files are already the right size and stand upright.
          def bake_transform(bb, entry)
            centre_only_transform(bb, entry)
          end

          IMAGE_FILTER = 'JPEG Image|*.jpg;*.jpeg;*.JPG;*.JPEG|Image Files|*.jpg;*.jpeg;*.png;*.tif;*.tiff||'

          def counter_instance?(ent)
            ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance) &&
              Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s == TYPE_FABRIC_COUNTER
          rescue StandardError
            false
          end

          # Kept for an older panel. The three face buttons are the way to paint.
          def run_artwork!
            run_artwork_side!('front')
          end

          GRAPHIC_NAMES = {
            'front' => 'Front Graphic',
            'left' => 'Left Graphic',
            'right' => 'Right Graphic'
          }.freeze

          # Choose the picture, then click the Front Graphic, Left Graphic,
          # or Right Graphic face. Only that face is painted.
          def run_artwork_side!(side)
            return false unless License.require_active!
            path = UI.openpanel('Choose counter artwork image', '', IMAGE_FILTER)
            return false if path.nil? || path.to_s.strip.empty?
            Sketchup.active_model.select_tool(FacePaintTool.new(path, side))
            true
          end

          # One button. The face he clicks is the face that takes the picture.
          def run_artwork_face!
            run_artwork_side!(nil)
          end

          def clear_artwork!
            return false unless License.require_active!
            model = Sketchup.active_model
            counter = selected_counter(model)
            unless counter
              UI.messagebox('Select a fabric counter, then Delete artwork.')
              return false
            end
            model.start_operation('Delete artwork', true)
            n = clear_artwork_faces!(counter)
            model.commit_operation
            Sketchup.status_text = n.positive? ? 'Counter artwork deleted.' : 'This counter has no artwork.'
            true
          rescue StandardError => e
            model.abort_operation if model
            UI.messagebox("Delete artwork failed:\n#{e.message}")
            false
          end

          def clear_artwork_faces!(counter)
            unique_counter!(counter)
            n = 0
            walk_faces(counter.definition, counter.transformation) do |face, _tr|
              next unless face && face.valid?
              front = face.material
              back = face.back_material
              painted = counter_artwork_material?(front) || counter_artwork_material?(back)
              next unless painted
              face.material = nil if counter_artwork_material?(front)
              face.back_material = nil if counter_artwork_material?(back)
              n += 1
            end
            n
          end

          def counter_artwork_material?(mat)
            return false unless mat && mat.respond_to?(:name)
            mat.name.to_s.start_with?('ISOframe Fabric Counter')
          rescue StandardError
            false
          end

          def graphic_name_for(side)
            GRAPHIC_NAMES[side.to_s]
          end

          def graphic_label(ent)
            return '' unless ent
            label = ent.respond_to?(:name) ? ent.name.to_s : ''
            if ent.respond_to?(:definition) && ent.definition
              label = "#{label} #{ent.definition.name}"
            end
            label
          end

          def graphic_side_of(ent)
            label = graphic_label(ent)
            return 'front' if label =~ /front\s*graphic/i
            return 'left' if label =~ /left\s*graphic/i
            return 'right' if label =~ /right\s*graphic/i
            nil
          end

          def side_label(side)
            case side.to_s
            when 'right' then 'right-hand side'
            when 'left' then 'left-hand side'
            else 'front'
            end
          end

          def selected_counter(model)
            return nil unless model && model.respond_to?(:selection)
            hit = model.selection.grep(Sketchup::ComponentInstance).find { |e| counter_instance?(e) }
            return hit if hit
            path = model.respond_to?(:active_path) ? model.active_path : nil
            return nil unless path
            path.reverse_each { |ent| return ent if counter_instance?(ent) }
            nil
          rescue StandardError
            nil
          end

          # Front of these counters is local -Y. From the front, right is local +X.
          def side_normal(counter, side)
            tr = counter.transformation
            case side.to_s
            when 'right'
              tr.xaxis
            when 'left'
              Geom::Vector3d.new(-tr.xaxis.x, -tr.xaxis.y, -tr.xaxis.z)
            else
              Geom::Vector3d.new(-tr.yaxis.x, -tr.yaxis.y, -tr.yaxis.z)
            end
          end

          def paint_side!(counter, side, path)
            unique_tree!(counter)
            want = side_normal(counter, side)
            faces = side_faces(counter, want)
            return 0 if faces.empty?
            model = counter.model
            name = "ISOframe Fabric Counter #{side_label(side)} #{counter.entityID}"
            mat = model.materials[name] || model.materials.add(name)
            load_path = path
            if defined?(SheetArtwork)
              load_path = SheetArtwork.safe_image_path(SheetArtwork.normalize_image_path(path)) || path
              unless SheetArtwork.attach_texture!(mat, load_path)
                raise 'SketchUp could not load that image.'
              end
            else
              mat.texture = load_path
            end
            raise 'SketchUp could not load that image.' unless mat.texture
            faces.each { |face, tr| paint_stretched!(face, mat, tr, want) }
            faces.size
          end

          def side_faces(counter, want)
            found = []
            walk_faces(counter.definition, counter.transformation) do |face, tr|
              normal = world_normal(face, tr)
              next unless normal
              dot = normal.x * want.x + normal.y * want.y + normal.z * want.z
              next unless dot.abs > 0.7
              next if normal.z.abs > 0.45
              found << [face, tr]
            end
            found
          end

          def walk_faces(defn, tr, seen = nil, &blk)
            return unless defn && defn.respond_to?(:entities)
            seen ||= {}
            return if seen[defn.object_id]
            seen[defn.object_id] = true
            defn.entities.each do |ent|
              next unless ent && ent.valid?
              if ent.is_a?(Sketchup::Face)
                blk.call(ent, tr)
              elsif ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
                child = ent.respond_to?(:transformation) ? tr * ent.transformation : tr
                inner = ent.respond_to?(:definition) && ent.definition ? ent.definition : nil
                inner = ent if ent.is_a?(Sketchup::Group) && inner.nil?
                walk_faces(inner || ent, child, seen, &blk) if inner || ent.is_a?(Sketchup::Group)
              end
            end
          end

          def world_normal(face, tr)
            n = face.normal
            v = Geom::Vector3d.new(
              tr.xaxis.x * n.x + tr.yaxis.x * n.y + tr.zaxis.x * n.z,
              tr.xaxis.y * n.x + tr.yaxis.y * n.y + tr.zaxis.y * n.z,
              tr.xaxis.z * n.x + tr.yaxis.z * n.y + tr.zaxis.z * n.z
            )
            len = v.length
            return nil if len < 1e-9
            v.length = 1.0
            v
          rescue StandardError
            nil
          end

          def unique_tree!(inst)
            inst.make_unique if inst.respond_to?(:make_unique)
            walk = lambda do |defn, seen|
              return unless defn && defn.respond_to?(:entities)
              return if seen[defn.object_id]
              seen[defn.object_id] = true
              defn.entities.each do |ent|
                next unless ent && ent.valid?
                next unless ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
                ent.make_unique if ent.respond_to?(:make_unique)
                inner = ent.respond_to?(:definition) && ent.definition ? ent.definition : nil
                walk.call(inner, seen) if inner
                walk.call(ent, seen) if ent.is_a?(Sketchup::Group)
              end
            end
            walk.call(inst.definition, {})
          end

          # Stretch the picture onto the face. Do not turn it 90 degrees.
          # U runs across the face, V runs up it.
          def paint_stretched!(face, mat, tr, outward)
            face.material = mat
            face.back_material = mat
            return unless face.respond_to?(:position_material) && mat.texture
            pts = face_points_world(face, tr)
            return if pts.size < 3
            across = Geom::Vector3d.new(-outward.y, outward.x, 0)
            begin
              across.length = 1.0
            rescue StandardError
              across = Geom::Vector3d.new(1, 0, 0)
            end
            dots = pts.map { |p| p.x * across.x + p.y * across.y }
            zs = pts.map(&:z)
            a0, a1 = dots.min, dots.max
            z0, z1 = zs.min, zs.max
            return if (a1 - a0).abs < 1e-6 || (z1 - z0).abs < 1e-6
            tw = (a1 - a0)
            th = (z1 - z0)
            mat.texture.size = [tw, th] if mat.texture.respond_to?(:size=)
            local = face_points_local(face)
            samples = local.each_with_index.map do |lp, i|
              wp = pts[i]
              u = (dots[i] - a0) / (a1 - a0)
              v = (wp.z - z0) / (z1 - z0)
              { point: lp, u: u, v: v }
            end
            bl = samples.min_by { |s| s[:u] + s[:v] }
            br = samples.max_by { |s| s[:u] - s[:v] }
            tl = samples.max_by { |s| s[:v] - s[:u] }
            mapping = [
              bl[:point], Geom::Point3d.new(bl[:u] * tw, bl[:v] * th, 1),
              br[:point], Geom::Point3d.new(br[:u] * tw, br[:v] * th, 1),
              tl[:point], Geom::Point3d.new(tl[:u] * tw, tl[:v] * th, 1)
            ]
            # Map the side that faces out, and the other side too, so the
            # picture is visible whichever way the counter face was drawn.
            face.position_material(mat, mapping, true)
            face.position_material(mat, mapping, false)
          rescue StandardError
            nil
          end

          def face_points_local(face)
            if face.respond_to?(:outer_loop) && face.outer_loop
              face.outer_loop.vertices.map(&:position)
            elsif face.respond_to?(:vertices)
              face.vertices.map(&:position)
            elsif face.respond_to?(:pts)
              face.pts
            else
              []
            end
          end

          def face_points_world(face, tr)
            face_points_local(face).map { |p| p.transform(tr) }
          end
        end

        # Click the floor to place a counter. Z locked to the floorspace top.
        class CounterPlaceTool
          def initialize(size = Counter::DEFAULT_SIZE, variant = Counter::DEFAULT_VARIANT)
            @size = size.to_s
            @variant = variant.to_s
            @entry = Counter.size_entry!(@size)
          end

          def activate
            @ip = Sketchup::InputPoint.new
            update_status
          end

          def deactivate(view)
            view.invalidate
          end

          def resume(view)
            update_status
            view.invalidate
          end

          def onCancel(_reason, view)
            view.invalidate
          end

          def onMouseMove(_flags, x, y, view)
            @ip.pick(view, x, y)
            view.tooltip = @ip.tooltip if @ip.valid?
            view.invalidate
          end

          def onLButtonDown(_flags, x, y, view)
            @ip.pick(view, x, y)
            return unless @ip.valid?
            place_at(@ip.position)
            view.invalidate
          end

          def draw(view)
            return unless @ip && @ip.valid?
            view.draw_points([@ip.position], 8, 2, 'blue')
          end

          def getExtents
            bb = Geom::BoundingBox.new
            bb.add(@ip.position) if @ip && @ip.valid?
            bb
          end

          private

          def label
            "Fabric #{@entry[:label]} counter"
          end

          def dims_suffix
            d = Counter.dims_text(@entry)
            d ? " (#{d} mm)" : ''
          end

          def update_status
            Sketchup.status_text =
              "#{label}: click the floor to place#{dims_suffix}. Esc cancels."
          end

          def place_at(point)
            return unless License.require_active!
            return unless Floorspace.require_defined!
            model = Sketchup.active_model
            model.start_operation("Place #{label}", true)
            begin
              defn = Counter.definition_for!(model, @size, @variant)
              origin = Geom::Point3d.new(point.x, point.y, Floorspace.module_base_z(model))
              inst = model.active_entities.add_instance(defn, Geom::Transformation.new(origin))
              inst.name = "ISOframe #{label}"
              Attributes.set_many(inst, {
                ::ISOframe::StandDesigner::Constants::KEY_TYPE => Counter::TYPE_FABRIC_COUNTER,
                Counter::KEY_SIZE => @size,
                Counter::KEY_VARIANT => @variant
              })
              Constraints.ensure_freestanding_on_floor!(inst)
              model.selection.clear
              model.selection.add(inst)
              Sketchup.status_text = "Placed #{label} — slides on the floor (Z locked)."
              model.commit_operation
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Place #{label} failed:\n#{e.message}")
            end
          end
        end

        # Click one face on a placed Fabric counter. That face takes the picture.
        class FacePaintTool
          def initialize(path, side = nil)
            @path = path.to_s
            @side = side.to_s
          end

          def activate
            Sketchup.status_text =
              'Fabric counter: click the face that should take the artwork. Esc cancels.'
          end

          def deactivate(view)
            view.invalidate if view
          end

          def onCancel(_reason, view)
            view.invalidate if view
          end

          def onLButtonDown(_flags, x, y, view)
            ph = view.pick_helper
            return unless ph
            ph.do_pick(x, y)
            hit = graphic_hit(ph)
            inst = hit && hit[:counter]
            unless inst
              UI.messagebox('Click a face on a Fabric counter.')
              return
            end
            model = inst.model
            model.start_operation('Counter Artwork', true)
            begin
              unique_counter!(inst)
              ph.do_pick(x, y)
              hit = graphic_hit(ph)
              unless hit && hit[:face] && hit[:graphic] && hit[:side]
                raise 'Click the front, the left-hand side, or the right-hand side of the counter.'
              end
              paint_face!(model, hit[:face], @path, hit[:graphic], hit[:transform])
              model.commit_operation
              Sketchup.status_text = "Painted the #{Counter.side_label(hit[:side])}."
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Counter artwork failed:\n#{e.message}")
            end
          end

          # PickHelper path_at is [counter, body, graphic, face]. The face's
          # parent is the graphic definition, not that definition's entities.
          def pick_path(ph, index)
            raw = ph.path_at(index)
            return [] unless raw
            raw.respond_to?(:to_a) ? raw.to_a : Array(raw)
          rescue StandardError
            []
          end

          def graphic_hit(ph)
            return nil unless ph
            body = nil
            side_hit = nil
            ph.count.times do |i|
              path = pick_path(ph, i)
              next if path.empty?
              counter = path.reverse.find { |ent| Counter.counter_instance?(ent) }
              body ||= counter
              next unless counter
              face = path.reverse.find { |ent| ent.is_a?(Sketchup::Face) }
              face ||= ph.leaf_at(i) if ph.respond_to?(:leaf_at)
              next unless face && face.is_a?(Sketchup::Face) && face.valid?
              graphic = path.reverse.find { |ent| Counter.graphic_side_of(ent) }
              graphic ||= graphic_from_face(face, counter)
              side = graphic ? Counter.graphic_side_of(graphic) : nil
              side ||= side_from_face(counter, face, ph.transformation_at(i))
              side ||= @side unless @side.to_s.empty?
              next unless side
              target = graphic_target(counter, side)
              next unless target
              side_hit ||= target.merge(counter: counter)
            end
            return side_hit if side_hit
            body ? { counter: body } : nil
          end

          # A side click does not have to land on the thin graphic face.
          # The left-hand side, the right-hand side, or the front of the
          # counter is enough. Left and right are from the front.
          def side_from_face(counter, face, tr)
            return nil unless counter && face && face.respond_to?(:normal)
            world = world_face_normal(face, tr || counter.transformation)
            return nil unless world
            best = nil
            best_dot = 0.55
            %w[front left right].each do |side|
              want = Counter.side_normal(counter, side)
              dot = world.x * want.x + world.y * want.y + world.z * want.z
              if dot > best_dot
                best_dot = dot
                best = side
              end
            end
            best
          rescue StandardError
            nil
          end

          def world_face_normal(face, tr)
            n = face.normal
            v = Geom::Vector3d.new(
              tr.xaxis.x * n.x + tr.yaxis.x * n.y + tr.zaxis.x * n.z,
              tr.xaxis.y * n.x + tr.yaxis.y * n.y + tr.zaxis.y * n.z,
              tr.xaxis.z * n.x + tr.yaxis.z * n.y + tr.zaxis.z * n.z
            )
            len = v.length
            return nil if len < 1.0e-9
            v.length = 1.0
            v
          rescue StandardError
            nil
          end

          def graphic_target(counter, side)
            want = Counter.graphic_name_for(side)
            return nil unless counter && want
            found = nil
            walk = lambda do |defn, tr|
              return if found || !defn || !defn.respond_to?(:entities)
              defn.entities.each do |ent|
                next unless ent && ent.valid?
                next unless ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
                child = tr * ent.transformation
                if Counter.graphic_side_of(ent) == side.to_s
                  face = graphic_face(ent)
                  if face
                    found = { face: face, graphic: ent, side: side.to_s, transform: child }
                    return
                  end
                end
                inner = ent.respond_to?(:definition) && ent.definition ? ent.definition : nil
                walk.call(inner, child) if inner
              end
            end
            walk.call(counter.definition, counter.transformation)
            found
          rescue StandardError
            nil
          end

          def graphic_face(graphic)
            return nil unless graphic && graphic.definition
            faces = graphic.definition.entities.grep(Sketchup::Face).select { |face| face && face.valid? }
            faces.max_by { |face| face.area.to_f }
          rescue StandardError
            nil
          end

          def graphic_from_face(face, counter)
            return nil unless face && counter
            owner = face.parent
            return nil unless owner && owner.respond_to?(:instances)
            owner.instances.find do |inst|
              inst && inst.valid? && Counter.graphic_side_of(inst) &&
                instance_inside?(inst, counter)
            end
          rescue StandardError
            nil
          end

          def instance_inside?(inst, counter)
            return true if inst == counter
            defn = inst.parent
            return false unless defn && defn.respond_to?(:instances)
            defn.instances.any? { |parent| parent && parent.valid? && instance_inside?(parent, counter) }
          rescue StandardError
            false
          end

          def face_belongs_to?(face, graphic)
            return false unless face && graphic && face.respond_to?(:parent)
            owner = face.parent
            return true if graphic.respond_to?(:definition) && owner == graphic.definition
            return true if graphic.respond_to?(:definition) && graphic.definition && owner == graphic.definition.entities
            graphic.respond_to?(:entities) && owner == graphic
          rescue StandardError
            false
          end

          def unique_counter!(inst)
            inst.make_unique if inst.respond_to?(:make_unique)
            seen = {}
            walk = lambda do |defn|
              return unless defn && defn.respond_to?(:entities)
              return if seen[defn.object_id]
              seen[defn.object_id] = true
              defn.entities.each do |ent|
                next unless ent && ent.valid?
                next unless ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
                ent.make_unique if ent.respond_to?(:make_unique)
                inner = ent.respond_to?(:definition) && ent.definition ? ent.definition : nil
                walk.call(inner) if inner
                walk.call(ent) if ent.is_a?(Sketchup::Group)
              end
            end
            walk.call(inst.definition)
          end

          def paint_face!(model, face, path, graphic, graphic_tr = nil)
            name = "ISOframe Fabric Counter #{graphic.definition.name} #{face.entityID}"
            mat = model.materials[name] || model.materials.add(name)
            load_path = path
            if defined?(SheetArtwork)
              load_path = SheetArtwork.safe_image_path(SheetArtwork.normalize_image_path(path)) || path
              unless SheetArtwork.attach_texture!(mat, load_path)
                raise 'SketchUp could not load that image.'
              end
            else
              mat.texture = load_path
            end
            raise 'SketchUp could not load that image.' unless mat.texture
            face.material = mat
            face.back_material = mat
            map_graphic_face!(face, mat, graphic_tr)
          end

          # Stretch the picture across the clicked graphic face. U runs across
          # the face and V runs up it. The picture is not turned.
          def map_graphic_face!(face, mat, graphic_tr = nil)
            return unless face.respond_to?(:position_material)
            pts = Counter.face_points_local(face)
            return if pts.size < 3
            tr = graphic_tr || Geom::Transformation.new
            world = pts.map { |p| p.transform(tr) }
            normal = face.normal
            world_n = Geom::Vector3d.new(
              tr.xaxis.x * normal.x + tr.yaxis.x * normal.y + tr.zaxis.x * normal.z,
              tr.xaxis.y * normal.x + tr.yaxis.y * normal.y + tr.zaxis.y * normal.z,
              tr.xaxis.z * normal.x + tr.yaxis.z * normal.y + tr.zaxis.z * normal.z
            )
            up = Geom::Vector3d.new(0, 0, 1)
            across = world_n.cross(up)
            if across.length < 1.0e-6
              across = Geom::Vector3d.new(1, 0, 0)
            else
              across.length = 1.0
            end
            dots = world.map { |p| p.x * across.x + p.y * across.y }
            ups = world.map(&:z)
            a0, a1 = dots.min, dots.max
            z0, z1 = ups.min, ups.max
            return if (a1 - a0).abs < 1.0e-6 || (z1 - z0).abs < 1.0e-6
            samples = pts.each_index.map do |i|
              {
                point: pts[i],
                u: (dots[i] - a0) / (a1 - a0),
                v: (ups[i] - z0) / (z1 - z0)
              }
            end
            bl = samples.min_by { |s| s[:u] + s[:v] }
            br = samples.max_by { |s| s[:u] - s[:v] }
            tl = samples.max_by { |s| s[:v] - s[:u] }
            pins = [bl, br, tl].flat_map { |s| [s[:point], Geom::Point3d.new(s[:u], s[:v], 1)] }
            states = []
            if face.respond_to?(:edges)
              face.edges.each do |edge|
                next unless edge && edge.valid?
                states << [edge, edge.soft?, edge.smooth?, edge.hidden?]
                edge.soft = false
                edge.smooth = false
                edge.hidden = false
              end
            end
            begin
              face.position_material(mat, pins, true)
              face.position_material(mat, pins, false)
            ensure
              states.each do |edge, soft, smooth, hidden|
                next unless edge && edge.valid?
                edge.soft = soft
                edge.smooth = smooth
                edge.hidden = hidden
              rescue StandardError
                nil
              end
            end
          end
        end
      end
    end
  end
end
