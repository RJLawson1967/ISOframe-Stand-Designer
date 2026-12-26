# frozen_string_literal: true

module ISOframe::StandDesigner
  module UVArtworkBridge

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

    # Walk the nested keyboard lip already inside the clicked gray table.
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
      hit = Tables.find_keyboard_lip_with_transform(defn.entities,0,Geom::Transformation.new)
      hit = Tables.find_best_geometric_apron_target(defn) if hit.nil? || hit[0].nil?
      fail_with('Keyboard apron missing.') unless hit && hit[0] && hit[0].valid? && hit[1]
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
      rails = rows.group_by { |r| [r[4],r[5]].map { |x| (x*254).round } }.values.flat_map { |band| uv_rails(band) }
      rail = rails.max_by { |r| uv_length(r) }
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
  end

  Artwork.singleton_class.prepend(UVArtworkBridge) unless Artwork.singleton_class < UVArtworkBridge
end
