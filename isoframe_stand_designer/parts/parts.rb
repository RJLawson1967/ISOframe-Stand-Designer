# frozen_string_literal: true
# ISOframe Parts List — loader + entry points.
#
# READ-ONLY scan of the model. It never mutates Wave, Fabric, Lumen, or Ripple.
# Richard enters price_gbp in parts_table.csv. Dealers choose GBP, EUR, or SEK.
# EUR and SEK come from exchange_rates.csv. Publish writes one PDF.
# graphic_price_gbp is the typed graphic price. A second graphics total is the
# square metreage times the rollable rate (Wave and Ripple) or the fabric rate
# (Fabric and Lumen). Typed graphic prices stay.

module ISOframe
  module StandDesigner
    module Parts
      PARTS_DIR = File.dirname(__FILE__).freeze unless defined?(PARTS_DIR)

      FILES = %w[keys csv_lite pricing rates table scanner report publish dialog].freeze
      PREF_CURRENCY = 'parts_currency'
      PREF_RATE_ROLLABLE = 'graphics_rate_wave_ripple'
      PREF_RATE_FABRIC = 'graphics_rate_fabric_lumen'
      PREF_RATE_CURRENCY = 'graphics_rate_currency'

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
        typed_rollable = typed_graphics_rate('wave_ripple', table)
        typed_fabric = typed_graphics_rate('fabric_lumen', table)
        apply_saved_graphics_rates!(table)
        name = model.path.to_s.empty? ? '' : File.basename(model.path, '.*')
        rep = Report.build(
          scan, table,
          licence: current_licence, model_name: name,
          currency: currency, rates: Rates.load_for(model)
        )
        # The boxes show the typed rate in the chosen rate currency.
        # The second graphics total still uses the GBP equivalent.
        rep[:graphics_rate_wave_ripple] = typed_rollable
        rep[:graphics_rate_fabric_lumen] = typed_fabric
        rep[:graphics_rate_currency] = graphics_rate_currency
        rep
      end

      def self.saved_graphics_rate(kind)
        key = kind.to_s == 'fabric_lumen' ? PREF_RATE_FABRIC : PREF_RATE_ROLLABLE
        raw = Sketchup.read_default(Constants::PREFS_SECTION, key, nil)
        return nil if raw.nil? || raw.to_s.strip.empty?
        n = Float(raw.to_s.strip.tr(',', '.'))
        n.positive? ? n : nil
      rescue StandardError
        nil
      end

      def self.save_graphics_rate(kind, value)
        key = kind.to_s == 'fabric_lumen' ? PREF_RATE_FABRIC : PREF_RATE_ROLLABLE
        text = value.to_s.strip.tr(',', '.')
        if text.empty?
          Sketchup.write_default(Constants::PREFS_SECTION, key, '')
          return nil
        end
        n = Float(text)
        Sketchup.write_default(Constants::PREFS_SECTION, key, n)
        n
      rescue StandardError
        nil
      end

      def self.graphics_rate_currency
        raw = Sketchup.read_default(Constants::PREFS_SECTION, PREF_RATE_CURRENCY, 'GBP')
        Rates.normalize(raw)
      rescue StandardError
        'GBP'
      end

      def self.graphics_rate_currency=(code)
        Sketchup.write_default(Constants::PREFS_SECTION, PREF_RATE_CURRENCY, Rates.normalize(code))
      rescue StandardError
        nil
      end

      def self.typed_graphics_rate(kind, table = nil)
        saved = saved_graphics_rate(kind)
        return saved if saved
        shipped = table && table.respond_to?(:graphics_rates) ? (table.graphics_rates || {}) : {}
        n = shipped[kind.to_s]
        n.is_a?(Numeric) ? n : nil
      end

      # Rates are typed in GBP, EUR, or SEK. The second graphics total uses GBP.
      def self.rate_as_gbp(amount, code = nil, book = nil)
        return nil unless amount.is_a?(Numeric)
        cur = Rates.normalize(code || graphics_rate_currency)
        return amount.to_f if cur == 'GBP'
        factor = Rates.factor(cur, book)
        return nil unless factor.to_f.positive?
        amount.to_f / factor.to_f
      end

      def self.apply_saved_graphics_rates!(table)
        return table unless table && table.respond_to?(:graphics_rates)
        book = Rates.load_for(defined?(Sketchup) && Sketchup.respond_to?(:active_model) ? Sketchup.active_model : nil)
        cur = graphics_rate_currency
        rates = (table.graphics_rates || {}).dup
        %w[wave_ripple fabric_lumen].each do |kind|
          typed = typed_graphics_rate(kind, table)
          gbp = rate_as_gbp(typed, cur, book)
          rates[kind] = gbp if gbp
        end
        table.graphics_rates = rates
        table
      rescue StandardError
        table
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
