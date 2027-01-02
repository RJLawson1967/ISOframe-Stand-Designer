# frozen_string_literal: true
# Parts List — READ-ONLY model scanner.
#
# Walks the model and emits "usages": (part_code, quantity, rule). It only
# reads attributes, names, bounds and transformations. It never writes an
# attribute, never edits geometry, never starts an operation, so Wave / Fabric /
# Lumen entities are untouched (test_v01140_parts.py greps this file for any
# mutating call).
#
# Each product is counted from what is really in its definitions (named
# groups / instances), not from what the placement code would build, so e.g. a
# Wave module whose FlexiBeam was removed by a Keyboard table is counted
# without a flexilink.
#
# Usage rules (the quantity is in the rule's unit):
#   each       a count
#   per_metre  metres of aluminium; length_mm is the cut length of one piece
#   per_m2     square metres of graphic; side is 'front' or 'rear'
# A usage is one sellable module, attachment, or accessory. Pieces inside a
# module (posts, beams, feet, hardware, graphic faces) are not listed.
# graphic_unit is 'drops' (Wave, Ripple, ISObar), 'm2' (Lumen, Fabric), or nil
# when that item has no graphic. graphic_qty is the drop count or the area.

module ISOframe
  module StandDesigner
    module Parts
      module Scanner
        module_function

        MM_PER_INCH = 25.4
        MAX_DEPTH = 3

        Usage = Struct.new(
          :part_code, :product, :qty, :rule, :length_mm, :side, :parent, :assembly, :source,
          :graphic_qty, :graphic_unit,
          keyword_init: true
        )
        Scan = Struct.new(:usages, :items, :warnings, :started_at)

        class Collector
          attr_reader :usages, :items, :warnings, :lumen_modules

          def initialize
            @usages = []
            @items = Hash.new(0)
            @warnings = []
            @lumen_modules = []
          end

          def use(code, product, rule, qty: 1.0, length_mm: nil, side: nil, parent: nil,
                  assembly: false, source: nil, graphic_qty: nil, graphic_unit: nil)
            @usages << Usage.new(
              part_code: code, product: product, qty: qty.to_f, rule: rule,
              length_mm: length_mm, side: side, parent: parent, assembly: assembly,
              source: source, graphic_qty: graphic_qty, graphic_unit: graphic_unit
            )
          end

          def item(product, label, n = 1)
            @items[[product, label]] += n
          end

          def warning(msg)
            @warnings << msg unless @warnings.include?(msg)
          end
        end

        def scan(model)
          c = Collector.new
          @counted_ids = {}
          walk(model.entities, nil, 0, c)
          count_every_matching_component!(model, c)
          add_lumen_straight_joins(c)
          Scan.new(c.usages, c.items, c.warnings, Time.now)
        end

        # ------------------------------------------------------------------
        # Entity walk
        # ------------------------------------------------------------------
        def container?(ent)
          ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
        end

        def definition_entities(ent)
          ent.definition.entities
        end

        def attr(ent, key)
          ent.get_attribute(Keys::DICT, key)
        end

        def attr_s(ent, key)
          attr(ent, key).to_s
        end

        def flag?(ent, key)
          v = attr(ent, key)
          v.to_s == '1' || v == true
        end

        def iso_entity?(ent)
          !ent.attribute_dictionary(Keys::DICT).nil?
        end

        def walk(entities, parent_tr, depth, c)
          entities.each do |e|
            next unless container?(e) && e.valid?
            tr = e.transformation
            world = parent_tr ? parent_tr * tr : tr
            kind = matching_kind(e)
            if kind.nil?
              walk(definition_entities(e), world, depth + 1, c) if depth < MAX_DEPTH
            elsif kind != :ignore
              count_match!(kind, e, world, c)
            end
          end
        end

        def matching_kind(ent)
          kind = classify(ent)
          return kind if kind && kind != :unknown
          unmarked = classify_unmarked_join(ent)
          unmarked || kind
        rescue StandardError
          classify(ent)
        end

        def countable_kind?(kind)
          kind && kind != :ignore && kind != :unknown
        end

        def count_match!(kind, ent, world, c)
          return if already_counted?(ent)
          remember_counted!(ent)
          handle(kind, ent, world, c)
        end

        # A copied join can lose its instance attributes. The definition name
        # or the instance name still marks it as a Fabric join, so the copy
        # is counted.
        def classify_unmarked_join(ent)
          name = definition_name(ent)
          iname = ent.respond_to?(:name) ? ent.name.to_s : ''
          return :fabric_join if name.start_with?('ISOframe Fabric Join Post')
          return :fabric_join if iname == 'ISOframe Fabric Join' || iname.start_with?('ISOframe Fabric Join')
          nil
        rescue StandardError
          nil
        end

        def definition_name(ent)
          return '' unless ent.respond_to?(:definition) && ent.definition
          ent.definition.name.to_s
        rescue StandardError
          ''
        end

        def entity_count_key(ent)
          return '' unless ent
          if ent.respond_to?(:persistent_id)
            pid = ent.persistent_id.to_s
            return pid unless pid.empty? || pid == '0'
          end
          ent.respond_to?(:entityID) ? ent.entityID.to_s : ent.object_id.to_s
        rescue StandardError
          ent.object_id.to_s
        end

        def remember_counted!(ent)
          @counted_ids ||= {}
          key = entity_count_key(ent)
          @counted_ids[key] = true unless key.empty?
        end

        def already_counted?(ent)
          @counted_ids ||= {}
          key = entity_count_key(ent)
          !key.empty? && @counted_ids[key]
        end

        ASSEMBLY_KINDS = %i[
          wave_module oval_shelf isobar table counter screen
          fabric_wall fabric_storage fabric_return fabric_fixed fabric_door
          fabric_counter lumen_module ripple_panel ripple_double
        ].freeze

        # Count every matching component in the whole drawing, including a
        # copy that sits in a group or lost its attributes. Two Fabric join
        # square Midi parts show as quantity 2. Nested pieces inside a module
        # stay uncounted. A join stays counted even if it sits inside a group.
        def count_every_matching_component!(model, c)
          return unless model
          if model.respond_to?(:definitions)
            model.definitions.each do |defn|
              next unless defn
              instances = defn.respond_to?(:instances) ? defn.instances : []
              Array(instances).each do |inst|
                next unless inst && inst.valid?
                next if already_counted?(inst)
                kind = matching_kind(inst)
                next unless countable_kind?(kind)
                next if kind != :fabric_join && nested_in_counted_assembly?(inst)
                count_match!(kind, inst, inst.transformation, c)
              end
            end
          end
          walk_remaining_matches!(model.entities, 0, c) if model.respond_to?(:entities)
        rescue StandardError => e
          puts "[ISOframe] Parts List full count failed: #{e.class}: #{e.message}"
        end

        def walk_remaining_matches!(entities, depth, c)
          entities.each do |e|
            next unless container?(e) && e.valid?
            kind = matching_kind(e)
            if countable_kind?(kind)
              unless already_counted?(e)
                next if kind != :fabric_join && nested_in_counted_assembly?(e)
                count_match!(kind, e, e.transformation, c)
              end
              walk_remaining_matches!(definition_entities(e), depth + 1, c) if kind == :fabric_join
            elsif kind.nil? || kind == :unknown || kind == :ignore
              walk_remaining_matches!(definition_entities(e), depth + 1, c)
            end
          end
        rescue StandardError
          nil
        end

        def nested_in_counted_assembly?(ent)
          return false unless ent.respond_to?(:parent)
          parent = ent.parent
          owner = parent.respond_to?(:parent) ? parent.parent : nil
          return false unless owner
          return false if defined?(Sketchup::Model) && owner.is_a?(Sketchup::Model)
          return false unless owner.respond_to?(:instances)
          Array(owner.instances).any? do |host|
            host && host.valid? && ASSEMBLY_KINDS.include?(matching_kind(host))
          end
        rescue StandardError
          false
        end

        def classify(ent)
          type = attr_s(ent, Keys::KEY_TYPE)
          return :ignore if type == Keys::TYPE_FLOORSPACE
          return :ignore if flag?(ent, Keys::KEY_SCREEN_FOOT)
          return :ignore if flag?(ent, 'wave_screen_beam')
          return :fabric_storage if flag?(ent, Keys::KEY_FABRIC_STORAGE_HOST)
          return :ignore unless attr_s(ent, Keys::KEY_FABRIC_STORAGE_PARENT).empty?
          return :fabric_return if flag?(ent, Keys::KEY_FABRIC_RETURN)
          return :fabric_fixed if flag?(ent, Keys::KEY_FABRIC_FIXED)
          return :fabric_door if flag?(ent, Keys::KEY_FABRIC_DOOR)
          return :fabric_side_foot if flag?(ent, 'fabric_side_foot')
          return :fabric_mid_foot if flag?(ent, 'fabric_mid_foot')
          return :fabric_screen_holder if flag?(ent, 'fabric_screen_holder')
          return :fabric_floodlight if flag?(ent, 'fabric_floodlight')
          return :fabric_ceiling if flag?(ent, 'fabric_ceiling')
          return :lumen_ceiling if flag?(ent, 'lumen_ceiling')
          return :oval_shelf if flag?(ent, Keys::KEY_OVAL_SHELVING)
          return :isobar if attr_s(ent, Keys::KEY_RANGE) == Keys::RANGE_ISOBAR || type.start_with?('isobar')
          return :table unless attr_s(ent, Keys::KEY_TABLE_KIND).empty?
          return :screen unless attr_s(ent, Keys::KEY_SCREEN_KIND).empty?
          return :counter if !attr_s(ent, Keys::KEY_COUNTER_KIND).empty? || type == Keys::TYPE_COUNTER
          case type
          when Keys::TYPE_STARTER, Keys::TYPE_EXTENSION then :wave_module
          when Keys::TYPE_FABRIC_WALL then :fabric_wall
          when Keys::TYPE_FABRIC_JOIN then :fabric_join
          when Keys::TYPE_FABRIC_COUNTER then :fabric_counter
          when Keys::TYPE_LUMEN_MODULE then :lumen_module
          when Keys::TYPE_LUMEN_JOIN then :lumen_join
          when 'ripple_panel' then :ripple_panel
          when 'ripple_double' then :ripple_double
          when 'ripple_link' then :ripple_link
          else
            return :ripple_spot if attr_s(ent, 'ripple_acc') == 'spot'
            return :ripple_screen if attr_s(ent, 'ripple_acc') == 'screen'
            case attr_s(ent, 'ripple_kind')
            when 'case' then return :ripple_case
            when 'tube' then return :ripple_tube
            end
            return :fabric_wall if attr_s(ent, Keys::KEY_RANGE) == Keys::RANGE_FABRIC
            iso_entity?(ent) ? :unknown : nil
          end
        end

        def handle(kind, ent, world, c)
          case kind
          when :wave_module then wave_module(ent, c)
          when :oval_shelf then oval_shelf(ent, c)
          when :isobar then isobar_module(ent, c)
          when :table then wave_accessory(ent, c, Keys::KEY_TABLE_KIND, 'WAVE-TABLE', 'Table')
          when :counter then wave_accessory(ent, c, Keys::KEY_COUNTER_KIND, 'WAVE-COUNTER', 'Counter')
          when :screen then wave_accessory(ent, c, Keys::KEY_SCREEN_KIND, 'WAVE-SCREEN', 'Media screen')
          when :fabric_wall then fabric_wall(ent, c)
          when :fabric_join then fabric_join(ent, c)
          when :fabric_counter then fabric_counter(ent, c)
          when :fabric_side_foot then fabric_base(ent, c, :side)
          when :fabric_mid_foot then fabric_base(ent, c, :mid)
          when :fabric_screen_holder then fabric_screen_holder(ent, c)
          when :fabric_floodlight then fabric_floodlight(ent, c)
          when :fabric_ceiling then fabric_ceiling(ent, c)
          when :lumen_ceiling then lumen_ceiling(ent, c)
          when :fabric_storage then fabric_storage(ent, c)
          when :fabric_return then fabric_return(ent, c)
          when :fabric_fixed then fabric_fixed(ent, c)
          when :fabric_door then fabric_door(ent, c)
          when :lumen_module then lumen_module(ent, world, c)
          when :lumen_join then lumen_join(ent, c)
          when :ripple_panel then ripple_piece(ent, c, 'RIPPLE-MODULE', 'Module', :module)
          when :ripple_double then ripple_piece(ent, c, 'RIPPLE-MODULE-DOUBLE-SIDED-GRAPHIC', 'Double-sided module', :double)
          when :ripple_link then ripple_piece(ent, c, 'RIPPLE-LINK', 'Flex link', :drop)
          when :ripple_spot then ripple_piece(ent, c, 'RIPPLE-SPOTLIGHT', 'Spotlight', nil)
          when :ripple_screen then ripple_piece(ent, c, 'RIPPLE-SCREEN', 'Media screen', :none)
          when :ripple_case then ripple_piece(ent, c, 'RIPPLE-CASE-COUNTER', 'Case to Counter', :drop)
          when :ripple_tube then ripple_piece(ent, c, 'RIPPLE-TUBE-COUNTER', 'Tube to Counter', :drop)
          else
            c.warning("Unrecognised ISOframe item '#{ent.name}' (type '#{attr_s(ent, Keys::KEY_TYPE)}') was not counted.")
          end
        end

        def ripple_piece(ent, c, code, label, graphic)
          qty = nil
          unit = nil
          if graphic == :none
            qty = 0
            unit = 'drops'
          elsif graphic == :module || graphic == :drop || graphic == :double
            qty = graphic == :double ? 2 : 1
            qty += 1 if graphic == :module && named_parts(ent).any? { |p| part_name(p) == Keys::RIPPLE_REAR_GRAPHIC }
            unit = 'drops'
          end
          c.use(code, 'Ripple', 'each', assembly: true, source: ent.name.to_s, graphic_qty: qty, graphic_unit: unit)
          c.item('Ripple', label)
        end

        # ------------------------------------------------------------------
        # Measuring helpers (all read-only)
        # ------------------------------------------------------------------
        def named_parts(ent)
          definition_entities(ent).select { |p| container?(p) && p.valid? }
        end

        def part_name(part)
          part.name.to_s
        end

        def bound_mm(part, dim)
          part.bounds.public_send(dim).to_f * MM_PER_INCH
        end

        # A fabric or Lumen graphic is a thin sheet. SketchUp bounds.height is
        # the Y extent, which is the 2 mm thickness, not the wall height.
        # The face area is the two largest bound sizes.
        def face_area_m2(part)
          dims = [
            bound_mm(part, :width),
            bound_mm(part, :height),
            bound_mm(part, :depth)
          ].map(&:to_f).sort
          (dims[1] / 1000.0) * (dims[2] / 1000.0)
        end

        def code_token(text)
          text.to_s.upcase.gsub(/[^A-Z0-9]+/, '-').gsub(/\A-|-\z/, '')
        end

        def nice(text)
          text.to_s.split('_').map(&:capitalize).join(' ')
        end

        def mm_i(v)
          v.to_f.round
        end

        # ------------------------------------------------------------------
        # Wave
        # ------------------------------------------------------------------
        def wave_module(ent, c)
          type = attr_s(ent, Keys::KEY_TYPE)
          hkey = attr_s(ent, Keys::KEY_HEIGHT).downcase
          hkey = Keys::WAVE_DEFAULT_HEIGHT if hkey.empty?
          asm = "WAVE-#{code_token(type)}-#{code_token(hkey)}"
          drops = named_parts(ent).count { |p| part_name(p) == Keys::WAVE_GRAPHIC_NAME }
          c.use(asm, 'Wave', 'each', assembly: true, source: "Wave #{type} #{hkey}",
                     graphic_qty: drops, graphic_unit: 'drops')
          c.item('Wave', "#{nice(type)} #{nice(hkey)}")

          if flag?(ent, Keys::KEY_LIGHT_LEFT)
            c.use('WAVE-LIGHT-FLOOD', 'Wave', 'each', source: 'Wave light left')
            c.item('Wave', 'LED flood light')
          end
          if flag?(ent, Keys::KEY_LIGHT_RIGHT)
            c.use('WAVE-LIGHT-FLOOD', 'Wave', 'each', source: 'Wave light right')
            c.item('Wave', 'LED flood light')
          end
        end

        def oval_shelf(ent, c)
          hkey = attr_s(ent, Keys::KEY_HEIGHT).downcase
          hkey = Keys::WAVE_DEFAULT_HEIGHT if hkey.empty?
          # Shelving has no graphic. The count stays 0.
          c.use("OVAL-SHELVING-#{code_token(hkey)}", 'Wave', 'each', source: 'Oval shelving',
                graphic_qty: 0, graphic_unit: 'drops')
          c.item('Wave', "Oval shelving #{nice(hkey)}")
        end

        def isobar_module(ent, c)
          code = isobar_part_code(ent)
          c.use(code, 'ISObar', 'each', assembly: true, source: ent.name.to_s,
                graphic_qty: 1, graphic_unit: 'drops')
          c.item('ISObar', isobar_item_label(ent))
        end

        # One graphic on the module row. An untyped ISObar stays ISOBAR-MODULE.
        def isobar_part_code(ent)
          angle = attr_s(ent, 'isobar_angle')
          role = attr_s(ent, 'isobar_role')
          return 'ISOBAR-MODULE' if angle.empty? || role.empty?
          angle_tok = angle == '30' ? '30' : code_token(angle)
          "ISOBAR-#{angle_tok}-#{code_token(role)}"
        end

        def isobar_item_label(ent)
          angle = attr_s(ent, 'isobar_angle')
          role = attr_s(ent, 'isobar_role')
          return 'Module' if angle.empty? || role.empty?
          deg = angle == '30' ? '30 degree' : angle
          "#{deg} #{nice(role)}"
        end

        def wave_accessory(ent, c, key, code_prefix, label_prefix)
          kind = attr_s(ent, key)
          # A table attachment or free-standing counter has one graphic wrap.
          # That wrap is priced on this row, as one drop, not as part of the module.
          wrap = code_prefix == 'WAVE-TABLE' || code_prefix == 'WAVE-COUNTER'
          # A media screen holder has no graphic. The count stays 0.
          c.use(
            "#{code_prefix}-#{code_token(kind)}", 'Wave', 'each',
            source: "#{label_prefix} #{kind}",
            graphic_qty: wrap ? 1 : 0,
            graphic_unit: 'drops'
          )
          c.item('Wave', "#{label_prefix}: #{nice(kind)}")
          if code_prefix == 'WAVE-COUNTER' && flag?(ent, Keys::KEY_COUNTER_SHELF)
            shelf = "WAVE-COUNTER-#{code_token(kind)}-SHELF"
            c.use(shelf, 'Wave', 'each', source: "#{label_prefix} #{kind} shelf",
                  graphic_qty: 0, graphic_unit: 'drops')
            c.item('Wave', "#{label_prefix} shelf: #{nice(kind)}")
          end
        end

        # ------------------------------------------------------------------
        # Fabric
        # ------------------------------------------------------------------
        # Mirror of Fabric::Geometry.decompose_width_mm (starter + greedy
        # extensions); only used to label the wall in the item summary.
        def fabric_segments(width_mm)
          rem = (width_mm.to_f - Keys::FABRIC_STARTER_MM).round
          segs = [Keys::FABRIC_STARTER_MM.round]
          [1000, 750, 500, 250].each do |piece|
            while rem >= piece
              segs << piece
              rem -= piece
            end
          end
          segs
        end

        def fabric_wall(ent, c)
          hkey = attr_s(ent, Keys::KEY_HEIGHT).downcase
          hkey = 'midi' if hkey.empty?
          parts = named_parts(ent)
          width = nil
          front = 0.0
          rear = 0.0
          parts.each do |p|
            n = part_name(p)
            if n == Keys::FABRIC_RAIL_BOT || n == Keys::FABRIC_RAIL_TOP
              width = bound_mm(p, :width) if n == Keys::FABRIC_RAIL_BOT || width.nil?
            elsif n == Keys::FABRIC_GRAPHIC
              width ||= bound_mm(p, :width)
              front += face_area_m2(p)
            elsif n == Keys::FABRIC_GRAPHIC_REAR
              rear += face_area_m2(p)
            end
          end
          if width.nil? || width <= 0
            c.warning("Fabric wall '#{ent.name}' has no width, so it was not counted as a module.")
            return
          end
          segs = fabric_segments(width)
          share = segs.sum.to_f
          share = width if share <= 0
          ht = code_token(hkey)
          segs.each_with_index do |seg, i|
            code = i.zero? ? "FABRIC-STARTER-#{ht}" : "FABRIC-EXT-#{seg.round}-#{ht}"
            area = (front + rear) * (seg.to_f / share)
            c.use(code, 'Fabric', 'each', assembly: true, source: 'Fabric wall',
                       graphic_qty: area, graphic_unit: 'm2')
            c.item('Fabric', i.zero? ? "Starter #{nice(hkey)}" : "Extension #{seg.round} #{nice(hkey)}")
          end
        end

        def fabric_height_token(ent, default = 'midi')
          hkey = attr_s(ent, Keys::KEY_HEIGHT).downcase
          hkey = default if hkey.empty?
          code_token(hkey)
        end

        def fabric_depth_token(ent, key)
          d = attr(ent, key).to_f
          (d - 3000.0).abs < 1.0 ? '3000' : '2470'
        end

        def fabric_join(ent, c)
          kind = attr_s(ent, Keys::KEY_FABRIC_JOIN_KIND)
          kind = 'quadrant_profile' if kind.empty? && definition_name(ent).include?('SoftQuadrant')
          ht = fabric_join_height_token(ent)
          if kind == 'quadrant_profile'
            c.use("FABRIC-QUADRANT-#{ht}", 'Fabric', 'each', source: 'Fabric join quadrant')
            c.item('Fabric', "Join: quadrant profile #{nice(ht)}")
          else
            c.use("FABRIC-JOIN-SQUARE-#{ht}", 'Fabric', 'each', assembly: true, source: 'Fabric join')
            c.item('Fabric', "Join: square #{nice(ht)}")
          end
        end

        # Midi join posts are named h2265. A copy with no height attribute still
        # counts as Midi, Maxi, Super Maxi, or Ultra Maxi from that name.
        def fabric_join_height_token(ent)
          hkey = attr_s(ent, Keys::KEY_HEIGHT).downcase
          return code_token(hkey) unless hkey.empty?
          name = definition_name(ent)
          tip = name[/h(\d+)\z/, 1].to_i
          {
            2265 => 'MIDI',
            2465 => 'MAXI',
            2995 => 'SUPER-MAXI',
            3465 => 'ULTRA-MAXI'
          }[tip] || 'MIDI'
        end

        # Placed Fabric feet. No graphic. Double-sided side feet are one part
        # whether they sit on the left end or the right end.
        def fabric_base(ent, c, where)
          if where == :mid
            kind = attr_s(ent, 'fabric_mid_foot_kind')
            code = kind == 'single' ? 'FABRIC-BASE-MID-SINGLE' : 'FABRIC-BASE-MID-DOUBLE'
            label = kind == 'single' ? 'Mid base support, single' : 'Mid base support, double'
          else
            place = attr_s(ent, 'fabric_side_foot_place')
            code, label = case place
                          when 'double_left', 'double_right'
                            ['FABRIC-BASE-SIDE-DOUBLE', 'Side base support, double']
                          when 'wall_left'
                            ['FABRIC-BASE-SIDE-SINGLE-LEFT', 'Side base support, single left']
                          when 'wall_right'
                            ['FABRIC-BASE-SIDE-SINGLE-RIGHT', 'Side base support, single right']
                          else
                            kind = attr_s(ent, 'fabric_side_foot_kind')
                            if kind == 'double'
                              ['FABRIC-BASE-SIDE-DOUBLE', 'Side base support, double']
                            else
                              ['FABRIC-BASE-SIDE-SINGLE-LEFT', 'Side base support, single left']
                            end
                          end
          end
          c.use(code, 'Fabric', 'each', source: label, graphic_qty: 0, graphic_unit: 'drops')
          c.item('Fabric', label)
        end

        # Screen holders have no graphic. The count stays 0.
        def fabric_ceiling(ent, c)
          ht = fabric_height_token(ent)
          depth = fabric_depth_token(ent, Keys::KEY_FABRIC_CEILING_DEPTH)
          c.use("FABRIC-CEILING-MODULE-#{ht}-#{depth}", 'Fabric', 'each', source: 'Ceiling module',
                graphic_qty: 1, graphic_unit: 'm2')
          c.item('Fabric', "Ceiling module #{nice(ht)} #{depth}")
          return unless flag?(ent, 'fabric_ceiling_screen')
          c.use('FABRIC-MEDIA-SCREEN-HOLDER-POSTMOUNT', 'Fabric', 'each',
                source: 'Ceiling media screen', graphic_qty: 0, graphic_unit: 'drops')
          c.item('Fabric', 'Ceiling media screen')
        end

        def lumen_ceiling(ent, c)
          ht = fabric_height_token(ent)
          depth = fabric_depth_token(ent, Keys::KEY_LUMEN_CEILING_DEPTH)
          c.use("FABRIC-CEILING-MODULE-LUMEN-#{ht}-#{depth}", 'Fabric', 'each', source: 'Lumen ceiling module',
                graphic_qty: 1, graphic_unit: 'm2')
          c.item('Fabric', "Lumen ceiling module #{nice(ht)} #{depth}")
        end

        def fabric_floodlight(_ent, c)
          c.use('WAVE-LIGHT-FLOOD', 'Fabric', 'each', source: 'Fabric floodlight')
          c.item('Fabric', 'LED flood light')
        end

        def fabric_screen_holder(ent, c)
          kind = attr_s(ent, 'fabric_screen_holder_kind')
          ht = attr_s(ent, Keys::KEY_SCREEN_HOLDER_HEIGHT).downcase
          ht = attr_s(ent, Keys::KEY_HEIGHT).downcase if ht.empty?
          ht = 'midi' if ht.empty?
          tok = code_token(ht)
          code, label = case kind
                        when 'single'
                          ["FABRIC-MEDIA-SCREEN-HOLDER-SINGLE-#{tok}", 'Media screen holder, single']
                        when 'postmount'
                          ['FABRIC-MEDIA-SCREEN-HOLDER-POSTMOUNT', 'Media screen holder, post mount']
                        else
                          ["FABRIC-MEDIA-SCREEN-HOLDER-DOUBLE-#{tok}", 'Media screen holder, double']
                        end
          c.use(code, 'Fabric', 'each', source: label, graphic_qty: 0, graphic_unit: 'drops')
          c.item('Fabric', label)
        end

        def fabric_storage(ent, c)
          kind = attr_s(ent, Keys::KEY_FABRIC_STORAGE_ROOM).downcase
          kind = 'left' if kind.empty?
          ht = fabric_height_token(ent)
          side = kind.include?('right') ? 'RIGHT' : 'LEFT'
          c.use("FABRIC-STORAGE-ROOM-MODULE-#{side}-#{ht}", 'Fabric', 'each',
                assembly: true, source: 'Storage room', graphic_qty: 1, graphic_unit: 'm2')
          c.item('Fabric', "#{nice(side)} storage room #{nice(ht)}")
          add_window_line!(c) if storage_has_window?(ent)
        end

        def fabric_return(ent, c)
          kind = attr_s(ent, Keys::KEY_FABRIC_RETURN_KIND).downcase
          kind = 'left' if kind.empty?
          ht = fabric_height_token(ent)
          token = case kind
                  when 'right' then 'RIGHT'
                  when 'both' then 'BOTH'
                  else 'LEFT'
                  end
          c.use("FABRIC-RETURN-#{token}-#{ht}", 'Fabric', 'each',
                assembly: true, source: 'Return module', graphic_qty: 1, graphic_unit: 'm2')
          c.item('Fabric', "Return #{nice(token)} #{nice(ht)}")
        end

        def fabric_fixed(ent, c)
          ht = fabric_height_token(ent)
          width = attr(ent, Keys::KEY_FABRIC_WIDTH_MM).to_f.round
          token = [250, 400, 500, 750, 1000].include?(width) ? width.to_s : 'SPECIAL'
          c.use("FABRIC-FIXED-#{token}-#{ht}", 'Fabric', 'each',
                assembly: true, source: 'Fixed frame', graphic_qty: 1, graphic_unit: 'm2')
          c.item('Fabric', "Fixed frame #{token} #{nice(ht)}")
        end

        def fabric_door(ent, c)
          ht = fabric_height_token(ent)
          window = flag?(ent, Keys::KEY_FABRIC_DOOR_WINDOW)
          c.use("FABRIC-UNIVERSAL-DOOR-#{ht}", 'Fabric', 'each', assembly: true, source: 'Universal door',
                graphic_qty: 1, graphic_unit: 'm2')
          c.item('Fabric', window ? "Universal door with window #{nice(ht)}" : "Universal door #{nice(ht)}")
          add_window_line!(c) if window
        end

        # The window is its own price line. The door or storage room stays.
        # One sheet line covers Midi, Maxi, Super Maxi, and Ultra Maxi.
        # Price and weight come from FABRIC-UNIVERSAL-DOOR-WINDOW.
        def add_window_line!(c)
          c.use('FABRIC-UNIVERSAL-DOOR-WINDOW', 'Fabric', 'each',
                source: 'Door window', graphic_qty: nil, graphic_unit: nil)
          c.item('Fabric', 'Door window')
        end

        def storage_has_window?(ent)
          return true if flag?(ent, Keys::KEY_FABRIC_DOOR_WINDOW)
          definition_entities(ent).each do |child|
            next unless container?(child) && child.valid?
            return true if flag?(child, Keys::KEY_FABRIC_DOOR_WINDOW)
          end
          false
        rescue StandardError
          false
        end

        def fabric_counter(ent, c)
          size = attr_s(ent, Keys::KEY_FABRIC_COUNTER_SIZE)
          variant = attr_s(ent, Keys::KEY_FABRIC_COUNTER_VARIANT)
          variant_tok = variant == 'lockable_door' ? 'DOOR' : code_token(variant)
          c.use("FABRIC-COUNTER-#{code_token(size)}-#{variant_tok}", 'Fabric', 'each',
                source: "Fabric counter #{size} #{variant}",
                graphic_qty: 1, graphic_unit: 'drops')
          c.item('Fabric', "Counter: #{nice(size)} #{nice(variant)}")
        end

        # ------------------------------------------------------------------
        # Lumen
        # ------------------------------------------------------------------
        def lumen_module(ent, world, c)
          w = attr(ent, Keys::KEY_LUMEN_WIDTH_MM).to_f
          w = Keys::LUMEN_DEFAULT_WIDTH_MM if w <= 0
          w = Keys::LUMEN_WIDTHS_MM.min_by { |cand| (cand - w).abs }
          hkey = attr_s(ent, Keys::KEY_HEIGHT).downcase
          hkey = Keys::LUMEN_DEFAULT_HEIGHT unless Keys::LUMEN_HEIGHTS_MM.key?(hkey)
          h = Keys::LUMEN_HEIGHTS_MM[hkey]
          asm = "LUMEN-MODULE-#{w.round}-#{code_token(hkey)}"
          src = "Lumen module #{w.round} x #{h.round}"
          area = 0.0
          named_parts(ent).each do |p|
            n = part_name(p)
            next unless n == Keys::LUMEN_GRAPHIC_FRONT || n == Keys::LUMEN_GRAPHIC_REAR
            area += face_area_m2(p)
          end
          c.use(asm, 'Lumen', 'each', assembly: true, source: src, graphic_qty: area, graphic_unit: 'm2')
          c.item('Lumen', "Module #{w.round} x #{h.round} mm #{nice(hkey)}")
          c.lumen_modules << { world: world, width_mm: w }
        end

        def lumen_join(ent, c)
          c.use('LUMEN-JOIN-INTERNAL-90', 'Lumen', 'each', assembly: true, source: 'Lumen Internal 90 join')
          c.item('Lumen', 'Join: Internal 90')
        end

        # A Lumen Straight join leaves no entity (click-together, no post). It
        # is recognised by two modules whose end tips touch in plan with
        # parallel wall axes. Each tip joins at most one other tip.
        def add_lumen_straight_joins(c)
          mods = c.lumen_modules
          return if mods.size < 2
          tol = Keys::LUMEN_TIP_TOL_MM / MM_PER_INCH
          tips = mods.each_with_index.flat_map do |m, i|
            tr = m[:world]
            [0.0, m[:width_mm]].map do |x|
              pt = Geom::Point3d.new(x / MM_PER_INCH, 0, 0).transform(tr)
              { mod: i, pt: pt, ax: tr.xaxis, used: false }
            end
          end
          tips.each_with_index do |a, ia|
            next if a[:used]
            tips.each_with_index do |b, ib|
              next if ib <= ia || b[:used] || b[:mod] == a[:mod]
              next unless Math.hypot(a[:pt].x - b[:pt].x, a[:pt].y - b[:pt].y) <= tol
              dot = a[:ax].x * b[:ax].x + a[:ax].y * b[:ax].y + a[:ax].z * b[:ax].z
              la = Math.sqrt(a[:ax].x**2 + a[:ax].y**2 + a[:ax].z**2)
              lb = Math.sqrt(b[:ax].x**2 + b[:ax].y**2 + b[:ax].z**2)
              next if la < 1e-9 || lb < 1e-9
              next unless (dot / (la * lb)).abs > 0.99
              a[:used] = b[:used] = true
              c.use('LUMEN-JOIN-STRAIGHT', 'Lumen', 'each', source: 'Lumen Straight join')
              c.item('Lumen', 'Join: Straight (click together, no post)')
              break
            end
          end
        end
      end
    end
  end
end
