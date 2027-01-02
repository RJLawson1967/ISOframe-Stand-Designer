# frozen_string_literal: true
# Dimensioned views. Saves Plan, Front, Side, and Isometric,
# measures the placed stand, and writes a PDF sheet. Floor area is the
# actual floorspace. If the stand goes past the floor, that extra size is
# not added as a floor dimension. LayOut is not used.

module ISOframe
  module StandDesigner
    module DimensionedViews
      module_function

      SCENE_PLAN = 'ISOframe Plan'
      SCENE_FRONT = 'ISOframe Front'
      SCENE_SIDE = 'ISOframe Side'
      SCENE_ISO = 'ISOframe Isometric'

      def run!
        return false unless License.require_active!
        model = Sketchup.active_model
        box = stand_box(model)
        unless box
          UI.messagebox('Place the stand first, then Dimensioned views.')
          return false
        end
        floor = floor_box(model)
        add_dimensions!(model, box, floor)
        save_scenes!(model, box)
        dir = model.path.to_s.empty? ? '' : File.dirname(model.path.to_s)
        base = model.path.to_s.empty? ? 'ISOframe-stand' : File.basename(model.path.to_s, '.*')
        path = UI.savepanel('Dimensioned views (PDF)', dir, "#{base}-dimensioned-views.pdf")
        return false unless path
        path = "#{path}.pdf" unless File.extname(path).casecmp('.pdf').zero?
        File.binwrite(path, pdf_for(box, floor))
        floor_w = floor ? floor[:width] : box[:width]
        floor_d = floor ? floor[:depth] : box[:depth]
        UI.messagebox(
          "Dimensioned views saved.\n" \
          "Width #{fmt(box[:width])} mm\n" \
          "Depth #{fmt(box[:depth])} mm\n" \
          "Height #{fmt(box[:height])} mm\n" \
          "Floor area #{fmt(floor_w * floor_d)} mm²\n\n#{path}"
        )
        true
      rescue StandardError => e
        UI.messagebox("Dimensioned views failed:\n#{e.message}")
        false
      end

      def stand_box(model)
        return nil unless model && model.respond_to?(:active_entities)
        pts = []
        model.active_entities.each do |ent|
          next unless ent && ent.valid?
          next if floorspace?(ent)
          next unless stand_piece?(ent)
          add_bounds!(pts, ent)
        end
        return nil if pts.empty?
        xs = pts.map(&:x)
        ys = pts.map(&:y)
        zs = pts.map(&:z)
        {
          minx: xs.min, maxx: xs.max,
          miny: ys.min, maxy: ys.max,
          minz: zs.min, maxz: zs.max,
          width: (xs.max - xs.min).to_mm,
          depth: (ys.max - ys.min).to_mm,
          height: (zs.max - zs.min).to_mm
        }
      rescue StandardError
        nil
      end

      def floorspace?(ent)
        return true if defined?(Floorspace) && Floorspace.respond_to?(:floorspace_group?) && Floorspace.floorspace_group?(ent)
        Attributes.get(ent, Constants::KEY_TYPE).to_s == Constants::TYPE_FLOORSPACE
      rescue StandardError
        false
      end

      def stand_piece?(ent)
        return false unless ent.is_a?(Sketchup::ComponentInstance) || ent.is_a?(Sketchup::Group)
        type = Attributes.get(ent, Constants::KEY_TYPE).to_s
        range = Attributes.get(ent, Constants::KEY_RANGE).to_s
        return true unless type.empty? && range.empty?
        ent.name.to_s.start_with?('ISOframe') || ent.name.to_s.include?('storage room')
      rescue StandardError
        false
      end

      def floor_box(model)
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
            width: (bb.max.x - bb.min.x).to_mm,
            depth: (bb.max.y - bb.min.y).to_mm
          }
        end
        w = Attributes.get(model, Constants::KEY_FLOOR_W)
        d = Attributes.get(model, Constants::KEY_FLOOR_D)
        return nil unless w && d && w.to_f.positive? && d.to_f.positive?
        { width: w.to_f, depth: d.to_f }
      rescue StandardError
        nil
      end

      def add_bounds!(pts, ent)
        bb = ent.bounds
        return unless bb && !bb.empty?
        [bb.min.x, bb.max.x].each do |x|
          [bb.min.y, bb.max.y].each do |y|
            [bb.min.z, bb.max.z].each { |z| pts << Geom::Point3d.new(x, y, z) }
          end
        end
      rescue StandardError
        nil
      end

      # SketchUp dimensions on the stand, so Plan, Front, and Side show the sizes.
      def add_dimensions!(model, box, floor = nil)
        return unless model && model.respond_to?(:active_entities)
        clear_dimensions!(model)
        ents = model.active_entities
        gap = 200.mm
        z = box[:minz]
        mark_dimension!(ents.add_dimension_linear(
          Geom::Point3d.new(box[:minx], box[:miny], box[:minz]),
          Geom::Point3d.new(box[:minx], box[:miny], box[:maxz]),
          Geom::Vector3d.new(-gap, 0, 0)
        ))
        if floor && floor[:minx]
          mark_dimension!(ents.add_dimension_linear(
            Geom::Point3d.new(floor[:minx], floor[:miny], floor[:minz] || z),
            Geom::Point3d.new(floor[:maxx], floor[:miny], floor[:minz] || z),
            Geom::Vector3d.new(0, -gap, 0)
          ))
          mark_dimension!(ents.add_dimension_linear(
            Geom::Point3d.new(floor[:maxx], floor[:miny], floor[:minz] || z),
            Geom::Point3d.new(floor[:maxx], floor[:maxy], floor[:minz] || z),
            Geom::Vector3d.new(gap, 0, 0)
          ))
          area = floor[:width].to_f * floor[:depth].to_f
          text = ents.add_text(
            "Floor area #{fmt(area)} mm²",
            Geom::Point3d.new((floor[:minx] + floor[:maxx]) / 2.0, (floor[:miny] + floor[:maxy]) / 2.0, z)
          )
          mark_dimension!(text)
        elsif floor
          area = floor[:width].to_f * floor[:depth].to_f
          text = ents.add_text(
            "Floor area #{fmt(area)} mm²",
            Geom::Point3d.new((box[:minx] + box[:maxx]) / 2.0, (box[:miny] + box[:maxy]) / 2.0, z)
          )
          mark_dimension!(text)
        end
      rescue StandardError
        nil
      end

      def clear_dimensions!(model)
        model.active_entities.to_a.each do |ent|
          next unless ent && ent.valid?
          named = ent.respond_to?(:name) && ent.name.to_s == 'ISOframe dimension'
          next unless named || Attributes.get(ent, 'isoframe_dimension', '').to_s == '1'
          ent.erase! if ent.respond_to?(:erase!)
        end
      rescue StandardError
        nil
      end

      def mark_dimension!(ent)
        return unless ent && ent.valid?
        ent.name = 'ISOframe dimension' if ent.respond_to?(:name=)
        Attributes.set(ent, 'isoframe_dimension', '1')
      rescue StandardError
        nil
      end

      def save_scenes!(model, box)
        view = model.active_view
        return unless view
        cx = (box[:minx] + box[:maxx]) / 2.0
        cy = (box[:miny] + box[:maxy]) / 2.0
        cz = (box[:minz] + box[:maxz]) / 2.0
        span = [box[:maxx] - box[:minx], box[:maxy] - box[:miny], box[:maxz] - box[:minz], 1.m].max
        target = Geom::Point3d.new(cx, cy, cz)
        save_scene!(model, view, SCENE_PLAN, Geom::Point3d.new(cx, cy, box[:maxz] + span), target, Geom::Vector3d.new(0, 1, 0))
        save_scene!(model, view, SCENE_FRONT, Geom::Point3d.new(cx, box[:miny] - span, cz), target, Geom::Vector3d.new(0, 0, 1))
        save_scene!(model, view, SCENE_SIDE, Geom::Point3d.new(box[:maxx] + span, cy, cz), target, Geom::Vector3d.new(0, 0, 1))
        save_scene!(
          model, view, SCENE_ISO,
          Geom::Point3d.new(cx + span * 0.85, cy - span * 0.85, cz + span * 0.62),
          target, Geom::Vector3d.new(0, 0, 1), true
        )
      end

      def save_scene!(model, view, name, eye, target, up, perspective = false)
        camera = Sketchup::Camera.new(eye, target, up)
        camera.perspective = perspective
        view.camera = camera
        page = model.pages[name]
        page ||= model.pages.add(name)
        page.update if page.respond_to?(:update)
        page
      rescue StandardError
        nil
      end

      def pdf_for(box, floor = nil)
        floor_w = floor ? floor[:width] : box[:width]
        floor_d = floor ? floor[:depth] : box[:depth]
        lines = []
        lines << 'BT /F1 16 Tf 40 800 Td (ISOframe dimensioned views) Tj ET'
        lines << "BT /F1 11 Tf 40 778 Td (Overall width #{fmt(box[:width])} mm) Tj ET"
        lines << "BT /F1 11 Tf 40 762 Td (Overall depth #{fmt(box[:depth])} mm) Tj ET"
        lines << "BT /F1 11 Tf 40 746 Td (Overall height #{fmt(box[:height])} mm) Tj ET"
        lines << "BT /F1 11 Tf 40 730 Td (Floor area #{fmt(floor_w * floor_d)} mm2) Tj ET"
        lines << 'BT /F1 9 Tf 40 712 Td (Floor area is the actual floorspace. Stand past the floor is not a floor dimension.) Tj ET'
        lines << view_block('Plan', 40, 560, floor_w, floor_d, "#{fmt(floor_w)} mm", "#{fmt(floor_d)} mm")
        lines << view_block('Front', 40, 360, box[:width], box[:height], "#{fmt(box[:width])} mm", "#{fmt(box[:height])} mm")
        lines << view_block('Side', 40, 180, box[:depth], box[:height], "#{fmt(box[:depth])} mm", "#{fmt(box[:height])} mm")
        lines << view_block('Isometric', 320, 180, box[:width], box[:height], "#{fmt(box[:width])} mm", "#{fmt(box[:height])} mm")
        stream = lines.join("\n")
        objects = []
        objects << '<< /Type /Catalog /Pages 2 0 R >>'
        objects << '<< /Type /Pages /Kids [3 0 R] /Count 1 >>'
        objects << '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>'
        objects << "<< /Length #{stream.bytesize} >>\nstream\n#{stream}\nendstream"
        objects << '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'
        assemble(objects)
      end

      def view_block(title, x, y, wide_mm, tall_mm, wide_label, tall_label)
        wide = wide_mm.to_f
        tall = tall_mm.to_f
        wide = 1.0 if wide < 1.0
        tall = 1.0 if tall < 1.0
        scale = [220.0 / wide, 140.0 / tall].min
        w = wide * scale
        h = tall * scale
        out = []
        out << "BT /F1 12 Tf #{x} #{y + h + 18} Td (#{title}) Tj ET"
        out << "#{x} #{y} #{w} #{h} re S"
        out << "#{x} #{y - 16} m #{x + w} #{y - 16} l S"
        out << "BT /F1 9 Tf #{x} #{y - 28} Td (#{wide_label}) Tj ET"
        out << "#{x - 16} #{y} m #{x - 16} #{y + h} l S"
        out << "BT /F1 9 Tf #{x - 14} #{y + h / 2.0} Td (#{tall_label}) Tj ET"
        out.join("\n")
      end

      def fmt(mm)
        format('%.0f', mm.to_f)
      end

      def assemble(objects)
        out = "%PDF-1.4\n".b
        offsets = []
        objects.each_with_index do |body, i|
          offsets << out.bytesize
          out << "#{i + 1} 0 obj\n".b
          out << body.to_s.b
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
