# frozen_string_literal: true
# Fabric Frame Size dialog (v0.1.105) — select Fabric wall → set height + width.
# Starter packs viewer-LEFT; widen grows graphic-front RIGHT.
# After height change, linked join posts/quadrants resize to min of the two walls.
# Rebuild uses current BRACE_Z_MM; restores rear graphic if flagged.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module FrameSize
          module_function

          C = Products::Fabric::Constants

          HEIGHT_CHOICES = [
            ['midi', 'Midi 2270'],
            ['maxi', 'Maxi 2470'],
            ['super_maxi', 'Super-Maxi 3000'],
            ['ultra_maxi', 'Ultra-Maxi 3470']
          ].freeze

          def prompt_selected!
            return false unless License.require_active!
            model = Sketchup.active_model
            rooms = defined?(StorageRoom) ? StorageRoom.rooms_in_selection(model) : []
            walls = fabric_walls_in_selection(model)
            walls = walls.reject { |w| defined?(StorageRoom) && StorageRoom.room?(w) }
            walls = walls.reject { |w| defined?(LeftReturn) && LeftReturn.left_return?(w) }
            # Fabric walls and a storage room together change height once.
            # Width, window, and other size questions stay off that prompt.
            if rooms.any? && (walls.any? || rooms.size > 1)
              return prompt_group_height!(walls, rooms)
            end
            if rooms.size == 1
              return StorageRoom.prompt_selected!(rooms.first)
            end
            if rooms.size > 1
              UI.messagebox('Select one storage room, then Height / Width.')
              return false
            end
            returns = defined?(LeftReturn) ? LeftReturn.returns_in_selection(model) : []
            if returns.size == 1
              return LeftReturn.prompt_selected!(returns.first)
            end
            if returns.size > 1
              UI.messagebox('Select one return module, then Height / Width.')
              return false
            end
            if walls.empty?
              UI.messagebox(
                'Select a Fabric wall, a fixed frame module, or a universal door module, then Frame Size.'
              )
              return false
            end
            # Several walls, or any fixed frame: change height only.
            # Each piece keeps the width it already has.
            if walls.size == 1 && defined?(UniversalDoor) && UniversalDoor.door?(walls.first)
              return prompt_door!(walls.first)
            end
            locked_width = walls.any? do |w|
              (defined?(FixedFrame) && FixedFrame.fixed?(w)) ||
                (defined?(UniversalDoor) && UniversalDoor.door?(w))
            end
            if walls.size > 1 || locked_width
              return prompt_height_for!(walls)
            end
            prompt_wall!(walls.first, count: 1)
          end

          # One door. Height stays a dropdown. Window is added or left here,
          # after the door is already placed. Cancel keeps the door as it is.
          def prompt_door!(wall)
            return false unless wall && wall.valid?
            return false unless defined?(UniversalDoor) && UniversalDoor.door?(wall)
            cur_label = label_for_height(Fabric::Geometry.wall_height_key(wall))
            labels = HEIGHT_CHOICES.map { |_, lab| lab }
            window_now = UniversalDoor.porthole?(wall) ? 'Window' : 'No window'
            input = UI.inputbox(
              ['Height', 'Window'],
              [cur_label, window_now],
              [labels.join('|'), 'No window|Window'],
              'Universal door'
            )
            return false unless input
            height_key = height_key_from_label(input[0])
            unless height_key
              UI.messagebox("Unknown height: #{input[0]}")
              return false
            end
            window = input[1].to_s.strip.casecmp('Window').zero?
            apply_door!(wall, height_key, window)
          end

          def apply_door!(wall, height_key, porthole)
            return false unless wall && wall.valid?
            return false unless defined?(UniversalDoor) && UniversalDoor.door?(wall)
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            model = wall.model
            model.start_operation('Universal door', true)
            begin
              Attributes.set(wall, UniversalDoor::KEY_PORTHOLE, porthole ? '1' : '0')
              apply_height!(wall, height)
              model.selection.clear
              model.selection.add(wall) if wall.valid?
              hole = porthole ? 'window' : 'no window'
              Sketchup.status_text =
                "Universal door → #{label_for_height(height)}, #{hole}."
              model.commit_operation
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Universal door failed:\n#{e.message}")
              false
            end
          end

          def prompt_group_height!(walls, rooms)
            walls = Array(walls).select { |w| w && w.valid? }
            rooms = Array(rooms).select { |r| r && r.valid? }
            return false if walls.empty? && rooms.empty?
            sample = walls.first || rooms.first
            cur = if walls.first
                    Fabric::Geometry.wall_height_key(walls.first)
                  else
                    Attributes.get(rooms.first, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, C::DEFAULT_HEIGHT)
                  end
            cur_label = label_for_height(cur)
            labels = HEIGHT_CHOICES.map { |_, lab| lab }
            input = UI.inputbox(
              ['Height'],
              [cur_label],
              [labels.join('|')],
              'Height'
            )
            return false unless input
            height_key = height_key_from_label(input[0])
            unless height_key
              UI.messagebox("Unknown height: #{input[0]}")
              return false
            end
            apply_group_height!(walls, rooms, height_key)
          end

          def apply_group_height!(walls, rooms, height_key)
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            walls = Array(walls).select { |w| w && w.valid? }
            rooms = Array(rooms).select { |r| r && r.valid? }
            walls = expand_fabric_external_walls(walls) unless walls.empty?
            model = (walls.first || rooms.first).model
            model.start_operation('Fabric Height', true)
            begin
              walls.each { |wall| apply_height!(wall, height) }
              rooms.each { |room| StorageRoom.apply_height_only!(room, height) }
              model.selection.clear
              (walls + rooms).each { |ent| model.selection.add(ent) if ent.valid? }
              Sketchup.status_text = "Height → #{label_for_height(height)}."
              model.commit_operation
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Height change failed:\n#{e.message}")
              false
            end
          end

          # Height only. Every highlighted fabric wall and fixed frame takes it.
          def prompt_height_for!(walls)
            walls = Array(walls).select { |w| w && w.valid? }
            return false if walls.empty?
            cur_label = label_for_height(Fabric::Geometry.wall_height_key(walls.first))
            labels = HEIGHT_CHOICES.map { |_, lab| lab }
            title = walls.size <= 1 ? 'Fixed frame height' : "Height (#{walls.size} selected)"
            input = UI.inputbox(
              ['Height'],
              [cur_label],
              [labels.join('|')],
              title
            )
            return false unless input
            height_key = height_key_from_label(input[0])
            unless height_key
              UI.messagebox("Unknown height: #{input[0]}")
              return false
            end
            apply_height_to_all!(walls, height_key)
          end

          # One wall, already chosen. Cancel leaves the size it has.
          def prompt_wall!(wall, count: 1)
            return false unless License.require_active!
            return false unless wall && wall.valid?
            if defined?(FixedFrame) && FixedFrame.fixed?(wall)
              return prompt_height_for!([wall])
            end
            if defined?(UniversalDoor) && UniversalDoor.door?(wall)
              return prompt_door!(wall)
            end
            cur_h = Fabric::Geometry.wall_height_key(wall)
            cur_w = Fabric::Geometry.wall_local_width_mm(wall).to_i
            cur_label = label_for_height(cur_h)
            labels = HEIGHT_CHOICES.map { |_, lab| lab }
            title = count.to_i <= 1 ? 'Fabric Frame Size' : "Fabric Frame Size (#{count} walls — first used)"
            input = UI.inputbox(
              ['Height', 'Width (mm)'],
              [cur_label, cur_w],
              [labels.join('|'), ''],
              title
            )
            return false unless input

            height_key = height_key_from_label(input[0])
            unless height_key
              UI.messagebox("Unknown height: #{input[0]}")
              return false
            end
            typed = input[1].to_f
            width = Fabric::Geometry.snap_width_mm(typed)
            if (typed - width).abs >= 0.5
              pack = Fabric::Geometry.decompose_width_mm(width).map { |piece| piece.to_i }.join(' + ')
              UI.messagebox("Width #{typed.round} mm is nearest #{width.round} mm: #{pack} mm.")
            end
            apply!(wall, height_key, width)
          end

          def apply!(wall, height_key, width_mm)
            return false unless wall && wall.valid?
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            if defined?(LumenCeiling) && LumenCeiling.respond_to?(:allow_wall_height?)
              expand_fabric_external_walls([wall]).each do |ent|
                return false unless LumenCeiling.allow_wall_height?(ent, height)
              end
            end
            width = Fabric::Geometry.snap_width_mm(width_mm)
            model = wall.model
            old_width = Fabric::Geometry.wall_local_width_mm(wall)
            old_tips = {
              left: Fabric::Geometry.viewer_left_tip_world(wall),
              right: Fabric::Geometry.viewer_right_tip_world(wall)
            }
            storage_snaps = if defined?(StorageRoom)
                              StorageRoom.snapshot_wall_joins(wall)
                            else
                              []
                            end

            model.start_operation('Fabric Frame Size', true)
            begin
              wall.make_unique if wall.respond_to?(:make_unique)
              Fabric::Geometry.rebuild!(wall.definition, width, height)
              # Rename so a resized body is never still called "… w900".
              Fabric::Geometry.ensure_definition_name!(wall.definition, width, height)
              Attributes.set(wall, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, height)
              Attributes.set(
                wall,
                ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM,
                width.to_f
              )
              Attributes.set(
                wall,
                ::ISOframe::StandDesigner::Constants::KEY_RANGE,
                ::ISOframe::StandDesigner::Constants::RANGE_FABRIC
              )
              Attributes.set(
                wall,
                ::ISOframe::StandDesigner::Constants::KEY_TYPE,
                ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL
              )
              # Extensions add to the RIGHT (front view); starter stays left-anchored.
              Fabric::Geometry.shift_for_widen_right!(wall, old_width, width)
              moved_walls = Fabric::Geometry.follow_connected_walls!(wall, old_tips)
              if defined?(StorageRoom)
                StorageRoom.follow_wall_resize!(wall, storage_snaps)
              end
              Array(moved_walls).each do |moved|
                next unless moved && moved.valid?
                Fabric::Geometry.sync_joins_for_wall_height!(moved)
                if defined?(ScreenHolders) && ScreenHolders.respond_to?(:sync_wall!)
                  ScreenHolders.sync_wall!(moved)
                end
                if defined?(Ceiling) && Ceiling.respond_to?(:sync_wall!)
                  Ceiling.sync_wall!(moved)
                end
                if defined?(LumenCeiling) && LumenCeiling.respond_to?(:sync_wall!)
                  LumenCeiling.sync_wall!(moved)
                end
              end
              Fabric::Geometry.reapply_fabric_external_graphics!(wall)
              # Rebuild clears entities — restore optional rear sheet if flagged.
              if Fabric::Geometry.rear_graphic_enabled?(wall)
                Fabric::Geometry.ensure_rear_graphic_on_definition!(
                  wall.definition, width, height
                )
              end
              Constraints.mark_floor_slide!(wall)
              Constraints.snap_floor_sitting_to_floor!(wall)
              # Live connector height: square/quadrant → min tip of the two walls.
              Fabric::Geometry.sync_joins_for_wall_height!(wall)
              sync_fabric_external_height!(wall, height)
              # Wall posts rebuild with the new height. Single and double
              # screen-mount posts follow that height. The screen stays drawn.
              if defined?(ScreenHolders) && ScreenHolders.respond_to?(:sync_wall!)
                ScreenHolders.sync_wall!(wall)
              end
              if defined?(Floodlight) && Floodlight.respond_to?(:sync_wall!)
                Floodlight.sync_wall!(wall)
              end
              if defined?(Ceiling) && Ceiling.respond_to?(:sync_wall!)
                Ceiling.sync_wall!(wall)
              end
              if defined?(LumenCeiling) && LumenCeiling.respond_to?(:sync_wall!)
                LumenCeiling.sync_wall!(wall)
              end
              model.selection.clear
              model.selection.add(wall)
              segs = Fabric::Geometry.decompose_width_mm(width)
              Sketchup.status_text =
                "Fabric Frame Size → #{label_for_height(height)} × #{width.to_i} mm " \
                "[#{segs.map(&:to_i).join('+')}] (grows right)"
              model.commit_operation
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Fabric Frame Size failed:\n#{e.message}")
              false
            end
          end

          # Change height and keep each piece's current width.
          # A fixed frame is rebuilt at that same width. It is not expanded.
          def apply_height_to_all!(walls, height_key)
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            walls = Array(walls).select { |w| w && w.valid? }
            return false if walls.empty?
            walls = expand_fabric_external_walls(walls)
            if defined?(LumenCeiling) && LumenCeiling.respond_to?(:allow_wall_height?)
              walls.each do |wall|
                return false unless LumenCeiling.allow_wall_height?(wall, height)
              end
            end
            model = walls.first.model
            model.start_operation('Fabric Height', true)
            begin
              walls.each { |wall| apply_height!(wall, height) }
              model.selection.clear
              walls.each { |wall| model.selection.add(wall) if wall.valid? }
              Sketchup.status_text =
                "Height → #{label_for_height(height)} on #{walls.size} " \
                "#{walls.size == 1 ? 'frame' : 'frames'}. Widths stay as placed."
              model.commit_operation
              true
            rescue StandardError => e
              model.abort_operation
              UI.messagebox("Height change failed:\n#{e.message}")
              false
            end
          end

          # A Fabric External chain takes the height of the wall that was changed.
          # Other join types keep the heights they already have.
          def expand_fabric_external_walls(walls)
            seen = {}
            out = []
            Array(walls).each do |wall|
              next unless wall && wall.valid?
              group = Fabric::Geometry.fabric_external_connected_walls(wall)
              group = [wall] if group.empty?
              group.each do |ent|
                next if seen[ent.entityID]
                seen[ent.entityID] = true
                out << ent
              end
            end
            out
          end

          def sync_fabric_external_height!(wall, height)
            return 0 unless wall && wall.valid?
            height = height.to_s
            n = 0
            Fabric::Geometry.fabric_external_connected_walls(wall).each do |other|
              next unless other && other.valid?
              next if other.entityID == wall.entityID
              next if Fabric::Geometry.wall_height_key(other) == height
              apply_height!(other, height)
              n += 1
            end
            n
          end

          def apply_height!(wall, height_key)
            return false unless wall && wall.valid?
            height = height_key.to_s
            height = C::DEFAULT_HEIGHT unless C::HEIGHTS_MM.key?(height)
            if defined?(LumenCeiling) && LumenCeiling.respond_to?(:allow_wall_height?)
              return false unless LumenCeiling.allow_wall_height?(wall, height)
            end
            width = Fabric::Geometry.wall_local_width_mm(wall)
            fixed = defined?(FixedFrame) && FixedFrame.fixed?(wall)
            door = defined?(UniversalDoor) && UniversalDoor.door?(wall)
            wall.make_unique if wall.respond_to?(:make_unique)
            if door
              UniversalDoor.rebuild_instance!(wall, height)
            elsif fixed
              Fabric::Geometry.rebuild_fixed!(wall.definition, width, height)
            else
              width = Fabric::Geometry.snap_width_mm(width)
              Fabric::Geometry.rebuild!(wall.definition, width, height)
              Fabric::Geometry.ensure_definition_name!(wall.definition, width, height)
            end
            Attributes.set(wall, ::ISOframe::StandDesigner::Constants::KEY_HEIGHT, height)
            Attributes.set(
              wall,
              ::ISOframe::StandDesigner::Constants::KEY_FABRIC_WIDTH_MM,
              width.to_f
            )
            Fabric::Geometry.reapply_fabric_external_graphics!(wall) unless fixed || door
            if Fabric::Geometry.rear_graphic_enabled?(wall)
              Fabric::Geometry.ensure_rear_graphic_on_definition!(
                wall.definition, width, height
              )
            end
            Constraints.mark_floor_slide!(wall)
            Constraints.snap_floor_sitting_to_floor!(wall)
            Fabric::Geometry.sync_joins_for_wall_height!(wall)
            if defined?(ScreenHolders) && ScreenHolders.respond_to?(:sync_wall!)
              ScreenHolders.sync_wall!(wall)
            end
            if defined?(Floodlight) && Floodlight.respond_to?(:sync_wall!)
              Floodlight.sync_wall!(wall)
            end
            if defined?(Ceiling) && Ceiling.respond_to?(:sync_wall!)
              Ceiling.sync_wall!(wall)
            end
            if defined?(LumenCeiling) && LumenCeiling.respond_to?(:sync_wall!)
              LumenCeiling.sync_wall!(wall)
            end
            true
          end

          def label_for_height(key)
            k = key.to_s
            pair = HEIGHT_CHOICES.find { |hk, _| hk == k }
            return pair[1] if pair
            mm = C::HEIGHTS_MM[k]
            mm ? "#{k} #{mm.to_i}" : C::DEFAULT_HEIGHT
          end

          def height_key_from_label(raw)
            s = raw.to_s.strip
            pair = HEIGHT_CHOICES.find { |_, lab| lab.casecmp(s).zero? }
            return pair[0] if pair
            # Accept bare key or leading token ("Midi", "super_maxi", …).
            down = s.downcase.tr(' ', '_')
            return down if C::HEIGHTS_MM.key?(down)
            token = down.split(/[^a-z_]+/).first.to_s
            map = {
              'midi' => 'midi',
              'maxi' => 'maxi',
              'super' => 'super_maxi',
              'super_maxi' => 'super_maxi',
              'ultra' => 'ultra_maxi',
              'ultra_maxi' => 'ultra_maxi'
            }
            key = map[token]
            return key if key && C::HEIGHTS_MM.key?(key)
            nil
          end

          # Side feet, mid feet, and screen holders can sit on a fabric wall
          # or on a return module. Frame Size still keeps returns on their own path.
          def accessory_hosts_in_selection(model = Sketchup.active_model)
            walls = fabric_walls_in_selection(model)
            return walls unless walls.empty?
            return [] unless defined?(LeftReturn)
            LeftReturn.returns_in_selection(model)
          end

          def fabric_walls_in_selection(model = Sketchup.active_model)
            out = []
            return out unless model
            model.selection.each { |ent| collect_fabric!(ent, out) }
            out.uniq
          end

          def collect_fabric!(ent, out, depth = 0)
            return if ent.nil? || depth > 12
            if ent.is_a?(Sketchup::ComponentInstance)
              if defined?(StorageRoom) && StorageRoom.room?(ent)
                out << ent
                return
              end
              return if defined?(StorageRoom) && StorageRoom.parent_of(ent)
              return if defined?(LeftReturn) && LeftReturn.left_return?(ent)
              out << ent if fabric_wall?(ent)
              ent.definition.entities.each do |child|
                next unless child.is_a?(Sketchup::ComponentInstance) || child.is_a?(Sketchup::Group)
                collect_fabric!(child, out, depth + 1)
              end
            elsif ent.is_a?(Sketchup::Group)
              ent.entities.each do |child|
                next unless child.is_a?(Sketchup::ComponentInstance) || child.is_a?(Sketchup::Group)
                collect_fabric!(child, out, depth + 1)
              end
            end
          end

          def fabric_wall?(ent)
            return false unless ent && ent.valid? && ent.is_a?(Sketchup::ComponentInstance)
            type = Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s
            return true if type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL
            Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_RANGE).to_s ==
              ::ISOframe::StandDesigner::Constants::RANGE_FABRIC
          end
        end
      end
    end
  end
end
