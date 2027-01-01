# frozen_string_literal: true

module ISOframe::StandDesigner
  module WaveUVBridge

    class PlacementError < StandardError; end
    EPS = 0.01 / 25.4 # inches
    Segment = Struct.new(:face, :a, :b, :top_a, :top_b, :transform, :front) do
      def start_point
        a.transform(transform)
      end

      def end_point
        b.transform(transform)
      end

      def length
        start_point.distance(end_point).to_f
      end
    end

    def fail_with(text)
      raise PlacementError, text
    end

    def container?(entity)
      entity.is_a?(Sketchup::ComponentInstance) || entity.is_a?(Sketchup::Group)
    end

    def close?(a, b)
      a.distance(b).to_f <= EPS
    end

    # Points stay in definition space for position_material. Measure only in model space.
    def segment(face, tr)
      points = face.outer_loop.vertices.map(&:position)
      fail_with('Select a vertical four-corner print face.') unless points.size == 4 && face.loops.size == 1
      a, b, c, d = points.sort_by { |p| p.z.to_f }
      c, d = d, c if Math.hypot(a.x - d.x, a.y - d.y) < Math.hypot(a.x - c.x, a.y - c.y)
      vertical = [[a, c], [b, d]].all? { |p, q| Math.hypot(p.x - q.x, p.y - q.y) <= EPS }
      unless vertical && (a.z - b.z).abs <= EPS && (c.z - d.z).abs <= EPS && c.z - a.z > EPS
        fail_with('The print face needs two level rails and vertical sides in its definition.')
      end
      Segment.new(face, a, b, c, d, tr, true)
    end

    def reverse_segment(s)
      Segment.new(s.face, s.b, s.a, s.top_b, s.top_a, s.transform, s.front)
    end

    def graphic_strip(group, tr)
      faces = group.definition.entities.grep(Sketchup::Face)
      walls = faces.select { |f| f.normal.z.abs < 1e-6 }.map { |f| segment(f, tr) }
      caps, sides = walls.partition { |s| ((s.a.distance(s.b).to_f * 25.4) - 3).abs <= 0.05 }
      fail_with('Unrecognised GraphicHint end caps.') unless caps.size == 2
      seed = Geom::Point3d.new(18.5 / 25.4, 22.5 / 25.4, 0)
      point = sides.flat_map { |s| [s.a, s.b] }.find { |p| Math.hypot(p.x - seed.x, p.y - seed.y) <= EPS }
      fail_with('GraphicHint has an unfamiliar print-side origin.') unless point
      strip = []
      loop do
        hits = sides.select { |s| close?(s.a, point) || close?(s.b, point) }
        break if hits.empty?
        fail_with('Branch in print skin.') unless hits.size == 1
        s = sides.delete(hits.first)
        s = reverse_segment(s) unless close?(s.a, point)
        # Viewed from the higher-Y side at the artwork origin.
        right = (s.b - s.a).cross(s.top_a - s.a)
        s.front = right.dot(s.face.normal) < 0
        strip << s
        point = s.b
      end
      unless strip.size == sides.size && !strip.empty? && caps.any? { |c| close?(c.a, point) || close?(c.b, point) }
        fail_with('GraphicHint skins do not form a matched pair.')
      end
      # Preserve text handedness on a mirrored instance.
      mirrored = tr.xaxis.cross(tr.yaxis).dot(tr.zaxis) < 0
      mirrored ? strip : strip.reverse.map { |s| reverse_segment(s) }
    end

    A = Attributes
    C = Constants
    MAT = 'artwork_mat_name'
    WRAP = 'uv_wrap_material'
    PATH = C::KEY_ARTWORK_PATH

    def uv_pin(face, mat, front, triples)
      states = []
      face.edges.each do |edge|
        next unless edge.valid?
        states << [edge,edge.soft?,edge.smooth?]
        edge.soft = false
        edge.smooth = false
      end
      pins = triples.flat_map { |p,u,v| [p, Geom::Point3d.new(u,v,0)] }
      face.clear_texture_projection(front) if face.texture_projected?(front)
      front ? face.material = mat : face.back_material = mat
      fail_with('Texture pins rejected') unless face.position_material(mat, pins, front)
    ensure
      restore_face_edges(states)
    end

    def uv_material(model, path, name = nil)
      mat = model.materials[name] unless name.to_s.empty?
      return mat if mat && mat.texture
      fail_with('Please select the original image again.') unless File.file?(path)
      mat = model.materials.add('ISOframe Artwork UV')
      mat.texture = path
      fail_with('Texture load failed') unless mat.texture
      mat
    end

    def uv_unique(node)
      fail_with('Unlock the selection first.') if node.locked?
      node.make_unique if node.definition.instances.size > 1
      fail_with('Shared definition') if node.definition.instances.size > 1
    end

    def uv_group(inst)
      fail_with('Unlock the module first.') if inst.locked?
      Geometry.force_unique_definition!(inst)
      groups = inst.definition.entities.select { |e| container?(e) && e.name == Geometry::GROUP_GRAPHIC }
      fail_with('Expected one GraphicHint per bay.') unless groups.size == 1
      uv_unique(groups.first)
      groups.first
    end

    def uv_strip(inst)
      g = uv_group(inst)
      graphic_strip(g, inst.model.edit_transform * inst.transformation * g.transformation)
    end

    def uv_order(mods)
      fail_with('Select a Wave wall.') if mods.empty?
      rows = mods.map { |m| [m,uv_strip(m)] }
      joins = lambda { |a,b| a.last.last.end_point.distance(b.last.first.start_point).to_f <= 0.1.mm }
      starts = rows.reject { |b| rows.any? { |a| joins.call(a,b) } }
      fail_with('Select one touching, open run.') unless starts.size == 1
      sorted = []
      hits = starts
      until rows.empty?
        fail_with('Gap or branch in selection.') unless hits.size == 1
        row = hits.first
        sorted << row
        rows.delete_if { |r| r.equal?(row) }
        hits = rows.select { |b| joins.call(row,b) }
      end
      sorted
    end

    def uv_draw(inst, strip, mat, lo, hi, height)
      group = inst.definition.entities.find { |e| container?(e) && e.name == Geometry::GROUP_GRAPHIC }
      restore_plain_wall_faces!(group.definition.entities.grep(Sketchup::Face), inst.model)
      total = strip.sum(&:length)
      offset = 0.0
      strip.each do |s|
        u = lo + (hi-lo)*offset/total
        offset += s.length
        r = lo + (hi-lo)*offset/total
        v = s.start_point.distance(s.top_a.transform(s.transform)).to_f / height
        uv_pin(s.face,mat,s.front,[[s.a,u,0],[s.b,r,0],[s.top_a,u,v]])
      end
      A.set_many(inst, {MAT=>mat.name, 'artwork_u0'=>lo, 'artwork_u1'=>hi,
                        'artwork_v0'=>0.0, 'artwork_v1'=>strip.first.a.distance(strip.first.top_a).to_f/height,
                        'artwork_panel_h_mm'=>height*25.4})
      strip.size
    end

    def uv_span(mods, mat, path, whole)
      rows = uv_order(mods)
      total = rows.sum { |_,s| s.sum(&:length) }
      height = rows.map { |_,s| s.first.start_point.distance(s.first.top_a.transform(s.first.transform)).to_f }.max
      at = 0.0
      rows.each do |inst,s|
        lo = at/total
        at += s.sum(&:length)
        A.set_many(inst,{PATH=>path,'uv_whole'=>whole})
        uv_draw(inst,s,mat,lo,at/total,height)
      end
      true
    end

    def uv_operation(model, title)
      return false unless model.start_operation(title,true)
      begin
        yield
        model.commit_operation
        true
      rescue StandardError => e
        model.abort_operation
        UI.messagebox(e.message)
        false
      end
    end

    def apply_to_wall!(model, wall_id, image_path)
      ok = uv_operation(model,'ISOframe Apply Artwork') do
        wall = WallGraph.modules_on_wall(model,wall_id)
        sel = SelectionUtil.wave_modules_in_selection(model)
        mods = sel.size > 1 ? sel : wall
        fail_with('Select modules directly on one wall.') unless (sel-wall).empty?
        uv_span(mods,uv_material(model,image_path),image_path,mods.size == wall.size)
      end
      Sketchup.status_text = 'Artwork applied to the Wave run.' if ok
      ok
    end

    def reapply_after_rebuild!(inst)
      return unless inst && inst.valid?
      name = A.get(inst,MAT)
      return super if name.to_s.empty?
      path = A.get(inst,PATH)
      mat = uv_material(inst.model,path,name)
      peers = WallGraph.modules_on_wall(inst.model,A.get(inst,C::KEY_WALL)).select { |i| A.get(i,MAT)==name }
      height = (peers | [inst]).map { |i| height_mm_for(i).to_f.mm.to_f }.max
      targets = (height*25.4-A.get(inst,'artwork_panel_h_mm').to_f).abs > 0.01 ? peers | [inst] : [inst]
      targets.each do |i|
        uv_draw(i,uv_strip(i),mat,A.get(i,'artwork_u0'),A.get(i,'artwork_u1'),height)
      end
      true
    rescue StandardError
      nil
    end

    def reapply_wall!(model, wall_id)
      mods = WallGraph.modules_on_wall(model,wall_id)
      painted = mods.select { |i| !A.get(i,MAT).to_s.empty? }
      return super if painted.empty?
      seed = painted.first
      return false unless painted.all? { |i| A.get(i,'uv_whole') && A.get(i,MAT)==A.get(seed,MAT) }
      path = A.get(seed,PATH)
      uv_span(mods,uv_material(model,path,A.get(seed,MAT)),path,true)
    rescue StandardError
      false
    end

    def clear_selected!
      return false unless License.require_active!
      model = Sketchup.active_model
      mods = model.selection.grep(Sketchup::ComponentInstance).select { |i| SelectionUtil.wave_module?(i) }
      if mods.empty?
        UI.messagebox('Select the Wave modules to clear.')
        return false
      end
      ok = uv_operation(model,'Clear Artwork') do
        mods.each do |i|
          restore_plain_wall_faces!(uv_group(i).definition.entities.grep(Sketchup::Face),model)
          [MAT,PATH,'artwork_u0','artwork_u1','artwork_v0','artwork_v1','artwork_panel_h_mm','uv_whole'].each do |k|
            i.delete_attribute(C::DICT,k)
          end
          WallGraph.modules_on_wall(model,A.get(i,C::KEY_WALL)).each { |p| A.set(p,'uv_whole',false) }
        end
      end
      Sketchup.status_text = "Artwork cleared from #{mods.size} Wave modules." if ok
      ok
    end

    # Recover rails in upright, baked space. Retain native points for the pins.
    def uv_has_apron?(node,depth=0)
      return false if depth>16
      return true if "#{node.name} #{node.definition.name}" =~ /extrude.thin|graphic|apron|keyboard\s*lip/i
      node.definition.entities.any? { |e| container?(e) && uv_has_apron?(e,depth+1) }
    end

    def uv_apron_skip?(node)
      "#{node.name} #{node.definition.name}" =~ /bracket|beam|support|shelf panel|table ?top|keyboard\s*top|keyboard\s*base|table\s*post|adjustable\s*foot|37\s*mm|square\s*profile|\bsree\b|flexibeam|graphic\s*hint/i
    end

    # Walk the Graphic Wrap component already nested in the clicked keyboard table.
    # Do not load or instance a separate wrap SKP.
    def uv_apron_mesh(node,tr,rows,depth=0)
      fail_with('Unexpected nesting.') if depth > 16
      return if depth > 0 && uv_apron_skip?(node)
      uv_unique(node)
      ents = node.is_a?(Sketchup::Group) ? node.entities : node.definition.entities
      ents.each do |e|
        if container?(e)
          uv_apron_mesh(e,tr*e.transformation,rows,depth+1)
        elsif e.is_a?(Sketchup::Face)
          pts = e.outer_loop.vertices.map(&:position)
          world = pts.map { |p| p.transform(tr) }
          z,h = world.map { |p| p.z.to_f }.minmax
          next unless h-z > 20.mm
          next unless world.all? { |p| [h-p.z,p.z-z].min < EPS }
          rows << [e,pts,world,tr,z,h]
        end
      end
    end

    def uv_purge_instanced_wrap!(defn)
      return unless defn && defn.valid?
      defn.entities.to_a.each do |e|
        next unless e.valid? && container?(e)
        marked = false
        begin
          marked = !!e.get_attribute('ISOframe','graphic_wrap_instanced')
        rescue StandardError
          marked = false
        end
        next unless marked || e.name.to_s == 'ISOframe Graphic Keyboard Wrap'
        e.erase! if e.valid?
      end
    end

    def uv_keyboard_apron(node)
      defn = node.definition
      Tables.purge_synthetic_table_graphic_panels!(defn)
      uv_purge_instanced_wrap!(defn)
      hit = Tables.find_keyboard_graphic_wrap_with_transform(defn.entities,0,Geom::Transformation.new)
      fail_with('Keyboard Graphic Wrap missing.') unless hit && hit[0] && hit[0].valid? && hit[1]
      hit
    end

    def uv_mesh(node,tr,table,rows,depth=0)
      fail_with('Unexpected nesting.') if depth > 16
      return if table && depth > 0 && !uv_has_apron?(node)
      uv_unique(node)
      node.definition.entities.each do |e|
        if container?(e)
          next if "#{e.name} #{e.definition.name}" =~ /bracket|beam|support|shelf panel|table ?top/i
          uv_mesh(e,tr*e.transformation,table,rows,depth+1)
        elsif e.is_a?(Sketchup::Face)
          pts = e.outer_loop.vertices.map(&:position)
          world = pts.map { |p| p.transform(tr) }
          z,h = world.map { |p| p.z.to_f }.minmax
          next unless table ? (h-z > 150.mm) : ((h-z-843.mm).abs < 0.8.mm)
          next unless world.all? { |p| [h-p.z,p.z-z].min < EPS }
          rows << [e,pts,world,tr,z,h]
        end
      end
    end

    def uv_key(p)
      [(p.x.to_f*10000).round,(p.y.to_f*10000).round]
    end

    # Counter wrap after Clear. The body is still there; take the upright
    # faces the first paint used, including a wrap nested under a renamed group.
    def uv_counter_wrap_mesh(node,tr,rows,depth=0)
      return if node.nil? || depth > 16
      ents = if node.is_a?(Sketchup::Group)
               node.entities
             elsif node.respond_to?(:definition) && node.definition
               node.definition.entities
             end
      return unless ents
      ents.each do |e|
        next unless e && e.valid?
        if container?(e)
          next if "#{e.name} #{e.definition.name}" =~ /bracket|beam|support|shelf panel|table ?top/i
          uv_counter_wrap_mesh(e,tr*e.transformation,rows,depth+1)
        elsif e.is_a?(Sketchup::Face)
          pts = e.outer_loop.vertices.map(&:position)
          world = pts.map { |p| p.transform(tr) }
          z,h = world.map { |p| p.z.to_f }.minmax
          next unless (h-z) > 400.mm
          next unless world.all? { |p| [h-p.z,p.z-z].min < 2.mm }
          rows << [e,pts,world,tr,z,h]
        end
      end
    end

    def uv_rails(rows)
      edges = {}
      rows.each do |_,_,ps,_,z,_|
        a,b = ps.select { |p| (p.z-z).abs < EPS }.uniq { |p| uv_key(p) }
        next unless b && a.distance(b) > 4.mm
        edges[[uv_key(a),uv_key(b)].sort] = [a,b]
      end
      rails = []
      until edges.empty?
        rail = edges.delete(edges.keys.first)
        2.times do
          loop do
            k = uv_key(rail.last)
            hits = edges.keys.select { |pair| pair.include?(k) }
            break unless hits.size == 1
            rail << edges.delete(hits.first).find { |p| uv_key(p)!=k }
          end
          rail.reverse!
        end
        rails << rail
      end
      rails
    end

    def uv_length(rail)
      rail.each_cons(2).sum { |a,b| a.distance(b).to_f }
    end

    # Cached placement definitions may have just one instance. Force a copy
    # on the clicked instance, never at the model origin, then erase the copy.
    def uv_detach_template(node)
      d = node.definition
      return unless d.name.to_s =~ /\AISOframe (Table|Counter) .+ v\d+( shelf)?\z/
      temp = nil
      if d.instances.size == 1
        parent = node.parent
        ents = (parent && parent.respond_to?(:entities)) ? parent.entities : node.model.entities
        temp = ents.add_instance(d, node.transformation)
        begin
          temp.hidden = true
        rescue StandardError
          nil
        end
      end
      uv_unique(node)
    ensure
      temp.erase! if temp && temp.valid?
    end

    def uv_wrap(node,mat,table)
      uv_detach_template(node)
      rows = []
      uv_unique(node)
      target = node
      transform = Geom::Transformation.new
      keyboard = table && A.get(node,C::KEY_TABLE_KIND).to_s == 'keyboard'
      if keyboard
        target, transform = uv_keyboard_apron(node)
      end
      if keyboard
        uv_apron_mesh(target,transform,rows)
      else
        uv_mesh(target,transform,table,rows)
      end
      # Clear leaves the wrap in place. If the strict height pass misses it,
      # collect the same upright wrap faces and paint those.
      if !table && rows.empty?
        uv_counter_wrap_mesh(target,transform,rows)
      end
      rails = rows.group_by { |r| [r[4],r[5]].map { |x| (x*254).round } }.values.flat_map { |band| uv_rails(band) }
      rail = rails.max_by { |r| uv_length(r) }
      if !table && !(rail && uv_length(rail) > 400.mm)
        rows.clear
        uv_counter_wrap_mesh(target,transform,rows)
        rails = rows.group_by { |r| [r[4],r[5]].map { |x| (x*254).round } }.values.flat_map { |band| uv_rails(band) }
        rail = rails.max_by { |r| uv_length(r) }
      end
      fail_with('No continuous upright wrap found.') unless rail && uv_length(rail) > 400.mm
      closed = uv_key(rail.first)==uv_key(rail.last)
      if closed
        rail.pop
        xmin,xmax = rail.map(&:x).minmax
        rear = rail.map(&:y).max
        rail.rotate!(rail.each_index.min_by { |i| Math.hypot(rail[i].x-(xmin+xmax)/2.0,rail[i].y-rear) })
        rail << rail.first
      end
      # Counter-clockwise seen from above gives viewer-right on the outside.
      area = (rail+[rail.first]).each_cons(2).sum { |a,b| a.x.to_f*b.y.to_f-b.x.to_f*a.y.to_f }
      rail.reverse! if area < 0
      total = uv_length(rail)
      positions = {}
      offset = 0.0
      rail.each_cons(2) do |a,b|
        positions[uv_key(a)] = offset/total
        offset += a.distance(b).to_f
      end
      positions[uv_key(rail.last)] = 1.0 unless closed
      painted = 0
      tr0 = node.model.edit_transform * node.transformation
      mirror = tr0.xaxis.cross(tr0.yaxis).dot(tr0.zaxis)<0
      rows.each do |face,pts,ps,tr,z,h|
        next if (z-rail.first.z).abs > 0.1.mm
        us = ps.map { |p| positions[uv_key(p)] }
        next if us.any?(&:nil?)
        us.map! { |u| u<0.5 ? u+1 : u } if closed && us.max-us.min>0.5
        a,b = us.each_index.minmax_by { |i| us[i] }
        next if us[a]==us[b]
        tangent = ps[b]-ps[a]
        right = tangent.cross(Geom::Vector3d.new(0,0,1))
        normal = (ps[1]-ps[0]).cross(ps[2]-ps[0])
        front = normal.dot(right)>0
        front = !front if (pts[1]-pts[0]).cross(pts[2]-pts[0]).dot(face.normal)<0
        front = !front if tr.xaxis.cross(tr.yaxis).dot(tr.zaxis)<0
        triples = pts.each_index.map { |i| [pts[i],mirror ? 1-us[i] : us[i],(ps[i].z.to_f-z)/(h-z)] }
        uv_pin(face,mat,front,triples.first(3))
        painted += 1
      end
      fail_with('Incomplete wrap. Check the asset version.') if painted < rail.size-1
      painted
    end

    def map_counter_instance!(counter_inst,image_path)
      mat = uv_material(counter_inst.model,image_path)
      A.set(counter_inst,WRAP,mat.name)
      uv_wrap(counter_inst,mat,false)
    end

    def map_table_instance!(table_inst,image_path)
      host = Tables.host_for_table(table_inst)
      mat = uv_material(table_inst.model,image_path)
      [host,table_inst].compact.each { |e| A.set(e,WRAP,mat.name) }
      n = uv_wrap(table_inst,mat,true)
      tex_sz = ([mat.texture.width, mat.texture.height] rescue (mat.texture.size rescue nil))
      @last_table_paint_report = {faces:n,textured:n,material:mat.name,texture_size:tex_sz}
      n
    end

    def reapply_table_instance!(table_inst)
      host = Tables.host_for_table(table_inst)
      name = A.get(table_inst,WRAP) || A.get(host,WRAP)
      return super unless name
      mat = uv_material(table_inst.model,A.get(table_inst,C::KEY_TABLE_ARTWORK_PATH),name)
      A.set(table_inst,WRAP,mat.name)
      uv_wrap(table_inst,mat,true)
    end

    # Lumen and Ripple use the same continuous UV method as a Wave wall:
    # one full-colour material, U windows by surface length, 0..1 pins.
    # The picture is not cropped per module, and the texture is not resized.
    def apply_lumen_artwork!(model, walls, side, path)
      ok = uv_operation(model, side.to_s == 'rear' ? 'Artwork Rear' : 'Artwork Front') do
        apply_lumen_span!(walls, side, path)
      end
      label = side.to_s == 'rear' ? 'rear' : 'front'
      Sketchup.status_text = "Artwork #{label}: one picture across the joined Lumen wall." if ok
      ok
    end

    def apply_lumen_span!(walls, side, path)
      sheet = Products::SheetArtwork
      run = sheet.expand_lumen_run(walls.first.model, Array(walls))
      ordered = sheet.order_walls(run.select { |wall| wall && wall.valid? })
      fail_with('Select a Lumen wall.') if ordered.empty?
      ordered.each { |inst| lumen_unique!(inst, side) }
      ordered = lumen_picture_order(sheet.order_walls(ordered))
      # Same material load as Wave. Do not set the colour after the texture,
      # or SketchUp colourises the picture and washes it pale.
      mat = uv_material(ordered.first.model, path)
      lengths = ordered.map { |inst| lumen_graphic_length(inst, side) }
      total = lengths.sum
      total = 1.0 if total <= 1e-9
      at = 0.0
      ordered.each_with_index do |inst, i|
        lo = at / total
        at += lengths[i]
        hi = at / total
        lumen_draw!(inst, side, mat, lo, hi, path)
      end
      true
    end

    def reapply_lumen_run!(inst)
      return unless inst && inst.valid?
      sheet = Products::SheetArtwork
      return unless sheet.lumen?(inst)
      run = sheet.expand_lumen_run(inst.model, [inst])
      %w[front rear].each do |side|
        painted = run.select { |mod| lumen_side_path(mod, side).to_s != '' }
        next if painted.empty?
        apply_lumen_span!(painted, side, lumen_side_path(painted.first, side))
      end
      true
    rescue StandardError
      nil
    end

    def apply_ripple_artwork!(members, path, side = :front)
      model = members.first.model
      title = side.to_s == 'rear' ? 'Ripple Rear Artwork' : 'Ripple Artwork'
      ok = uv_operation(model, title) do
        apply_ripple_span!(members, path, side)
      end
      Sketchup.status_text = "Ripple artwork: one picture across #{members.size} #{members.size == 1 ? 'panel' : 'panels'}." if ok
      ok
    end

    def apply_ripple_span!(members, path, side = :front)
      ordered = ripple_chain_order(members)
      fail_with('Select a Ripple panel or FlexiLink.') if ordered.empty?
      ordered.each do |inst|
        Products::Ripple.unique_instance!(inst)
        Products::Ripple.unique_nested!(inst.definition)
      end
      ordered = ripple_chain_order(ordered)
      # Same GraphicHint strip and UV pins as a Wave wall.
      # The rear uses that same span, lined up with the front of the run.
      mat = uv_material(ordered.first.model, path)
      rows = ordered.map { |inst| [inst, ripple_run_strip(inst, side, ordered)] }
      total = rows.sum { |_, strip| strip.sum(&:length) }
      total = 1.0 if total <= 1e-9
      height = rows.map { |_, strip| strip.first.start_point.distance(strip.first.top_a.transform(strip.first.transform)).to_f }.max
      at = 0.0
      rows.each do |inst, strip|
        lo = at / total
        at += strip.sum(&:length)
        hi = at / total
        painted = ripple_kit_draw!(inst, mat, lo, hi, path, side, strip, height)
        fail_with('No GraphicHint faces found to paint.') if painted.to_i <= 0
      end
      true
    end

    def ripple_kit_hints(inst, side = :front)
      fail_with('Select a Ripple panel or FlexiLink.') unless inst && inst.valid?
      found = []
      root_tr = inst.model.edit_transform * inst.transformation
      ripple_collect_hints(inst.definition.entities, root_tr, [], found, 0)
      fail_with('Expected a GraphicHint on that Ripple panel.') if found.empty?
      rear = side.to_s == 'rear'
      picked = found.select { |row| row[:rear] == rear }
      picked = found if picked.empty? && !rear && found.size == 1
      fail_with(rear ? 'Expected a rear GraphicHint.' : 'Expected a front GraphicHint.') if picked.empty?
      picked
    end

    def ripple_collect_hints(entities, tr, labels, found, depth)
      return if entities.nil? || depth > 12
      entities.each do |ent|
        next unless container?(ent)
        child = tr * ent.transformation
        name = ent.name.to_s
        defn_name = ent.definition ? ent.definition.name.to_s : ''
        next_labels = labels + [name, defn_name]
        if name == Geometry::GROUP_GRAPHIC
          rear = next_labels.any? { |label| label.to_s =~ /rear/i }
          found << { hint: ent, transform: child, rear: rear }
        else
          ripple_collect_hints(ent.definition.entities, child, next_labels, found, depth + 1)
        end
      end
    end

    def ripple_kit_strip(inst, side = :front)
      hints = ripple_kit_hints(inst, side)
      fail_with('Expected one GraphicHint on that side.') unless hints.size == 1
      hint = hints.first[:hint]
      uv_unique(hint)
      if Products::Ripple.link_instance?(inst)
        # Straight, the FlexiLink graphic is the module front graphic, so the
        # same GraphicHint rules paint it. A bent sheet no longer has that seed.
        begin
          graphic_strip(hint, hints.first[:transform])
        rescue PlacementError
          link_graphic_strip(hint, hints.first[:transform])
        end
      else
        graphic_strip(hint, hints.first[:transform])
      end
    end

    # One rear picture across the joined modules, in the same order as the front.
    def ripple_run_strip(inst, side, ordered)
      strip = ripple_kit_strip(inst, side)
      axis = ordered.first.transformation.xaxis
      strip = ripple_align_strip(strip, axis)
      ripple_paint_side!(strip, inst, side)
      strip
    end

    def ripple_align_strip(strip, axis)
      return strip if strip.nil? || strip.size < 1 || axis.nil?
      start = strip.first.start_point
      finish = strip.last.end_point
      along = (finish.x - start.x) * axis.x + (finish.y - start.y) * axis.y
      return strip if along >= 0.0
      strip.reverse.map { |seg| reverse_segment(seg) }
    end

    # Front paints the viewer side of the module. Rear paints the outward rear.
    # A FlexiLink keeps the print side its own strip already chose.
    def ripple_paint_side!(strip, inst, side)
      return strip unless inst && inst.valid? && strip
      return strip if Products::Ripple.link_instance?(inst)
      axis = inst.transformation.yaxis
      want = side.to_s == 'rear' ? axis : axis.reverse
      strip.each do |seg|
        face = seg.face
        next unless face && face.valid?
        normal = face.normal.transform(seg.transform)
        seg.front = normal.dot(want) >= 0.0
      end
      strip
    end

    # Bent FlexiLink. The print face is the module side, the face that
    # starts on the viewer side of the copied module graphic.
    # A bent print face can drift a fraction off the straight quad. Keep the
    # stored picture on that face instead of dropping the whole strip.
    def bent_print_segment(face, tr)
      segment(face, tr)
    rescue PlacementError
      points = face.outer_loop.vertices.map(&:position)
      return nil unless points.size == 4 && face.loops.size == 1
      a, b, c, d = points.sort_by { |p| p.z.to_f }
      c, d = d, c if Math.hypot(a.x - d.x, a.y - d.y) < Math.hypot(a.x - c.x, a.y - c.y)
      return nil unless (c.z - a.z) > EPS
      Segment.new(face, a, b, c, d, tr, true)
    end

    def link_face_centre(seg)
      Geom::Point3d.new(
        (seg.start_point.x + seg.end_point.x) * 0.5,
        (seg.start_point.y + seg.end_point.y) * 0.5,
        (seg.start_point.z + seg.end_point.z) * 0.5
      )
    end

    # Order the bent print faces along the sheet so one picture runs end to end.
    def order_link_strip(sides)
      return sides if sides.size < 2
      centres = sides.map { |seg| link_face_centre(seg) }
      best = [0, 1]
      best_d = -1.0
      centres.each_index do |i|
        ((i + 1)...centres.size).each do |j|
          d = centres[i].distance(centres[j]).to_f
          if d > best_d
            best_d = d
            best = [i, j]
          end
        end
      end
      origin = centres[best[0]]
      axis = centres[best[1]] - centres[best[0]]
      axis = Geom::Vector3d.new(1, 0, 0) if axis.length < 1.0e-9
      ordered = sides.sort_by do |seg|
        centre = link_face_centre(seg)
        (centre.x - origin.x) * axis.x + (centre.y - origin.y) * axis.y
      end
      ordered.each_with_index.map do |seg, index|
        nxt = ordered[index + 1]
        prev = ordered[index - 1] if index > 0
        target = nxt ? link_face_centre(nxt) : link_face_centre(prev)
        start_d = seg.start_point.distance(target)
        end_d = seg.end_point.distance(target)
        if nxt
          end_d > start_d ? reverse_segment(seg) : seg
        else
          start_d > end_d ? reverse_segment(seg) : seg
        end
      end
    end

    def link_graphic_strip(group, tr)
      faces = group.definition.entities.grep(Sketchup::Face)
      walls = faces.select { |f| f.normal.z.abs < 0.2 }.map { |f| bent_print_segment(f, tr) }.compact
      caps, sides = walls.partition { |s| (s.a.distance(s.b).to_f * 25.4) <= 8.05 }
      fail_with('Unrecognised FlexiLink end caps.') if sides.empty?
      viewer = sides.select { |s| s.face.normal.transform(tr).y < 0 }
      # A bend turns some print faces away from local -Y. Keep the longer skin.
      viewer = sides if viewer.size < (sides.size / 2.0)
      strip = order_link_strip(viewer)
      strip.each do |seg|
        outward = seg.face.normal.transform(tr)
        seg.front = outward.y < 0 || (outward.y.abs < 0.2 && seg.face.normal.y < 0)
      end
      fail_with('No FlexiLink print faces.') if strip.empty?
      strip
    end

    def ripple_kit_draw!(inst, mat, lo, hi, path, side = :front, strip = nil, height = nil)
      strip ||= ripple_kit_strip(inst, side)
      hint = ripple_kit_hints(inst, side).first[:hint]
      restore_plain_wall_faces!(hint.definition.entities.grep(Sketchup::Face), inst.model)
      height ||= strip.first.start_point.distance(strip.first.top_a.transform(strip.first.transform)).to_f
      total = strip.sum(&:length)
      total = 1.0 if total <= 1e-9
      offset = 0.0
      strip.each do |seg|
        u = lo + (hi - lo) * offset / total
        offset += seg.length
        r = lo + (hi - lo) * offset / total
        v = seg.start_point.distance(seg.top_a.transform(seg.transform)).to_f / height
        uv_pin(seg.face, mat, seg.front, [[seg.a, u, 0], [seg.b, r, 0], [seg.top_a, u, v]])
      end
      ripple = Products::Ripple
      A.set_many(inst, {
        ripple::KEY_ART => path.to_s,
        PATH => path.to_s,
        MAT => mat.name,
        'artwork_u0' => lo,
        'artwork_u1' => hi,
        'artwork_v0' => 0.0,
        'artwork_v1' => strip.first.a.distance(strip.first.top_a).to_f / height,
        'artwork_panel_h_mm' => height * 25.4,
        'ripple_art_side' => side.to_s
      })
      strip.size
    end

    # One picture across the Graphic wrap of a case counter or tube counter.
    # Each facet is a slice of that picture, not its own copy of the image.
    def apply_ripple_wrap!(piece, path)
      fail_with('Select a case counter or tube counter.') unless piece && piece.valid?
      ripple = Products::Ripple
      ripple.unique_instance!(piece)
      ripple.unique_nested!(piece.definition)
      rows = ripple_wrap_rows(piece)
      fail_with('No Graphic wrap group on that counter. The case and hardware stay plain.') if rows.empty?
      mat = uv_material(piece.model, path)
      rail = ripple_wrap_rail(rows)
      rail = ripple_wrap_from_rear!(rail, piece)
      fail_with('No Graphic wrap group on that counter. The case and hardware stay plain.') if rail.nil? || rail.size < 2
      total = 0.0
      rail.each_cons(2) { |a, b| total += Math.hypot(b.x - a.x, b.y - a.y) }
      fail_with('No Graphic wrap group on that counter. The case and hardware stay plain.') if total < 1.mm
      z0 = rows.map { |row| row[:z0] }.min
      z1 = rows.map { |row| row[:z1] }.max
      height = z1 - z0
      height = 1.mm if height < 1e-6
      painted = 0
      rows.each do |row|
        samples = row[:locals].each_with_index.map do |local, i|
          world = row[:worlds][i]
          along = ripple_wrap_along(world, rail, total)
          up = (world.z - z0) / height
          up = 0.0 if up < 0.0
          up = 1.0 if up > 1.0
          { local: local, across: along, up: up, u: along, v: up }
        end
        uv_pin_samples(row[:face], mat, row[:front], samples)
        uv_pin_samples(row[:face], mat, !row[:front], samples.map { |sample| sample.merge(u: 1.0 - sample[:u]) })
        painted += 1
      end
      A.set_many(piece, {
        ripple::KEY_ART => path.to_s,
        PATH => path.to_s,
        MAT => mat.name
      })
      painted
    end

    def ripple_wrap_rows(piece)
      rows = []
      walk = lambda do |entities, tr, inside, depth|
        return if entities.nil? || depth > 8
        entities.each do |ent|
          next unless ent && (!ent.respond_to?(:valid?) || ent.valid?)
          if ent.is_a?(Sketchup::Face)
            next unless inside
            pts = uv_face_points(ent)
            next if pts.size < 3
            world = pts.map { |point| point.transform(tr) }
            zs = world.map(&:z)
            next unless zs.max - zs.min > 50.mm
            cx = world.map(&:x).sum / world.size
            cy = world.map(&:y).sum / world.size
            rows << {
              face: ent,
              tr: tr,
              locals: pts,
              worlds: world,
              z0: zs.min,
              z1: zs.max,
              cx: cx,
              cy: cy,
              front: true
            }
          elsif ent.is_a?(Sketchup::Group) || ent.is_a?(Sketchup::ComponentInstance)
            label = "#{ent.respond_to?(:name) ? ent.name : ''} #{ent.respond_to?(:definition) && ent.definition ? ent.definition.name : ''}"
            now = inside || label =~ /graphic\s*wrap/i
            child = tr * (ent.respond_to?(:transformation) ? ent.transformation : Geom::Transformation.new)
            inner = if ent.respond_to?(:definition) && ent.definition
                      ent.definition.entities
                    elsif ent.respond_to?(:entities)
                      ent.entities
                    end
            walk.call(inner, child, now, depth + 1)
          end
        end
      end
      origin = piece.model.edit_transform * piece.transformation
      walk.call(piece.definition.entities, origin, false, 0)
      return rows if rows.empty?
      mx = rows.map { |row| row[:cx] }.sum / rows.size
      my = rows.map { |row| row[:cy] }.sum / rows.size
      rows.each do |row|
        normal = row[:face].normal
        world_n = normal.transform(row[:tr])
        outward = Geom::Vector3d.new(row[:cx] - mx, row[:cy] - my, 0)
        row[:front] = world_n.dot(outward) >= 0
      end
      rows
    end

    def ripple_wrap_rail(rows)
      edges = []
      rows.each do |row|
        bottom = row[:worlds].select { |point| (point.z - row[:z0]).abs <= 1.mm }
        next if bottom.size < 2
        pair = bottom.combination(2).max_by { |a, b| a.distance(b) }
        a, b = pair
        next if a.distance(b) < 0.5.mm
        edges << [a, b]
      end
      return nil if edges.empty?
      rail = [edges.first[0], edges.first[1]]
      used = { 0 => true }
      grew = true
      while grew
        grew = false
        edges.each_with_index do |edge, i|
          next if used[i]
          if edge[0].distance(rail.last) <= 1.5.mm
            rail << edge[1]
          elsif edge[1].distance(rail.last) <= 1.5.mm
            rail << edge[0]
          elsif edge[0].distance(rail.first) <= 1.5.mm
            rail.unshift(edge[1])
          elsif edge[1].distance(rail.first) <= 1.5.mm
            rail.unshift(edge[0])
          else
            next
          end
          used[i] = true
          grew = true
        end
      end
      rail
    end

    # The wrap paint stays the continuous picture. Only the seam moves,
    # from the right-hand side to the centre of the rear.
    def ripple_wrap_from_rear!(rail, piece)
      return rail if rail.nil? || rail.size < 3 || piece.nil?
      looped = rail.dup
      looped.pop if looped.first.distance(looped.last) <= 1.5.mm
      return rail if looped.size < 3
      inv = piece.transformation.inverse
      locals = looped.map { |point| point.transform(inv) }
      xs = locals.map { |point| point.x.to_f }
      cx = (xs.min + xs.max) * 0.5
      best = nil
      looped.each_index do |i|
        a = locals[i]
        b = locals[(i + 1) % locals.size]
        ax = a.x.to_f
        bx = b.x.to_f
        next if (ax - cx) * (bx - cx) > 0.0 && (ax - cx).abs > 0.2.mm && (bx - cx).abs > 0.2.mm
        t = (bx - ax).abs < 1.0e-9 ? 0.0 : (cx - ax) / (bx - ax)
        next if t < -0.01 || t > 1.01
        y = a.y.to_f + t * (b.y.to_f - a.y.to_f)
        z = a.z.to_f + t * (b.z.to_f - a.z.to_f)
        world = Geom::Point3d.new(cx, y, z).transform(piece.transformation)
        best = [y, i, t, world] if best.nil? || y > best[0]
      end
      return rail unless best
      _y, index, t, world = best
      started = if t <= 0.01
                  looped.rotate(index)
                elsif t >= 0.99
                  looped.rotate((index + 1) % looped.size)
                else
                  opened = looped.rotate(index)
                  [world] + opened
                end
      started + [started.first]
    rescue StandardError
      rail
    end

    def ripple_wrap_along(point, rail, total)
      best = 1e9
      along = 0.0
      covered = 0.0
      rail.each_cons(2) do |a, b|
        dx = b.x - a.x
        dy = b.y - a.y
        len = Math.hypot(dx, dy)
        if len > 1e-9
          t = ((point.x - a.x) * dx + (point.y - a.y) * dy) / (len * len)
          t = 0.0 if t < 0.0
          t = 1.0 if t > 1.0
          px = a.x + dx * t
          py = a.y + dy * t
          dist = Math.hypot(point.x - px, point.y - py)
          if dist < best
            best = dist
            along = covered + len * t
          end
        end
        covered += len
      end
      u = along / total
      u = 0.0 if u < 0.0
      u = 1.0 if u > 1.0
      u
    end

    def reapply_ripple_run!(seed)
      return unless seed && seed.valid?
      path = A.get(seed, Products::Ripple::KEY_ART).to_s
      return if path.empty? || !File.file?(path)
      side = A.get(seed, 'ripple_art_side').to_s
      side = 'front' if side.empty?
      members = if Products::Ripple.double_instance?(seed)
                  Products::Ripple.double_wallpaper_members([seed])
                else
                  Products::Ripple.artwork_assembly(seed)
                end
      members = [seed] if members.nil? || members.empty?
      apply_ripple_span!(members, path, side)
      true
    rescue StandardError
      nil
    end

    def uv_face_points(face)
      if face.respond_to?(:outer_loop) && face.outer_loop
        pts = face.outer_loop.vertices.map(&:position)
        return pts if pts.size >= 3
      end
      if face.respond_to?(:vertices)
        pts = face.vertices.map(&:position)
        return pts if pts.size >= 3
      end
      []
    end

    def uv_pin_samples(face, mat, front, samples)
      fail_with('Could not pin that graphic face.') if samples.nil? || samples.size < 3
      bl = samples.min_by { |sample| sample[:across] + sample[:up] }
      br = samples.max_by { |sample| sample[:across] - sample[:up] }
      tl = samples.max_by { |sample| sample[:up] - sample[:across] }
      picked = [bl, br, tl].uniq { |sample| sample[:local] }
      fail_with('Could not pin that graphic face.') if picked.size < 3
      uv_pin(face, mat, front, picked.map { |sample| [sample[:local], sample[:u], sample[:v]] })
    end

    def lumen_unique!(inst, side)
      fail_with('Unlock the module first.') if inst.respond_to?(:locked?) && inst.locked?
      if defined?(Geometry) && Geometry.respond_to?(:force_unique_definition!)
        Geometry.force_unique_definition!(inst)
      elsif inst.definition.instances.size > 1
        inst.make_unique
      end
      group = Products::SheetArtwork.graphic_group(inst, side)
      fail_with('No Lumen graphic face.') unless group
      group.make_unique if group.respond_to?(:make_unique)
    end

    def lumen_graphic_length(inst, side)
      faces = Products::SheetArtwork.outer_faces(inst, side)
      group = Products::SheetArtwork.graphic_group(inst, side)
      tr = inst.model.edit_transform * inst.transformation
      tr *= group.transformation if group && group.respond_to?(:transformation)
      pts = faces.flat_map { |face| uv_face_points(face).map { |point| point.transform(tr) } }
      return Products::SheetArtwork.width_mm(inst).to_f.mm if pts.size < 2
      right = Geometry.graphic_front_right_vector(inst)
      dots = pts.map { |point| Geometry.plan_dot(point, right) }
      span = dots.max - dots.min
      span > 1e-6 ? span : Products::SheetArtwork.width_mm(inst).to_f.mm
    rescue StandardError
      Products::SheetArtwork.width_mm(inst).to_f.mm
    end

    def lumen_draw!(inst, side, mat, lo, hi, path)
      sheet = Products::SheetArtwork
      faces = sheet.outer_faces(inst, side)
      fail_with('No Lumen graphic face.') if faces.empty?
      positive = sheet.viewer_right_is_positive_x?(inst)
      pts = faces.flat_map { |face| uv_face_points(face) }
      xs = pts.map { |point| point.x.to_f }
      zs = pts.map { |point| point.z.to_f }
      x0, x1 = xs.min, xs.max
      z0, z1 = zs.min, zs.max
      fail_with('The Lumen graphic face has no size.') if (x1 - x0).abs < 1e-9 || (z1 - z0).abs < 1e-9
      outward = side.to_s == 'rear' ? Geom::Vector3d.new(0, -1, 0) : Geom::Vector3d.new(0, 1, 0)
      faces.each do |face|
        sheet.remember_plain!(face, inst)
        samples = uv_face_points(face).map do |point|
          across = sheet.u_at(point.x.to_f, x0, x1, 0.0, 1.0, positive)
          up = sheet.z_frac(point.z.to_f, z0, z1)
          { local: point, across: across, up: up, u: lo + across * (hi - lo), v: up }
        end
        front = face.normal.dot(outward) >= 0
        uv_pin_samples(face, mat, front, samples)
      end
      key = side.to_s == 'rear' ? 'lumen_art_rear' : 'lumen_art_front'
      A.set_many(inst, {
        PATH => path,
        MAT => mat.name,
        key => path,
        'lumen_art_side' => side.to_s,
        'artwork_u0' => lo,
        'artwork_u1' => hi,
        sheet::KEY_U0 => format('%.6f', lo),
        sheet::KEY_U1 => format('%.6f', hi),
        sheet::KEY_SIDE => side.to_s,
        sheet::KEY_MAT => mat.name
      })
      faces.size
    end

    # The chain walk can start at the viewer-right end. The picture reads
    # left to right, the same way a Wave wall does, so the run starts at
    # the viewer-left end and each module's U increases toward viewer-right.
    def lumen_picture_order(walls)
      ordered = Array(walls)
      return ordered if ordered.size < 2
      right = Geometry.graphic_front_right_vector(ordered.first)
      first = Geometry.plan_dot(ordered.first.transformation.origin, right)
      last = Geometry.plan_dot(ordered.last.transformation.origin, right)
      last < first ? ordered.reverse : ordered
    rescue StandardError
      Array(walls)
    end

    def lumen_side_path(inst, side)
      key = side.to_s == 'rear' ? 'lumen_art_rear' : 'lumen_art_front'
      stored = A.get(inst, key).to_s
      return stored unless stored.empty?
      return '' unless A.get(inst, 'lumen_art_side').to_s == side.to_s || (side.to_s == 'front' && A.get(inst, 'lumen_art_side').to_s.empty?)
      A.get(inst, PATH).to_s
    end

    def ripple_chain_order(members)
      list = Array(members).select { |ent| ent && ent.valid? }
      return list if list.size < 2
      ripple = Products::Ripple
      neighbors = lambda do |ent|
        ends = ripple.joint_points(ent)
        list.select do |other|
          next false if other.equal?(ent)
          ends.any? { |point| ripple.joint_points(other).any? { |other_point| point.distance(other_point) < ripple::JOIN_MM.mm } }
        end
      end
      starts = list.select { |ent| neighbors.call(ent).size <= 1 }
      starts = list if starts.empty?
      axis = list.first.transformation.xaxis
      start = starts.min_by { |ent| ripple.run_axis_key(ent.transformation.origin, axis) }
      ordered = []
      seen = {}
      current = start
      prev = nil
      while current && !seen[current.object_id]
        ordered << current
        seen[current.object_id] = true
        nxt = neighbors.call(current).find { |ent| !seen[ent.object_id] && (prev.nil? || !ent.equal?(prev)) }
        prev = current
        current = nxt
      end
      leftover = list.reject { |ent| seen[ent.object_id] }
      ordered + ripple.order_wallpaper(leftover)
    rescue StandardError
      Products::Ripple.order_wallpaper(members)
    end

    def ripple_surface_length(inst)
      ripple = Products::Ripple
      if ripple.link_instance?(inst)
        path = ripple.link_sheet_plan(A.get(inst, C::KEY_FLEX, 0).to_f)
        length = 0.0
        path.each_cons(2) { |a, b| length += Math.hypot(b.x - a.x, b.y - a.y) }
        return length if length > 1e-6
      end
      records = ripple_records(inst, :front)
      pts = records.flat_map { |rec| ripple.world_points(rec[:face], rec[:tr]) }
      if pts.size >= 2
        xs = pts.map(&:x)
        span = xs.max - xs.min
        return span if span > 1e-6
      end
      ripple::WIDTH_MM.mm
    rescue StandardError
      Products::Ripple::WIDTH_MM.mm
    end

    def ripple_records(inst, side)
      ripple = Products::Ripple
      if ripple.double_instance?(inst) && side.to_s == 'rear'
        ripple.module_rear_records(inst.definition)
      elsif ripple.link_instance?(inst)
        ripple_flex_records(inst)
      else
        ripple.module_outward_records(inst.definition)
      end
    end

    def ripple_flex_records(inst)
      ripple = Products::Ripple
      angle = A.get(inst, C::KEY_FLEX, 0).to_f
      path = ripple.link_sheet_plan(angle)
      grouped = []
      every = []
      ripple.walk_faces(inst.definition.entities, Geom::Transformation.new, 0) do |face, tr, group, inherited|
        rec = ripple.vertical_record(face, tr, inherited, 0.45)
        next unless rec
        every << rec
        grouped << rec if group == ripple::GRAPHIC_GROUP
      end
      records = grouped.empty? ? every : grouped
      return [] if records.empty?
      # The viewer face sits on the sheet path. The far face is one
      # thickness behind it, so a 0.8 mm band keeps the print face only.
      toward = records.select { |rec| ripple.path_distance(rec[:center], path) <= 0.8.mm }
      if toward.empty?
        nearest = records.map { |rec| ripple.path_distance(rec[:center], path) }.min
        toward = records.select { |rec| ripple.path_distance(rec[:center], path) <= nearest + 1.2.mm }
      end
      toward
    end

    def ripple_draw!(inst, mat, lo, hi, path, side)
      ripple = Products::Ripple
      records = ripple_records(inst, side)
      return 0 if records.empty?
      height = A.get(inst, C::KEY_HEIGHT, ripple::AUTHORED_MM).to_f
      height = ripple::AUTHORED_MM if height < 10
      z_span = height.mm
      z_span = 1.0.mm if z_span < 1e-6
      link = ripple.link_instance?(inst)
      sheet_path = link ? ripple.link_sheet_plan(A.get(inst, C::KEY_FLEX, 0).to_f) : nil
      if link
        across_of = lambda { |point| ripple.path_parameter(point, sheet_path) }
        viewer = lambda { |point| ripple.sheet_viewer(point, sheet_path) }
      else
        pts = records.flat_map { |rec| ripple.world_points(rec[:face], rec[:tr]) }
        xs = pts.map(&:x)
        x0 = xs.min
        span = xs.max - xs.min
        span = ripple::WIDTH_MM.mm if span < 1.mm
        across_of = lambda { |point| (point.x - x0) / span }
        viewer = side.to_s == 'rear' ? Geom::Vector3d.new(0, 1, 0) : Geom::Vector3d.new(0, -1, 0)
      end
      count = 0
      records.each do |rec|
        face = rec[:face]
        dir = viewer.respond_to?(:call) ? viewer.call(rec[:center]) : viewer
        front = ripple.vec_dot(rec[:normal], dir) >= 0
        local_pts = uv_face_points(face)
        next if local_pts.size < 3
        samples = local_pts.map do |point|
          world = point.transform(rec[:tr])
          across = across_of.call(world).to_f
          across = 0.0 if across < 0.0
          across = 1.0 if across > 1.0
          up = world.z / z_span
          up = 0.0 if up < 0.0
          up = 1.0 if up > 1.0
          u_front, v = ripple.picture_uv(across, up, true)
          { local: point, across: across, up: up, u: lo + u_front * (hi - lo), v: v, u_back: lo + ripple.picture_uv(across, up, false)[0] * (hi - lo) }
        end
        # Both sides carry the picture. A plain colour on the other side
        # makes SketchUp drop the texture.
        uv_pin_samples(face, mat, true, samples.map { |sample| sample.merge(u: front ? sample[:u] : sample[:u_back]) })
        uv_pin_samples(face, mat, false, samples.map { |sample| sample.merge(u: front ? sample[:u_back] : sample[:u]) })
        count += 1
      end
      A.set_many(inst, {
        ripple::KEY_ART => path.to_s,
        PATH => path.to_s,
        MAT => mat.name,
        'artwork_u0' => lo,
        'artwork_u1' => hi,
        'ripple_art_side' => side.to_s
      })
      count
    end
  end

  Artwork.singleton_class.prepend(WaveUVBridge) unless Artwork.singleton_class < WaveUVBridge
end
