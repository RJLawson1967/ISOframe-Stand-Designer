# frozen_string_literal: true
# Lightweight OBJ → ComponentDefinition builder (no SketchUp importer needed).
# Bundled meshes live under isoframe_stand_designer/models/ (mm units).
#
# v0.1.111: robust SKP/OBJ resolve — try every known plugin models/ root
# (this file, EXTENSION_DIR, case-insensitive basename). Oval-style success
# path for all Wave place buttons; clear miss diagnostics.

module ISOframe
  module StandDesigner
    module MeshImport
      module_function

      # Resolve at call time from this file's directory (release zip layout:
      # isoframe_stand_designer/mesh_import.rb + isoframe_stand_designer/models/).
      def models_dir
        File.expand_path(File.join(File.dirname(File.expand_path(__FILE__)), 'models'))
      end

      MODELS_DIR = File.join(File.dirname(__FILE__), 'models').freeze

      # Every plausible models/ folder for a SketchUp Plugins install / zip layout.
      def models_dir_candidates
        here = File.dirname(File.expand_path(__FILE__)) # .../isoframe_stand_designer
        dirs = [
          File.expand_path(File.join(here, 'models')),
          File.expand_path(File.join(here, '..', 'isoframe_stand_designer', 'models'))
        ]
        if defined?(::ISOframe::StandDesigner::EXTENSION_DIR)
          dirs << File.expand_path(
            File.join(::ISOframe::StandDesigner::EXTENSION_DIR, 'models')
          )
        end
        # main.rb lives next to models/ as sibling of this file's dir.
        main = File.expand_path(File.join(here, 'main.rb'))
        if File.file?(main)
          dirs << File.expand_path(File.join(File.dirname(main), 'models'))
        end
        dirs.map { |d| File.expand_path(d) }.uniq
      end

      def model_path(filename)
        name = filename.to_s
        hit = find_model_file(name)
        return hit if hit
        # Default path for error messages (primary models/ next to this file).
        File.join(models_dir, name)
      end

      # Raise with a full tried-path dump when the bundled file is missing.
      def model_path!(filename)
        name = filename.to_s
        hit = find_model_file(name)
        return hit if hit
        tried = models_dir_candidates.map do |dir|
          direct = File.join(dir, name)
          exists = File.directory?(dir)
          listing = if exists
                      begin
                        Dir.entries(dir).select { |e| e =~ /\.(skp|obj)\z/i }.sort.take(40)
                      rescue StandardError
                        []
                      end
                    else
                      []
                    end
          "dir=#{dir} exists=#{exists} file=#{File.file?(direct)} skp_sample=#{listing.inspect}"
        end
        raise "Missing bundled SKP: #{name}\nTried models/ roots:\n  #{tried.join("\n  ")}"
      end

      def find_model_file(filename)
        name = filename.to_s
        return nil if name.empty?
        models_dir_candidates.each do |dir|
          next unless File.directory?(dir)
          direct = File.join(dir, name)
          if File.file?(direct)
            puts "[ISOframe] models HIT #{direct}"
            return direct
          end
          # Case-insensitive basename match (APFS usually insensitive; be safe).
          begin
            hit = Dir.entries(dir).find { |e| e.casecmp(name).zero? }
            if hit
              path = File.join(dir, hit)
              if File.file?(path)
                puts "[ISOframe] models HIT (casefold) #{path}"
                return path
              end
            end
          rescue StandardError
            nil
          end
        end
        nil
      end

      # Load (or reuse) a definition named `defn_name` from a bundled OBJ.
      # OBJ vertices are millimetres; converted with .mm for SketchUp inches.
      # v0.1.79: soften only when caller asks (lights / flood OBJ). Foot stays hard-edged.
      def definition_from_obj!(model, defn_name, filename, color: nil, soften: false)
        existing = model.definitions[defn_name]
        if existing && !existing.image? && existing.entities.size > 0
          if soften && defined?(Geometry)
            Geometry.soften_definition_edges!(existing)
          end
          return existing
        end

        path = model_path!(filename)
        defn = existing || model.definitions.add(defn_name)
        defn.entities.clear! if defn.entities.size > 0
        build_obj_into!(defn.entities, path, color: color)
        if soften && defined?(Geometry)
          Geometry.soften_definition_edges!(defn)
        end
        defn
      end

      def build_obj_into!(ents, path, color: nil)
        verts = []
        File.foreach(path) do |line|
          line = line.strip
          next if line.empty? || line.start_with?('#')
          parts = line.split
          case parts[0]
          when 'v'
            verts << Geom::Point3d.new(
              parts[1].to_f.mm,
              parts[2].to_f.mm,
              parts[3].to_f.mm
            )
          when 'f'
            idxs = parts[1..-1].map { |tok| tok.split('/').first.to_i }
            next if idxs.size < 3
            pts = idxs.map { |i| verts[i - 1] }
            next if pts.any?(&:nil?)
            # Fan triangulated faces (OBJ may be n-gons; ours are tris).
            (1...pts.size - 1).each do |k|
              face = ents.add_face(pts[0], pts[k], pts[k + 1])
              next unless face && color
              face.material = color
              face.back_material = color
            end
          end
        end
        ents
      end
    end
  end
end
