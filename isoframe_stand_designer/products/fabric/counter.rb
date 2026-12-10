# frozen_string_literal: true
# Fabric table accessories — counters (v0.1.125). Products::Fabric only.
#
# Freestanding on the floorspace top (click-to-place, Z locked, feet at Z=0).
# Not Wave: no Wave Counters/Tables/Artwork code, no shared mutable state.
# The baked definition is cached in the model by name, so Place is instant
# after the first bake (no per-face scans; only the SKP's top-level items are
# looked at).
#
# Sizes: Small | Medium | Large buttons. Only Medium Enclosed has an SKP today;
# a size/variant button turns on by itself once its SKP (name listed in
# VARIANTS) is dropped into models/ — no code change needed. Small/Large sizes
# are not known yet (width/depth/height nil): the bake then only centres the
# SKP on XY with feet at Z=0 (no size check, no scaling).
#
# Variants: Enclosed (fabric on 4 sides, shipped for Medium), Shelf (fabric
# on 3 sides, shelf from the rear), Door (lockable rear door, fabric-covered).
#
# Medium_Enclosed SKP facts (inspected from model.dat): metres file, 800 ×
# 500 × 1000 mm, upright Z-up, origin at the (x=0,y=0,z=0) corner of the
# footprint, feet on z=0. Root holds the counter instance ("Medium Counter",
# def "Group1", identity) plus an "ISOframe Floorspace" slab that is skipped.
# Edges are softened on place so the mesh reads clean. Fabric faces stay.
# v0.1.126: panel/menu redesign only — place, pose, orientation, floor lock
# are exactly as tested in v0.1.125.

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

          DEFN_VERSION = 'v125'
          DEFAULT_SIZE = 'medium'
          DEFAULT_VARIANT = 'enclosed'

          # Small / Large: dimensions unknown until Richard supplies the SKPs.
          SIZES = {
            'small' => {
              label: 'Small', width_mm: nil, depth_mm: nil, height_mm: nil,
              front_rot_z_deg: 0.0
            },
            'medium' => {
              label: 'Medium',
              width_mm: 800.0,
              depth_mm: 500.0,
              height_mm: 1000.0,
              # Extra spin about Z at bake (0 = SKP as drawn). Set to 180 if the
              # drawn "front" turns out to face the rear.
              front_rot_z_deg: 0.0
            },
            'large' => {
              label: 'Large', width_mm: nil, depth_mm: nil, height_mm: nil,
              front_rot_z_deg: 0.0
            }
          }.freeze
          SIZE_ORDER = %w[small medium large].freeze

          # SKP file per size. A file that is not in models/ = coming soon.
          VARIANTS = {
            'enclosed' => {
              label: 'Enclosed',
              skp: {
                'small' => 'Fabric_Counter_Small_Enclosed.skp',
                'medium' => 'Fabric_Counter_Medium_Enclosed.skp',
                'large' => 'Fabric_Counter_Large_Enclosed.skp'
              }
            },
            'shelf' => {
              label: 'Shelf',
              skp: {
                'small' => 'Fabric_Counter_Small_Shelf.skp',
                'medium' => 'Fabric_Counter_Medium_Shelf.skp',
                'large' => 'Fabric_Counter_Large_Shelf.skp'
              }
            },
            'lockable_door' => {
              label: 'Door',
              skp: {
                'small' => 'Fabric_Counter_Small_Door.skp',
                'medium' => 'Fabric_Counter_Medium_Door.skp',
                'large' => 'Fabric_Counter_Large_Door.skp'
              }
            }
          }.freeze
          VARIANT_ORDER = %w[enclosed shelf lockable_door].freeze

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

          # Menu / panel entry: place one size + variant (default Medium Enclosed).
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

          # payload: nil (Medium Enclosed) or JSON from the panel:
          #   {"size":"medium","variant":"enclosed"}
          def run!(payload = nil)
            size = DEFAULT_SIZE
            variant = DEFAULT_VARIANT
            if payload && !payload.to_s.strip.empty?
              begin
                h = JSON.parse(payload.to_s)
                size = h['size'].to_s unless h['size'].to_s.empty?
                variant = h['variant'].to_s unless h['variant'].to_s.empty?
              rescue StandardError
                nil
              end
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
            raise "No counter geometry in #{File.basename(path)}" if parts.empty?

            bb = Geom::BoundingBox.new
            parts.each { |e| bb.add(e.bounds) }
            final = bake_transform(bb, entry)

            defn = existing || model.definitions.add(name)
            defn.entities.clear! if defn.entities.size > 0
            sources = parts.map { |e| part_source(e) }
            sources.each do |src, tr|
              defn.entities.add_instance(src, final * tr)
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

          # Size not known yet (Small/Large): centre on XY, feet at Z=0, front spin.
          def centre_only_transform(bb, entry)
            ext = extents_after(bb, Geom::Transformation.new)
            lift = Geom::Transformation.translation(
              Geom::Vector3d.new(-(ext[0] + ext[1]) * 0.5, -(ext[2] + ext[3]) * 0.5, -ext[4])
            )
            puts '[ISOframe] Fabric counter orient=identity (size not specified; centre only)'
            rotation(:z, entry[:front_rot_z_deg].to_f) * lift
          end

          # Upright + size check at bake: rotate only when the SKP does not
          # already read W × D × H on X × Y × Z; scale only when the whole size
          # is off but proportional. Result: centred on XY, feet at Z = 0.
          def bake_transform(bb, entry)
            return centre_only_transform(bb, entry) if entry[:width_mm].nil?
            target = [entry[:width_mm].mm, entry[:depth_mm].mm, entry[:height_mm].mm]
            best_name = 'identity'
            best_tr = Geom::Transformation.new
            best_err = orientation_error(extents_after(bb, best_tr), target)
            if best_err > ORIENT_TOL
              rotation_candidates.each do |name, tr|
                err = orientation_error(extents_after(bb, tr), target)
                next unless err < best_err - 1.0e-3
                best_name = name
                best_tr = tr
                best_err = err
              end
            end

            ext = extents_after(bb, best_tr)
            dh = ext[5] - ext[4]
            scale_tr = Geom::Transformation.new
            scale_note = 'none'
            if dh > 1.0e-6 && (dh / target[2] - 1.0).abs > SCALE_TOL
              s = target[2] / dh
              fits = ((ext[1] - ext[0]) * s / target[0] - 1.0).abs <= SCALE_FIT_TOL &&
                     ((ext[3] - ext[2]) * s / target[1] - 1.0).abs <= SCALE_FIT_TOL
              if fits
                scale_tr = Geom::Transformation.scaling(s)
                scale_note = format('%.4f', s)
              else
                scale_note = 'skipped (not proportional)'
              end
            end

            base = scale_tr * best_tr
            e2 = extents_after(bb, base)
            cx = (e2[0] + e2[1]) * 0.5
            cy = (e2[2] + e2[3]) * 0.5
            lift = Geom::Transformation.translation(Geom::Vector3d.new(-cx, -cy, -e2[4]))
            spin = rotation(:z, entry[:front_rot_z_deg].to_f)
            puts "[ISOframe] Fabric counter orient=#{best_name} err=#{best_err.round(4)} " \
                 "scale=#{scale_note} frontRotZ=#{entry[:front_rot_z_deg]}"
            spin * lift * base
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
      end
    end
  end
end
