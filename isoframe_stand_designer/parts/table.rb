# frozen_string_literal: true
# Parts List — the editable parts data file (parts_table.csv).
#
# Columns: part_code, description, product, count_rule, weight_kg_per_unit,
# notes, supplier_part_no, price_gbp, case_fill (the last three are optional).
#   count_rule   each | per_metre | per_m2
#   weight       kg per each / per metre / per m2. Blank or 0 = UNWEIGHTED.
#   price_gbp    Richard enters GBP only. Blank means no price, not zero.
#                EUR and SEK are yearly rates in exchange_rates.csv, not columns here.
#   case_fill    percent of one carry case used by one of that item. 25 is a
#                quarter of a case. Blank means not entered.
#   part_code    internal key the scanner emits; do not rename. Put the real
#                part number in supplier_part_no (shown in the report).

module ISOframe
  module StandDesigner
    module Parts
      module PartsTable
        module_function

        RULES = %w[each per_metre per_m2].freeze
        COLUMNS = %w[
          part_code description product count_rule weight_kg_per_unit notes supplier_part_no price_gbp case_fill
        ].freeze
        FILE_NAME = 'parts_table.csv'
        OVERRIDE_NAME = 'isoframe_parts_table.csv'

        Row = Struct.new(
          :part_code, :description, :product, :rule, :weight, :notes, :supplier_part_no, :price_gbp, :case_fill, :index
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
            row = Row.new(
              code, get.call('description'), get.call('product'), rule, weight,
              get.call('notes'), get.call('supplier_part_no'), price, fill, rows.size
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
