# frozen_string_literal: true
# Parts List — turns scanner usages + the parts table into a report.
#
# Pure data in, plain Hash out (no SketchUp calls), so it is unit-testable and
# the dialog / CSV / clipboard all render the same thing.
#
# Each line is one sellable item. Its weight and price exclude the graphic.
# Graphics weight and graphics price are separate columns on that same line.
# Wave, Ripple, and ISObar multiply those by the drop count. Fabric and Lumen
# use the typed graphic price and graphic weight on that module row. n/a adds nothing.
#   UNWEIGHTED     module weight blank or 0
#   NOT IN TABLE   the scanner found a part_code the table does not have
#   RULE MISMATCH  table count_rule differs from how the scanner counts it
#   OK             module weight is a positive number

module ISOframe
  module StandDesigner
    module Parts
      module Report
        module_function

        PRODUCT_ORDER = %w[Wave Fabric Lumen Ripple ISObar Graphics].freeze
        UNITS = { 'each' => 'ea', 'per_metre' => 'm', 'per_m2' => 'm2' }.freeze

        def build(scan, table, licence: nil, pricing: Pricing, model_name: '', currency: 'GBP', rates: nil)
          code = currency.to_s.strip.upcase
          code = 'GBP' unless %w[GBP EUR SEK].include?(code)
          usages = scan.usages
          lines = aggregate(usages, table, licence, pricing, code, rates)
          lines.concat(case_part_lines(lines, table, licence, pricing, code, rates))
          lines.sort_by! do |l|
            [PRODUCT_ORDER.index(l[:product]) || 99, l[:table_index] || 1_000_000, l[:part_code]]
          end

          totals = column_totals(lines)
          counts = Hash.new(0)
          lines.each { |l| counts[l[:status]] += 1 }
          unweighted = counts['UNWEIGHTED'] + counts['NOT IN TABLE'] + counts['RULE MISMATCH']
          total_case_fill = Array(lines).map { |l| l[:line_case_fill] }.select { |v| v.is_a?(Numeric) }
          total_case_fill = total_case_fill.empty? ? nil : total_case_fill.sum
          added_cases = lines.select { |l| CASE_PARTS.value?(l[:part_code].to_s) }
                             .sum { |l| l[:qty].to_i }
          carry_cases = added_cases.positive? ? added_cases : nil
          rate = if defined?(Rates) && Rates.respond_to?(:factor)
                   Rates.factor(code, rates)
                 else
                   1.0
                 end
          gfx_rates = table.respond_to?(:graphics_rates) ? (table.graphics_rates || {}) : {}
          area_totals = area_graphic_totals(lines, gfx_rates, code, rates)

          {
            title: model_name.to_s.empty? ? 'ISOframe Parts List' : "ISOframe Parts List - #{model_name}",
            currency: code,
            rate_per_gbp: rate,
            rates_source: rates && rates[:source] ? rates[:source].to_s : '',
            total_price: totals[:line_price],
            total_graphic_price: totals[:graphic_line_price],
            total_graphic_price_from_area: area_totals[:price],
            rollable_graphic_m2: area_totals[:rollable_m2],
            fabric_graphic_m2: area_totals[:fabric_m2],
            graphics_rate_wave_ripple: gfx_rates['wave_ripple'],
            graphics_rate_fabric_lumen: gfx_rates['fabric_lumen'],
            graphics_rate_currency: (defined?(Parts) && Parts.respond_to?(:currency) ? Parts.currency : 'GBP'),
            total_graphic_weight_kg: totals[:graphic_total_weight_kg],
            total_case_fill: total_case_fill,
            carry_cases: carry_cases,
            column_totals: totals,
            lines: lines,
            total_weight_kg: totals[:total_weight_kg],
            unweighted_count: unweighted,
            not_in_table_count: counts['NOT IN TABLE'],
            weighed_count: counts['OK'],
            line_count: lines.size,
            areas: [],
            items: items(scan),
            warnings: scan.warnings + table.problems.map { |p| "Parts table: #{p}" },
            table_source: table.source.to_s,
            empty: usages.empty?
          }
        end

        def aggregate(usages, table, licence, pricing, currency, rates)
          groups = {}
          usages.each do |u|
            g = (groups[u.part_code] ||= {
              part_code: u.part_code, product: u.product, rule: u.rule, assembly: u.assembly,
              qty: 0.0, graphic_qty: nil, graphic_unit: nil
            })
            g[:qty] += u.qty
            if u.graphic_unit
              g[:graphic_unit] ||= u.graphic_unit
              g[:graphic_qty] = g[:graphic_qty].to_f + u.graphic_qty.to_f
            end
          end
          groups.values.map { |g| line_for(g, table, licence, pricing, currency, rates) }
        end

        def line_for(g, table, licence, pricing, currency = 'GBP', rates = nil)
          row = table.by_code[g[:part_code]]
          unit_weight = row && row.weighed? ? row.weight : nil
          status =
            if row.nil? then 'NOT IN TABLE'
            elsif row.rule != g[:rule] then 'RULE MISMATCH'
            elsif unit_weight then 'OK'
            else 'UNWEIGHTED'
            end
          unit_weight = nil unless status == 'OK'
          qty = g[:rule] == 'each' ? g[:qty].round : g[:qty].round(3)
          gbp = pricing.lookup(g[:part_code], licence)
          gbp = row.price_gbp if gbp.nil? && row && row.respond_to?(:price_gbp)
          price = shown_price(gbp, currency, rates)
          unit_case = row && row.respond_to?(:case_fill) ? row.case_fill : nil
          line_case = unit_case.nil? ? nil : (unit_case.to_f * qty).round(4)
          graphic = graphic_figures(row, g, currency, rates)
          {
            part_code: g[:part_code],
            part_no: row ? row.supplier_part_no.to_s : '',
            product: row ? (row.product.empty? ? g[:product] : row.product) : g[:product],
            rule: g[:rule],
            unit: UNITS[g[:rule]] || 'ea',
            qty: qty,
            unit_weight_kg: unit_weight,
            total_weight_kg: unit_weight ? (unit_weight * g[:qty]).round(3) : nil,
            status: status,
            level: 'module',
            notes: row ? row.notes : '',
            table_index: row ? row.index : nil,
            unit_price: price,
            line_price: price ? (price * g[:qty]).round(2) : nil,
            case_fill: unit_case,
            line_case_fill: line_case
          }.merge(graphic)
        end

        # Graphic price and weight stay off the module price and module weight.
        # n/a in one graphic column adds nothing for that column. A number in the
        # other column still counts. Blank is not entered, so it is not zero.
        # Wave, Ripple, and ISObar multiply the typed graphic figures by drops.
        # Fabric and Lumen keep the typed graphic figures on the module row.
        # Those typed Fabric graphic prices already match the sheet totals.
        def graphic_figures(row, g, currency, rates)
          unit_name = g[:graphic_unit]
          qty = g[:graphic_qty]
          gw = row && row.respond_to?(:graphic_weight) ? row.graphic_weight : nil
          gp = row && row.respond_to?(:graphic_price) ? row.graphic_price : nil
          weight = gw.is_a?(Numeric) ? gw : nil
          unit_price = gp.is_a?(Numeric) ? shown_price(gp, currency, rates) : nil
          if unit_name.nil? && weight.nil? && unit_price.nil?
            return {
              graphic_unit: (gw == :na || gp == :na) ? 'n/a' : '',
              graphic_qty: nil,
              graphic_weight: gw == :na ? 'n/a' : nil,
              graphic_total_weight_kg: nil,
              graphic_price: gp == :na ? 'n/a' : nil,
              graphic_line_price: nil,
              graphic_area_m2: nil,
              graphic_area_kind: nil,
              graphics_area: line_graphics_area(row, g[:qty])
            }
          end
          measure = unit_name ? qty.to_f : nil
          # Graphics qty for Fabric and Lumen is the agreed sheet area when
          # the sheet has one. A measured 0.002 m2 thickness is not used.
          if unit_name.to_s == 'm2'
            sheet = sheet_graphics_area(row)
            measure = sheet.to_f * g[:qty].to_f if sheet.is_a?(Numeric)
          end
          per_module = fabric_or_lumen_graphic?(row, g)
          factor = if per_module
                     g[:qty].to_f
                   else
                     measure
                   end
          area = graphic_area_m2(row, g, unit_name, measure)
          {
            graphic_unit: unit_name || '',
            graphic_qty: measure.nil? ? nil : (unit_name == 'drops' ? measure.round : measure.round(3)),
            graphic_weight: gw == :na ? 'n/a' : weight,
            graphic_total_weight_kg: weight && factor ? (weight * factor).round(3) : nil,
            graphic_price: gp == :na ? 'n/a' : unit_price,
            graphic_line_price: unit_price && factor ? (unit_price * factor).round(2) : nil,
            graphic_area_m2: area,
            graphic_area_kind: area_rate_kind(row, g),
            graphics_area: line_graphics_area(row, g[:qty])
          }
        end

        # The Parts List graphics area column is the sheet graphics_area.
        # Blank and n/a stay as they are. No area is invented.
        def sheet_graphics_area(row)
          return nil unless row && row.respond_to?(:graphics_area)
          area = row.graphics_area
          return 'n/a' if area == :na
          area.is_a?(Numeric) ? area : nil
        end

        # One line shows the total graphics area for that quantity.
        # One starter at 1.816 stays 1.816. Six extensions at 1.816 show 10.896.
        def line_graphics_area(row, qty)
          area = sheet_graphics_area(row)
          return area unless area.is_a?(Numeric)
          (area.to_f * qty.to_f).round(3)
        end

        # Square metres for the second graphics total. Typed graphic prices stay.
        # The area comes from the sheet graphics_area. Wave and Ripple multiply
        # by the drop count. Fabric and Lumen multiply by the module quantity.
        # A blank sheet area is not replaced with a measured or invented area.
        def graphic_area_m2(row, g, unit_name, measure)
          return nil if unit_name.nil? || unit_name.to_s == 'n/a'
          area = row && row.respond_to?(:graphics_area) ? row.graphics_area : nil
          return nil unless area.is_a?(Numeric)
          code = g[:part_code].to_s
          if unit_name.to_s == 'drops'
            if code.include?('DOUBLE-SIDED')
              (area.to_f * g[:qty].to_f).round(3)
            elsif measure
              (area.to_f * measure.to_f).round(3)
            else
              (area.to_f * g[:qty].to_f).round(3)
            end
          else
            (area.to_f * g[:qty].to_f).round(3)
          end
        end

        def area_rate_kind(row, g)
          product = (row && row.product.to_s)
          product = g[:product].to_s if product.nil? || product.empty?
          code = g[:part_code].to_s
          return nil if CASE_PARTS.value?(code)
          return 'wave_ripple' if product == 'Wave' || product == 'Ripple' ||
                                  code.start_with?('WAVE-', 'RIPPLE-')
          return 'fabric_lumen' if product == 'Fabric' || product == 'Lumen' ||
                                   code.start_with?('FABRIC-', 'LUMEN-')
          nil
        end

        def area_graphic_totals(lines, gfx_rates, currency, rates)
          rollable = 0.0
          fabric = 0.0
          rollable_any = false
          fabric_any = false
          Array(lines).each do |line|
            area = line[:graphic_area_m2]
            next unless area.is_a?(Numeric) && area.positive?
            kind = line[:graphic_area_kind].to_s
            if kind == 'wave_ripple'
              rollable += area.to_f
              rollable_any = true
            elsif kind == 'fabric_lumen'
              fabric += area.to_f
              fabric_any = true
            end
          end
          rollable_m2 = rollable_any ? rollable.round(3) : nil
          fabric_m2 = fabric_any ? fabric.round(3) : nil
          price = nil
          rr = gfx_rates['wave_ripple']
          fr = gfx_rates['fabric_lumen']
          if rollable_m2 && rr.is_a?(Numeric)
            price = (price || 0.0) + rollable_m2 * rr.to_f
          end
          if fabric_m2 && fr.is_a?(Numeric)
            price = (price || 0.0) + fabric_m2 * fr.to_f
          end
          {
            rollable_m2: rollable_m2,
            fabric_m2: fabric_m2,
            price: price.nil? ? nil : shown_price(price, currency, rates)
          }
        end

        def fabric_or_lumen_graphic?(row, g)
          product = (row && row.product.to_s) || g[:product].to_s
          code = g[:part_code].to_s
          return false if code.include?('COUNTER')
          product == 'Fabric' || product == 'Lumen' || code.start_with?('FABRIC-', 'LUMEN-MODULE')
        end

        # One case_fill is the fraction of one carry case used by one item.
        # 0.4 is four tenths of a case. The Wave and Fabric totals round up.
        def case_pieces(g)
          cuts = g[:cuts]
          return cuts.values.sum if cuts && !cuts.empty?
          g[:qty].to_f
        end

        def carry_cases_from(total_fill)
          return nil if total_fill.nil?
          return 0 if total_fill.to_f <= 0
          n = ((total_fill.to_f * 10_000).round) / 10_000.0
          n.ceil
        end

        # Wave hardware packs in the standard Wave case. Fabric hardware packs
        # in the extra long Fabric case. Wave graphics pack in tubes of 8.
        # Lumen and Ripple come in their own cases, so they add no case line.
        # A blank or zero fill does not invent a case.
        CASE_PARTS = {
          'Wave' => 'WAVE-CASE-STANDARD',
          'Fabric' => 'FABRIC-CASE-EXTRA-LONG',
          'Graphics' => 'GRAPHICS-TUBE'
        }.freeze
        GRAPHICS_PER_TUBE = 8

        def case_part_lines(lines, table, licence, pricing, currency, rates)
          wanted = [
            ['Wave', 'WAVE-CASE-STANDARD', carry_cases_from(sum_case_fill(lines, 'Wave'))],
            ['Fabric', 'FABRIC-CASE-EXTRA-LONG', carry_cases_from(sum_case_fill(lines, 'Fabric'))],
            ['Graphics', 'GRAPHICS-TUBE', tubes_from(wave_graphic_count(lines))]
          ]
          wanted.map do |product, code, qty|
            next if qty.nil? || qty <= 0
            line_for(
              {
                part_code: code, product: product,
                rule: 'each', assembly: false, qty: qty.to_f,
                graphic_qty: nil, graphic_unit: nil
              },
              table, licence, pricing, currency, rates
            )
          end.compact
        end

        def sum_case_fill(lines, product)
          fills = Array(lines).select { |l| case_fill_product(l) == product }
                             .map { |l| l[:line_case_fill] }
                             .select { |v| v.is_a?(Numeric) }
          return nil if fills.empty?
          fills.sum
        end

        def case_fill_product(line)
          code = line[:part_code].to_s
          return nil if CASE_PARTS.value?(code)
          product = line[:product].to_s
          return product if product == 'Wave' || product == 'Fabric'
          nil
        end

        def wave_graphic_count(lines)
          Array(lines).select { |l|
            l[:product].to_s == 'Wave' &&
              l[:graphic_unit].to_s == 'drops' &&
              l[:graphic_qty].is_a?(Numeric)
          }.sum { |l| l[:graphic_qty].to_f }
        end

        def tubes_from(count)
          n = count.to_f
          return 0 if n <= 0
          (n / GRAPHICS_PER_TUBE.to_f).ceil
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
            'Part code', 'Part number', 'Product', 'Quantity', 'Unit',
            'Module weight (kg)', 'Module total weight (kg)',
            "Module price (#{code})", "Module total price (#{code})",
            'Graphics', 'Graphics qty', 'Graphics area',
            'Graphics weight', 'Graphics total weight (kg)',
            "Graphics price (#{code})", "Total graphics price (#{code})",
            'Case fill',
            'Status', 'Notes'
          ]
        end

        HEADER = header_row('GBP').freeze

        def fmt(v)
          return '' if v.nil?
          v.is_a?(Float) ? format('%.3f', v).sub(/\.?0+\z/, '') : v.to_s
        end

        # Blank and n/a add nothing. Drops and square metres stay separate.
        def column_totals(lines)
          lines = Array(lines)
          num = lambda do |key, places|
            vals = lines.map { |l| l[key] }.select { |v| v.is_a?(Numeric) }
            vals.empty? ? nil : vals.sum.round(places)
          end
          drops = lines.select { |l| l[:graphic_unit] == 'drops' && l[:graphic_qty].is_a?(Numeric) }
          areas = lines.select { |l| l[:graphic_unit] == 'm2' && l[:graphic_qty].is_a?(Numeric) }
          {
            qty: num.call(:qty, 3),
            unit_weight_kg: num.call(:unit_weight_kg, 3),
            total_weight_kg: num.call(:total_weight_kg, 3),
            unit_price: num.call(:unit_price, 2),
            line_price: num.call(:line_price, 2),
            graphic_drops: drops.empty? ? nil : drops.sum { |l| l[:graphic_qty].to_f }.round(3),
            graphic_m2: areas.empty? ? nil : areas.sum { |l| l[:graphic_qty].to_f }.round(3),
            graphic_weight: num.call(:graphic_weight, 3),
            graphic_total_weight_kg: num.call(:graphic_total_weight_kg, 3),
            graphic_price: num.call(:graphic_price, 2),
            graphic_line_price: num.call(:graphic_line_price, 2),
            graphics_area: num.call(:graphics_area, 3),
            case_fill: nil,
            line_case_fill: num.call(:line_case_fill, 4)
          }
        end

        def graphic_qty_total(totals)
          parts = []
          parts << "#{fmt(totals[:graphic_drops])} drops" if totals[:graphic_drops]
          parts << "#{fmt(totals[:graphic_m2])} m2" if totals[:graphic_m2]
          parts.join('; ')
        end

        def table_rows(rep)
          rows = rep[:lines].map do |l|
            [
              l[:part_code], l[:part_no], l[:product], fmt(l[:qty]), l[:unit],
              fmt(l[:unit_weight_kg]), fmt(l[:total_weight_kg]),
              money(l[:unit_price]), money(l[:line_price]),
              l[:graphic_unit].to_s, fmt(l[:graphic_qty]), cell(l[:graphics_area]),
              cell(l[:graphic_weight]), cell(l[:graphic_total_weight_kg]),
              cell(l[:graphic_price], money: true), cell(l[:graphic_line_price], money: true),
              fmt(l[:line_case_fill]),
              l[:status], l[:notes]
            ]
          end
          rows << totals_row(rep) unless rep[:lines].empty?
          rows
        end

        def totals_row(rep)
          t = rep[:column_totals] || column_totals(rep[:lines])
          [
            'Total', '', '', fmt(t[:qty]), '',
            '', fmt(t[:total_weight_kg]),
            '', money(t[:line_price]),
            '', graphic_qty_total(t), fmt(t[:graphics_area]),
            '', fmt(t[:graphic_total_weight_kg]),
            '', money(t[:graphic_line_price]),
            fmt(t[:line_case_fill]),
            '', ''
          ]
        end

        def summary_rows(rep)
          rows = []
          rows << ['MODULE TOTAL KG', fmt(rep[:total_weight_kg])]
          rows << ['GRAPHICS TOTAL KG', rep[:total_graphic_weight_kg].nil? ? '' : fmt(rep[:total_graphic_weight_kg])]
          cur = rep[:currency].to_s.empty? ? 'GBP' : rep[:currency]
          rows << ["MODULE TOTAL PRICE (#{cur})", rep[:total_price].nil? ? '' : format('%.2f', rep[:total_price])]
          rows << ["TOTAL GRAPHICS PRICE (#{cur})", rep[:total_graphic_price].nil? ? '' : format('%.2f', rep[:total_graphic_price])]
          rows << ["GRAPHICS PRICE FROM AREA (#{cur})", rep[:total_graphic_price_from_area].nil? ? '' : format('%.2f', rep[:total_graphic_price_from_area])]
          rows << ['ROLLABLE GRAPHICS M2', rep[:rollable_graphic_m2].nil? ? '' : fmt(rep[:rollable_graphic_m2])]
          rows << ['FABRIC GRAPHICS M2', rep[:fabric_graphic_m2].nil? ? '' : fmt(rep[:fabric_graphic_m2])]
          rows << ['ROLLABLE GRAPHICS GBP PER M2', rep[:graphics_rate_wave_ripple].nil? ? '' : fmt(rep[:graphics_rate_wave_ripple])]
          rows << ['FABRIC GRAPHICS GBP PER M2', rep[:graphics_rate_fabric_lumen].nil? ? '' : fmt(rep[:graphics_rate_fabric_lumen])]
          rows << ['Currency', cur]
          rows << ['Rate per 1 GBP', cur == 'GBP' ? '1' : fmt(rep[:rate_per_gbp])]
          rows << ['CARRY CASES (rounded up)', rep[:carry_cases].nil? ? '' : rep[:carry_cases].to_s]
          rows << ['Lines weighed', rep[:weighed_count].to_s]
          rows << ['UNWEIGHTED lines (missing weight)', rep[:unweighted_count].to_s]
          rows << ['Parts not in table', rep[:not_in_table_count].to_s]
          rows << ['Parts table', rep[:table_source]]
          rep[:warnings].each { |w| rows << ['WARNING', w] }
          rows
        end

        def money(v)
          return '' if v.nil?
          format('%.2f', v.to_f)
        end

        def cell(v, money: false)
          return 'n/a' if v == :na || v == 'n/a'
          return '' if v.nil?
          money ? money(v) : fmt(v)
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
