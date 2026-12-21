# frozen_string_literal: true
# Lightweight OBJ → ComponentDefinition builder (no SketchUp importer needed).
# Bundled meshes live under isoframe_stand_designer/models/ (mm units).
#
# v0.1.111: robust SKP/OBJ resolve — try every known plugin models/ root
# (this file, EXTENSION_DIR, case-insensitive basename). Oval-style success
# path for all Wave place buttons; clear miss diagnostics.
# v0.1.124: also match stray Finder suffixes (~, " (2)") via normalised names
# so Keyboard_Extension_Module_Grey~.skp never raises Missing bundled SKP.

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

      # SketchUp can hand back the component it already loaded from this path,
      # even after the file on disk has been replaced. Load a versioned copy
      # so a new plugin build reads the drawing that shipped with it.
      def load_definition!(model, filename)
        path = model_path!(filename)
        model.definitions.load(fresh_copy_path(path))
      end

      def fresh_copy_path(path)
        require 'fileutils'
        require 'tmpdir'
        ver = if defined?(::ISOframe::StandDesigner::EXTENSION_VERSION)
                ::ISOframe::StandDesigner::EXTENSION_VERSION.to_s
              else
                '0'
              end
        dir = File.join(Dir.tmpdir, 'isoframe-skp', ver)
        FileUtils.mkdir_p(dir)
        dest = File.join(dir, File.basename(path))
        unless File.file?(dest) && File.size(dest) == File.size(path)
          FileUtils.cp(path, dest)
        end
        dest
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

      # Strip Finder/download noise: trailing ~, " (2)", " (3)", duplicate spaces.
      # "Keyboard_Extension_Module_Grey~.skp" → "Keyboard_Extension_Module_Grey.skp"
      # "Semi-circular_Table_Attachment_Grey (2).skp" → "….Grey.skp"
      def normalize_model_basename(filename)
        base = File.basename(filename.to_s)
        return '' if base.empty?
        # Repeatedly peel common suffixes before the extension.
        loop do
          next_base = base.sub(/~+\.(skp|obj)\z/i, '.\1')
          next_base = next_base.sub(/\s*\(\d+\)\.(skp|obj)\z/i, '.\1')
          next_base = next_base.sub(/\s+\.(skp|obj)\z/i, '.\1')
          break if next_base == base
          base = next_base
        end
        base.gsub(/\s+/, ' ').strip
      end

      def find_model_file(filename)
        name = filename.to_s
        return nil if name.empty?
        wanted_norm = normalize_model_basename(name)
        models_dir_candidates.each do |dir|
          next unless File.directory?(dir)
          direct = File.join(dir, name)
          if File.file?(direct)
            puts "[ISOframe] models HIT #{direct}"
            return direct
          end
          # Canonical name if caller passed a noisy variant.
          if !wanted_norm.empty? && wanted_norm.casecmp(File.basename(name)) != 0
            canon = File.join(dir, wanted_norm)
            if File.file?(canon)
              puts "[ISOframe] models HIT (normalized #{File.basename(name)} → #{wanted_norm}) #{canon}"
              return canon
            end
          end
          # Case-insensitive / normalised basename match among *.skp/*.obj.
          begin
            entries = Dir.entries(dir)
            hit = entries.find { |e| e.casecmp(name).zero? }
            if hit
              path = File.join(dir, hit)
              if File.file?(path)
                puts "[ISOframe] models HIT (casefold) #{path}"
                return path
              end
            end
            unless wanted_norm.empty?
              hit = entries.find do |e|
                next false unless e =~ /\.(skp|obj)\z/i
                normalize_model_basename(e).casecmp(wanted_norm).zero?
              end
              if hit
                path = File.join(dir, hit)
                if File.file?(path)
                  puts "[ISOframe] models HIT (normalized #{File.basename(name)} ≈ #{hit}) #{path}"
                  return path
                end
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
