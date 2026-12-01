# frozen_string_literal: true
# Fabric table accessories — counters (v0.1.125). Products::Fabric only.
#
# Freestanding on the floorspace top (click-to-place, Z locked, feet at Z=0).
# Not Wave: no Wave Counters/Tables/Artwork code, no shared mutable state.
# The baked definition is cached in the model by name, so Place is instant
# after the first bake (no per-face scans; only the SKP's top-level items are
# looked at).
#
# Sizes: only Medium exists. To add Small / Large later, drop the SKP into
# models/ and add one entry to SIZES (plus its filename in VARIANTS).
#
# Variants (what Richard will request as upgrades):
#   enclosed       fabric on 4 sides (default)           — Medium SKP shipped
#   shelf          fabric on 3 sides, shelf from rear    — SKP coming
#   lockable_door  rear door also covered in fabric      — SKP coming
# An option is only enabled in the panel once its SKP is listed for that size
# in VARIANTS and the file exists in models/.
#
# Medium_Enclosed SKP facts (inspected from model.dat): metres file, 800 ×
# 500 × 1000 mm, upright Z-up, origin at the (x=0,y=0,z=0) corner of the
# footprint, feet on z=0. Root holds the counter instance ("Medium Counter",
# def "Group1", identity) plus an "ISOframe Floorspace" slab that is skipped.
# Edges stay hard. Fabric faces are left intact so artwork can be added later.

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

          # Add Small / Large here later (do not invent them before the SKPs).
          SIZES = {
            'medium' => {
              label: 'Medium',
              width_mm: 800.0,
              depth_mm: 500.0,
              height_mm: 1000.0,
              # Extra spin about Z at bake (0 = SKP as drawn). Set to 180 if the
              # drawn "front" turns out to face the rear.
              front_rot_z_deg: 0.0
            }
          }.freeze
          SIZE_ORDER = %w[medium].freeze

          # SKP file per size. Empty hash = not supplied yet ("coming soon").
          VARIANTS = {
            'enclosed' => {
              label: 'Fully enclosed (fabric on 4 sides)',
              skp: { 'medium' => 'Fabric_Counter_Medium_Enclosed.skp' }
            },
            'shelf' => {
              label: 'Shelf upgrade (fabric on 3 sides, shelf reachable from the rear)',
              skp: {}
            },
            'lockable_door' => {
              label: 'Lockable rear door (door also covered in fabric)',
              skp: {}
            },
            'shelf_lockable_door' => {
              label: 'Shelf upgrade + lockable rear door',
              skp: {}
            }
          }.freeze

          # Panel check-boxes → variant (sorted option ids joined by '+').
          OPTIONS = [
            { id: 'shelf', label: 'Shelf upgrade' },
            { id: 'lockable_door', label: 'Lockable rear door' }
          ].freeze
          VARIANT_BY_OPTIONS = {
            '' => 'enclosed',
            'shelf' => 'shelf',
            'lockable_door' => 'lockable_door',
            'lockable_door+shelf' => 'shelf_lockable_door'
          }.freeze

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

          def variant_key_for(options)
            ids = Array(options).map(&:to_s).sort
            VARIANT_BY_OPTIONS[ids.join('+')] || 'enclosed'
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

          # Data for the panel (JSON). Options stay disabled until their SKP exists.
          def panel_state(size = DEFAULT_SIZE)
            sizes = SIZE_ORDER.map { |id| size_panel_row(id) }
            options = OPTIONS.map do |o|
              {
                'id' => o[:id],
                'label' => o[:label],
                'available' => variant_available?(size, VARIANT_BY_OPTIONS[o[:id]])
              }
            end
            { 'default_size' => DEFAULT_SIZE, 'sizes' => sizes, 'options' => options }
          end

          def size_panel_row(id)
            s = SIZES[id]
            dims = [s[:width_mm], s[:depth_mm], s[:height_mm]].map(&:to_i).join(' × ')
            {
              'id' => id,
              'label' => "#{s[:label]} (#{dims} mm)",
              'available' => variant_available?(id, DEFAULT_VARIANT)
            }
          end

          def panel_state_json(size = DEFAULT_SIZE)
            JSON.generate(panel_state(size))
          end

          # payload: nil (menu → Medium, fully enclosed) or JSON from the panel:
          #   {"size":"medium","shelf":false,"lockable_door":false}
          def run!(payload = nil)
            return unless License.require_active!
            size, options = parse_payload(payload)
            variant = variant_key_for(options)
            unless variant_available?(size, variant)
              UI.messagebox(
                "#{VARIANTS[variant][:label]} is coming soon.\n\n" \
                'Uncheck it to place the standard fully enclosed counter.'
              )
              return false
            end
            Sketchup.active_model.select_tool(CounterPlaceTool.new(size, variant))
            true
          end

          def parse_payload(payload)
            size = DEFAULT_SIZE
            options = []
            if payload && !payload.to_s.strip.empty?
              begin
                h = JSON.parse(payload.to_s)
                size = h['size'].to_s unless h['size'].to_s.empty?
                OPTIONS.each { |o| options << o[:id] if h[o[:id]] == true }
              rescue StandardError
                nil
              end
            end
            size = DEFAULT_SIZE unless SIZES.key?(size)
            [size, options]
          end

          # Cached per model by name — Place after the first bake is instant.
          def definition_for!(model, size, variant)
            entry = size_entry!(size)
            skp = variant_skp(size, variant)
            raise "No SKP for Fabric counter #{size}/#{variant} yet" unless skp
            name = defn_name(size, variant)
            existing = model.definitions[name]
            if existing && existing.valid? && !existing.image? && existing.entities.size > 0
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
            defn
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

          # Upright + size check at bake: rotate only when the SKP does not
          # already read W × D × H on X × Y × Z; scale only when the whole size
          # is off but proportional. Result: centred on XY, feet at Z = 0.
          def bake_transform(bb, entry)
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

          def update_status
            Sketchup.status_text =
              "#{label}: click the floor to place " \
              "(#{@entry[:width_mm].to_i} × #{@entry[:depth_mm].to_i} × #{@entry[:height_mm].to_i} mm). Esc cancels."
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
