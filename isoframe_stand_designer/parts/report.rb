# frozen_string_literal: true
# Parts List — turns scanner usages + the parts table into a report.
#
# Pure data in, plain Hash out (no SketchUp calls), so it is unit-testable and
# the dialog / CSV / clipboard all render the same thing.
#
# Weights: a part counts toward the total weight only when its table weight is
# a positive number. Everything else is flagged, never silently zero:
#   UNWEIGHTED     weight blank/0 in the table
#   NOT IN TABLE   the scanner found a part_code the table does not have
#   RULE MISMATCH  table count_rule differs from how the scanner measures it
#   BREAKDOWN      a module line whose components are listed (and weighed) below
#   AREA ONLY      a graphic row with no weight; its area is in the area table
#   OK             weighed
# A module (assembly) with a positive table weight replaces its components:
# the components are then left out so nothing is weighed twice.

module ISOframe
  module StandDesigner
    module Parts
      module Report
        module_function

        PRODUCT_ORDER = %w[Wave Fabric Lumen Ripple].freeze
        UNITS = { 'each' => 'ea', 'per_metre' => 'm', 'per_m2' => 'm2' }.freeze

        def build(scan, table, licence: nil, pricing: Pricing, model_name: '', currency: 'GBP', rates: nil)
          code = currency.to_s.strip.upcase
          code = 'GBP' unless %w[GBP EUR SEK].include?(code)
          usages = scan.usages
          weighed_asm = weighed_assemblies(usages, table)
          considered = usages.reject { |u| u.parent && weighed_asm.include?(u.parent) }

          lines = aggregate(considered, table, licence, pricing, weighed_asm, code, rates)
          lines.sort_by! do |l|
            [PRODUCT_ORDER.index(l[:product]) || 99, l[:table_index] || 1_000_000, l[:part_code]]
          end

          total_weight = lines.sum { |l| l[:total_weight_kg] || 0.0 }
          counts = Hash.new(0)
          lines.each { |l| counts[l[:status]] += 1 }
          unweighted = counts['UNWEIGHTED'] + counts['NOT IN TABLE'] + counts['RULE MISMATCH']
          priced = lines.map { |l| l[:line_price] }.compact
          fills = lines.map { |l| l[:line_case_fill] }.compact
          total_case_fill = fills.empty? ? nil : fills.sum.round(2)
          rate = if defined?(Rates) && Rates.respond_to?(:factor)
                   Rates.factor(code, rates)
                 else
                   1.0
                 end

          {
            title: model_name.to_s.empty? ? 'ISOframe Parts List' : "ISOframe Parts List - #{model_name}",
            currency: code,
            rate_per_gbp: rate,
            rates_source: rates && rates[:source] ? rates[:source].to_s : '',
            total_price: priced.empty? ? nil : priced.sum.round(2),
            total_case_fill: total_case_fill,
            carry_cases: carry_cases_from(total_case_fill),
            lines: lines,
            total_weight_kg: total_weight.round(3),
            unweighted_count: unweighted,
            not_in_table_count: counts['NOT IN TABLE'],
            weighed_count: counts['OK'],
            line_count: lines.size,
            areas: areas(usages),
            items: items(scan),
            warnings: scan.warnings + table.problems.map { |p| "Parts table: #{p}" },
            table_source: table.source.to_s,
            empty: usages.empty?
          }
        end

        def weighed_assemblies(usages, table)
          set = {}
          usages.each do |u|
            next unless u.assembly
            row = table.by_code[u.part_code]
            set[u.part_code] = true if row && row.weighed? && row.rule == 'each'
          end
          set
        end

        def aggregate(usages, table, licence, pricing, weighed_asm, currency, rates)
          groups = {}
          usages.each do |u|
            g = (groups[u.part_code] ||= {
              part_code: u.part_code, product: u.product, rule: u.rule, assembly: u.assembly,
              qty: 0.0, cuts: Hash.new(0)
            })
            g[:qty] += u.qty
            g[:cuts][u.length_mm.round] += 1 if u.length_mm
          end
          groups.values.map { |g| line_for(g, table, licence, pricing, weighed_asm, currency, rates) }
        end

        def line_for(g, table, licence, pricing, weighed_asm, currency = 'GBP', rates = nil)
          row = table.by_code[g[:part_code]]
          unit_weight = row && row.weighed? ? row.weight : nil
          status =
            if row.nil? then 'NOT IN TABLE'
            elsif row.rule != g[:rule] then 'RULE MISMATCH'
            elsif g[:assembly] && !weighed_asm[g[:part_code]] then 'BREAKDOWN'
            elsif unit_weight then 'OK'
            elsif g[:rule] == 'per_m2' then 'AREA ONLY'
            else 'UNWEIGHTED'
            end
          unit_weight = nil unless status == 'OK'
          qty = g[:rule] == 'each' ? g[:qty].round : g[:qty].round(3)
          gbp = pricing.lookup(g[:part_code], licence)
          gbp = row.price_gbp if gbp.nil? && row && row.respond_to?(:price_gbp)
          price = shown_price(gbp, currency, rates)
          unit_case = row && row.respond_to?(:case_fill) ? row.case_fill : nil
          pieces = case_pieces(g)
          line_case = unit_case.nil? ? nil : (unit_case.to_f * pieces).round(2)
          {
            part_code: g[:part_code],
            part_no: row ? row.supplier_part_no.to_s : '',
            description: row ? row.description : '(not in parts table)',
            product: row ? (row.product.empty? ? g[:product] : row.product) : g[:product],
            rule: g[:rule],
            unit: UNITS[g[:rule]],
            qty: qty,
            unit_weight_kg: unit_weight,
            total_weight_kg: unit_weight ? (unit_weight * g[:qty]).round(3) : nil,
            status: status,
            level: g[:assembly] ? 'module' : 'part',
            cuts: cut_text(g[:cuts]),
            notes: row ? row.notes : '',
            table_index: row ? row.index : nil,
            unit_price: price,
            line_price: price ? (price * g[:qty]).round(2) : nil,
            case_fill: unit_case,
            line_case_fill: line_case
          }
        end

        # One case_fill is the percent of one carry case used by one item.
        # Per-metre rows count one item per cut piece. The total rounds up.
        def case_pieces(g)
          cuts = g[:cuts]
          return cuts.values.sum if cuts && !cuts.empty?
          g[:qty].to_f
        end

        def carry_cases_from(total_percent)
          return nil if total_percent.nil?
          return 0 if total_percent.to_f <= 0
          (total_percent.to_f / 100.0).ceil
        end

        def shown_price(gbp, currency, rates)
          return nil if gbp.nil?
          if defined?(Rates) && Rates.respond_to?(:convert)
            Rates.convert(gbp, currency, rates)
          else
            gbp.to_f.round(2)
          end
        end

        def cut_text(cuts)
          return '' if cuts.empty?
          cuts.sort_by { |len, _| -len }.map { |len, n| "#{len} mm x#{n}" }.join('; ')
        end

        def areas(usages)
          sums = Hash.new(0.0)
          usages.each do |u|
            next unless u.rule == 'per_m2'
            sums[[u.product, u.side || 'front']] += u.qty
          end
          rows = sums.map { |(product, side), v| { product: product, side: side, m2: v.round(3) } }
          rows.sort_by! { |r| [PRODUCT_ORDER.index(r[:product]) || 99, r[:side] == 'front' ? 0 : 1] }
          rows << { product: 'All', side: 'total', m2: rows.sum { |r| r[:m2] }.round(3) } unless rows.empty?
          rows
        end

        def items(scan)
          rows = scan.items.map { |(product, label), n| { product: product, label: label, qty: n } }
          rows.sort_by { |r| [PRODUCT_ORDER.index(r[:product]) || 99, r[:label]] }
        end

        # ------------------------------------------------------------------
        # Renderers (CSV file / clipboard text share one row builder)
        # ------------------------------------------------------------------
        def header_row(currency = 'GBP')
          code = currency.to_s.strip.upcase
          code = 'GBP' unless %w[GBP EUR SEK].include?(code)
          [
            'Part code', 'Part no.', 'Description', 'Product', 'Quantity', 'Unit',
            'Unit weight (kg)', 'Total weight (kg)',
            "Unit price (#{code})", "Line price (#{code})",
            'Case fill (%)', 'Line fill (%)',
            'Status', 'Cut lengths', 'Notes'
          ]
        end

        HEADER = header_row('GBP').freeze

        def fmt(v)
          return '' if v.nil?
          v.is_a?(Float) ? format('%.3f', v).sub(/\.?0+\z/, '') : v.to_s
        end

        def table_rows(rep)
          rep[:lines].map do |l|
            [
              l[:part_code], l[:part_no], l[:description], l[:product], fmt(l[:qty]), l[:unit],
              fmt(l[:unit_weight_kg]), fmt(l[:total_weight_kg]),
              money(l[:unit_price]), money(l[:line_price]),
              fmt(l[:case_fill]), fmt(l[:line_case_fill]),
              l[:status], l[:cuts], l[:notes]
            ]
          end
        end

        def summary_rows(rep)
          rows = []
          rows << ['TOTAL WEIGHT (kg)', fmt(rep[:total_weight_kg])]
          cur = rep[:currency].to_s.empty? ? 'GBP' : rep[:currency]
          rows << ["TOTAL PRICE (#{cur})", rep[:total_price].nil? ? '' : format('%.2f', rep[:total_price])]
          rows << ['Currency', cur]
          rows << ['Rate per 1 GBP', cur == 'GBP' ? '1' : fmt(rep[:rate_per_gbp])]
          rows << ['CASE FILL TOTAL (%)', rep[:total_case_fill].nil? ? '' : fmt(rep[:total_case_fill])]
          rows << ['CARRY CASES (rounded up)', rep[:carry_cases].nil? ? '' : rep[:carry_cases].to_s]
          rows << ['Lines weighed', rep[:weighed_count].to_s]
          rows << ['UNWEIGHTED lines (missing weight)', rep[:unweighted_count].to_s]
          rows << ['Parts not in table', rep[:not_in_table_count].to_s]
          rep[:areas].each do |a|
            label = a[:side] == 'total' ? 'Graphic area TOTAL (m2)' : "Graphic area #{a[:product]} #{a[:side]} (m2)"
            rows << [label, fmt(a[:m2])]
          end
          rows << ['Parts table', rep[:table_source]]
          rep[:warnings].each { |w| rows << ['WARNING', w] }
          rows
        end

        def money(v)
          return '' if v.nil?
          format('%.2f', v.to_f)
        end

        def to_csv(rep)
          rows = [[rep[:title]], []]
          rows << header_row(rep[:currency] || 'GBP')
          rows.concat(table_rows(rep))
          rows << []
          rows.concat(summary_rows(rep))
          CsvLite.generate(rows)
        end

        def to_tsv(rep)
          lines = [rep[:title], header_row(rep[:currency] || 'GBP').join("\t")]
          table_rows(rep).each { |r| lines << r.map { |f| f.to_s.tr("\t\r\n", ' ') }.join("\t") }
          lines << ''
          summary_rows(rep).each { |r| lines << r.map { |f| f.to_s.tr("\t\r\n", ' ') }.join("\t") }
          lines.join("\n")
        end
      end
    end
  end
end
