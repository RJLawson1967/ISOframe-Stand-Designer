# frozen_string_literal: true
# Lumen light-box look (v0.1.132). Products::Lumen only.
#
# The front / rear graphic sheets of a Lumen module get ONE shared material,
# 'Lumen_Backlit' (Constants::BACKLIT_RGB, opaque), so they read as a brighter, cooler
# illuminated panel next to Wave / Fabric graphics, and later artwork can replace
# that single material. Wave and Fabric materials are not touched.
#
# The locked Geometry functions are unchanged: definition_for! is wrapped (prepend)
# and the named material is applied to the finished definition's graphic groups.
# Idempotent, so definitions cached in an older model are updated on first use.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module Look
          module_function

          C = Products::Lumen::Constants

          def material(model)
            mat = model.materials[C::BACKLIT_MATERIAL] || model.materials.add(C::BACKLIT_MATERIAL)
            want = Sketchup::Color.new(*C::BACKLIT_RGB)
            mat.color = want
            mat.alpha = 1.0 if mat.respond_to?(:alpha=)
            mat
          end

          def sheets(defn)
            names = [C::GROUP_GRAPHIC_FRONT, C::GROUP_GRAPHIC_REAR]
            defn.entities.grep(Sketchup::Group).select { |g| names.include?(g.name.to_s) }
          end

          def apply!(defn)
            return defn unless defn && defn.valid? && defn.respond_to?(:model) && defn.model
            todo = sheets(defn)
            return defn if todo.empty?
            mat = nil
            todo.each do |g|
              g.entities.grep(Sketchup::Face).each do |f|
                next if f.material && f.material.respond_to?(:name) && f.material.name == C::BACKLIT_MATERIAL
                mat ||= material(defn.model)
                f.material = mat
                f.back_material = mat
              end
            end
            defn
          rescue StandardError => e
            puts "[ISOframe][Lumen] light-box material failed: #{e.message}"
            defn
          end

          module DefinitionHook
            def definition_for!(*args, **kw)
              Look.apply!(super)
            end
          end

          Products::Lumen::Geometry.singleton_class.prepend(DefinitionHook)
        end
      end
    end
  end
end
