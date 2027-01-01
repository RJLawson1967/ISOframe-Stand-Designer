# frozen_string_literal: true
# Rotate artwork 90 degrees clockwise on a highlighted graphic.
# Loaded after the UV kit so a later rebuild can put the turn back.
# The kit paint path itself is not changed.
# A highlighted face, table, counter, or wall is enough. Joined Wave and
# Lumen faces turn as one continuous wall.

module ISOframe
  module StandDesigner
    module ArtworkRotate
      module_function

      KEY_TURNS = 'artwork_quarter_turns'
      KEY_TURNS_FRONT = 'artwork_quarter_turns_front'
      KEY_TURNS_REAR = 'artwork_quarter_turns_rear'
      KEY_UV_FRONT = 'artwork_rotate_uv_front'
      KEY_UV_BACK = 'artwork_rotate_uv_back'

      KEY_REFLECT = 'artwork_reflected'
      KEY_REFLECT_FRONT = 'artwork_reflected_front'
      KEY_REFLECT_REAR = 'artwork_reflected_rear'
      KEY_SIDE_UV_FRONT = 'artwork_reflect_side_uv_front'
      KEY_SIDE_UV_REAR = 'artwork_reflect_side_uv_rear'

      def reflect_selected!(forced_side = nil)
        return false unless License.require_active!
        model = Sketchup.active_model
        targets = highlighted_graphics(model)
        if targets.empty?
          UI.messagebox('Highlight a graphic, then Reflect artwork.')
          return false
        end
        model.start_operation('Reflect artwork', true)
        begin
          turned = 0
          seen = {}
          targets.each do |inst|
            hosts = expand_joined(inst).select { |host| host && host.valid? && !seen[host.entityID] }
            hosts.each { |host| seen[host.entityID] = true }
            side = forced_side || reflect_side_choice(model, hosts)
            if side == :cancel
              model.abort_operation
              return false
            end
            turned += reflect_run!(hosts, true, side)
          end
          model.commit_operation
          if turned <= 0
            UI.messagebox('That graphic has no artwork to reflect.')
            return false
          end
          Sketchup.status_text = "Reflect artwork: mirrored #{turned} #{turned == 1 ? 'graphic' : 'graphics'}."
          true
        rescue StandardError => e
          model.abort_operation
          UI.messagebox("Reflect artwork failed:\n#{e.message}")
          false
        end
      end

      def reflect_run!(hosts, remember = true, side = nil)
        hosts = Array(hosts).select { |host| host && host.valid? }
        return 0 if hosts.empty?
        # Wave Reflect stays on the locked path: one flag, both painted sides.
        side = nil if hosts.all? { |host| wave_host?(host) }
        hosts.each { |host| Artwork.unique_artwork_tree!(host) }
        rows = run_rows(hosts)
        rows = rows.select { |row| row_graphic_side(row) == side } if side
        return 0 if rows.empty?
        painted = current_paint(rows)
        return 0 if painted.empty?
        # A second press starts from the picture already showing, so the
        # mirror flips back. The first press keeps the joined picture as one
        # image. It is rebuilt only when a read shows the full image on each module.
        showing_reflected = if side
                              hosts.all? { |host| side_reflected?(host, side) }
                            else
                              hosts.all? { |host| Attributes.get(host, KEY_REFLECT, '0').to_s == '1' }
                            end
        if remember && showing_reflected
          if side
            attach_side_samples!(painted, side) if side_paint_ready?(painted, side)
          else
            attach_host_samples!(painted) if host_paint_ready?(painted)
          end
        else
          world_reflect_rows!(hosts, painted) unless wrap_hosts?(hosts)
          joined_picture!(hosts, painted, side)
        end
        bounds = bounds_from_paint(painted)
        return 0 unless bounds
        turned = 0
        painted.each { |row| turned += 1 if reflect_painted!(row, bounds) }
        soften_wrap_edges!(painted) if wrap_hosts?(hosts)
        return 0 if turned <= 0
        if remember
          hosts.each do |host|
            if side
              flag = side_reflected?(host, side) ? '0' : '1'
              Attributes.set(host, side_reflect_key(side), flag)
            else
              flag = Attributes.get(host, KEY_REFLECT, '0').to_s == '1' ? '0' : '1'
              Attributes.set(host, KEY_REFLECT, flag)
            end
          end
        end
        if side
          save_side_paint!(hosts, painted, side)
        else
          save_host_paint!(hosts, painted)
        end
        hosts.size
      end

      def reflect_painted!(row, bounds)
        reflected = false
        if row[:front] && row[:front_samples]
          reflected = reflect_samples!(row[:face], true, row[:front_samples], bounds) || reflected
        end
        if row[:back] && row[:back_samples]
          reflected = reflect_samples!(row[:face], false, row[:back_samples], bounds) || reflected
        end
        reflected
      end

      # Mirror the picture in the vertical plane. Left and right swap.
      def reflect_samples!(face, front, samples, bounds = nil)
        return false unless face.respond_to?(:position_material)
        mat = side_material(face, front)
        return false unless textured?(mat)
        return false if samples.nil? || samples.size < 3
        face.material = mat if front && face.material != mat
        face.back_material = mat if !front && face.back_material != mat
        us = samples.map { |sample| sample[:u] }
        umin, umax = bounds ? [bounds[0], bounds[1]] : [us.min, us.max]
        return false if (umax - umin).abs < 1.0e-9
        samples.each { |sample| sample[:u] = umin + umax - sample[:u].to_f }
        corners = pin_corners(samples)
        return false unless corners
        pins = corners.flat_map do |sample|
          [sample[:point], Geom::Point3d.new(sample[:u], sample[:v], 0)]
        end
        soften = harden_edges(face)
        begin
          ok = face.position_material(mat, pins, front)
        ensure
          restore_edges(soften)
        end
        return false if ok == false
        save_samples(face, front, samples)
        true
      rescue StandardError
        false
      end

      def reapply_reflect!(inst)
        return unless inst && inst.valid?
        if wave_host?(inst)
          return unless Attributes.get(inst, KEY_REFLECT, '0').to_s == '1'
          reapply_wave_reflect!(inst)
          return
        end
        restored = false
        %i[front rear].each do |side|
          next unless side_reflected?(inst, side)
          reflect_run!([inst], false, side)
          restored = true
        end
        return if restored
        return unless Attributes.get(inst, KEY_REFLECT, '0').to_s == '1'
        reflect_run!([inst], false)
      rescue StandardError
        nil
      end

      # Flex redraws the placed slices. Put the reflected picture back across
      # the whole Wave run, using the run bounds rather than one panel.
      def reapply_wave_reflect!(inst)
        hosts = expand_joined(inst).select { |host| host && host.valid? }
        hosts = [inst] if hosts.empty?
        rows = run_rows([inst])
        return if rows.empty?
        painted = current_paint(rows)
        return if painted.empty?
        turns = Attributes.get(inst, KEY_TURNS, '0').to_i % 4
        assign_wave_samples!(painted) if turns <= 0
        bounds = wave_run_u_bounds(hosts) || bounds_from_paint(painted)
        return unless bounds
        painted.each { |row| reflect_painted!(row, bounds) }
        save_host_paint!([inst], painted)
      rescue StandardError
        nil
      end

      def wave_run_u_bounds(hosts)
        windows = Array(hosts).map { |host| slice_window(host) }.compact
        return nil if windows.empty?
        lo = windows.map(&:first).min
        hi = windows.map(&:last).max
        return nil if (hi - lo).abs < 1.0e-9
        [lo, hi]
      rescue StandardError
        nil
      end

      def rotate_selected!(forced_side = nil)
        return false unless License.require_active!
        model = Sketchup.active_model
        targets = highlighted_graphics(model)
        if targets.empty?
          UI.messagebox('Highlight a graphic, then Rotate artwork.')
          return false
        end
        title = rotate_title(forced_side)
        model.start_operation(title, true)
        begin
          turned = 0
          seen = {}
          targets.each do |inst|
            hosts = expand_joined(inst).select { |host| host && host.valid? && !seen[host.entityID] }
            hosts.each { |host| seen[host.entityID] = true }
            turned += rotate_run!(hosts, forced_side)
          end
          model.commit_operation
          if turned <= 0
            UI.messagebox('That graphic has no artwork to rotate.')
            return false
          end
          Sketchup.status_text = "#{title}: turned #{turned} #{turned == 1 ? 'graphic' : 'graphics'} 90 degrees clockwise."
          true
        rescue StandardError => e
          model.abort_operation
          UI.messagebox("#{rotate_title(forced_side)} failed:\n#{e.message}")
          false
        end
      end

      def rotate_title(side)
        return 'Rotate rear artwork' if side == :rear
        return 'Rotate front artwork' if side == :front
        'Rotate artwork'
      end

      def highlighted_graphics(model)
        return [] unless model
        found = []
        if model.respond_to?(:selection)
          model.selection.each do |ent|
            found.concat(hosts_for(ent, model))
          end
        end
        path = model.respond_to?(:active_path) ? model.active_path : nil
        if path
          path.reverse_each do |ent|
            hosts = hosts_for(ent, model)
            unless hosts.empty?
              found.concat(hosts)
              break
            end
          end
        end
        found.uniq
      rescue StandardError
        []
      end

      def hosts_for(ent, model)
        return [] unless ent && ent.valid?
        return [ent] if ent.is_a?(Sketchup::ComponentInstance) && artwork_host?(ent)
        parent = parent_host(ent, model)
        parent ? [parent] : []
      end

      def parent_host(ent, model)
        path = model.respond_to?(:active_path) ? model.active_path : nil
        if path
          path.reverse_each do |item|
            return item if item.is_a?(Sketchup::ComponentInstance) && artwork_host?(item)
          end
        end
        node = ent
        16.times do
          break unless node
          if node.is_a?(Sketchup::ComponentInstance) && artwork_host?(node)
            return node
          end
          owner = node.respond_to?(:parent) ? node.parent : nil
          if owner.is_a?(Sketchup::ComponentDefinition)
            hit = instance_holding(owner, model)
            return hit if hit
          end
          node = owner
        end
        nil
      rescue StandardError
        nil
      end

      # Prefer the instance that actually carries the artwork. A shared
      # definition can list an unpainted copy first.
      def instance_holding(defn, model)
        return nil unless defn && defn.respond_to?(:instances)
        hosts = defn.instances.select { |inst| inst && inst.valid? && artwork_host?(inst) }
        painted = hosts.find { |inst| artwork_faces_with_transform(inst).any? }
        painted || hosts.first
      rescue StandardError
        nil
      end

      # Fabric walls already match TYPE_FABRIC_WALL. Ceilings, doors inside a
      # storage room, storage rooms, returns, and fixed frames carry a picture
      # without that type, so Rotate artwork accepts those hosts too.
      def fabric_artwork_host?(ent)
        return true if defined?(Products::Fabric::StorageRoom) && Products::Fabric::StorageRoom.room?(ent)
        return true if defined?(Products::Fabric::LeftReturn) && Products::Fabric::LeftReturn.return_module?(ent)
        return true if defined?(Products::Fabric::UniversalDoor) && Products::Fabric::UniversalDoor.door?(ent)
        return true if defined?(Products::Fabric::Ceiling) && Products::Fabric::Ceiling.ceiling?(ent)
        return true if defined?(Products::Fabric::FixedFrame) && Products::Fabric::FixedFrame.fixed?(ent)
        false
      rescue StandardError
        false
      end

      def artwork_host?(ent)
        return false unless ent.is_a?(Sketchup::ComponentInstance)
        return true if defined?(Tables) && Tables.table_instance?(ent)
        return true if Artwork.counter_artwork_target?(ent)
        return true if Artwork.wave_module?(ent)
        type = Attributes.get(ent, Constants::KEY_TYPE).to_s
        return true if type == Constants::TYPE_FABRIC_WALL
        return true if fabric_artwork_host?(ent)
        return true if defined?(Products::Lumen::Geometry) && Products::Lumen::Geometry.lumen_module?(ent)
        kind = Attributes.get(ent, 'ripple_kind').to_s
        %w[panel link double case tube].include?(kind)
      rescue StandardError
        false
      end

      def ceiling_host?(ent)
        return true if defined?(Products::Fabric::Ceiling) && Products::Fabric::Ceiling.ceiling?(ent)
        return true if defined?(Products::Fabric::LumenCeiling) && Products::Fabric::LumenCeiling.ceiling?(ent)
        false
      rescue StandardError
        false
      end

      def rotate_ceiling!(ceiling, remember = true)
        painted_all = []
        turned = 0
        ceiling_paint_groups(ceiling).each do |rows|
          painted = current_paint(rows)
          next if painted.empty?
          bounds = bounds_from_paint(painted)
          next unless bounds
          painted.each { |row| turned += 1 if rotate_painted!(row, bounds) }
          painted_all.concat(painted)
        end
        return 0 if turned <= 0
        order = run_rows([ceiling]).map { |row| row[:face] }
        painted_all.sort_by! { |row| order.index(row[:face]) || order.size }
        if remember
          turns = Attributes.get(ceiling, KEY_TURNS, '0').to_i
          Attributes.set(ceiling, KEY_TURNS, ((turns + 1) % 4).to_s)
        end
        save_host_paint!([ceiling], painted_all)
        1
      end

      # Each ceiling graphic group is its own picture: the panel, the
      # upright front, and the upright rear.
      def ceiling_paint_groups(ceiling)
        buckets = {}
        artwork_faces_with_transform(ceiling).each do |face, tr|
          key = face.respond_to?(:parent) ? face.parent.object_id : face.object_id
          buckets[key] ||= []
          buckets[key] << { face: face, tr: tr, host: ceiling }
        end
        buckets.values
      end

      def expand_joined(inst)
        return [] unless inst && inst.valid?
        if Artwork.wave_module?(inst) && defined?(WallGraph)
          wall = Attributes.get(inst, Constants::KEY_WALL).to_s
          mods = wall.empty? ? [] : WallGraph.modules_on_wall(inst.model, wall)
          return mods unless mods.empty?
        end
        if defined?(Products::SheetArtwork) && Products::SheetArtwork.lumen?(inst)
          return Products::SheetArtwork.expand_lumen_run(inst.model, [inst])
        end
        kind = Attributes.get(inst, 'ripple_kind').to_s
        if kind == 'double' && defined?(Products::Ripple) &&
           Products::Ripple.respond_to?(:double_wallpaper_members)
          members = Products::Ripple.double_wallpaper_members([inst])
          return members unless members.nil? || members.empty?
        end
        if %w[panel link].include?(kind) && defined?(Products::Ripple) &&
           Products::Ripple.respond_to?(:artwork_assembly)
          members = Products::Ripple.artwork_assembly(inst)
          return members unless members.nil? || members.empty?
        end
        room = storage_reflect_host(inst)
        return [room] if room
        fabric = fabric_placement(inst)
        return fabric unless fabric.nil? || fabric.empty?
        [inst]
      rescue StandardError
        [inst]
      end

      # One click turns the whole joined run. Each face is not turned on its own.
      # The next click starts from the picture that is showing now.
      def rotate_run!(hosts, side = nil)
        hosts = Array(hosts).select { |host| host && host.valid? }
        return 0 if hosts.empty?
        hosts.each { |host| Artwork.unique_artwork_tree!(host) }
        # A ceiling panel, front, and rear are separate pictures. Turning them
        # as one run flips the upright faces. Each ceiling graphic turns on
        # its own, 90 degrees clockwise, the same as a fabric wall.
        if hosts.size == 1 && ceiling_host?(hosts.first)
          return rotate_ceiling!(hosts.first, true)
        end
        rows = run_rows(hosts)
        return 0 if rows.empty?
        painted_all = current_paint(rows)
        return 0 if painted_all.empty?
        painted = side ? painted_all.select { |row| row_graphic_side(row) == side } : painted_all
        return 0 if painted.empty?
        # One picture across the joined run. Do not turn each module on its own.
        joined_picture!(hosts, painted, side)
        bounds = bounds_from_paint(painted)
        return 0 unless bounds
        turned = 0
        painted.each { |row| turned += 1 if rotate_painted!(row, bounds) }
        return 0 if turned <= 0
        hosts.each do |host|
          if side
            turns = side_turns(host, side)
            Attributes.set(host, side_turns_key(side), ((turns + 1) % 4).to_s)
          else
            turns = Attributes.get(host, KEY_TURNS, '0').to_i
            Attributes.set(host, KEY_TURNS, ((turns + 1) % 4).to_s)
          end
        end
        save_host_paint!(hosts, painted_all)
        hosts.size
      end

      def side_turns_key(side)
        side == :rear ? KEY_TURNS_REAR : KEY_TURNS_FRONT
      end

      def side_turns(host, side)
        stored = Attributes.get(host, side_turns_key(side), nil)
        return stored.to_i % 4 unless stored.nil? || stored.to_s.empty?
        Attributes.get(host, KEY_TURNS, '0').to_i % 4
      rescue StandardError
        0
      end

      def run_rows(hosts)
        rows = []
        Array(hosts).each do |host|
          artwork_side_faces(host).each do |face, tr, side|
            rows << { face: face, tr: tr, host: host, side: side }
          end
        end
        rows
      end

      # A face inside a definition cannot walk back to its instance. The rear
      # group is named while the tree is walked down, the same way Ripple paint
      # finds the rear GraphicHint.
      def artwork_side_faces(inst, tr = nil, depth = 0, rear = false)
        return [] if inst.nil? || depth > 16
        tr ||= Geom::Transformation.new
        rear = true if container_rear?(inst)
        ents = if inst.is_a?(Sketchup::Group)
                 inst.entities
               elsif inst.respond_to?(:definition) && inst.definition
                 inst.definition.entities
               end
        return [] unless ents
        found = []
        ents.each do |ent|
          next unless ent && ent.valid?
          if ent.is_a?(Sketchup::Face)
            found << [ent, tr, rear ? :rear : :front] if artwork_face?(ent)
          elsif ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
            found.concat(artwork_side_faces(ent, tr * ent.transformation, depth + 1, rear))
          end
        end
        found
      rescue StandardError
        []
      end

      def container_rear?(ent)
        return false unless ent
        label = +''
        label << ent.name.to_s if ent.respond_to?(:name)
        if ent.respond_to?(:definition) && ent.definition
          label << ' ' << ent.definition.name.to_s
        end
        label =~ /rear/i
      rescue StandardError
        false
      end

      # Read the picture that is on the faces now. A joined run stays one
      # picture: a failed UV read is rebuilt across the run, not as a full
      # image on every face.
      def current_paint(rows, side = nil)
        painted = rows.map do |row|
          face = row[:face]
          front = textured?(side_material(face, true))
          back = textured?(side_material(face, false))
          next unless front || back
          row.merge(front: front, back: back)
        end.compact
        return [] if painted.empty?

        # A later click must start from the turn already showing. The placed
        # slice is the unturned picture, so it is not used again here.
        turned = painted.any? { |row| paint_turned?(row[:host]) }
        reflected = painted.any? { |row| Attributes.get(row[:host], KEY_REFLECT, '0').to_s == '1' }
        if (turned || reflected) && host_paint_ready?(painted)
          attach_host_samples!(painted)
          return painted
        end

        helper_ready = painted.all? do |row|
          side_ready?(row, true) && side_ready?(row, false)
        end
        # SketchUp can read a texture back as a full picture on every face.
        # That read is usable, and rotating it repeats the image on each face.
        # Use it only when the faces still share one picture.
        if helper_ready && !turned
          painted.each { |row| attach_helper_samples!(row) }
          return painted unless repeated_picture?(painted)
        end
        if helper_ready && turned && !host_paint_ready?(painted)
          painted.each { |row| attach_helper_samples!(row) }
          return painted unless repeated_picture?(painted)
        end

        stored_ready = painted.all? do |row|
          stored_ready?(row, true) && stored_ready?(row, false)
        end
        if stored_ready
          painted.each { |row| attach_stored_samples!(row) }
          return painted
        end

        assign_continuous_samples!(painted)
        painted
      end

      # The picture already on a joined run stays one image. Rotate and
      # Reflect use that picture. A rebuild happens only when the read shows
      # the full image on each module, which would split the picture.
      def joined_picture!(hosts, painted, side = nil)
        return if painted.nil? || painted.empty?
        hosts = Array(hosts).select { |host| host && host.valid? }
        if picture_already_changed?(hosts, side) && showing_paint_ready?(painted, side)
          attach_showing_paint!(painted, side)
          return
        end
        if wrap_hosts?(hosts)
          keep_wrap_picture!(painted)
          return
        end
        return if joined_picture_intact?(hosts, painted)
        assign_reflect_picture!(hosts, painted, side)
        return if joined_picture_intact?(hosts, painted)
        assign_run_span!(painted) if painted.size >= 2 && !wrap_hosts?(hosts)
      rescue StandardError
        nil
      end

      def picture_already_changed?(hosts, side = nil)
        Array(hosts).any? do |host|
          next false unless host && host.valid?
          if side
            side_turns(host, side) > 0 || side_reflected?(host, side)
          else
            paint_turned?(host) ||
              Attributes.get(host, KEY_REFLECT, '0').to_s == '1' ||
              side_reflected?(host, :front) || side_reflected?(host, :rear)
          end
        end
      rescue StandardError
        false
      end

      def showing_paint_ready?(painted, side = nil)
        return side_paint_ready?(painted, side) if side
        host_paint_ready?(painted)
      rescue StandardError
        false
      end

      def attach_showing_paint!(painted, side = nil)
        if side
          attach_side_samples!(painted, side)
        else
          attach_host_samples!(painted)
        end
      end

      def joined_picture_intact?(hosts, painted)
        return false if painted.nil? || painted.empty?
        return false unless painted.all? { |row| usable_samples?(row[:front_samples] || row[:back_samples]) }
        return false if repeated_picture?(painted)
        return true if Array(hosts).size < 2
        painted.group_by { |row| row[:host] }.each do |host, rows|
          window = slice_window(host)
          next unless window
          slice = (window[1] - window[0]).abs
          next if slice > 0.98
          rows.each do |row|
            span = sample_u_span(row[:front_samples] || row[:back_samples])
            return false if span && span > slice + 0.08 && span > 0.85
          end
        end
        true
      rescue StandardError
        false
      end

      def paint_turned?(host, side = nil)
        if side
          return true if side_turns(host, side) > 0
          return Attributes.get(host, KEY_TURNS, '0').to_i % 4 > 0
        end
        return true if Attributes.get(host, KEY_TURNS, '0').to_i % 4 > 0
        side_turns(host, :front) > 0 || side_turns(host, :rear) > 0
      rescue StandardError
        false
      end

      def side_ready?(row, front)
        return true unless row[front ? :front : :back]
        usable_samples?(helper_samples(row[:face], front))
      end

      def stored_ready?(row, front)
        return true unless row[front ? :front : :back]
        usable_samples?(load_samples(row[:face], front))
      end

      def attach_helper_samples!(row)
        row[:front_samples] = helper_samples(row[:face], true) if row[:front]
        row[:back_samples] = helper_samples(row[:face], false) if row[:back]
      end

      def attach_stored_samples!(row)
        row[:front_samples] = load_samples(row[:face], true) if row[:front]
        row[:back_samples] = load_samples(row[:face], false) if row[:back]
      end

      def repeated_picture?(painted)
        rows = painted.select { |row| row[:front_samples] || row[:back_samples] }
        return false if rows.size < 2
        spans = rows.map { |row| sample_u_span(row[:front_samples] || row[:back_samples]) }
        return false if spans.any?(&:nil?)
        run_lo = rows.map { |row| sample_u_min(row[:front_samples] || row[:back_samples]) }.min
        run_hi = rows.map { |row| sample_u_max(row[:front_samples] || row[:back_samples]) }.max
        run_span = run_hi - run_lo
        return false if run_span < 1.0e-6
        wide = spans.count { |span| span > run_span * 0.85 }
        return true if wide >= 2

        painted.group_by { |row| row[:host] }.each do |host, host_rows|
          window = slice_window(host)
          next unless window
          slice = (window[1] - window[0]).abs
          next if slice > 0.98
          host_rows.each do |row|
            samples = row[:front_samples] || row[:back_samples]
            span = sample_u_span(samples)
            return true if span && span > slice + 0.08 && span > 0.85
          end
        end
        false
      rescue StandardError
        false
      end

      def sample_u_span(samples)
        return nil if samples.nil? || samples.empty?
        us = samples.map { |sample| sample[:u].to_f }
        us.max - us.min
      end

      def sample_u_min(samples)
        samples.map { |sample| sample[:u].to_f }.min
      end

      def sample_u_max(samples)
        samples.map { |sample| sample[:u].to_f }.max
      end

      # Front and rear are separate pictures. A rear graphic group is named
      # with Rear. Everything else on the module is the front picture.
      # The open edit path is the only way up from a selected face.
      def face_graphic_side(face)
        model = face.model if face.respond_to?(:model)
        path = model.respond_to?(:active_path) ? model.active_path : nil
        Array(path).each do |ent|
          return :rear if container_rear?(ent)
        end
        :front
      rescue StandardError
        :front
      end

      def row_graphic_side(row)
        return row[:side] if row && row[:side]
        face_graphic_side(row[:face])
      end

      def side_reflect_key(side)
        side == :rear ? KEY_REFLECT_REAR : KEY_REFLECT_FRONT
      end

      def side_uv_key(side)
        side == :rear ? KEY_SIDE_UV_REAR : KEY_SIDE_UV_FRONT
      end

      def side_reflected?(host, side)
        Attributes.get(host, side_reflect_key(side), '0').to_s == '1'
      rescue StandardError
        false
      end

      def painted_sides(hosts)
        sides = []
        run_rows(hosts).each do |row|
          face = row[:face]
          next unless textured?(side_material(face, true)) || textured?(side_material(face, false))
          sides << row_graphic_side(row)
        end
        sides.uniq
      rescue StandardError
        []
      end

      def selected_graphic_side(model)
        return nil unless model && model.respond_to?(:selection)
        sides = []
        model.selection.each do |ent|
          next unless ent && ent.valid?
          if ent.is_a?(Sketchup::Face)
            sides << face_graphic_side(ent)
          elsif ent.respond_to?(:name) && ent.name.to_s =~ /rear/i
            sides << :rear
          end
        end
        path = model.respond_to?(:active_path) ? model.active_path : nil
        Array(path).each do |ent|
          next unless ent && ent.respond_to?(:name)
          sides << :rear if ent.name.to_s =~ /rear/i
        end
        sides.uniq!
        return sides.first if sides.size == 1
        nil
      rescue StandardError
        nil
      end

      # Wave keeps its locked Reflect. Other products flip one side at a time.
      # Lumen uses Reflect front artwork and Reflect rear artwork, so it never
      # asks which side.
      def reflect_side_choice(model, hosts)
        return nil if hosts.all? { |host| wave_host?(host) }
        return nil if wrap_hosts?(hosts)
        picked = selected_graphic_side(model)
        return picked if picked
        sides = painted_sides(hosts)
        return sides.first if sides.size <= 1
        return :front if hosts.all? { |host| lumen_host?(host) }
        answer = UI.inputbox(['Side'], ['Front'], ['Front|Rear'], 'Reflect artwork')
        return :cancel if answer.nil?
        answer[0].to_s.downcase.start_with?('r') ? :rear : :front
      rescue StandardError
        :front
      end

      def save_side_paint!(hosts, painted, side)
        Array(hosts).each do |host|
          rows = painted.select { |row| row[:host].equal?(host) || row[:host] == host }
          text = rows.map do |row|
            encode_samples(row[:front_samples] || row[:back_samples])
          end.join('|')
          Attributes.set(host, side_uv_key(side), text)
        end
      rescue StandardError
        nil
      end

      def side_paint_ready?(painted, side)
        painted.group_by { |row| row[:host] }.all? do |host, rows|
          parts = Attributes.get(host, side_uv_key(side), '').to_s.split('|', -1)
          rows.each_with_index.all? do |row, i|
            usable_samples?(decode_samples(row[:face], parts[i]))
          end
        end
      rescue StandardError
        false
      end

      def attach_side_samples!(painted, side)
        painted.group_by { |row| row[:host] }.each do |host, rows|
          parts = Attributes.get(host, side_uv_key(side), '').to_s.split('|', -1)
          rows.each_with_index do |row, i|
            samples = decode_samples(row[:face], parts[i])
            row[:front_samples] = samples if row[:front]
            row[:back_samples] = samples if row[:back]
          end
        end
      end

      def storage_reflect_host(inst)
        return nil unless defined?(Products::Fabric::StorageRoom)
        return inst if Products::Fabric::StorageRoom.room?(inst)
        Products::Fabric::StorageRoom.parent_of(inst)
      rescue StandardError
        nil
      end

      # Mirror the placement as one picture. A Wave run keeps the slices the
      # kit painted, so Reflect does not stamp the whole picture on each panel.
      # Ripple uses the joined run. A storage room uses the door face and the
      # return together.
      def assign_reflect_picture!(hosts, painted, side = nil)
        return if painted.nil? || painted.empty?
        if hosts.any? { |host| storage_reflect_host(host) }
          return if painted.size < 2
          assign_unfolded_span!(painted)
        elsif hosts.all? { |host| wave_host?(host) }
          return if painted.size < 2
          assign_wave_samples!(painted)
        elsif hosts.all? { |host| ripple_host?(host) }
          # Front and rear both rebuild from the joined run slices. A full
          # picture on each panel is what split the front into four images.
          assign_ripple_slices!(hosts, painted)
        elsif hosts.all? { |host| lumen_host?(host) }
          # A joined Lumen run is one picture. Rebuild the same slices the
          # paint used, including viewer-right, then mirror that one picture.
          assign_lumen_slices!(hosts, painted)
        elsif painted.size < 2
          return
        elsif hosts.size > 1 && hosts.all? { |host| slice_window(host) }
          hosts.each do |host|
            assign_host_slice!(painted.select { |row| row[:host].equal?(host) || row[:host] == host }, host)
          end
        elsif hosts.size > 1
          assign_run_span!(painted)
        end
      rescue StandardError
        nil
      end

      # Fabric Place artwork keeps one picture across the panels clicked.
      # Those panels share the sheet material written for that placement.
      def fabric_placement(inst)
        return nil unless fabric_sheet_host?(inst)
        mat = Attributes.get(inst, 'sheet_mat_name', '').to_s
        return [inst] if mat.empty?
        side = Attributes.get(inst, 'sheet_side', 'front').to_s
        found = []
        Artwork.each_model_instance(inst.model) do |other|
          next unless fabric_sheet_host?(other)
          next unless Attributes.get(other, 'sheet_mat_name', '').to_s == mat
          next unless Attributes.get(other, 'sheet_side', 'front').to_s == side
          found << other
        end
        found = [inst] if found.empty?
        found.sort_by { |host| Attributes.get(host, 'sheet_u0', '0').to_f }
      rescue StandardError
        [inst]
      end

      def fabric_sheet_host?(ent)
        return false unless ent && ent.valid?
        type = Attributes.get(ent, Constants::KEY_TYPE).to_s
        return true if type == Constants::TYPE_FABRIC_WALL
        fabric_artwork_host?(ent)
      rescue StandardError
        false
      end

      def ripple_host?(host)
        %w[panel link double].include?(Attributes.get(host, 'ripple_kind').to_s)
      rescue StandardError
        false
      end

      def lumen_host?(host)
        defined?(Products::Lumen::Geometry) && Products::Lumen::Geometry.lumen_module?(host)
      rescue StandardError
        false
      end

      # One picture across the joined Lumen run. Each module keeps the slice
      # the paint wrote. Local X is not viewer-right on a placed Lumen module,
      # so the rebuild uses the same u_at mapping as Apply artwork.
      def assign_lumen_slices!(hosts, painted)
        windows = lumen_slice_windows(hosts)
        hosts.each do |host|
          rows = painted.select { |row| row[:host].equal?(host) || row[:host] == host }
          next if rows.empty?
          window = windows[host] || slice_window(host) || [0.0, 1.0]
          assign_lumen_host_slice!(rows, host, window[0], window[1])
        end
      rescue StandardError
        nil
      end

      def lumen_slice_windows(hosts)
        windows = {}
        list = Array(hosts).select { |host| host && host.valid? }
        if list.all? { |host| slice_window(host) }
          list.each { |host| windows[host] = slice_window(host) }
          return windows
        end
        ordered = list
        if defined?(Products::SheetArtwork)
          ordered = Products::SheetArtwork.order_walls(list)
          ordered = Artwork.lumen_picture_order(ordered) if defined?(Artwork) && Artwork.respond_to?(:lumen_picture_order)
          widths = ordered.map { |host| Products::SheetArtwork.width_mm(host).to_f }
          spans = Products::SheetArtwork.u_windows(widths)
          ordered.zip(spans).each { |host, span| windows[host] = span }
        end
        windows
      rescue StandardError
        {}
      end

      def assign_lumen_host_slice!(rows, host, u0, u1)
        sheet = defined?(Products::SheetArtwork) ? Products::SheetArtwork : nil
        positive = sheet ? sheet.viewer_right_is_positive_x?(host) : true
        pts = rows.flat_map { |row| face_points(row[:face]) }
        return if pts.size < 3
        xs = pts.map { |point| point.x.to_f }
        zs = pts.map { |point| point.z.to_f }
        x0, x1 = xs.min, xs.max
        z0, z1 = zs.min, zs.max
        return if (x1 - x0).abs < 1.0e-9 || (z1 - z0).abs < 1.0e-9
        rows.each do |row|
          mapped = face_points(row[:face]).map do |point|
            across = if sheet
                       sheet.u_at(point.x.to_f, x0, x1, 0.0, 1.0, positive)
                     else
                       t = (point.x.to_f - x0) / (x1 - x0)
                       positive ? t : 1.0 - t
                     end
            {
              point: point,
              u: u0 + across * (u1 - u0),
              v: (point.z.to_f - z0) / (z1 - z0)
            }
          end
          row[:front_samples] = mapped if row[:front]
          row[:back_samples] = mapped if row[:back]
        end
      end

      # One picture across the joined Ripple run. Each module keeps the slice
      # the kit painted, measured in the model so front and rear match.
      def assign_ripple_slices!(hosts, painted)
        axis = hosts.first.transformation.xaxis
        hosts.each do |host|
          rows = painted.select { |row| row[:host].equal?(host) || row[:host] == host }
          next if rows.empty?
          window = slice_window(host) || [0.0, 1.0]
          assign_ripple_host_slice!(rows, axis, window[0], window[1])
        end
      rescue StandardError
        nil
      end

      def assign_ripple_host_slice!(rows, axis, u0, u1)
        placed = []
        rows.each do |row|
          face_points(row[:face]).each { |point| placed << world_point(row[:tr], point) }
        end
        return if placed.size < 3
        coords = placed.map { |point| point.x.to_f * axis.x + point.y.to_f * axis.y + point.z.to_f * axis.z }
        lo = coords.min
        hi = coords.max
        return if (hi - lo).abs < 1.0e-9
        zs = placed.map { |point| point.z.to_f }
        z0 = zs.min
        z1 = zs.max
        return if (z1 - z0).abs < 1.0e-9
        rows.each do |row|
          mapped = face_points(row[:face]).map do |point|
            world = world_point(row[:tr], point)
            along = world.x.to_f * axis.x + world.y.to_f * axis.y + world.z.to_f * axis.z
            {
              point: point,
              u: u0 + ((along - lo) / (hi - lo)) * (u1 - u0),
              v: (world.z.to_f - z0) / (z1 - z0)
            }
          end
          row[:front_samples] = mapped if row[:front]
          row[:back_samples] = mapped if row[:back]
        end
      end

      def slice_window(host)
        u0 = Attributes.get(host, 'artwork_u0', nil)
        u1 = Attributes.get(host, 'artwork_u1', nil)
        if u0.nil? || u1.nil? || u0.to_s.empty? || u1.to_s.empty?
          u0 = Attributes.get(host, 'sheet_u0', nil)
          u1 = Attributes.get(host, 'sheet_u1', nil)
        end
        return nil if u0.nil? || u1.nil?
        u0 = u0.to_f
        u1 = u1.to_f
        return nil if (u1 - u0).abs < 1.0e-9
        [u0, u1]
      end

      def wrap_hosts?(hosts)
        Array(hosts).any? { |host| wrap_host?(host) }
      end

      def wrap_host?(host)
        return true if defined?(Tables) && Tables.table_instance?(host)
        Artwork.counter_artwork_target?(host)
      rescue StandardError
        false
      end

      # Keep the wrap UVs already on the table or counter. A flat span
      # turns the curved picture into facets.
      def keep_wrap_picture!(painted)
        return if painted.all? { |row| usable_samples?(row[:front_samples] || row[:back_samples]) } &&
                  !repeated_picture?(painted)
        if host_paint_ready?(painted)
          attach_host_samples!(painted)
          return
        end
        painted.each { |row| attach_helper_samples!(row) }
      rescue StandardError
        nil
      end

      def world_reflect_rows!(hosts, painted)
        return if hosts.all? { |host| wave_host?(host) }
        return if hosts.any? { |host| storage_reflect_host(host) }
        painted.each do |row|
          host = row[:host]
          next unless host && host.respond_to?(:transformation)
          row[:tr] = host.transformation * (row[:tr] || Geom::Transformation.new)
        end
      rescue StandardError
        nil
      end

      def soften_wrap_edges!(painted)
        faces = painted.map { |row| row[:face] }.compact
        Artwork.soften_smooth_graphic_front_edges!(faces) if Artwork.respond_to?(:soften_smooth_graphic_front_edges!)
      rescue StandardError
        nil
      end

      def remember_wrap_paint!(inst)
        return unless inst && inst.valid? && wrap_host?(inst)
        rows = run_rows([inst])
        painted = current_paint(rows)
        return if painted.empty?
        painted.each { |row| attach_helper_samples!(row) }
        save_host_paint!([inst], painted)
        painted.each do |row|
          save_samples(row[:face], true, row[:front_samples]) if row[:front]
          save_samples(row[:face], false, row[:back_samples]) if row[:back]
        end
      rescue StandardError
        nil
      end

      def assign_unfolded_span!(painted)
        panels = painted.group_by { |row| face_owner_key(row[:face]) }.values
        ordered = order_unfolded_panels(panels)
        return if ordered.size < 2
        lengths = ordered.map { |rows| panel_length(rows) }
        total = lengths.sum
        return if total < 1.0e-6
        at = 0.0
        ordered.each_with_index do |rows, index|
          lo = at / total
          at += lengths[index]
          hi = at / total
          rows.each do |row|
            mapped = span_face(row, lo, hi)
            row[:front_samples] = mapped if row[:front]
            row[:back_samples] = mapped if row[:back]
          end
        end
      end

      def face_owner_key(face)
        owner = face.respond_to?(:parent) ? face.parent : nil
        owner ? owner.object_id : face.object_id
      end

      def order_unfolded_panels(panels)
        remaining = panels.dup
        ordered = [remaining.shift]
        until remaining.empty?
          last = panel_ends(ordered.last)
          nearest = remaining.min_by do |rows|
            ends = panel_ends(rows)
            [last[0].distance(ends[0]), last[0].distance(ends[1]), last[1].distance(ends[0]), last[1].distance(ends[1])].min
          end
          remaining.delete(nearest)
          ordered << nearest
        end
        ordered
      rescue StandardError
        panels
      end

      def panel_points(rows)
        rows.flat_map { |row| face_points(row[:face]).map { |point| world_point(row[:tr], point) } }
      end

      def panel_ends(rows)
        pts = panel_points(rows)
        zs = pts.map { |point| point.z.to_f }
        mid = (zs.min + zs.max) * 0.5
        level = pts.select { |point| (point.z.to_f - mid).abs <= (zs.max - zs.min) * 0.25 + 1.mm }
        level = pts if level.size < 2
        a, b = level.minmax_by { |point| [point.x.to_f, point.y.to_f] }
        [a, b]
      end

      def panel_length(rows)
        a, b = panel_ends(rows)
        Math.hypot(a.x - b.x, a.y - b.y).to_f
      end

      def span_face(row, lo, hi)
        points = face_points(row[:face])
        world = points.map { |point| world_point(row[:tr], point) }
        a, b = panel_ends([row])
        span = Math.hypot(a.x - b.x, a.y - b.y).to_f
        span = 1.0 if span < 1.0e-6
        zs = world.map { |point| point.z.to_f }
        z0 = zs.min
        tall = zs.max - z0
        tall = 1.0 if tall < 1.0e-6
        axis = Geom::Vector3d.new(b.x - a.x, b.y - a.y, 0)
        points.each_with_index.map do |point, index|
          placed = world[index]
          along = ((placed.x - a.x) * axis.x + (placed.y - a.y) * axis.y) / (span * span)
          along = 0.0 if along < 0.0
          along = 1.0 if along > 1.0
          { point: point, u: lo + along * (hi - lo), v: (placed.z.to_f - z0) / tall }
        end
      end

      def assign_continuous_samples!(painted)
        hosts = painted.map { |row| row[:host] }.uniq
        if hosts.all? { |host| wave_host?(host) } && assign_wave_samples!(painted)
          return
        end
        if hosts.all? { |host| lumen_host?(host) }
          assign_lumen_slices!(hosts, painted)
          return
        end
        if hosts.all? { |host| ripple_host?(host) }
          assign_ripple_slices!(hosts, painted)
          return
        end
        sliced = hosts.all? { |host| slice_window(host) }
        if sliced
          hosts.each do |host|
            assign_host_slice!(painted.select { |row| row[:host].equal?(host) }, host)
          end
        else
          assign_run_span!(painted)
        end
      end

      def wave_host?(host)
        defined?(Artwork) && Artwork.respond_to?(:wave_module?) && Artwork.wave_module?(host)
      rescue StandardError
        false
      end

      # Rebuild the Wave picture from the same strip the kit painted, so a
      # curved wall keeps its own slices instead of a full image on each face.
      def assign_wave_samples!(painted)
        return false unless defined?(Artwork) && Artwork.respond_to?(:uv_strip)
        hosts = painted.map { |row| row[:host] }.uniq
        strips = hosts.map { |host| [host, Artwork.uv_strip(host)] }
        return false if strips.any? { |_host, strip| strip.nil? || strip.empty? }
        total = strips.sum { |_host, strip| strip.sum(&:length) }
        return false if total <= 0
        sliced = hosts.all? { |host| slice_window(host) }
        at = 0.0
        strips.each do |host, strip|
          window = slice_window(host)
          lo, hi = if sliced
                     window
                   else
                     [at / total, (at + strip.sum(&:length)) / total]
                   end
          at += strip.sum(&:length)
          strip_total = strip.sum(&:length)
          offset = 0.0
          strip.each do |segment|
            u0 = lo + (hi - lo) * offset / strip_total
            offset += segment.length
            u1 = lo + (hi - lo) * offset / strip_total
            rows = painted.select { |row| row[:face].equal?(segment.face) || row[:face] == segment.face }
            rows.each { |row| attach_segment_samples!(row, segment, u0, u1) }
          end
        end
        painted.all? { |row| usable_samples?(row[:front_samples] || row[:back_samples]) }
      rescue StandardError
        false
      end

      def attach_segment_samples!(row, segment, u0, u1)
        a = segment.a
        b = segment.b
        top = segment.top_a
        dx = b.x.to_f - a.x.to_f
        dy = b.y.to_f - a.y.to_f
        len2 = dx * dx + dy * dy
        z0 = a.z.to_f
        z1 = top.z.to_f
        return if len2 < 1.0e-12 || (z1 - z0).abs < 1.0e-9
        mapped = face_points(row[:face]).map do |point|
          t = ((point.x.to_f - a.x.to_f) * dx + (point.y.to_f - a.y.to_f) * dy) / len2
          t = 0.0 if t < 0.0
          t = 1.0 if t > 1.0
          v = (point.z.to_f - z0) / (z1 - z0)
          { point: point, u: u0 + t * (u1 - u0), v: v }
        end
        row[:front_samples] = mapped if row[:front]
        row[:back_samples] = mapped if row[:back]
      end

      # slice_window is defined with the Reflect placement rules.

      def assign_host_slice!(rows, host)
        window = slice_window(host)
        return unless window
        u0, u1 = window
        points = rows.flat_map { |row| face_points(row[:face]) }
        samples_for = span_samples(points, u0, u1, 0.0, 1.0)
        rows.each do |row|
          mapped = face_points(row[:face]).map do |point|
            found = samples_for[point_key(point)]
            next unless found
            { point: point, u: found[:u], v: found[:v] }
          end.compact
          row[:front_samples] = mapped if row[:front]
          row[:back_samples] = mapped if row[:back]
        end
      end

      def assign_run_span!(rows)
        world = []
        rows.each do |row|
          face_points(row[:face]).each do |point|
            world << world_point(row[:tr], point)
          end
        end
        return if world.size < 3
        axes = face_uv_axes(world)
        return unless axes
        across, up, a0, a1, v0, v1 = axes
        rows.each do |row|
          mapped = face_points(row[:face]).map do |point|
            placed = world_point(row[:tr], point)
            { point: point, u: (across.call(placed) - a0) / (a1 - a0), v: (up.call(placed) - v0) / (v1 - v0) }
          end
          row[:front_samples] = mapped if row[:front]
          row[:back_samples] = mapped if row[:back]
        end
      end

      def span_samples(points, u0, u1, v0, v1)
        mapped = {}
        return mapped if points.nil? || points.size < 3
        axes = face_uv_axes(points)
        return mapped unless axes
        across, up, a0, a1, b0, b1 = axes
        points.each do |point|
          mapped[point_key(point)] = {
            point: point,
            u: u0 + ((across.call(point) - a0) / (a1 - a0)) * (u1 - u0),
            v: v0 + ((up.call(point) - b0) / (b1 - b0)) * (v1 - v0)
          }
        end
        mapped
      end

      def world_point(tr, point)
        return point unless tr
        return tr * point if tr.respond_to?(:*) && !tr.is_a?(Geom::Transformation)
        return tr.apply(point) if tr.respond_to?(:apply)
        tr * point
      rescue StandardError
        point
      end

      def point_key(point)
        [point.x.to_f.round(6), point.y.to_f.round(6), point.z.to_f.round(6)]
      end

      def bounds_from_paint(painted)
        us = []
        vs = []
        painted.each do |row|
          [row[:front_samples], row[:back_samples]].each do |samples|
            next unless samples
            samples.each do |sample|
              us << sample[:u].to_f
              vs << sample[:v].to_f
            end
          end
        end
        return nil if us.empty?
        bounds = [us.min, us.max, vs.min, vs.max]
        return nil if (bounds[1] - bounds[0]).abs < 1.0e-9 || (bounds[3] - bounds[2]).abs < 1.0e-9
        bounds
      end

      def rotate_painted!(row, bounds)
        rotated = false
        if row[:front] && row[:front_samples]
          rotated = rotate_samples!(row[:face], true, row[:front_samples], bounds) || rotated
        end
        if row[:back] && row[:back_samples]
          rotated = rotate_samples!(row[:face], false, row[:back_samples], bounds) || rotated
        end
        rotated
      end

      def artwork_faces_with_transform(inst, tr = nil, depth = 0)
        return [] if inst.nil? || depth > 16
        tr ||= Geom::Transformation.new
        ents = if inst.is_a?(Sketchup::Group)
                 inst.entities
               elsif inst.respond_to?(:definition) && inst.definition
                 inst.definition.entities
               end
        return [] unless ents
        found = []
        ents.each do |ent|
          next unless ent && ent.valid?
          if ent.is_a?(Sketchup::Face)
            found << [ent, tr] if artwork_face?(ent)
          elsif ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
            found.concat(artwork_faces_with_transform(ent, tr * ent.transformation, depth + 1))
          end
        end
        found
      rescue StandardError
        []
      end

      def rotate_instance!(inst)
        return false unless inst && inst.valid?
        rotate_run!([inst]).positive?
      end

      # After a rebuild, turn this graphic again. A joined wall uses the
      # whole run's UV bounds, and only this module's faces are turned, so
      # each module in the run puts its own share back once.
      def reapply_turns!(inst)
        return unless inst && inst.valid?
        hosts = expand_joined(inst).select { |host| host && host.valid? }
        hosts = [inst] if hosts.empty?
        hosts.each { |host| Artwork.unique_artwork_tree!(host) }
        if hosts.size == 1 && ceiling_host?(hosts.first)
          turns = Attributes.get(inst, KEY_TURNS, '0').to_i % 4
          return if turns <= 0
          turns.times { break if rotate_ceiling!(hosts.first, false) <= 0 }
          Attributes.set(hosts.first, KEY_TURNS, turns.to_s)
          return
        end
        front_turns = side_turns_stored?(inst, :front) ? side_turns(inst, :front) : 0
        rear_turns = side_turns_stored?(inst, :rear) ? side_turns(inst, :rear) : 0
        if front_turns > 0 || rear_turns > 0
          reapply_side_turns!(inst, hosts, :front, front_turns) if front_turns > 0
          reapply_side_turns!(inst, hosts, :rear, rear_turns) if rear_turns > 0
          return
        end
        turns = Attributes.get(inst, KEY_TURNS, '0').to_i % 4
        return if turns <= 0
        rows = run_rows(hosts)
        painted = current_paint(rows)
        return if painted.empty?
        joined_picture!(hosts, painted)
        turns.times do
          bounds = bounds_from_paint(painted)
          break unless bounds
          painted.each do |row|
            next unless row[:host].equal?(inst) || row[:host] == inst
            rotate_painted!(row, bounds)
          end
          painted = current_paint(run_rows(hosts))
          break if painted.empty?
        end
        save_host_paint!(hosts, painted) unless painted.empty?
      rescue StandardError
        nil
      end

      def side_turns_stored?(host, side)
        stored = Attributes.get(host, side_turns_key(side), nil)
        !stored.nil? && !stored.to_s.empty?
      rescue StandardError
        false
      end

      def reapply_side_turns!(inst, hosts, side, turns)
        rows = run_rows(hosts)
        painted_all = current_paint(rows)
        return if painted_all.empty?
        painted = painted_all.select { |row| row_graphic_side(row) == side }
        joined_picture!(hosts, painted, side)
        turns.times do
          painted = painted_all.select { |row| row_graphic_side(row) == side }
          bounds = bounds_from_paint(painted)
          break unless bounds
          painted.each do |row|
            next unless row[:host].equal?(inst) || row[:host] == inst
            rotate_painted!(row, bounds)
          end
          painted_all = current_paint(run_rows(hosts))
          break if painted_all.empty?
        end
        save_host_paint!(hosts, painted_all) unless painted_all.empty?
        Attributes.set(inst, side_turns_key(side), turns.to_s)
      end

      def artwork_faces(inst)
        Artwork.collect_faces_deep(inst.definition, 0).select do |face|
          face && face.valid? && artwork_face?(face)
        end
      rescue StandardError
        []
      end

      def artwork_face?(face)
        return true if Artwork.plugin_artwork_face?(face)
        textured?(side_material(face, true)) || textured?(side_material(face, false))
      rescue StandardError
        false
      end

      # Place artwork writes the picture onto the face. If the face itself is
      # blank, the picture can still be showing from the group or instance.
      def side_material(face, front)
        mat = front ? face.material : face.back_material
        return mat if textured?(mat)
        inherited = inherited_material(face)
        return inherited if textured?(inherited)
        mat
      rescue StandardError
        front ? face.material : face.back_material
      end

      def inherited_material(face)
        owner = face.respond_to?(:parent) ? face.parent : nil
        parent = owner.respond_to?(:parent) ? owner.parent : nil
        return parent.material if parent && parent.respond_to?(:material) && textured?(parent.material)
        nil
      rescue StandardError
        nil
      end

      # Clockwise as seen on the face: the picture's top edge moves to the right.
      def run_uv_bounds(faces)
        us = []
        vs = []
        faces.each do |face, _tr|
          [true, false].each do |front|
            next unless textured?(side_material(face, front))
            samples = uv_samples(face, front)
            samples.each do |sample|
              us << sample[:u]
              vs << sample[:v]
            end
          end
        end
        return nil if us.empty?
        bounds = [us.min, us.max, vs.min, vs.max]
        return nil if (bounds[1] - bounds[0]).abs < 1.0e-9 || (bounds[3] - bounds[2]).abs < 1.0e-9
        bounds
      rescue StandardError
        nil
      end

      def rotate_face_clockwise!(face, tr = nil, bounds = nil)
        rotated = false
        rotated = rotate_side!(face, true, tr, bounds) || rotated if textured?(side_material(face, true))
        rotated = rotate_side!(face, false, tr, bounds) || rotated if textured?(side_material(face, false))
        rotated
      end

      def textured?(mat)
        mat && mat.respond_to?(:texture) && mat.texture
      rescue StandardError
        false
      end

      def rotate_side!(face, front, tr = nil, bounds = nil)
        samples = uv_samples(face, front)
        stored = load_samples(face, front)
        samples = stored if !usable_samples?(helper_samples(face, front)) && usable_samples?(stored)
        rotate_samples!(face, front, samples, bounds)
      end

      def rotate_samples!(face, front, samples, bounds = nil)
        return false unless face.respond_to?(:position_material)
        mat = side_material(face, front)
        return false unless textured?(mat)
        return false if samples.nil? || samples.size < 3
        face.material = mat if front && face.material != mat
        face.back_material = mat if !front && face.back_material != mat
        us = samples.map { |sample| sample[:u] }
        vs = samples.map { |sample| sample[:v] }
        umin, umax, vmin, vmax = bounds || [us.min, us.max, vs.min, vs.max]
        return false if (umax - umin).abs < 1.0e-9 || (vmax - vmin).abs < 1.0e-9
        samples.each do |sample|
          u = sample[:u]
          v = sample[:v]
          # Clockwise: the top of the picture moves to the right.
          sample[:u] = umin + ((vmax - v) / (vmax - vmin)) * (umax - umin)
          sample[:v] = vmin + ((u - umin) / (umax - umin)) * (vmax - vmin)
        end
        corners = pin_corners(samples)
        return false unless corners
        # Same pin form the artwork kit uses, so the next click can read the turn.
        pins = corners.flat_map do |sample|
          [sample[:point], Geom::Point3d.new(sample[:u], sample[:v], 0)]
        end
        soften = harden_edges(face)
        begin
          ok = face.position_material(mat, pins, front)
        ensure
          restore_edges(soften)
        end
        return false if ok == false
        save_samples(face, front, samples)
        true
      rescue StandardError
        false
      end

      def helper_samples(face, front)
        pts = face_points(face)
        return [] if pts.size < 3
        helper = nil
        if face.respond_to?(:get_UVHelper)
          begin
            helper = face.get_UVHelper(front, !front)
          rescue StandardError
            helper = nil
          end
        end
        return [] unless helper
        pts.map do |point|
          uv = read_uv(helper, point, front)
          { point: point, u: uv[0], v: uv[1] }
        end
      rescue StandardError
        []
      end

      def usable_samples?(samples)
        return false if samples.nil? || samples.size < 3
        us = samples.map { |sample| sample[:u] }
        vs = samples.map { |sample| sample[:v] }
        return false if us.any?(&:nil?) || vs.any?(&:nil?)
        (us.max - us.min).abs >= 1.0e-9 && (vs.max - vs.min).abs >= 1.0e-9
      rescue StandardError
        false
      end

      def encode_samples(samples)
        return '' if samples.nil? || samples.empty?
        samples.map { |sample| "#{sample[:u]},#{sample[:v]}" }.join(';')
      end

      def decode_samples(face, text)
        parts = text.to_s.split(';')
        pts = face_points(face)
        return [] if text.to_s.empty? || parts.size != pts.size
        pts.each_with_index.map do |point, i|
          u, v = parts[i].split(',')
          { point: point, u: u.to_f, v: v.to_f }
        end
      end

      def save_host_paint!(hosts, painted)
        Array(hosts).each do |host|
          rows = painted.select { |row| row[:host].equal?(host) || row[:host] == host }
          front = rows.map { |row| encode_samples(row[:front_samples]) }.join('|')
          back = rows.map { |row| encode_samples(row[:back_samples]) }.join('|')
          Attributes.set(host, KEY_UV_FRONT, front)
          Attributes.set(host, KEY_UV_BACK, back)
        end
      rescue StandardError
        nil
      end

      def host_paint_ready?(painted)
        painted.group_by { |row| row[:host] }.all? do |host, rows|
          front = Attributes.get(host, KEY_UV_FRONT, '').to_s.split('|', -1)
          back = Attributes.get(host, KEY_UV_BACK, '').to_s.split('|', -1)
          rows.each_with_index.all? do |row, i|
            front_ok = !row[:front] || usable_samples?(decode_samples(row[:face], front[i]))
            back_ok = !row[:back] || usable_samples?(decode_samples(row[:face], back[i]))
            front_ok && back_ok
          end
        end
      rescue StandardError
        false
      end

      def attach_host_samples!(painted)
        painted.group_by { |row| row[:host] }.each do |host, rows|
          front = Attributes.get(host, KEY_UV_FRONT, '').to_s.split('|', -1)
          back = Attributes.get(host, KEY_UV_BACK, '').to_s.split('|', -1)
          rows.each_with_index do |row, i|
            row[:front_samples] = decode_samples(row[:face], front[i]) if row[:front]
            row[:back_samples] = decode_samples(row[:face], back[i]) if row[:back]
          end
        end
      end

      def save_samples(face, front, samples)
        return unless face && samples
        text = samples.map { |sample| "#{sample[:u]},#{sample[:v]}" }.join(';')
        Attributes.set(face, front ? KEY_UV_FRONT : KEY_UV_BACK, text)
      rescue StandardError
        nil
      end

      def load_samples(face, front)
        text = Attributes.get(face, front ? KEY_UV_FRONT : KEY_UV_BACK, '').to_s
        return [] if text.empty?
        pts = face_points(face)
        parts = text.split(';')
        return [] unless parts.size == pts.size
        pts.each_with_index.map do |point, i|
          u, v = parts[i].split(',')
          { point: point, u: u.to_f, v: v.to_f }
        end
      rescue StandardError
        []
      end

      def uv_samples(face, front)
        pts = face_points(face)
        return [] if pts.size < 3
        helper = nil
        if face.respond_to?(:get_UVHelper)
          begin
            helper = face.get_UVHelper(front, !front)
          rescue StandardError
            helper = nil
          end
        end
        samples = pts.map do |point|
          uv = read_uv(helper, point, front)
          { point: point, u: uv[0], v: uv[1] }
        end
        us = samples.map { |sample| sample[:u] }
        vs = samples.map { |sample| sample[:v] }
        if us.any?(&:nil?) || vs.any?(&:nil?) || us.size < 3 ||
           (us.max - us.min).abs < 1.0e-9 || (vs.max - vs.min).abs < 1.0e-9
          samples = geometric_uv_samples(pts, face)
        end
        samples
      rescue StandardError
        geometric_uv_samples(face_points(face), face)
      end

      def read_uv(helper, point, front)
        return [nil, nil] unless helper
        uvq = front ? helper.get_front_UVQ(point) : helper.get_back_UVQ(point)
        q = uvq.q.to_f
        # The kit pins with q = 0. Those u and v values are already the picture position.
        return [uvq.u.to_f, uvq.v.to_f] if q.abs < 1.0e-12
        [uvq.u.to_f / q, uvq.v.to_f / q]
      rescue StandardError
        [nil, nil]
      end

      # When the placed UVs cannot be read, turn the picture from the face
      # itself: U across the face, V up it. Place artwork maps that way.
      # A ceiling face lies flat, so V follows the other plan axis.
      def geometric_uv_samples(pts, face = nil)
        return [] if pts.nil? || pts.size < 3
        axes = face_uv_axes(pts, face)
        return [] unless axes
        across, up, a0, a1, v0, v1 = axes
        pts.map do |point|
          { point: point, u: (across.call(point) - a0) / (a1 - a0), v: (up.call(point) - v0) / (v1 - v0) }
        end
      end

      # Vertical faces keep U across the plan and V up Z. A face whose Z span
      # is the thin one uses the two plan axes, so a ceiling can still turn.
      # The face normal decides when it is known: an upright ceiling face
      # stays vertical even when its local Z span is the thin one.
      def face_uv_axes(pts, face = nil)
        return nil if pts.nil? || pts.size < 3
        xs = pts.map { |p| p.x.to_f }
        ys = pts.map { |p| p.y.to_f }
        zs = pts.map { |p| p.z.to_f }
        xspan = xs.max - xs.min
        yspan = ys.max - ys.min
        zspan = zs.max - zs.min
        flat = if face && face.respond_to?(:normal) && face.normal
                 face.normal.z.to_f.abs > 0.55
               else
                 zspan < xspan && zspan < yspan
               end
        if flat
          if xspan >= yspan
            across = ->(p) { p.x.to_f }
            up = ->(p) { p.y.to_f }
            a0, a1, v0, v1 = xs.min, xs.max, ys.min, ys.max
          else
            across = ->(p) { p.y.to_f }
            up = ->(p) { p.x.to_f }
            a0, a1, v0, v1 = ys.min, ys.max, xs.min, xs.max
          end
        else
          if xspan >= yspan
            across = ->(p) { p.x.to_f }
            a0, a1 = xs.min, xs.max
          else
            across = ->(p) { p.y.to_f }
            a0, a1 = ys.min, ys.max
          end
          up = ->(p) { p.z.to_f }
          v0, v1 = zs.min, zs.max
        end
        return nil if (a1 - a0).abs < 1.0e-9 || (v1 - v0).abs < 1.0e-9
        [across, up, a0, a1, v0, v1]
      end

      def pin_corners(samples)
        bl = samples.min_by { |sample| sample[:u].to_f + sample[:v].to_f }
        br = samples.max_by { |sample| sample[:u].to_f - sample[:v].to_f }
        tl = samples.max_by { |sample| sample[:v].to_f - sample[:u].to_f }
        picked = [bl, br, tl].uniq { |sample| sample[:point] }
        return nil if picked.size < 3
        [bl, br, tl]
      end

      def face_points(face)
        if face.respond_to?(:outer_loop) && face.outer_loop
          pts = face.outer_loop.vertices.map(&:position)
          return pts if pts.size >= 3
        end
        return face.vertices.map(&:position) if face.respond_to?(:vertices)
        []
      end

      def harden_edges(face)
        return [] unless face.respond_to?(:edges)
        face.edges.map do |edge|
          next unless edge && edge.valid?
          state = [edge, edge.soft?, edge.smooth?]
          edge.soft = false
          edge.smooth = false
          state
        end.compact
      rescue StandardError
        []
      end

      def restore_edges(states)
        Array(states).each do |edge, soft, smooth|
          next unless edge && edge.valid?
          edge.soft = soft
          edge.smooth = smooth
        rescue StandardError
          nil
        end
      end
    end

    module ArtworkRotateReapply
      def reapply_after_rebuild!(inst)
        result = super
        ArtworkRotate.reapply_turns!(inst)
        ArtworkRotate.reapply_reflect!(inst)
        result
      end

      def reapply_table_instance!(table_inst)
        result = super
        ArtworkRotate.remember_wrap_paint!(table_inst)
        ArtworkRotate.reapply_turns!(table_inst)
        result
      end

      def map_table_instance!(table_inst, image_path)
        result = super
        ArtworkRotate.remember_wrap_paint!(table_inst)
        result
      end

      def map_counter_instance!(counter_inst, image_path)
        result = super
        ArtworkRotate.remember_wrap_paint!(counter_inst)
        result
      end

      def reapply_wall!(model, wall_id)
        result = super
        if defined?(WallGraph)
          WallGraph.modules_on_wall(model, wall_id).each { |inst| ArtworkRotate.reapply_turns!(inst) }
        end
        result
      end
    end

    Artwork.singleton_class.prepend(ArtworkRotateReapply) unless Artwork.singleton_class < ArtworkRotateReapply
  end
end
