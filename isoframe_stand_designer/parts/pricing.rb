# frozen_string_literal: true
# Parts List — price lookup seam (v0.1.140).
#
# No prices ship with the plugin and none are shown. This is the one place a
# server lookup plugs in later without touching the scanner, table or report:
#
#   Parts::Pricing.provider = lambda do |part_code, licence|
#     # call the price server, return a Numeric (price per table unit) or nil
#   end
#
# The report asks Pricing.lookup for every part_code; nil means "no price".

module ISOframe
  module StandDesigner
    module Parts
      module Pricing
        module_function

        # Price per table unit (each / metre / m2) for part_code, or nil.
        def lookup(part_code, licence = nil)
          fn = @provider
          return nil unless fn
          value = fn.call(part_code.to_s, licence)
          value.is_a?(Numeric) ? value : nil
        rescue StandardError
          nil
        end

        def provider=(callable)
          @provider = callable
        end

        def provider
          @provider
        end
      end
    end
  end
end
