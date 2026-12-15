# frozen_string_literal: true
# Parts List — the editable parts data file (parts_table.csv).
#
# Columns: part_code, product, count_rule, weight_kg_per_unit, price_gbp,
# graphic_weight, graphic_price_gbp, case_fill, supplier_part_no, notes.
# There is no description column. One row is one module, attachment, or accessory.
#   weight / price_gbp     the module, without its graphic. Blank is not zero.
#   graphic_weight         kg per drop (Wave, Ripple, ISObar) or per m2
#                          (Lumen, Fabric). n/a when that item has no graphic.
#   graphic_price_gbp      GBP the same way. n/a adds nothing. Blank is not zero.
#   case_fill              percent of one carry case used by one of that item.
# EUR and SEK are yearly rates in exchange_rates.csv, not columns here.

module ISOframe
  module StandDesigner
    module Parts
      module PartsTable
        module_function

        RULES = %w[each per_metre per_m2].freeze
        COLUMNS = %w[
          part_code product count_rule weight_kg_per_unit price_gbp
          graphic_weight graphic_price_gbp case_fill supplier_part_no notes
        ].freeze
        FILE_NAME = 'parts_table.csv'
        OVERRIDE_NAME = 'isoframe_parts_table.csv'

        Row = Struct.new(
          :part_code, :product, :rule, :weight, :price_gbp,
          :graphic_weight, :graphic_price, :case_fill, :notes, :supplier_part_no, :index
        ) do
          def weighed?
            weight.is_a?(Numeric) && weight > 0
          end
        end

        Table = Struct.new(:rows, :by_code, :source, :problems)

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

        def load_file(path)
          from_text(File.read(path, encoding: 'bom|utf-8'), path)
        rescue StandardError => e
          Table.new([], {}, path, ["cannot read #{path}: #{e.message}"])
        end

        def from_text(text, source = '(memory)')
          grid = CsvLite.parse(text)
          problems = []
          rows = []
          by_code = {}
          header = (grid.shift || []).map { |h| h.to_s.strip.downcase }
          idx = ->(name) { header.index(name) }
          missing = %w[part_code count_rule weight_kg_per_unit].reject { |c| idx.call(c) }
          problems << "missing column(s): #{missing.join(', ')}" unless missing.empty?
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
            row = Row.new(
              code, get.call('product'), rule, weight, price,
              g_weight, g_price, fill, get.call('notes'), get.call('supplier_part_no'), rows.size
            )
            rows << row
            by_code[code] = row
          end
          Table.new(rows, by_code, source, problems)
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
          load_file(resolve_path(dir))
        end
      end
    end
  end
end
