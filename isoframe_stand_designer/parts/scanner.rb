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
# A usage with assembly: true is a whole module (e.g. WAVE-STARTER-MIDI);
# its components carry parent: <assembly code> so the report can either weigh
# the module as one part or break it into components.

module ISOframe
  module StandDesigner
    module Parts
      module Scanner
        module_function

        MM_PER_INCH = 25.4
        MAX_DEPTH = 3

        Usage = Struct.new(
          :part_code, :product, :qty, :rule, :length_mm, :side, :parent, :assembly, :source,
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
                  assembly: false, source: nil)
            @usages << Usage.new(
              part_code: code, product: product, qty: qty.to_f, rule: rule,
              length_mm: length_mm, side: side, parent: parent, assembly: assembly,
              source: source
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
          walk(model.entities, nil, 0, c)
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
            kind = classify(e)
            if kind.nil?
              walk(definition_entities(e), world, depth + 1, c) if depth < MAX_DEPTH
            elsif kind != :ignore
              handle(kind, e, world, c)
            end
          end
        end

        def classify(ent)
          type = attr_s(ent, Keys::KEY_TYPE)
          return :ignore if type == Keys::TYPE_FLOORSPACE
          return :ignore if flag?(ent, 'fabric_side_foot') || flag?(ent, 'fabric_mid_foot')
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
          when :table then wave_accessory(ent, c, Keys::KEY_TABLE_KIND, 'WAVE-TABLE', 'Table')
          when :counter then wave_accessory(ent, c, Keys::KEY_COUNTER_KIND, 'WAVE-COUNTER', 'Counter')
          when :screen then wave_accessory(ent, c, Keys::KEY_SCREEN_KIND, 'WAVE-SCREEN', 'Media screen')
          when :fabric_wall then fabric_wall(ent, c)
          when :fabric_join then fabric_join(ent, c)
          when :fabric_counter then fabric_counter(ent, c)
          when :lumen_module then lumen_module(ent, world, c)
          when :lumen_join then lumen_join(ent, c)
          when :ripple_panel then ripple_piece(ent, c, 'RIPPLE-MODULE', 'Module')
          when :ripple_link then ripple_piece(ent, c, 'RIPPLE-LINK', 'Flex link')
          when :ripple_spot then ripple_piece(ent, c, 'RIPPLE-SPOTLIGHT', 'Spotlight')
          when :ripple_screen then ripple_piece(ent, c, 'RIPPLE-SCREEN', 'Media screen')
          when :ripple_case then ripple_piece(ent, c, 'RIPPLE-CASE-COUNTER', 'Case to Counter')
          when :ripple_tube then ripple_piece(ent, c, 'RIPPLE-TUBE-COUNTER', 'Tube to Counter')
          else
            c.warning("Unrecognised ISOframe item '#{ent.name}' (type '#{attr_s(ent, Keys::KEY_TYPE)}') was not counted.")
          end
        end

        def ripple_piece(ent, c, code, label)
          c.use(code, 'Ripple', 'each', assembly: true, source: ent.name.to_s)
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
          src = "Wave #{type} #{hkey}"
          c.use(asm, 'Wave', 'each', assembly: true, source: src)
          c.item('Wave', "#{nice(type)} #{nice(hkey)}")

          parts = named_parts(ent)
          recognised = 0
          parts.each do |p|
            n = part_name(p)
            if Keys::WAVE_POST_NAMES.include?(n)
              c.use('WAVE-POST', 'Wave', 'per_metre', qty: bound_mm(p, :height) / 1000.0,
                                                      length_mm: bound_mm(p, :height), parent: asm, source: src)
              recognised += 1
            elsif n.start_with?(Keys::WAVE_FOOT_PREFIX)
              c.use('WAVE-FOOT', 'Wave', 'each', parent: asm, source: src)
              recognised += 1
            elsif n == Keys::WAVE_FLEXILINK_NAME
              c.use('WAVE-FLEXILINK', 'Wave', 'each', parent: asm, source: src)
              recognised += 1
            elsif n == Keys::WAVE_GRAPHIC_NAME
              h = Keys::WAVE_HEIGHTS_MM[hkey] || Keys::WAVE_HEIGHTS_MM[Keys::WAVE_DEFAULT_HEIGHT]
              area = (Keys::WAVE_GRAPHIC_BAY_MM / 1000.0) * (h / 1000.0)
              c.use('WAVE-GRAPHIC', 'Wave', 'per_m2', qty: area, side: 'front', parent: asm, source: src)
              recognised += 1
            end
          end
          if recognised.zero?
            c.warning("Wave #{type} '#{ent.name}' has no recognisable parts in its definition (counted as a module only).")
          end

          if flag?(ent, Keys::KEY_LIGHT_LEFT)
            c.use('WAVE-LIGHT-FLOOD', 'Wave', 'each', source: 'Wave light left')
            c.item('Wave', 'LED flood light')
          end
          if flag?(ent, Keys::KEY_LIGHT_RIGHT)
            c.use('WAVE-LIGHT-FLOOD', 'Wave', 'each', source: 'Wave light right')
            c.item('Wave', 'LED flood light')
          end
        end

        def wave_accessory(ent, c, key, code_prefix, label_prefix)
          kind = attr_s(ent, key)
          c.use("#{code_prefix}-#{code_token(kind)}", 'Wave', 'each', source: "#{label_prefix} #{kind}")
          c.item('Wave', "#{label_prefix}: #{nice(kind)}")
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
          src = 'Fabric wall'
          parts = named_parts(ent)
          width = nil
          height = nil
          parts.each do |p|
            n = part_name(p)
            if n.start_with?(Keys::FABRIC_POST_PREFIX)
              len = bound_mm(p, :height)
              c.use('FABRIC-POST', 'Fabric', 'per_metre', qty: len / 1000.0, length_mm: len, source: src)
            elsif n == Keys::FABRIC_RAIL_TOP
              len = bound_mm(p, :width)
              width ||= len
              c.use('FABRIC-RAIL-TOP', 'Fabric', 'per_metre', qty: len / 1000.0, length_mm: len, source: src)
            elsif n == Keys::FABRIC_RAIL_BOT
              len = bound_mm(p, :width)
              width = len
              c.use('FABRIC-RAIL-BOTTOM', 'Fabric', 'per_metre', qty: len / 1000.0, length_mm: len, source: src)
            elsif n.start_with?(Keys::FABRIC_BRACE_PREFIX)
              len = bound_mm(p, :width)
              c.use('FABRIC-BRACE', 'Fabric', 'per_metre', qty: len / 1000.0, length_mm: len, source: src)
            elsif n == Keys::FABRIC_GRAPHIC
              w = bound_mm(p, :width)
              h = bound_mm(p, :height)
              width ||= w
              height = h
              c.use('FABRIC-GRAPHIC-FRONT', 'Fabric', 'per_m2', qty: (w / 1000.0) * (h / 1000.0),
                                                                side: 'front', source: src)
            elsif n == Keys::FABRIC_GRAPHIC_REAR
              w = bound_mm(p, :width)
              h = bound_mm(p, :height)
              c.use('FABRIC-GRAPHIC-REAR', 'Fabric', 'per_m2', qty: (w / 1000.0) * (h / 1000.0),
                                                               side: 'rear', source: src)
            end
          end
          height ||= Keys::FABRIC_HEIGHTS_MM[hkey]
          if width.nil?
            c.warning("Fabric wall '#{ent.name}' has no recognisable parts in its definition.")
            c.item('Fabric', 'Wall (no parts found)')
            return
          end
          w = mm_i(width)
          segs = fabric_segments(w).join(' + ')
          label = "Wall #{w} x #{height ? mm_i(height) : '?'} mm #{nice(hkey)} (#{segs})"
          c.item('Fabric', label)
        end

        def fabric_join(ent, c)
          kind = attr_s(ent, Keys::KEY_FABRIC_JOIN_KIND)
          len = bound_mm(ent.definition, :height)
          if kind == 'quadrant_profile'
            c.use('FABRIC-QUADRANT', 'Fabric', 'per_metre', qty: len / 1000.0, length_mm: len,
                                                            source: 'Fabric join quadrant')
            c.item('Fabric', 'Join: quadrant profile')
          else
            asm = 'FABRIC-JOIN-SQUARE'
            c.use(asm, 'Fabric', 'each', assembly: true, source: 'Fabric join post')
            c.use('FABRIC-POST', 'Fabric', 'per_metre', qty: len / 1000.0, length_mm: len,
                                                         parent: asm, source: 'Fabric join post')
            c.item('Fabric', 'Join: 37 mm square post')
          end
        end

        def fabric_counter(ent, c)
          size = attr_s(ent, Keys::KEY_FABRIC_COUNTER_SIZE)
          variant = attr_s(ent, Keys::KEY_FABRIC_COUNTER_VARIANT)
          variant_tok = variant == 'lockable_door' ? 'DOOR' : code_token(variant)
          c.use("FABRIC-COUNTER-#{code_token(size)}-#{variant_tok}", 'Fabric', 'each',
                source: "Fabric counter #{size} #{variant}")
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
          c.use(asm, 'Lumen', 'each', assembly: true, source: src)
          c.item('Lumen', "Module #{w.round} x #{h.round} mm #{nice(hkey)}")
          c.lumen_modules << { world: world, width_mm: w }

          recognised = 0
          named_parts(ent).each do |p|
            n = part_name(p)
            if n.start_with?(Keys::LUMEN_FRAME_PREFIX)
              len = n =~ /left|right/i ? bound_mm(p, :height) : bound_mm(p, :width)
              c.use('LUMEN-FRAME', 'Lumen', 'per_metre', qty: len / 1000.0, length_mm: len,
                                                         parent: asm, source: src)
              recognised += 1
            elsif n.start_with?(Keys::LUMEN_FOOT_PREFIX)
              c.use('LUMEN-FOOT', 'Lumen', 'each', parent: asm, source: src)
              recognised += 1
            elsif n == Keys::LUMEN_GRAPHIC_FRONT || n == Keys::LUMEN_GRAPHIC_REAR
              front = n == Keys::LUMEN_GRAPHIC_FRONT
              area = (bound_mm(p, :width) / 1000.0) * (bound_mm(p, :height) / 1000.0)
              c.use(front ? 'LUMEN-GRAPHIC-FRONT' : 'LUMEN-GRAPHIC-REAR', 'Lumen', 'per_m2',
                    qty: area, side: front ? 'front' : 'rear', parent: asm, source: src)
              recognised += 1
            end
          end
          if recognised.zero?
            c.warning("Lumen module '#{ent.name}' has no recognisable parts in its definition (counted as a module only).")
          end
        end

        def lumen_join(ent, c)
          asm = 'LUMEN-JOIN-INTERNAL-90'
          len = bound_mm(ent.definition, :height)
          c.use(asm, 'Lumen', 'each', assembly: true, source: 'Lumen Internal 90 join')
          c.use('LUMEN-JOIN-POST', 'Lumen', 'per_metre', qty: len / 1000.0, length_mm: len,
                                                         parent: asm, source: 'Lumen Internal 90 join')
          c.item('Lumen', 'Join: Internal 90 (37 mm post)')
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
