# frozen_string_literal: true
# Publish writes one PDF of the current stand.
# Sizes come from the placed instances. The price uses the dealer's currency
# (GBP as entered, EUR and SEK from the yearly rate). Views are drawn here
# from those sizes. No SketchUp screenshot and no outside image service.

require 'zlib'

module ISOframe
  module StandDesigner
    module Parts
      module Publish
        module_function

        BAG_TYPES = %w[starter extension fabric_wall lumen_module ripple_panel].freeze
        PACK_FILE = 'packing.csv'
        PACK_OVERRIDE = 'isoframe_packing.csv'
        VIEW_W = 300
        VIEW_H = 190

        def run!
          return unless defined?(License) && License.require_active!
          model = Sketchup.active_model
          boxes = boxes_from(model)
          types = types_in(model)
          rep = begin
            Parts.report_for_model(model)
          rescue StandardError
            nil
          end
          pdf = document(boxes, summary_for(boxes, types, rep))
          dir = model.path.to_s.empty? ? '' : File.dirname(model.path.to_s)
          base = model.path.to_s.empty? ? 'ISOframe-stand' : File.basename(model.path.to_s, '.*')
          path = UI.savepanel('Publish stand (PDF)', dir, "#{base}.pdf")
          return unless path
          path = "#{path}.pdf" unless File.extname(path).casecmp('.pdf').zero?
          File.binwrite(path, pdf)
          UI.messagebox("Published:\n#{path}")
          true
        rescue StandardError => e
          UI.messagebox("Publish failed:\n#{e.message}")
          false
        end

        def bag_count(types, per = nil)
          step = per.nil? ? modules_per_bag : per.to_f
          step = 1.0 if !step.is_a?(Numeric) || step <= 0
          n = Array(types).count { |t| BAG_TYPES.include?(t.to_s) }
          return 0 if n.zero?
          (n / step).ceil
        end

        def modules_per_bag(model = nil)
          pack = load_pack(model)
          n = pack[:per].to_f
          n.positive? ? n : 1.0
        end

        def bag_note(model = nil)
          load_pack(model)[:note].to_s
        end

        def load_pack(model = nil)
          path = pack_path(model)
          per = 1.0
          note = 'One carry bag for each module or wall.'
          if path && File.file?(path)
            CsvLite.parse(File.read(path, encoding: 'bom|utf-8')).each do |row|
              key = row[0].to_s.strip.downcase
              per = row[1].to_f if key == 'modules_per_bag' && row[1].to_f.positive?
              note = row[1].to_s if key == 'note' && !row[1].to_s.strip.empty?
            end
          end
          { per: per, note: note, source: path.to_s }
        rescue StandardError
          { per: 1.0, note: 'One carry bag for each module or wall.', source: '' }
        end

        def pack_path(model)
          dir = Rates.model_dir(model) if defined?(Rates)
          if dir && !dir.empty?
            cand = File.join(dir, PACK_OVERRIDE)
            return cand if File.file?(cand)
          end
          File.join(File.dirname(__FILE__), PACK_FILE)
        end

        def summary_for(boxes, types, rep, model = nil)
          ext = extents(boxes)
          cur = rep && rep[:currency] ? rep[:currency] : 'GBP'
          rate = rep && rep[:rate_per_gbp] ? rep[:rate_per_gbp] : 1.0
          {
            title: rep && !rep[:title].to_s.empty? ? rep[:title] : 'ISOframe stand',
            currency: cur,
            total_price: rep ? rep[:total_price] : nil,
            rate_per_gbp: rate,
            rates_source: rep ? rep[:rates_source].to_s : '',
            total_weight_kg: rep ? rep[:total_weight_kg] : nil,
            unweighted_count: rep ? rep[:unweighted_count].to_i : 0,
            bags: bag_count(types, modules_per_bag(model)),
            carry_cases: rep ? rep[:carry_cases] : nil,
            case_fill_percent: rep ? rep[:total_case_fill] : nil,
            total_graphic_price: rep ? rep[:total_graphic_price] : nil,
            total_graphic_weight_kg: rep ? rep[:total_graphic_weight_kg] : nil,
            lines: rep ? rep[:lines] : nil,
            column_totals: rep ? rep[:column_totals] : nil,
            bag_note: 'Case fill is the percent of one carry case used by one item. Publish adds those percentages and rounds up.',
            width_mm: ext[:width_mm],
            depth_mm: ext[:depth_mm],
            height_mm: ext[:height_mm]
          }
        end

        def document(boxes, summary = {})
          boxes = Array(boxes)
          ext = extents(boxes)
          summary = {
            title: 'ISOframe stand',
            currency: 'GBP',
            total_price: nil,
            rate_per_gbp: 1.0,
            rates_source: '',
            total_weight_kg: nil,
            unweighted_count: 0,
            bags: 0,
            bag_note: bag_note,
            width_mm: ext[:width_mm],
            depth_mm: ext[:depth_mm],
            height_mm: ext[:height_mm]
          }.merge(summary || {})
          views = [
            ['Front', render(boxes, 'front')],
            ['Side', render(boxes, 'side')],
            ['Isometric', render(boxes, 'iso')]
          ]
          build_pdf(page_plan(boxes, summary), page_views(views), views.map { |(_, img)| img }, parts_page(summary))
        end

        def extents(boxes)
          pts = Array(boxes).flat_map { |box| corners(box) }
          return { width_mm: 0.0, depth_mm: 0.0, height_mm: 0.0 } if pts.empty?
          xs = pts.map { |p| p[0] }
          ys = pts.map { |p| p[1] }
          zs = pts.map { |p| p[2] }
          {
            width_mm: (xs.max - xs.min).round(1),
            depth_mm: (ys.max - ys.min).round(1),
            height_mm: (zs.max - zs.min).round(1)
          }
        end

        def corners(box)
          o = box[:origin] || [0, 0, 0]
          x = box[:x] || [0, 0, 0]
          y = box[:y] || [0, 0, 0]
          z = box[:z] || [0, 0, 0]
          8.times.map do |i|
            vadd(o, (i & 1).zero? ? [0, 0, 0] : x, (i & 2).zero? ? [0, 0, 0] : y, (i & 4).zero? ? [0, 0, 0] : z)
          end
        end

        def types_in(model)
          return [] unless model && model.respond_to?(:active_entities)
          model.active_entities.grep(Sketchup::ComponentInstance).map do |ent|
            next '' unless ent && ent.valid?
            Attributes.get(ent, Constants::KEY_TYPE).to_s
          end
        rescue StandardError
          []
        end

        def boxes_from(model)
          return [] unless model && model.respond_to?(:active_entities)
          model.active_entities.grep(Sketchup::ComponentInstance).filter_map do |ent|
            box_from(ent)
          end
        rescue StandardError
          []
        end

        def box_from(inst)
          return nil unless inst && inst.valid?
          type = Attributes.get(inst, Constants::KEY_TYPE).to_s
          return nil if type == Constants::TYPE_FLOORSPACE
          named = inst.name.to_s.start_with?('ISOframe')
          return nil if type.empty? && !named
          local = local_edges(inst)
          return nil unless local
          {
            name: inst.name.to_s.empty? ? type : inst.name.to_s,
            type: type,
            rgb: colour_for(type),
            origin: local[:origin],
            x: local[:x],
            y: local[:y],
            z: local[:z]
          }
        rescue StandardError
          nil
        end

        def local_edges(inst)
          defn = inst.respond_to?(:definition) ? inst.definition : nil
          bb = defn && defn.respond_to?(:bounds) ? defn.bounds : nil
          tr = inst.transformation
          if bb && !bb.empty? && bb.respond_to?(:min) && bb.respond_to?(:max)
            dx = bb.max.x - bb.min.x
            dy = bb.max.y - bb.min.y
            dz = bb.max.z - bb.min.z
            origin = tr * Geom::Point3d.new(bb.min.x, bb.min.y, bb.min.z)
            return nil if [dx, dy, dz].all? { |n| n.abs < 0.2 }
            return {
              origin: mm_pt(origin),
              x: mm_vec(tr.xaxis, dx),
              y: mm_vec(tr.yaxis, dy),
              z: mm_vec(tr.zaxis, dz)
            }
          end
          world = inst.respond_to?(:bounds) ? inst.bounds : nil
          return nil unless world && world.respond_to?(:min) && world.respond_to?(:max) && !world.empty?
          dx = (world.max.x - world.min.x) * 25.4
          dy = (world.max.y - world.min.y) * 25.4
          dz = (world.max.z - world.min.z) * 25.4
          return nil if [dx, dy, dz].all? { |n| n.abs < 5 }
          {
            origin: [world.min.x * 25.4, world.min.y * 25.4, world.min.z * 25.4],
            x: [dx, 0, 0],
            y: [0, dy, 0],
            z: [0, 0, dz]
          }
        end

        def mm_pt(pt)
          [pt.x.to_f * 25.4, pt.y.to_f * 25.4, pt.z.to_f * 25.4]
        end

        def mm_vec(vec, inches)
          [vec.x.to_f * inches * 25.4, vec.y.to_f * inches * 25.4, vec.z.to_f * inches * 25.4]
        end

        def colour_for(type)
          case type.to_s
          when 'starter', 'extension' then [70, 110, 160]
          when 'fabric_wall' then [176, 96, 72]
          when 'lumen_module' then [214, 176, 64]
          when 'ripple_panel' then [72, 140, 120]
          when 'ripple_link' then [210, 210, 210]
          else [150, 150, 154]
          end
        end

        # ------------------------------------------------------------------
        # Raster views. Each box is its eight corners. No network call.
        # ------------------------------------------------------------------
        def render(boxes, mode)
          w = VIEW_W
          h = VIEW_H
          rgb = Array.new(w * h) { [236, 236, 234] }
          return { w: w, h: h, rgb: rgb } if boxes.empty?
          pts = boxes.flat_map { |box| corners(box) }
          center = [
            pts.map { |p| p[0] }.sum / pts.size,
            pts.map { |p| p[1] }.sum / pts.size,
            pts.map { |p| p[2] }.sum / pts.size
          ]
          radius = pts.map { |p| vlen(vsub(p, center)) }.max.to_f
          radius = 400.0 if radius < 1
          cam = look(mode, center, radius)
          projected = []
          boxes.each do |box|
            cs = corners(box)
            faces_of.each do |idxs|
              tri = idxs.map { |i| project(cs[i], cam) }
              projected << tri
            end
          end
          zs = projected.flatten(1).map { |p| p[2] }
          return { w: w, h: h, rgb: rgb } if zs.empty? || zs.max <= 1
          xs = projected.flatten(1).map { |p| p[0] / p[2] }
          ys = projected.flatten(1).map { |p| p[1] / p[2] }
          span = [xs.max - xs.min, ys.max - ys.min, 1e-6].max
          scale = [w, h].min * 0.72 / span
          ox = (xs.min + xs.max) / 2.0
          oy = (ys.min + ys.max) / 2.0
          faces = []
          boxes.each do |box|
            cs = corners(box)
            faces_of.each_with_index do |idxs, n|
              screen = idxs.map do |i|
                p = project(cs[i], cam)
                [
                  w / 2.0 + (p[0] / p[2] - ox) * scale,
                  h / 2.0 - (p[1] / p[2] - oy) * scale,
                  p[2]
                ]
              end
              faces << [screen, shade(box, n, cam)]
            end
          end
          faces.sort_by! { |screen, _| -screen.map { |p| p[2] }.sum }
          zbuf = Array.new(w * h, 1.0e12)
          faces.each { |screen, col| paint_tri(rgb, zbuf, w, h, screen[0], screen[1], screen[2], col) }
          { w: w, h: h, rgb: rgb }
        end

        def faces_of
          [
            [0, 1, 3], [0, 3, 2],
            [4, 6, 7], [4, 7, 5],
            [0, 4, 5], [0, 5, 1],
            [2, 3, 7], [2, 7, 6],
            [0, 2, 6], [0, 6, 4],
            [1, 5, 7], [1, 7, 3]
          ]
        end

        def look(mode, center, radius)
          dist = radius * 2.8
          eye = case mode.to_s
                when 'side' then vadd(center, [dist, dist * 0.05, dist * 0.35])
                when 'iso' then vadd(center, [dist * 0.85, -dist * 0.85, dist * 0.62])
                else vadd(center, [0.0, -dist, dist * 0.28])
                end
          forward = vnorm(vsub(center, eye))
          up = [0.0, 0.0, 1.0]
          right = vnorm(vcross(forward, up))
          right = [1.0, 0.0, 0.0] if vlen(right) < 1e-6
          up2 = vnorm(vcross(right, forward))
          { eye: eye, forward: forward, right: right, up: up2 }
        end

        def project(pt, cam)
          d = vsub(pt, cam[:eye])
          [vdot(d, cam[:right]), vdot(d, cam[:up]), vdot(d, cam[:forward])]
        end

        def shade(box, face_index, cam)
          base = box[:rgb] || [150, 150, 154]
          # Alternate the two triangles of a face slightly so edges read.
          lift = (face_index / 2).even? ? 1.0 : 0.82
          light = vnorm([-0.3, -0.5, 0.8])
          n = face_normal(box, faces_of[face_index])
          facing = n ? vdot(n, light).abs : 0.6
          k = (0.42 + 0.58 * facing) * lift
          base.map { |c| [(c * k).round, 0].max.clamp(0, 255) }
        end

        def face_normal(box, idxs)
          cs = corners(box)
          a = cs[idxs[0]]
          b = cs[idxs[1]]
          c = cs[idxs[2]]
          vnorm(vcross(vsub(b, a), vsub(c, a)))
        end

        def paint_tri(buf, zbuf, w, h, a, b, c, col)
          area = edge(a, b, c)
          return if area.abs < 0.01
          minx = [[a[0], b[0], c[0]].min.floor, 0].max
          maxx = [[a[0], b[0], c[0]].max.ceil, w - 1].min
          miny = [[a[1], b[1], c[1]].min.floor, 0].max
          maxy = [[a[1], b[1], c[1]].max.ceil, h - 1].min
          return if minx > maxx || miny > maxy
          (miny..maxy).each do |y|
            (minx..maxx).each do |x|
              p = [x + 0.5, y + 0.5]
              w0 = edge(b, c, p)
              w1 = edge(c, a, p)
              w2 = edge(a, b, p)
              next unless w0 * area >= 0 && w1 * area >= 0 && w2 * area >= 0
              z = (a[2] * w0 + b[2] * w1 + c[2] * w2) / area
              i = y * w + x
              next unless z < zbuf[i]
              zbuf[i] = z
              buf[i] = col
            end
          end
        end

        def edge(a, b, c)
          (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        end

        def vadd(*vs)
          [vs.sum { |v| v[0] }, vs.sum { |v| v[1] }, vs.sum { |v| v[2] }]
        end

        def vsub(a, b)
          [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
        end

        def vdot(a, b)
          a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
        end

        def vcross(a, b)
          [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
        end

        def vlen(v)
          Math.sqrt(vdot(v, v))
        end

        def vnorm(v)
          n = vlen(v)
          return nil if n < 1e-9
          [v[0] / n, v[1] / n, v[2] / n]
        end

        # ------------------------------------------------------------------
        # PDF
        # ------------------------------------------------------------------
        def page_plan(boxes, summary)
          lines = []
          lines << text(40, 800, 16, summary[:title].to_s)
          lines << text(40, 778, 10, 'Dimensions in millimetres. Views on the next page are drawn from the model sizes.')
          price = price_line(summary)
          lines << text(40, 756, 12, price)
          rate = rate_line(summary)
          lines << text(40, 740, 10, rate) unless rate.empty?
          weight = summary[:total_weight_kg]
          weight_s = weight.nil? ? 'Total weight: not available' : "Total weight: #{format('%.3f', weight.to_f).sub(/\.?0+\z/, '')} kg"
          weight_s += ' (some parts have no weight yet)' if summary[:unweighted_count].to_i.positive?
          lines << text(40, 722, 12, weight_s)
          note_y = 688
          overall_y = 668
          if summary.key?(:total_graphic_price)
            gfx = summary[:total_graphic_price]
            cur = summary[:currency].to_s
            cur = 'GBP' if cur.empty?
            gfx_s = gfx.nil? ? "Graphics price: not entered (#{cur})" : "Graphics price: #{cur} #{format('%.2f', gfx.to_f)}"
            lines << text(40, 704, 12, gfx_s)
            lines << text(40, 688, 12, cases_line(summary))
            note_y = 674
            overall_y = 656
          else
            lines << text(40, 704, 12, cases_line(summary))
          end
          lines << text(40, note_y, 9, summary[:bag_note].to_s[0, 140])
          lines << text(40, overall_y, 12, "Overall #{num(summary[:width_mm])} wide, #{num(summary[:depth_mm])} deep, #{num(summary[:height_mm])} high")
          y = overall_y - 20
          Array(boxes).first(12).each do |box|
            sx = vlen(box[:x] || [0, 0, 0]).round(0)
            sy = vlen(box[:y] || [0, 0, 0]).round(0)
            sz = vlen(box[:z] || [0, 0, 0]).round(0)
            lines << text(40, y, 9, "#{box[:name]}  #{sx.to_i} x #{sy.to_i} x #{sz.to_i}")
            y -= 12
          end
          lines << plan_commands(boxes, 40, 70, 515, [y - 24, 360].min)
          lines.join
        end

        def cases_line(summary)
          if summary.key?(:carry_cases)
            n = summary[:carry_cases]
            shown = n.nil? ? 'not entered' : n.to_i.to_s
            pct = summary[:case_fill_percent]
            extra = pct.nil? ? '' : " (#{num(pct)}% added, rounded up)"
            "Carry cases: #{shown}#{extra}"
          else
            "Carry bags: #{summary[:bags].to_i}"
          end
        end

        def price_line(summary)
          cur = summary[:currency].to_s
          cur = 'GBP' if cur.empty?
          if summary[:total_price].nil?
            "Price: not entered (#{cur})"
          else
            "Price: #{cur} #{format('%.2f', summary[:total_price].to_f)}"
          end
        end

        def rate_line(summary)
          cur = summary[:currency].to_s.upcase
          return '' if cur.empty? || cur == 'GBP'
          "1 GBP = #{summary[:rate_per_gbp]} #{cur}. Yearly rate, edited apart from the part prices."
        end

        def plan_commands(boxes, left, bottom, width, top)
          pts = boxes.flat_map { |box| corners(box) }
          return '' if pts.empty? || top < bottom + 40
          xs = pts.map { |p| p[0] }
          ys = pts.map { |p| p[1] }
          minx, maxx = xs.min, xs.max
          miny, maxy = ys.min, ys.max
          spanx = [maxx - minx, 1.0].max
          spany = [maxy - miny, 1.0].max
          pad = 36
          avail_w = width - pad * 2
          avail_h = (top - bottom) - pad * 2
          return '' if avail_w < 20 || avail_h < 20
          scale = [avail_w / spanx, avail_h / spany].min
          ox = left + pad + (avail_w - spanx * scale) / 2.0
          oy = bottom + pad + (avail_h - spany * scale) / 2.0
          map = lambda do |p|
            [ox + (p[0] - minx) * scale, oy + (p[1] - miny) * scale]
          end
          out = ["0.6 w", "0 0 0 RG", "0.93 0.93 0.93 rg"]
          boxes.each do |box|
            cs = corners(box)
            quad = [cs[0], cs[1], cs[3], cs[2]].map { |p| map.call(p) }
            out << "0.85 0.85 0.88 rg"
            out << path_poly(quad, true)
          end
          # Overall width under the plan, overall depth at the left.
          x0 = map.call([minx, miny])
          x1 = map.call([maxx, miny])
          y1 = map.call([minx, maxy])
          out << "0 0 0 RG"
          out << "#{fmt_n(x0[0])} #{fmt_n(x0[1] - 16)} m #{fmt_n(x1[0])} #{fmt_n(x0[1] - 16)} l S"
          out << "#{fmt_n(x0[0] - 16)} #{fmt_n(x0[1])} m #{fmt_n(y1[0] - 16)} #{fmt_n(y1[1])} l S"
          out << text(x0[0], x0[1] - 28, 9, "#{num(maxx - minx)} mm")
          out << text(left, (x0[1] + y1[1]) / 2.0, 9, "#{num(maxy - miny)} mm")
          out.join("\n")
        end

        def path_poly(pts, fill)
          return '' if pts.size < 3
          cmd = +"#{fmt_n(pts[0][0])} #{fmt_n(pts[0][1])} m"
          pts[1..].each { |p| cmd << " #{fmt_n(p[0])} #{fmt_n(p[1])} l" }
          cmd << (fill ? ' h B' : ' h S')
          cmd
        end

        def page_views(views)
          lines = [text(40, 800, 14, 'Views drawn from the model')]
          lines << text(40, 784, 9, 'Front, side, and isometric. These are not a SketchUp screenshot.')
          views.each_with_index do |(label, img), i|
            x = 40 + (i % 1) * 0
            y = 560 - i * 250
            lines << text(x, y + img[:h] + 8, 11, label)
            lines << "q #{img[:w]} 0 0 #{img[:h]} #{x} #{y} cm /Im#{i + 1} Do Q"
          end
          lines.join("\n")
        end

        def text(x, y, size, str)
          "BT /F1 #{size} Tf 1 0 0 1 #{fmt_n(x)} #{fmt_n(y)} Tm (#{pdf_esc(str)}) Tj ET"
        end

        def pdf_esc(str)
          str.to_s.encode('Windows-1252', invalid: :replace, undef: :replace).gsub(/[()\\]/) { |c| "\\#{c}" }
        rescue StandardError
          str.to_s.gsub(/[^\x20-\x7e]/, '?').gsub(/[()\\]/) { |c| "\\#{c}" }
        end

        def num(v)
          format('%.1f', v.to_f).sub(/\.0\z/, '')
        end

        def fmt_n(n)
          format('%.2f', n.to_f)
        end

        def parts_page(summary)
          rows = Array(summary[:lines])
          return nil if rows.empty?
          cur = summary[:currency].to_s
          cur = 'GBP' if cur.empty?
          totals = summary[:column_totals]
          totals = Report.column_totals(rows) if totals.nil? && defined?(Report)
          cols = parts_columns(cur)
          lines = []
          lines << text(24, 560, 14, 'Parts')
          lines << text(24, 544, 8, 'Totals sit under each column. Blank and n/a add nothing. Drops and m2 are not added together.')
          cols.each { |col| lines << text(col[0], 526, 6, col[1]) }
          y = 512
          shown = rows.first(42)
          shown.each do |row|
            parts_cells(row, cur).each_with_index do |value, i|
              lines << text(cols[i][0], y, 6, value.to_s[0, cols[i][2]])
            end
            y -= 10
          end
          if rows.size > shown.size
            lines << text(24, y, 8, "#{rows.size - shown.size} more lines are in the Parts List.")
            y -= 12
          end
          y -= 4
          lines << text(24, y, 8, 'Total')
          parts_total_cells(totals, summary).each_with_index do |value, i|
            next if i.zero?
            lines << text(cols[i][0], y, 7, value.to_s[0, cols[i][2]])
          end
          y -= 16
          cases = summary[:carry_cases]
          case_note = cases.nil? ? 'Carry cases: not entered' : "Carry cases (rounded up): #{cases.to_i}"
          lines << text(24, [y, 28].max, 9, case_note)
          lines.join("\n")
        end

        def parts_columns(cur)
          [
            [20, 'Code', 14],
            [100, 'Part number', 16],
            [186, 'Qty', 6],
            [214, 'Mod kg', 8],
            [252, 'Total kg', 8],
            [296, "Price #{cur}", 8],
            [342, 'Total price', 10],
            [396, 'Gfx', 6],
            [424, 'Gfx qty', 12],
            [492, 'Gfx kg', 8],
            [532, 'Gfx total kg', 10],
            [590, 'Gfx price', 8],
            [638, 'Total gfx price', 10],
            [708, 'Fill %', 6],
            [746, 'Line fill', 10]
          ]
        end

        def parts_cells(row, _cur)
          kind = row[:graphic_unit].to_s
          gqty = if kind == 'n/a'
                   'n/a'
                 elsif row[:graphic_qty].nil?
                   ''
                 else
                   row[:graphic_qty].to_s
                 end
          [
            row[:part_code],
            row[:part_no].to_s,
            row[:qty],
            price_cell(row[:unit_weight_kg]),
            price_cell(row[:total_weight_kg]),
            price_cell(row[:unit_price]),
            price_cell(row[:line_price]),
            kind,
            gqty,
            price_cell(row[:graphic_weight]),
            price_cell(row[:graphic_total_weight_kg]),
            price_cell(row[:graphic_price]),
            price_cell(row[:graphic_line_price]),
            price_cell(row[:case_fill]),
            price_cell(row[:line_case_fill])
          ]
        end

        def parts_total_cells(totals, summary)
          totals ||= {}
          bits = []
          bits << "#{fmt_plain(totals[:graphic_drops])} drops" if totals[:graphic_drops]
          bits << "#{fmt_plain(totals[:graphic_m2])} m2" if totals[:graphic_m2]
          fill = totals[:line_case_fill].nil? ? '' : format('%.2f', totals[:line_case_fill].to_f)
          cases = summary[:carry_cases]
          fill = "#{fill} (#{cases} cases)" if cases && !fill.empty?
          [
            'Total',
            '',
            fmt_plain(totals[:qty]),
            fmt_plain(totals[:unit_weight_kg]),
            fmt_plain(totals[:total_weight_kg]),
            money_cell(totals[:unit_price]),
            money_cell(totals[:line_price]),
            '',
            bits.join('; '),
            fmt_plain(totals[:graphic_weight]),
            fmt_plain(totals[:graphic_total_weight_kg]),
            money_cell(totals[:graphic_price]),
            money_cell(totals[:graphic_line_price]),
            fmt_plain(totals[:case_fill]),
            fill
          ]
        end

        def fmt_plain(v)
          return '' if v.nil?
          format('%.3f', v.to_f).sub(/\.?0+\z/, '')
        end

        def money_cell(v)
          return '' if v.nil?
          format('%.2f', v.to_f)
        end

        def price_cell(v)
          return 'n/a' if v == :na || v == 'n/a'
          return '' if v.nil?
          format('%.2f', v.to_f)
        end

        def build_pdf(plan_stream, view_stream, images, parts_stream = nil)
          imgs = images.each_with_index.map { |img, i| image_object(img, i) }
          parts = parts_stream && !parts_stream.to_s.empty?
          if parts
            # 1 catalog, 2 pages, 3 plan page, 4 views page, 5 parts page, 6 font,
            # 7 plan, 8 views, 9 parts, then images.
            xobjects = (1..imgs.size).map { |i| "/Im#{i} #{9 + i} 0 R" }.join(' ')
            objects = []
            objects << '<< /Type /Catalog /Pages 2 0 R >>'
            objects << '<< /Type /Pages /Kids [3 0 R 4 0 R 5 0 R] /Count 3 >>'
            objects << '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 7 0 R /Resources << /Font << /F1 6 0 R >> >> >>'
            objects << "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 8 0 R /Resources << /Font << /F1 6 0 R >> /XObject << #{xobjects} >> >> >>"
            objects << '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 842 595] /Contents 9 0 R /Resources << /Font << /F1 6 0 R >> >> >>'
            objects << '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'
            objects << stream_object(plan_stream)
            objects << stream_object(view_stream)
            objects << stream_object(parts_stream)
          else
            # 1 catalog, 2 pages, 3 page1, 4 page2, 5 font, 6 plan, 7 views, then images
            xobjects = (1..imgs.size).map { |i| "/Im#{i} #{7 + i} 0 R" }.join(' ')
            objects = []
            objects << '<< /Type /Catalog /Pages 2 0 R >>'
            objects << '<< /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 >>'
            objects << '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 6 0 R /Resources << /Font << /F1 5 0 R >> >> >>'
            objects << "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 7 0 R /Resources << /Font << /F1 5 0 R >> /XObject << #{xobjects} >> >> >>"
            objects << '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'
            objects << stream_object(plan_stream)
            objects << stream_object(view_stream)
          end
          imgs.each { |body| objects << body }
          assemble(objects)
        end

        def image_object(img, _index)
          raw = +''.b
          img[:rgb].each do |px|
            raw << (px[0].to_i.clamp(0, 255).chr(Encoding::BINARY))
            raw << (px[1].to_i.clamp(0, 255).chr(Encoding::BINARY))
            raw << (px[2].to_i.clamp(0, 255).chr(Encoding::BINARY))
          end
          packed = Zlib::Deflate.deflate(raw)
          "<< /Type /XObject /Subtype /Image /Width #{img[:w]} /Height #{img[:h]} " \
            "/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /Length #{packed.bytesize} >>\n" \
            "stream\n#{packed}\nendstream"
        end

        def stream_object(text)
          data = text.to_s.b
          "<< /Length #{data.bytesize} >>\nstream\n#{data}\nendstream"
        end

        def assemble(objects)
          out = "%PDF-1.4\n".b
          offsets = []
          objects.each_with_index do |body, i|
            offsets << out.bytesize
            out << "#{i + 1} 0 obj\n".b
            out << body.b
            out << "\nendobj\n".b
          end
          xref = out.bytesize
          out << "xref\n0 #{objects.size + 1}\n".b
          out << "0000000000 65535 f \n".b
          offsets.each { |off| out << format("%010d 00000 n \n", off).b }
          out << "trailer\n<< /Size #{objects.size + 1} /Root 1 0 R >>\nstartxref\n#{xref}\n%%EOF\n".b
          out
        end
      end
    end
  end
end
