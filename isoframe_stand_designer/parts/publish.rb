# frozen_string_literal: true
# Publish writes one PDF of the current stand.
# Sizes come from the placed instances. The price uses the dealer's currency
# (GBP as entered, EUR and SEK from the yearly rate). Front, Side, and
# Isometric, and Plan are SketchUp pictures of the stand: PNG, slightly grey
# background, shadows off, anti-alias on, large enough for print. The floor
# stays visible. Only the actual floor is dimensioned. Plan, Front, Side,
# and Isometric each sit on their own page, then the parts table.

require 'zlib'
require 'tmpdir'
require 'fileutils'

module ISOframe
  module StandDesigner
    module Parts
      module Publish
        module_function

        BAG_TYPES = %w[starter extension fabric_wall lumen_module ripple_panel].freeze
        PACK_FILE = 'packing.csv'
        PACK_OVERRIDE = 'isoframe_packing.csv'
        VIEW_W = 3000
        VIEW_H = 2000
        PAGE_W = 842.0
        PAGE_H = 595.0
        GREY_RGB = [214, 214, 214].freeze
        RENDER_KEYS = %w[
          BackgroundColor DrawGround DrawHorizon DisplayFog DisplaySketchAxes
          DisplayInstanceAxes DisplayWatermarks Texture SkyColor GroundColor
        ].freeze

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
          dir = model.path.to_s.empty? ? '' : File.dirname(model.path.to_s)
          base = model.path.to_s.empty? ? 'ISOframe-stand' : File.basename(model.path.to_s, '.*')
          path = UI.savepanel('Publish stand (PDF)', dir, "#{base}.pdf")
          return unless path
          path = "#{path}.pdf" unless File.extname(path).casecmp('.pdf').zero?
          pictures = capture_views!(model)
          floor = floor_size(model)
          summary = summary_for(boxes, types, rep)
          summary[:floor_width_mm] = floor[:width_mm] if floor
          summary[:floor_depth_mm] = floor[:depth_mm] if floor
          pdf = document(boxes, summary, pictures)
          File.binwrite(path, pdf)
          pngs = save_pngs!(path, pictures)
          UI.messagebox("Published:\n#{path}\n\nPictures:\n#{pngs.join("\n")}")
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
            case_fill_percent: nil,
            total_graphic_price: rep ? rep[:total_graphic_price] : nil,
            total_graphic_price_from_area: rep ? rep[:total_graphic_price_from_area] : nil,
            total_graphic_weight_kg: rep ? rep[:total_graphic_weight_kg] : nil,
            graphic_drops: rep && rep[:column_totals] ? rep[:column_totals][:graphic_drops] : nil,
            graphic_m2: rep && rep[:column_totals] ? rep[:column_totals][:graphic_m2] : nil,
            lines: rep ? rep[:lines] : nil,
            column_totals: rep ? rep[:column_totals] : nil,
            bag_note: 'Wave case fill rounds up to standard cases. Fabric case fill rounds up to extra long cases. Each graphics tube holds 8 Wave graphics.',
            width_mm: ext[:width_mm],
            depth_mm: ext[:depth_mm],
            height_mm: ext[:height_mm]
          }
        end

        def document(boxes, summary = {}, views = nil)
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
          views = fallback_views if views.nil? || views.empty?
          build_pdf(views, parts_page(summary), summary)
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
        # SketchUp pictures. Plan, Front, Side, and Isometric of the real stand.
        # ------------------------------------------------------------------
        def fallback_views
          [
            ['Plan', blank_view],
            ['Front', blank_view],
            ['Side', blank_view],
            ['Isometric', blank_view]
          ]
        end

        def blank_view
          w = 8
          h = 6
          pixel = GREY_RGB.map(&:chr).join.b
          { w: w, h: h, raw: (pixel * (w * h)) }
        end

        def capture_views!(model)
          view = model && model.respond_to?(:active_view) ? model.active_view : nil
          raise 'SketchUp view is not available' unless view
          box = stand_box(model)
          raise 'Place the stand first, then Publish.' unless box
          saved = save_view_state(model, view)
          dir = Dir.mktmpdir('isoframe-publish')
          begin
            apply_publish_look!(model)
            hide_helpers!(model, saved)
            add_publish_dimensions!(model, box, saved)
            shots = []
            [
              ['Plan', 'top', 'plan.png'],
              ['Front', 'front', 'front.png'],
              ['Side', 'side', 'side.png'],
              ['Isometric', 'iso', 'isometric.png']
            ].each do |label, mode, name|
              aim_camera!(view, box, mode)
              view.invalidate if view.respond_to?(:invalidate)
              view.refresh if view.respond_to?(:refresh)
              path = File.join(dir, name)
              ok = view.write_image(
                filename: path,
                width: VIEW_W,
                height: VIEW_H,
                antialias: true,
                compression: 1.0,
                transparent: false
              )
              raise "Could not save the #{label} picture" unless ok && File.file?(path)
              png = File.binread(path)
              img = png_image(png)
              img[:png] = png
              img[:file] = name
              shots << [label, img]
            end
            shots
          ensure
            restore_view_state!(model, view, saved)
            FileUtils.remove_entry(dir) if dir && File.directory?(dir)
          end
        end

        def save_pngs!(pdf_path, pictures)
          dir = File.dirname(pdf_path)
          base = File.basename(pdf_path, '.*')
          Array(pictures).map do |label, img|
            name = case label.to_s
                   when 'Front' then "#{base}-front.png"
                   when 'Side' then "#{base}-side.png"
                   when 'Plan' then "#{base}-plan.png"
                   else "#{base}-isometric.png"
                   end
            out = File.join(dir, name)
            File.binwrite(out, img[:png]) if img[:png]
            out
          end
        end

        def stand_box(model)
          return nil unless model && model.respond_to?(:active_entities)
          pts = []
          model.active_entities.each do |ent|
            next unless ent && ent.valid?
            next if dimension_entity?(ent)
            next unless stand_piece?(ent) || floorspace?(ent)
            add_bounds!(pts, ent)
          end
          return nil if pts.empty?
          xs = pts.map { |p| p[0] }
          ys = pts.map { |p| p[1] }
          zs = pts.map { |p| p[2] }
          {
            minx: xs.min, maxx: xs.max,
            miny: ys.min, maxy: ys.max,
            minz: zs.min, maxz: zs.max
          }
        rescue StandardError
          nil
        end

        def stand_piece?(ent)
          return false unless ent.respond_to?(:bounds)
          return true if defined?(Sketchup::ComponentInstance) && ent.is_a?(Sketchup::ComponentInstance)
          return true if defined?(Sketchup::Group) && ent.is_a?(Sketchup::Group)
          type = Attributes.get(ent, Constants::KEY_TYPE).to_s
          range = Attributes.get(ent, Constants::KEY_RANGE).to_s
          return true unless type.empty? && range.empty?
          ent.name.to_s.start_with?('ISOframe')
        rescue StandardError
          false
        end

        def helper_entity?(ent)
          dimension_entity?(ent)
        end

        def dimension_entity?(ent)
          named = ent.respond_to?(:name) && ent.name.to_s == 'ISOframe dimension'
          named || Attributes.get(ent, 'isoframe_dimension', '').to_s == '1'
        rescue StandardError
          false
        end

        def floor_size(model)
          group = nil
          if defined?(Floorspace) && Floorspace.respond_to?(:find_group)
            group = Floorspace.find_group(model)
          end
          if group && group.valid? && group.respond_to?(:bounds) && !group.bounds.empty?
            bb = group.bounds
            return {
              minx: bb.min.x, maxx: bb.max.x,
              miny: bb.min.y, maxy: bb.max.y,
              minz: bb.min.z, maxz: bb.max.z,
              width_mm: ((bb.max.x - bb.min.x) * 25.4).round(1),
              depth_mm: ((bb.max.y - bb.min.y) * 25.4).round(1)
            }
          end
          w = Attributes.get(model, Constants::KEY_FLOOR_W)
          d = Attributes.get(model, Constants::KEY_FLOOR_D)
          return nil unless w && d && w.to_f.positive? && d.to_f.positive?
          { width_mm: w.to_f, depth_mm: d.to_f }
        rescue StandardError
          nil
        end

        def add_publish_dimensions!(model, box, saved)
          return unless model && model.respond_to?(:active_entities) && box
          ents = model.active_entities
          saved[:added] ||= []
          gap = 200.mm
          z = box[:minz]
          mark = lambda do |ent|
            return unless ent && ent.valid?
            ent.name = 'ISOframe dimension' if ent.respond_to?(:name=)
            Attributes.set(ent, 'isoframe_dimension', '1')
            saved[:added] << ent
          rescue StandardError
            nil
          end
          mark.call(ents.add_dimension_linear(
            Geom::Point3d.new(box[:minx], box[:miny], box[:minz]),
            Geom::Point3d.new(box[:minx], box[:miny], box[:maxz]),
            Geom::Vector3d.new(-gap, 0, 0)
          ))
          floor = floor_size(model)
          if floor && floor[:minx]
            mark.call(ents.add_dimension_linear(
              Geom::Point3d.new(floor[:minx], floor[:miny], floor[:minz]),
              Geom::Point3d.new(floor[:maxx], floor[:miny], floor[:minz]),
              Geom::Vector3d.new(0, -gap, 0)
            ))
            mark.call(ents.add_dimension_linear(
              Geom::Point3d.new(floor[:maxx], floor[:miny], floor[:minz]),
              Geom::Point3d.new(floor[:maxx], floor[:maxy], floor[:minz]),
              Geom::Vector3d.new(gap, 0, 0)
            ))
          end
        rescue StandardError
          nil
        end

        def floorspace?(ent)
          return true if defined?(Floorspace) && Floorspace.respond_to?(:floorspace_group?) && Floorspace.floorspace_group?(ent)
          Attributes.get(ent, Constants::KEY_TYPE).to_s == Constants::TYPE_FLOORSPACE
        rescue StandardError
          false
        end

        def add_bounds!(pts, ent)
          bb = ent.bounds
          return unless bb && !bb.empty?
          [bb.min.x, bb.max.x].each do |x|
            [bb.min.y, bb.max.y].each do |y|
              [bb.min.z, bb.max.z].each { |z| pts << [x, y, z] }
            end
          end
        rescue StandardError
          nil
        end

        def save_view_state(model, view)
          cam = view.camera
          ro = model.rendering_options
          saved_ro = {}
          RENDER_KEYS.each do |key|
            saved_ro[key] = ro[key]
          rescue StandardError
            nil
          end
          shadows = begin
            model.shadow_info['DisplayShadows']
          rescue StandardError
            nil
          end
          {
            eye: cam.eye,
            target: cam.target,
            up: cam.up,
            perspective: cam.perspective?,
            fov: (cam.fov rescue nil),
            height: (cam.height rescue nil),
            rendering: saved_ro,
            shadows: shadows,
            selection: model.selection.to_a,
            hidden: [],
            added: []
          }
        end

        def apply_publish_look!(model)
          ro = model.rendering_options
          grey = grey_colour
          set_ro(ro, 'BackgroundColor', grey)
          set_ro(ro, 'SkyColor', grey)
          set_ro(ro, 'GroundColor', grey)
          set_ro(ro, 'DrawGround', false)
          set_ro(ro, 'DrawHorizon', false)
          set_ro(ro, 'DisplayFog', false)
          set_ro(ro, 'DisplaySketchAxes', false)
          set_ro(ro, 'DisplayInstanceAxes', false)
          set_ro(ro, 'DisplayWatermarks', false)
          set_ro(ro, 'Texture', true)
          model.shadow_info['DisplayShadows'] = false
        rescue StandardError
          nil
        end

        def set_ro(ro, key, value)
          ro[key] = value
        rescue StandardError
          nil
        end

        def grey_colour
          return Sketchup::Color.new(*GREY_RGB) if defined?(Sketchup::Color)
          GREY_RGB
        end

        def hide_helpers!(model, saved)
          model.selection.clear if model.selection.respond_to?(:clear)
          model.active_entities.each do |ent|
            next unless ent && ent.valid? && helper_entity?(ent)
            saved[:hidden] << [ent, ent.hidden?]
            ent.hidden = true
          end
        rescue StandardError
          nil
        end

        def restore_view_state!(model, view, saved)
          return unless saved
          Array(saved[:added]).each do |ent|
            next unless ent && ent.valid?
            ent.erase! if ent.respond_to?(:erase!)
          rescue StandardError
            nil
          end
          Array(saved[:hidden]).each do |ent, was|
            next unless ent && ent.valid?
            ent.hidden = was
          rescue StandardError
            nil
          end
          if model.selection.respond_to?(:clear)
            model.selection.clear
            Array(saved[:selection]).each do |ent|
              model.selection.add(ent) if ent && ent.valid?
            rescue StandardError
              nil
            end
          end
          ro = model.rendering_options
          (saved[:rendering] || {}).each { |key, value| set_ro(ro, key, value) }
          unless saved[:shadows].nil?
            model.shadow_info['DisplayShadows'] = saved[:shadows]
          end
          cam = Sketchup::Camera.new(saved[:eye], saved[:target], saved[:up])
          cam.perspective = saved[:perspective]
          if saved[:perspective]
            cam.fov = saved[:fov] if saved[:fov]
          elsif saved[:height]
            cam.height = saved[:height]
          end
          view.camera = cam
          view.invalidate if view.respond_to?(:invalidate)
        rescue StandardError
          nil
        end

        def aim_camera!(view, box, mode)
          cx = (box[:minx] + box[:maxx]) / 2.0
          cy = (box[:miny] + box[:maxy]) / 2.0
          cz = (box[:minz] + box[:maxz]) / 2.0
          span = [box[:maxx] - box[:minx], box[:maxy] - box[:miny], box[:maxz] - box[:minz], 1.m].max
          dist = span * 2.4
          target = Geom::Point3d.new(cx, cy, cz)
          up = Geom::Vector3d.new(0, 0, 1)
          eye, perspective = case mode.to_s
                             when 'side'
                               [Geom::Point3d.new(box[:maxx] + dist, cy, cz), false]
                             when 'iso'
                               [Geom::Point3d.new(cx + dist * 0.85, cy - dist * 0.85, cz + dist * 0.62), true]
                             when 'top'
                               up = Geom::Vector3d.new(0, 1, 0)
                               [Geom::Point3d.new(cx, cy, box[:maxz] + dist), false]
                             else
                               [Geom::Point3d.new(cx, box[:miny] - dist, cz), false]
                             end
          camera = Sketchup::Camera.new(eye, target, up)
          camera.perspective = perspective
          camera.height = span * 1.25 unless perspective
          view.camera = camera
          view.zoom_extents if view.respond_to?(:zoom_extents)
        end

        def png_image(data)
          data = data.to_s.b
          raise 'The SketchUp picture is not a PNG' unless data.start_with?("\x89PNG\r\n\x1A\n".b)
          pos = 8
          width = height = bit_depth = color_type = interlace = nil
          idat = +''.b
          while pos + 8 <= data.bytesize
            len = data.byteslice(pos, 4).unpack1('N')
            type = data.byteslice(pos + 4, 4)
            chunk = data.byteslice(pos + 8, len)
            pos += 12 + len
            case type
            when 'IHDR'
              width, height, bit_depth, color_type, _comp, _filt, interlace = chunk.unpack('NNCCCCC')
            when 'IDAT'
              idat << chunk
            when 'IEND'
              break
            end
          end
          raise 'The SketchUp picture could not be read' unless width && height && !idat.empty?
          raise 'The SketchUp picture is not 8-bit' unless bit_depth == 8
          raise 'The SketchUp picture is interlaced' unless interlace.to_i.zero?
          raw = Zlib::Inflate.inflate(idat)
          bpp = png_bpp(color_type)
          rows = png_unfilter(raw, width, height, bpp)
          { w: width, h: height, raw: png_rgb(rows, width, height, color_type, bpp) }
        end

        def png_bpp(color_type)
          case color_type
          when 0 then 1
          when 2 then 3
          when 4 then 2
          when 6 then 4
          else
            raise 'The SketchUp picture uses an unsupported colour type'
          end
        end

        def png_unfilter(raw, width, height, bpp)
          stride = width * bpp
          out = []
          prev = Array.new(stride, 0)
          offset = 0
          height.times do
            filter = raw.getbyte(offset)
            offset += 1
            row = raw.byteslice(offset, stride).bytes
            offset += stride
            recon = Array.new(stride, 0)
            stride.times do |i|
              left = i >= bpp ? recon[i - bpp] : 0
              up = prev[i]
              up_left = i >= bpp ? prev[i - bpp] : 0
              x = row[i]
              recon[i] = case filter
                         when 0 then x
                         when 1 then (x + left) & 255
                         when 2 then (x + up) & 255
                         when 3 then (x + ((left + up) / 2)) & 255
                         when 4 then (x + paeth(left, up, up_left)) & 255
                         else
                           raise 'The SketchUp picture has an unknown PNG filter'
                         end
            end
            out << recon
            prev = recon
          end
          out
        end

        def paeth(a, b, c)
          p = a + b - c
          pa = (p - a).abs
          pb = (p - b).abs
          pc = (p - c).abs
          return a if pa <= pb && pa <= pc
          return b if pb <= pc
          c
        end

        def png_rgb(rows, width, height, color_type, bpp)
          raw = +''.b
          height.times do |y|
            row = rows[y]
            width.times do |x|
              i = x * bpp
              r, g, b, a = case color_type
                           when 0
                             v = row[i]
                             [v, v, v, 255]
                           when 2
                             [row[i], row[i + 1], row[i + 2], 255]
                           when 4
                             v = row[i]
                             [v, v, v, row[i + 1]]
                           else
                             [row[i], row[i + 1], row[i + 2], row[i + 3]]
                           end
              if a < 255
                r = ((r * a) + (GREY_RGB[0] * (255 - a))) / 255
                g = ((g * a) + (GREY_RGB[1] * (255 - a))) / 255
                b = ((b * a) + (GREY_RGB[2] * (255 - a))) / 255
              end
              raw << r.chr << g.chr << b.chr
            end
          end
          raw
        end

        def vadd(*vs)
          [vs.sum { |v| v[0] }, vs.sum { |v| v[1] }, vs.sum { |v| v[2] }]
        end

        def vdot(a, b)
          a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
        end

        def vlen(v)
          Math.sqrt(vdot(v, v))
        end

        # ------------------------------------------------------------------
        # PDF
        # ------------------------------------------------------------------
        def page_plan(boxes, summary)
          lines = []
          lines << text(36, 560, 16, summary[:title].to_s)
          lines << text(36, 542, 10, 'Dimensions in millimetres. Plan, front, side, and isometric views follow on separate pages.')
          price = price_line(summary)
          lines << text(36, 522, 12, price)
          rate = rate_line(summary)
          y = 506
          unless rate.empty?
            lines << text(36, y, 10, rate)
            y -= 16
          end
          weight = summary[:total_weight_kg]
          weight_s = weight.nil? ? 'Total weight: not available' : "Total weight: #{format('%.3f', weight.to_f).sub(/\.?0+\z/, '')} kg"
          weight_s += ' (some parts have no weight yet)' if summary[:unweighted_count].to_i.positive?
          lines << text(36, y, 12, weight_s)
          y -= 18
          if summary.key?(:total_graphic_price)
            gfx = summary[:total_graphic_price]
            cur = summary[:currency].to_s
            cur = 'GBP' if cur.empty?
            gfx_s = gfx.nil? ? "Graphics price: not entered (#{cur})" : "Graphics price: #{cur} #{format('%.2f', gfx.to_f)}"
            lines << text(36, y, 12, gfx_s)
            y -= 16
            area = summary[:total_graphic_price_from_area]
            area_s = area.nil? ? "Graphics price from area: not entered (#{cur})" : "Graphics price from area: #{cur} #{format('%.2f', area.to_f)}"
            lines << text(36, y, 12, area_s)
            y -= 16
          end
          lines << text(36, y, 12, cases_line(summary))
          y -= 16
          gfx_drops = gfx_drops_line(summary)
          unless gfx_drops.empty?
            lines << text(36, y, 12, gfx_drops)
            y -= 16
          end
          lines << text(36, y, 9, 'Prices are exclusive of VAT and delivery. Weights are indicative only.')
          y -= 14
          lines << text(36, y, 9, summary[:bag_note].to_s[0, 140])
          y -= 18
          lines << text(36, y, 12, "Overall #{num(summary[:width_mm])} wide, #{num(summary[:depth_mm])} deep, #{num(summary[:height_mm])} high")
          y -= 16
          if summary[:floor_width_mm] && summary[:floor_depth_mm]
            lines << text(36, y, 12, "Floor #{num(summary[:floor_width_mm])} wide, #{num(summary[:floor_depth_mm])} deep")
            y -= 16
          end
          Array(boxes).first(8).each do |box|
            sx = vlen(box[:x] || [0, 0, 0]).round(0)
            sy = vlen(box[:y] || [0, 0, 0]).round(0)
            sz = vlen(box[:z] || [0, 0, 0]).round(0)
            lines << text(36, y, 9, "#{box[:name]}  #{sx.to_i} x #{sy.to_i} x #{sz.to_i}")
            y -= 12
          end
          lines << plan_commands(boxes, 430, 36, 390, [y + 8, 520].min, summary)
          lines.join("\n")
        end

        def gfx_drops_line(summary)
          totals = summary[:column_totals] || {}
          drops = summary[:graphic_drops]
          drops = totals[:graphic_drops] if drops.nil?
          m2 = summary[:graphic_m2]
          m2 = totals[:graphic_m2] if m2.nil?
          if drops.nil?
            drop_lines = Array(summary[:lines]).select { |l| l[:graphic_unit].to_s == 'drops' && l[:graphic_qty].is_a?(Numeric) }
            drops = drop_lines.empty? ? nil : drop_lines.sum { |l| l[:graphic_qty].to_f }
          end
          if m2.nil?
            area_lines = Array(summary[:lines]).select { |l| l[:graphic_unit].to_s == 'm2' && l[:graphic_qty].is_a?(Numeric) }
            m2 = area_lines.empty? ? nil : area_lines.sum { |l| l[:graphic_qty].to_f }
          end
          bits = []
          bits << "#{fmt_plain(drops)} drops" unless drops.nil?
          bits << "#{fmt_plain(m2)} m2" unless m2.nil?
          return '' if bits.empty?
          "GFX: #{bits.join('; ')}"
        end

        def cases_line(summary)
          if summary.key?(:carry_cases)
            n = summary[:carry_cases]
            shown = n.nil? ? 'not entered' : n.to_i.to_s
            "Carry cases: #{shown}"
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

        def plan_commands(boxes, left, bottom, width, top, summary = {})
          pts = boxes.flat_map { |box| corners(box) }
          floor_w = summary[:floor_width_mm].to_f
          floor_d = summary[:floor_depth_mm].to_f
          if floor_w.positive? && floor_d.positive?
            pts += [[0.0, 0.0, 0.0], [floor_w, floor_d, 0.0]]
          end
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
          if floor_w.positive? && floor_d.positive?
            floor_quad = [[0.0, 0.0], [floor_w, 0.0], [floor_w, floor_d], [0.0, floor_d]].map { |p| map.call(p) }
            out << "0.84 0.84 0.84 rg"
            out << path_poly(floor_quad, true)
            out << "0 0 0 RG"
            fx0 = map.call([0.0, 0.0])
            fx1 = map.call([floor_w, 0.0])
            fy1 = map.call([0.0, floor_d])
            out << "#{fmt_n(fx0[0])} #{fmt_n(fx0[1] - 28)} m #{fmt_n(fx1[0])} #{fmt_n(fx0[1] - 28)} l S"
            out << "#{fmt_n(fx0[0] - 28)} #{fmt_n(fx0[1])} m #{fmt_n(fy1[0] - 28)} #{fmt_n(fy1[1])} l S"
            out << text(fx0[0], fx0[1] - 40, 8, "Floor #{num(floor_w)} mm")
            out << text(left, (fx0[1] + fy1[1]) / 2.0, 8, "Floor #{num(floor_d)} mm")
          end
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

        def page_one_view(label, img, image_index, summary = {})
          lines = [text(28, 568, 14, "#{label} view")]
          caption = 'SketchUp views of the stand. SketchUp picture. Grey background. Actual floor dimensions shown. Shadows off.'
          if summary[:floor_width_mm] && summary[:floor_depth_mm]
            caption = "SketchUp picture. Grey background. Floor #{num(summary[:floor_width_mm])} mm wide, Floor #{num(summary[:floor_depth_mm])} mm deep. Shadows off."
          end
          lines << text(28, 552, 9, caption)
          if label.to_s == 'Plan' && summary[:width_mm] && summary[:height_mm]
            lines << text(28, 540, 8, "Stand #{num(summary[:width_mm])} wide, #{num(summary[:depth_mm])} deep, #{num(summary[:height_mm])} high")
          end
          max_w = 786.0
          max_h = 500.0
          scale = [max_w / img[:w].to_f, max_h / img[:h].to_f].min
          dw = img[:w].to_f * scale
          dh = img[:h].to_f * scale
          x = 28 + (max_w - dw) / 2.0
          y = 36 + (max_h - dh) / 2.0
          lines << "q #{fmt_n(dw)} 0 0 #{fmt_n(dh)} #{fmt_n(x)} #{fmt_n(y)} cm /Im#{image_index} Do Q"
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
          lines << text(24, 534, 8, 'Prices are exclusive of VAT and delivery. Weights are indicative only.')
          cols.each { |col| lines << text(col[0], 518, 6, col[1]) }
          y = 504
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
          lines << text(24, [y, 40].max, 9, case_note)
          y -= 14
          area = summary[:total_graphic_price_from_area]
          cur = summary[:currency].to_s
          cur = 'GBP' if cur.empty?
          area_note = area.nil? ? "Graphics price from area: not entered (#{cur})" : "Graphics price from area: #{cur} #{format('%.2f', area.to_f)}"
          lines << text(24, [y, 26].max, 9, area_note)
          y -= 14
          weight = summary[:total_weight_kg]
          weight_s = weight.nil? ? 'Total weight: not available' : "Total weight: #{format('%.3f', weight.to_f).sub(/\.?0+\z/, '')} kg"
          weight_s += ' (some parts have no weight yet)' if summary[:unweighted_count].to_i.positive?
          lines << text(24, [y, 14].max, 9, weight_s)
          gfx_drops = gfx_drops_line(summary)
          unless gfx_drops.empty?
            y -= 12
            lines << text(24, [y, 8].max, 9, gfx_drops)
          end
          lines.join("\n")
        end

        def parts_columns(cur)
          [
            [20, 'Code', 36],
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
            [746, 'Case fill', 10]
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
            price_cell(row[:line_case_fill])
          ]
        end

        def parts_total_cells(totals, summary)
          totals ||= {}
          bits = []
          bits << "#{fmt_plain(totals[:graphic_drops])} drops" if totals[:graphic_drops]
          bits << "#{fmt_plain(totals[:graphic_m2])} m2" if totals[:graphic_m2]
          [
            'Total',
            '',
            fmt_plain(totals[:qty]),
            '',
            fmt_plain(totals[:total_weight_kg]),
            '',
            money_cell(totals[:line_price]),
            '',
            bits.join('; '),
            '',
            fmt_plain(totals[:graphic_total_weight_kg]),
            '',
            money_cell(totals[:graphic_line_price]),
            fmt_plain(totals[:line_case_fill])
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

        def build_pdf(views, parts_stream = nil, summary = {})
          views = Array(views)
          images = views.map { |(_, img)| img }
          imgs = images.each_with_index.map { |img, i| image_object(img, i) }
          view_streams = views.each_with_index.map { |(label, img), i| page_one_view(label, img, i + 1, summary) }
          parts = parts_stream && !parts_stream.to_s.empty?
          # 1 catalog, 2 pages, then one page object per sheet, then font,
          # then content streams, then images. Drawings first, then the parts table.
          page_count = view_streams.size + (parts ? 1 : 0)
          first_page = 3
          font_id = first_page + page_count
          first_content = font_id + 1
          first_image = first_content + view_streams.size + (parts ? 1 : 0)
          kids = (0...page_count).map { |i| "#{first_page + i} 0 R" }.join(' ')
          objects = []
          objects << '<< /Type /Catalog /Pages 2 0 R >>'
          objects << "<< /Type /Pages /Kids [#{kids}] /Count #{page_count} >>"
          view_streams.each_with_index do |_, i|
            objects << "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 842 595] /Contents #{first_content + i} 0 R /Resources << /Font << /F1 #{font_id} 0 R >> /XObject << /Im#{i + 1} #{first_image + i} 0 R >> >> >>"
          end
          if parts
            parts_content = first_content + view_streams.size
            objects << "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 842 595] /Contents #{parts_content} 0 R /Resources << /Font << /F1 #{font_id} 0 R >> >> >>"
          end
          objects << '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'
          view_streams.each { |stream| objects << stream_object(stream) }
          objects << stream_object(parts_stream) if parts
          imgs.each { |body| objects << body }
          assemble(objects)
        end

        def image_object(img, _index)
          raw = img[:raw]
          if raw.nil?
            raw = +''.b
            Array(img[:rgb]).each do |px|
              raw << (px[0].to_i.clamp(0, 255).chr(Encoding::BINARY))
              raw << (px[1].to_i.clamp(0, 255).chr(Encoding::BINARY))
              raw << (px[2].to_i.clamp(0, 255).chr(Encoding::BINARY))
            end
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
          out = "%PDF-1.4\n%\xE2\xE3\xCF\xD3\n".b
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
