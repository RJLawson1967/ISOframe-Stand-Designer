# frozen_string_literal: true
# Parts List — the editable parts data file (parts_table.csv).
#
# Columns: part_code, product, count_rule, weight_kg_per_unit, price_gbp,
# graphic_weight, graphic_price_gbp, graphics_area, case_fill, supplier_part_no, notes.
# There is no description column. One row is one module, attachment, or accessory.
#   weight / price_gbp     the module, without its graphic. Blank is not zero.
#   graphic_weight         typed kg. n/a when that item has no graphic.
#   graphic_price_gbp      typed GBP. n/a adds nothing. Blank is not zero.
#   graphics_area          square metres, used only with a matching graphics rate.
#   graphic_price_from_area  graphics_area times the Wave/Ripple rate or the
#                          Fabric/Lumen rate. Used only when graphic_price_gbp
#                          is blank and both the area and the matching rate are filled.
#   case_fill              fraction of one carry case used by one of that item.
# EUR and SEK are yearly rates in exchange_rates.csv, not columns here.

module ISOframe
  module StandDesigner
    module Parts
      module PartsTable
        module_function

        RULES = %w[each per_metre per_m2].freeze
        COLUMNS = %w[
          part_code product count_rule weight_kg_per_unit price_gbp
          graphic_weight graphic_price_gbp graphics_area case_fill supplier_part_no notes
        ].freeze
        FILE_NAME = 'parts_table.csv'
        OVERRIDE_NAME = 'isoframe_parts_table.csv'
        RATES_FILE = 'graphics_rates.csv'
        RATES_OVERRIDE = 'isoframe_graphics_rates.csv'

        Row = Struct.new(
          :part_code, :product, :rule, :weight, :price_gbp,
          :graphic_weight, :graphic_price, :case_fill, :notes, :supplier_part_no, :index,
          :graphics_area, :graphic_from_area
        ) do
          def weighed?
            weight.is_a?(Numeric) && weight > 0
          end
        end

        Table = Struct.new(:rows, :by_code, :source, :problems, :graphics_rates)

        def shipped_path
          File.join(File.dirname(__FILE__), FILE_NAME)
        end

        # An isoframe_parts_table.csv next to the saved model wins, so a dealer
        # can keep their own weights without editing (or losing them on update).
        def resolve_path(model_dir = nil)
          if model_dir && !model_dir.to_s.empty?
            cand = File.join(model_dir.to_s, OVERRIDE_NAME)
            return cand if File.file?(cand)
          end
          shipped_path
        end

        def load_file(path, rates = nil)
          from_text(File.read(path, encoding: 'bom|utf-8'), path, rates)
        rescue StandardError => e
          Table.new([], {}, path, ["cannot read #{path}: #{e.message}"], rates || {})
        end

        def from_text(text, source = '(memory)', rates = nil)
          grid = CsvLite.parse(text)
          problems = []
          rows = []
          by_code = {}
          header = (grid.shift || []).map { |h| h.to_s.strip.downcase }
          idx = ->(name) { header.index(name) }
          missing = %w[part_code count_rule weight_kg_per_unit].reject { |c| idx.call(c) }
          problems << "missing column(s): #{missing.join(', ')}" unless missing.empty?
          rates = normalize_rates(rates || rates_from_grid_header(header, grid) || load_graphics_rates)
          grid.each_with_index do |r, n|
            get = lambda do |name|
              i = idx.call(name)
              i ? r[i].to_s.strip : ''
            end
            code = get.call('part_code')
            next if code.empty?
            rule = get.call('count_rule').downcase
            unless RULES.include?(rule)
              problems << "row #{n + 2} #{code}: unknown count_rule '#{rule}'"
              next
            end
            w_raw = get.call('weight_kg_per_unit')
            weight = parse_weight(w_raw)
            if weight.nil? && !w_raw.empty?
              problems << "row #{n + 2} #{code}: weight '#{w_raw}' is not a number (treated as unweighted)"
            end
            if by_code.key?(code)
              problems << "row #{n + 2}: duplicate part_code #{code} (first one kept)"
              next
            end
            price = parse_weight(get.call('price_gbp'))
            fill = parse_weight(get.call('case_fill'))
            g_weight = parse_optional(get.call('graphic_weight'), problems, n + 2, code, 'graphic_weight')
            g_price = parse_optional(get.call('graphic_price_gbp'), problems, n + 2, code, 'graphic_price_gbp')
            area = parse_optional(get.call('graphics_area'), problems, n + 2, code, 'graphics_area')
            from_area = area_price(code, get.call('product'), area, rates)
            # Typed graphic_price_gbp wins. The area price is only a fallback.
            if g_price.nil? && from_area
              g_price = from_area
            end
            row = Row.new(
              code, get.call('product'), rule, weight, price,
              g_weight, g_price, fill, get.call('notes'), get.call('supplier_part_no'), rows.size,
              area, from_area
            )
            rows << row
            by_code[code] = row
          end
          Table.new(rows, by_code, source, problems, rates)
        end

        def parse_weight(raw)
          s = raw.to_s.strip.tr(',', '.')
          return nil if s.empty?
          Float(s)
        rescue ArgumentError
          nil
        end

        # Blank is not entered. n/a means this item has no graphic. A number is the value.
        def parse_optional(raw, problems, row_no, code, column)
          s = raw.to_s.strip
          return nil if s.empty?
          return :na if s.casecmp('n/a').zero? || s.casecmp('na').zero?
          n = parse_weight(s)
          if n.nil?
            problems << "row #{row_no} #{code}: #{column} '#{s}' is not a number or n/a"
          end
          n
        end

        def load_for_model(model = nil)
          dir = begin
            path = model && model.respond_to?(:path) ? model.path.to_s : ''
            path.empty? ? nil : File.dirname(path)
          rescue StandardError
            nil
          end
          load_file(resolve_path(dir), load_graphics_rates(dir))
        end

        def load_graphics_rates(model_dir = nil)
          path = rates_path(model_dir)
          rates = {}
          if path && File.file?(path)
            CsvLite.parse(File.read(path, encoding: 'bom|utf-8')).each do |row|
              kind = row[0].to_s.strip.downcase
              next if kind.empty? || kind == 'kind'
              n = parse_weight(row[1])
              rates[kind] = n if n
            end
          end
          normalize_rates(rates)
        rescue StandardError
          {}
        end

        def rates_path(model_dir = nil)
          if model_dir && !model_dir.to_s.empty?
            cand = File.join(model_dir.to_s, RATES_OVERRIDE)
            return cand if File.file?(cand)
          end
          File.join(File.dirname(__FILE__), RATES_FILE)
        end

        def normalize_rates(rates)
          h = {}
          (rates || {}).each do |k, v|
            n = v.is_a?(Numeric) ? v.to_f : parse_weight(v)
            h[k.to_s] = n if n
          end
          h
        end

        def rates_from_grid_header(_header, _grid)
          nil
        end

        # Wave and Ripple share one rate. Fabric and Lumen share the other.
        # Counters, tables, shelves, screens, lights, and ISObar keep typed prices.
        def rate_kind_for(code, product)
          c = code.to_s.upcase
          p = product.to_s
          return nil if c.include?('COUNTER') || c.include?('TABLE') || c.include?('SHELF') ||
                        c.include?('SCREEN') || c.include?('LIGHT') || c.include?('SPOTLIGHT') ||
                        c.start_with?('ISOBAR') || c.start_with?('OVAL-SHELVING')
          return 'wave_ripple' if p == 'Wave' || c.start_with?('WAVE-STARTER', 'WAVE-EXTENSION')
          return 'wave_ripple' if p == 'Ripple' || c.start_with?('RIPPLE-MODULE', 'RIPPLE-LINK')
          return 'fabric_lumen' if p == 'Fabric' || p == 'Lumen' || c.start_with?('FABRIC-', 'LUMEN-')
          nil
        end

        def area_price(code, product, area, rates)
          return nil unless area.is_a?(Numeric)
          kind = rate_kind_for(code, product)
          return nil unless kind
          rate = rates[kind]
          return nil unless rate.is_a?(Numeric)
          (area.to_f * rate.to_f)
        end
      end
    end
  end
end
