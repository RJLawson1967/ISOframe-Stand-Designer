# frozen_string_literal: true
# Freestanding counters (Wave only). Place anywhere on the floor — NOT attached
# to Wave starter/extension, no flexilink delete, no host-follow.
#
# v0.1.72: Oval Counter from Oval_Counter.skp (full wraparound graphic body).
# SKP is a scene with Freestanding Counter Ellipse.STL (+ floorspace / Sree);
# bake only the counter mesh into a plugin definition.
# v0.1.73: STL/CAD import lies on its side in SketchUp (Y-up). LOCK upright bake:
# +90° about +X so feet sit on the floor (min Z); then translate so min Z = 0.
# v0.1.74: soft/smooth/hide all edges on bake (and cached defs) — clean import look.
# v0.1.78: floor-slide lock — KEY_FLOOR_SLIDE on place; Constraints clamps feet
# to floorspace top (XY free, no sink/lift). Not attached to Wave S/E.
# v0.1.79: edges ON again (no soften on counter bake) — lights keep soft edges.
# v0.1.80: Oval Counter soft+smooth+hide again (counter only). Tables/screens
# stay hard-edged; lights stay soft.
# v0.1.108: Platinum baked into Oval SKP; add Kidney / Lg Circular / Lg Rect /
# Sm Rect freestanding counters (Wave panel only; same place/soft/floor/artwork).
# v0.1.109: bake source scoped to the loaded SKP + kind (no cross-button steal).
# v0.1.110: Kidney/Lg Circ/Lg Rect/Sm Rect same Oval upright bake (+90° X,
# feet Z=0); never bake SKP root/floorspace (that left counters + floor at 90°).
# v0.1.190: Oval, Kidney, large circular, and large rectangular with-shelf
# drawings are the uploaded SKPs, used as-is.
# v0.1.191: small rectangular with-shelf is the uploaded SKP, used as-is.
# v0.1.192: with-shelf files are already upright. Re-baking them at +90°
# shears the scaled mid-shelf. Those five are copied with the drawing's
# own instance transform. Shelf: No still uses the upright bake.
# v0.1.193: the floor sit was still softening every edge, which made the
# thin shelf look wavy. With-shelf copies are not softened. New drawings.

