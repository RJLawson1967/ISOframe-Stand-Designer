# frozen_string_literal: true
# ISOframe Parts List — loader + entry points.
#
# READ-ONLY scan of the model. It never mutates Wave, Fabric, Lumen, or Ripple.
# Richard enters price_gbp in parts_table.csv. Dealers choose GBP, EUR, or SEK.
# EUR and SEK come from exchange_rates.csv. Publish writes one PDF.
# graphic_price_gbp is the typed graphic price. graphic_price_from_area is used
# only when graphic_price_gbp is blank and graphics_area and the matching rate
# are both filled. Wave and Ripple share one rate. Fabric and Lumen share the other.

module ISOframe
  module StandDesigner
    module Parts
      PARTS_DIR = File.dirname(__FILE__).freeze unless defined?(PARTS_DIR)

      FILES = %w[keys csv_lite pricing rates table scanner report publish dialog].freeze
      PREF_CURRENCY = 'parts_currency'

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

      def self.currency
        raw = Sketchup.read_default(Constants::PREFS_SECTION, PREF_CURRENCY, 'GBP')
        Rates.normalize(raw)
      rescue StandardError
        'GBP'
      end

      def self.currency=(code)
        Sketchup.write_default(Constants::PREFS_SECTION, PREF_CURRENCY, Rates.normalize(code))
      rescue StandardError
        nil
      end

      def self.report_for_model(model)
        scan = Scanner.scan(model)
        table = PartsTable.load_for_model(model)
        name = model.path.to_s.empty? ? '' : File.basename(model.path, '.*')
        Report.build(
          scan, table,
          licence: current_licence, model_name: name,
          currency: currency, rates: Rates.load_for(model)
        )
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
