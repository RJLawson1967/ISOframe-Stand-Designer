# frozen_string_literal: true
# ISOframe Parts List (v0.1.140) — loader + entry points.
#
# READ-ONLY module: scans Wave / Fabric / Lumen entities and attributes and
# reports part counts, weights and graphic area. It never mutates them.
# Parts data lives in parts/parts_table.csv. Prices are NOT part of this
# module; Parts::Pricing is the seam for a later server lookup.

module ISOframe
  module StandDesigner
    module Parts
      PARTS_DIR = File.dirname(__FILE__).freeze unless defined?(PARTS_DIR)

      FILES = %w[keys csv_lite pricing table scanner report dialog].freeze

      def self.load_files!
        FILES.each do |rel|
          begin
            Sketchup.require "isoframe_stand_designer/parts/#{rel}"
          rescue LoadError
            load File.join(PARTS_DIR, "#{rel}.rb")
          rescue StandardError => e
            puts "[ISOframe] failed loading parts/#{rel}: #{e.class}: #{e.message}"
          end
        end
      end

      def self.report_for_model(model)
        scan = Scanner.scan(model)
        table = PartsTable.load_for_model(model)
        name = model.path.to_s.empty? ? '' : File.basename(model.path, '.*')
        Report.build(scan, table, licence: current_licence, model_name: name)
      end

      def self.current_licence
        Sketchup.read_default(Constants::PREFS_SECTION, Constants::PREFS_LICENSE_KEY, '')
      rescue StandardError
        nil
      end

      def self.show!
        PartsDialog.show!
      end

      load_files!
    end
  end
end