module ISOframe
  module StandDesigner
    module Counters
      module_function

      REGISTRY = {
        'oval' => {
          kind: 'oval',
          label: 'Oval Counter',
          short_label: 'Oval',
          skp_file: 'Oval_Counter.skp',
          shelf_skp: 'Oval_Counter_with_shelf.skp',
          # Oval bake LOCKED (same +90° X upright) — unchanged in v0.1.110.
          defn_name: 'ISOframe Counter Oval v109',
          instance_name: 'ISOframe Oval Counter',
          upright_rot_x_deg: 90.0
        },
        'kidney' => {
          kind: 'kidney',
          label: 'Kidney Counter',
          short_label: 'Kidney',
          skp_file: 'Kidney_Counter_w_o_shelf.skp',
          shelf_skp: 'Kidney_Counter_with_shelf.skp',
          defn_name: 'ISOframe Counter Kidney v111',
          instance_name: 'ISOframe Kidney Counter',
          upright_rot_x_deg: 90.0
        },
        'large_circular' => {
          kind: 'large_circular',
          label: 'Large Circular Table',
          short_label: 'Lg Circ',
          skp_file: 'Large_Circular_Table_w_o_shelf.skp',
          shelf_skp: 'Large_Circular_Table_with_shelf.skp',
          defn_name: 'ISOframe Counter Lg Circular v227',
          instance_name: 'ISOframe Large Circular Table',
          upright_rot_x_deg: 90.0
        },
        'large_rectangular' => {
          kind: 'large_rectangular',
          label: 'Large Rectangular Table',
          short_label: 'Lg Rect',
          skp_file: 'Large_Rectangular_Table_w_o_shelf.skp',
          shelf_skp: 'Large_Rectangular_Table_with_shelf.skp',
          defn_name: 'ISOframe Counter Lg Rectangular v111',
          instance_name: 'ISOframe Large Rectangular Table',
          upright_rot_x_deg: 90.0
        },
        'small_rectangular' => {
          kind: 'small_rectangular',
          label: 'Small Rectangular Table',
          short_label: 'Sm Rect',
          skp_file: 'Small_Rectangular_Table_w_o_shelf.skp',
          shelf_skp: 'Small_Rectangular_Table_with_shelf.skp',
          defn_name: 'ISOframe Counter Sm Rectangular v111',
          instance_name: 'ISOframe Small Rectangular Table',
          upright_rot_x_deg: 90.0
        }
      }.freeze

      # LOCKED v0.1.73 — STL Y-up → SketchUp Z-up (Oval). Same bake for the four
      # freestanding counters (v0.1.110). Do not change Oval unless Richard asks.
      # +90° about +X maps source +Y → world +Z (feet toward −Z / floor).
      OVAL_UPRIGHT_ROT_X_DEG = 90.0

      SKIP_NAME_RE = /
        \bsree\b|
        floorspace|
        isoframe\s*wave|
        wave\s*(starter|extension)|
        flexibeam|
        flood\s*light|
        led\s*flood|
        \bprice\b
      /ix

      COUNTER_NAME_RE = /
        freestanding\s*counter|
        counter\s*ellipse|
        oval\s*counter|
        ellipse\.stl|
        freestanding\s*counter\s*ellipse|
        kidney|
        circular\s*table|
        rectangular\s*table|
        large\s*circular|
        large\s*rectangular|
        small\s*rectangular|
        w_o_shelf|
        without\s*shelf
      /ix

      # Near-horizontal = countertop / base slab (do not paint).
      TOP_NORMAL_Z = 0.85
      # Wrap faces: mostly vertical around the body.
      WRAP_MAX_ABS_NZ = 0.45

      def label_for(kind)
        entry = REGISTRY[kind.to_s]
        entry ? entry[:label] : kind.to_s
      end

      def counter_instance?(ent)
        return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
        kind = Attributes.get(ent, Constants::KEY_COUNTER_KIND, '').to_s
        return true unless kind.empty?
        Attributes.get(ent, Constants::KEY_TYPE).to_s == Constants::TYPE_COUNTER
      end

      def counter_kind(ent)
        Attributes.get(ent, Constants::KEY_COUNTER_KIND, '').to_s
      end

      def selected_counter(model = Sketchup.active_model)
        return nil unless model
        model.selection.grep(Sketchup::ComponentInstance).find { |e| counter_instance?(e) }
      end

      # Same question as a Fabric counter. Yes needs the with-shelf file.
      # No keeps the locked without-shelf bake. Cancel places nothing.
      def prompt_shelf!(label)
        ans = UI.inputbox(['Shelf'], ['No'], ['Yes|No'], label)
        return nil unless ans && ans[0]
        ans[0].to_s.strip.casecmp('yes').zero?
      end

      def place_selected!(kind = 'oval')
        return unless License.require_active!
        kind = kind.to_s
        entry = REGISTRY[kind]
        raise ArgumentError, "Unknown counter: #{kind}" unless entry
        shelf = prompt_shelf!(entry[:label])
        return false if shelf.nil?
        if shelf && !shelf_file(entry)
          UI.messagebox(missing_shelf_message(entry))
          return false
        end
        Sketchup.active_model.select_tool(Tools::PlaceCounterTool.new(kind, shelf: shelf))
        true
      end

      def shelf_file(entry)
        name = entry[:shelf_skp].to_s
        return nil if name.empty?
        hit = MeshImport.find_model_file(name)
        hit if hit && File.file?(hit)
      rescue StandardError
        nil
      end

      def missing_shelf_message(entry)
        "#{entry[:label]} has no shelf file yet.\n\n" \
          "Upload this file, used as-is:\n#{entry[:shelf_skp]}\n\n" \
          "Put it in the plugin models folder. A shelf is not invented."
      end

      def definition_for!(model, kind, shelf: false)
        entry = REGISTRY[kind.to_s]
        raise ArgumentError, "Unknown counter: #{kind}" unless entry
        return place_uploaded_shelf!(model, entry) if shelf
        defn_name = entry[:defn_name]
        existing = model.definitions[defn_name]
        if existing && !existing.image? && existing.entities.size > 0
          Geometry.soften_definition_edges!(existing)
          return existing
        end

        skp_name = entry[:skp_file]
        path = MeshImport.model_path!(skp_name)

        root = model.definitions.load(path)
        raise "Failed to load #{File.basename(path)}" unless root

        src = pick_counter_source(model, root, kind: kind, skp_file: skp_name)
        raise "No counter geometry in #{File.basename(path)}" unless src

        defn = existing || model.definitions.add(defn_name)
        defn.entities.clear! if defn.entities.size > 0

        rot_x = upright_rot_x_deg_for(entry)
        local = upright_sit_transform(src, kind, rot_x_deg: rot_x)
        inst = defn.entities.add_instance(src, local)
        inst.name = entry[:instance_name] if inst.respond_to?(:name=)
        Geometry.soften_definition_edges!(defn)
        puts "[ISOframe] Counter bake kind=#{kind} skp=#{skp_name} shelf=false " \
             "src=#{src.name.inspect} upright_x=#{rot_x}° " \
             "soft_edges=true entities=#{defn.entities.size}"
        defn
      end

      # The with-shelf drawing is already standing up. Its mid-shelf is a
      # scaled piece inside the counter. A fresh +90° bake turns that scale
      # into a shear, so the shelf goes wavy. Copy the drawing's own
      # instances and their transforms. Do not rotate, scale, explode, or soften.
      def place_uploaded_shelf!(model, entry)
        defn_name = "#{entry[:defn_name]} shelf v195"
        existing = model.definitions[defn_name]
        if existing && !existing.image? && existing.entities.size > 0
          # The large circular drawing arrives with visible mesh edges.
          # Soften that placed copy. Other with-shelf counters stay as drawn.
          soften_large_circular!(existing, entry)
          return existing
        end
        root = MeshImport.load_definition!(model, entry[:shelf_skp])
        raise "Failed to load #{File.basename(path)}" unless root
        defn = existing || model.definitions.add(defn_name)
        defn.entities.clear! if defn.entities.size > 0
        copied = copy_uploaded_instances!(defn, root)
        raise "No counter geometry in #{File.basename(path)}" if copied.zero?
        soften_large_circular!(defn, entry)
        puts "[ISOframe] Counter shelf as uploaded kind=#{entry[:kind]} " \
             "skp=#{entry[:shelf_skp]} copies=#{copied}"
        defn
      end

      # Copy every instance except the floorspace, with the drawing's own
      # transform. A later translation only slides that pose onto the click.
      def copy_uploaded_instances!(defn, root)
        kept = []
        bb = Geom::BoundingBox.new
        root.entities.each do |ent|
          next unless ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
          next unless ent.respond_to?(:definition) && ent.definition && ent.respond_to?(:transformation)
          label = "#{ent.name} #{ent.definition.name}"
          next if skip_named?(label)
          kept << ent
          if ent.respond_to?(:bounds) && ent.bounds && !ent.bounds.empty?
            bb.add(ent.bounds)
          end
        end
        return 0 if kept.empty?
        dx = 0.0
        dy = 0.0
        dz = 0.0
        unless bb.empty?
          dx = -((bb.min.x + bb.max.x) * 0.5)
          dy = -((bb.min.y + bb.max.y) * 0.5)
          dz = -bb.min.z
        end
        shift = Geom::Transformation.translation(Geom::Vector3d.new(dx, dy, dz))
        kept.each do |ent|
          inst = defn.entities.add_instance(ent.definition, shift * ent.transformation)
          inst.name = ent.name if inst.respond_to?(:name=)
        end
        kept.size
      end

      # Soft, smooth, and hidden edges on the large circular counter only.
      # The drawing file is not rewritten. Other with-shelf counters stay hard
      # so the thin shelf does not look wavy.
      def soften_large_circular!(defn, entry)
        return unless entry && entry[:kind].to_s == 'large_circular'
        return unless defn && defined?(Geometry)
        Geometry.soften_definition_edges!(defn)
      rescue StandardError
        nil
      end

      def upright_rot_x_deg_for(entry)
        v = entry && entry[:upright_rot_x_deg]
        return v.to_f if v
        OVAL_UPRIGHT_ROT_X_DEG
      end

      # Rotate source upright, then translate so feet (min Z) sit on Z=0.
      # Same Oval bake (+90° about +X) for Kidney / Lg Circ / Lg Rect / Sm Rect.
      def upright_sit_transform(src, kind = 'oval', rot_x_deg: OVAL_UPRIGHT_ROT_X_DEG)
        rot_x = rot_x_deg.nil? ? OVAL_UPRIGHT_ROT_X_DEG : rot_x_deg.to_f
        origin = Geom::Point3d.new(0, 0, 0)
        x_axis = Geom::Vector3d.new(1, 0, 0)
        rot = Geom::Transformation.rotation(
          origin, x_axis, rot_x * Math::PI / 180.0
        )
        bb = src.bounds
        if bb.nil? || bb.empty?
          puts "[ISOframe] Counter upright: no bounds; rotation only"
          return rot
        end
        # Transform the eight corners to find post-rotation min Z (feet).
        corners = [
          Geom::Point3d.new(bb.min.x, bb.min.y, bb.min.z),
          Geom::Point3d.new(bb.min.x, bb.min.y, bb.max.z),
          Geom::Point3d.new(bb.min.x, bb.max.y, bb.min.z),
          Geom::Point3d.new(bb.min.x, bb.max.y, bb.max.z),
          Geom::Point3d.new(bb.max.x, bb.min.y, bb.min.z),
          Geom::Point3d.new(bb.max.x, bb.min.y, bb.max.z),
          Geom::Point3d.new(bb.max.x, bb.max.y, bb.min.z),
          Geom::Point3d.new(bb.max.x, bb.max.y, bb.max.z)
        ]
        zs = corners.map { |p| p.transform(rot).z }
        dz = -zs.min
        sit = Geom::Transformation.translation(Geom::Vector3d.new(0, 0, dz))
        puts "[ISOframe] Counter upright kind=#{kind} rotX=#{rot_x}° " \
             "sit_z_mm=#{(dz / 1.mm).round(1)}"
        sit * rot
      end

      def skip_named?(name)
        name.to_s =~ SKIP_NAME_RE
      end

      # True when a def's direct children include floorspace / Wave / Sree.
      def definition_has_scene_clutter?(defn)
        return false unless defn && defn.valid?
        defn.entities.each do |e|
          next unless e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance)
          label = e.name.to_s
          label = "#{label} #{e.definition.name}" if e.respond_to?(:definition)
          return true if skip_named?(label)
        end
        false
      rescue StandardError
        false
      end

      # Kind keywords so Oval never steals Kidney geometry (and vice versa).
      def kind_name_re(kind)
        case kind.to_s
        when 'kidney'
          /kidney/i
        when 'large_circular'
          /large\s*circular|circular\s*table|lg\s*circ|circle\s*freestanding/i
        when 'large_rectangular'
          /large\s*rectangular|lg\s*rect|large\s*rectangle/i
        when 'small_rectangular'
          /small\s*rectangular|sm\s*rect|small\s*rectangle/i
        else
          /oval|ellipse/i
        end
      end

      # Collect ComponentDefinitions reachable from the loaded SKP root only.
      def definitions_reachable_from(root)
        out = {}
        visit = lambda do |node, depth|
          return if node.nil? || depth > 12
          if node.is_a?(Sketchup::ComponentDefinition)
            return if out[node.object_id]
            out[node.object_id] = node
            ents = node.entities
          elsif node.is_a?(Sketchup::Group)
            ents = node.entities
          elsif node.is_a?(Sketchup::ComponentInstance)
            visit.call(node.definition, depth + 1)
            return
          else
            return
          end
          return unless ents
          ents.each do |e|
            if e.is_a?(Sketchup::ComponentInstance)
              visit.call(e.definition, depth + 1)
            elsif e.is_a?(Sketchup::Group)
              visit.call(e, depth + 1)
            end
          end
        end
        visit.call(root, 0)
        out.values
      rescue StandardError
        root && root.valid? ? [root] : []
      end

      # Score only defs inside the loaded SKP. Prefer names matching this kind /
      # skp filename so buttons cannot cross-wire after another counter is placed.
      # Never pick the SKP root / floorspace scene (v0.1.110 — that baked a second
      # floor at 90° with Kidney/Lg Circ/Lg Rect/Sm Rect).
      def pick_counter_source(model, root, kind: 'oval', skp_file: nil)
        kind = kind.to_s
        kind = 'oval' if kind.empty?
        kind_re = kind_name_re(kind)
        stem = File.basename(skp_file.to_s, '.*')
        stem_re = stem.empty? ? nil : Regexp.new(Regexp.escape(stem).gsub(/[\s_\-]+/, '[\\s_\\-]*'), 'i')

        pool = definitions_reachable_from(root)
        pool = [root] if pool.empty? && root && root.valid?

        scored = []
        pool.each do |d|
          next unless d && d.valid?
          next if d.respond_to?(:image?) && d.image?
          n = d.name.to_s
          next if skip_named?(n)
          # Skip defs that embed floorspace / Wave / Sree (scene roots).
          next if definition_has_scene_clutter?(d)
          # Never bake the outer SKP root — it is the scene, not the counter.
          next if root && d.object_id == root.object_id
          faces = 0
          begin
            faces = count_faces_deep(d.entities, 0)
          rescue StandardError
            faces = 0
          end
          next if faces < 8
          score = 0.0
          score += 120.0 if n =~ kind_re
          score += 100.0 if stem_re && n =~ stem_re
          score += 80.0 if n =~ COUNTER_NAME_RE
          score += 40.0 if n =~ /\.stl/i
          score += 20.0 if n =~ /counter|ellipse|oval|freestanding|kidney|circular|rectangular|table/i
          # Penalize names that clearly belong to a different counter kind.
          other_hit = %w[oval kidney large_circular large_rectangular small_rectangular].any? do |k|
            next false if k == kind
            n =~ kind_name_re(k)
          end
          score -= 150.0 if other_hit
          score += [faces, 5000].min * 0.01
          begin
            bb = d.bounds
            unless bb.nil? || bb.empty?
              dx = (bb.max.x - bb.min.x).abs / 1.mm
              dy = (bb.max.y - bb.min.y).abs / 1.mm
              dz = (bb.max.z - bb.min.z).abs / 1.mm
              score += 25.0 if dz.between?(600.0, 1600.0) && [dx, dy].min >= 400.0
              score -= 50.0 if dz > 2200.0
              score -= 40.0 if dx > 4000.0 || dy > 4000.0
            end
          rescue StandardError
            nil
          end
          scored << [score, d]
        end
        scored.sort_by! { |s, _| -s }
        if scored.empty?
          # Last resort: best direct child instance def under root (no floorspace).
          child = pick_counter_child_under_root(root, kind)
          return child if child
          puts "[ISOframe] Counter source kind=#{kind}: no mesh (refusing scene root)"
          return nil
        end
        best = scored.first[1]
        puts "[ISOframe] Counter source kind=#{kind} def=#{best.name.inspect} " \
             "score=#{scored.first[0].round(1)} pool=#{pool.size} upright=+90°X"
        best
      end

      def pick_counter_child_under_root(root, kind)
        return nil unless root && root.valid?
        kind_re = kind_name_re(kind)
        best = nil
        best_score = -1.0
        root.entities.each do |e|
          next unless e.is_a?(Sketchup::ComponentInstance)
          label = "#{e.name} #{e.definition.name}"
          next if skip_named?(label)
          next if definition_has_scene_clutter?(e.definition)
          faces = count_faces_deep(e.definition.entities, 0)
          next if faces < 8
          score = faces * 0.01
          score += 50.0 if label =~ kind_re || label =~ COUNTER_NAME_RE
          if score > best_score
            best_score = score
            best = e.definition
          end
        end
        best
      rescue StandardError
        nil
      end

      def count_faces_deep(entities, depth)
        return 0 if entities.nil? || depth > 8
        n = entities.grep(Sketchup::Face).size
        entities.each do |e|
          if e.is_a?(Sketchup::Group)
            n += count_faces_deep(e.entities, depth + 1)
          elsif e.is_a?(Sketchup::ComponentInstance)
            n += count_faces_deep(e.definition.entities, depth + 1)
          end
        end
        n
      end

      # Vertical body faces for full wraparound paint (exclude top + near-flat base).
      def select_wrap_faces(defn)
        samples = []
        gather_face_samples!(defn.entities, samples, 0, Geom::Transformation.new)
        wrap = samples.select do |s|
          f = s[:face]
          next false unless f && f.valid?
          n = f.normal
          begin
            n = n.transform(s[:tr])
            n.normalize! if n.length > 1e-9
          rescue StandardError
            next false
          end
          next false if n.z.abs >= WRAP_MAX_ABS_NZ # not vertical enough
          area = 0.0
          begin
            area = f.area.to_f
          rescue StandardError
            area = 0.0
          end
          next false if area < 1.0e-6
          true
        end
        faces = wrap.map { |s| s[:face] }.uniq
        puts "[ISOframe] Counter wrap faces=#{faces.size} (from #{samples.size} samples)"
        faces
      end

      def gather_face_samples!(entities, out, depth, tr)
        return if entities.nil? || depth > 10
        entities.each do |e|
          if e.is_a?(Sketchup::Face)
            out << { face: e, tr: tr }
          elsif e.is_a?(Sketchup::Group)
            next if e.name.to_s =~ SKIP_NAME_RE
            gather_face_samples!(e.entities, out, depth + 1, tr * e.transformation)
          elsif e.is_a?(Sketchup::ComponentInstance)
            n = "#{e.name} #{e.definition.name}"
            next if n =~ SKIP_NAME_RE
            gather_face_samples!(e.definition.entities, out, depth + 1, tr * e.transformation)
          end
        end
      end

      # Developed circumference path in definition XY for continuous UV.
      def wrap_path_and_size(faces)
        pts = []
        faces.each do |f|
          next unless f && f.valid?
          f.outer_loop.vertices.each { |v| pts << v.position }
        rescue StandardError
          nil
        end
        raise 'No counter wrap vertices' if pts.empty?

        xs = pts.map { |p| p.x.to_f }
        ys = pts.map { |p| p.y.to_f }
        zs = pts.map { |p| p.z.to_f }
        cx = (xs.min + xs.max) * 0.5
        cy = (ys.min + ys.max) * 0.5
        z0 = zs.min
        z1 = zs.max
        height_mm = [(z1 - z0).abs / 1.mm, 10.0].max

        # Sample ellipse ring from plan extents (Ramanujan approx circumference).
        rx = [(xs.max - xs.min) * 0.5, 1.0.mm].max
        ry = [(ys.max - ys.min) * 0.5, 1.0.mm].max
        h = ((rx - ry) / (rx + ry))**2
        circ = Math::PI * (rx + ry) * (1.0 + (3.0 * h) / (10.0 + Math.sqrt(4.0 - 3.0 * h)))
        width_mm = [circ / 1.mm, 10.0].max

        # Path along ellipse at mid-height for paint_front_face! U mapping.
        mid_z = (z0 + z1) * 0.5
        path = []
        steps = 36
        (0..steps).each do |i|
          ang = (i.to_f / steps) * 2.0 * Math::PI
          path << Geom::Point3d.new(cx + rx * Math.cos(ang), cy + ry * Math.sin(ang), mid_z)
        end
        [width_mm, height_mm, path]
      end
    end
  end
end
