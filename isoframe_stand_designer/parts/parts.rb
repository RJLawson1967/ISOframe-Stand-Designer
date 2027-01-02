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
        new_code = Rates.normalize(code)
        old_code = currency
        convert_saved_graphics_rates!(old_code, new_code) if old_code != new_code
        Sketchup.write_default(Constants::PREFS_SECTION, PREF_CURRENCY, new_code)
        Sketchup.write_default(Constants::PREFS_SECTION, PREF_RATE_CURRENCY, new_code)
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
        # The boxes show the typed rate in the Parts List currency.
        # Switching GBP, euro, or SEK converts those boxes. Typing while
        # already in that currency stores the typed number and does not convert it.
        # The second graphics total still uses the GBP equivalent.
        rep[:graphics_rate_wave_ripple] = typed_rollable
        rep[:graphics_rate_fabric_lumen] = typed_fabric
        rep[:graphics_rate_currency] = currency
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
        Sketchup.write_default(Constants::PREFS_SECTION, PREF_RATE_CURRENCY, currency)
        n
      rescue StandardError
        nil
      end

      def self.graphics_rate_currency
        raw = Sketchup.read_default(Constants::PREFS_SECTION, PREF_RATE_CURRENCY, currency)
        Rates.normalize(raw)
      rescue StandardError
        currency
      end

      def self.graphics_rate_currency=(code)
        Sketchup.write_default(Constants::PREFS_SECTION, PREF_RATE_CURRENCY, Rates.normalize(code))
      rescue StandardError
        nil
      end

      def self.typed_graphics_rate(kind, table = nil)
        saved = saved_graphics_rate(kind)
        if saved
          return convert_amount(saved, graphics_rate_currency, currency)
        end
        shipped = table && table.respond_to?(:graphics_rates) ? (table.graphics_rates || {}) : {}
        n = shipped[kind.to_s]
        return nil unless n.is_a?(Numeric)
        convert_amount(n, 'GBP', currency)
      end

      def self.convert_amount(amount, from_code, to_code, book = nil)
        return nil unless amount.is_a?(Numeric)
        from = Rates.normalize(from_code)
        to = Rates.normalize(to_code)
        return amount.to_f if from == to
        book ||= Rates.load_for(defined?(Sketchup) && Sketchup.respond_to?(:active_model) ? Sketchup.active_model : nil)
        gbp = from == 'GBP' ? amount.to_f : amount.to_f / Rates.factor(from, book)
        to == 'GBP' ? gbp : gbp * Rates.factor(to, book)
      rescue StandardError
        amount.to_f
      end

      def self.convert_saved_graphics_rates!(from_code, to_code)
        book = Rates.load_for(defined?(Sketchup) && Sketchup.respond_to?(:active_model) ? Sketchup.active_model : nil)
        %w[wave_ripple fabric_lumen].each do |kind|
          saved = saved_graphics_rate(kind)
          next unless saved
          converted = convert_amount(saved, from_code, to_code, book)
          save_graphics_rate(kind, converted) if converted
        end
      rescue StandardError
        nil
      end

      # Rates are typed in GBP, euro, or SEK. The second graphics total uses GBP.
      def self.rate_as_gbp(amount, code = nil, book = nil)
        return nil unless amount.is_a?(Numeric)
        cur = Rates.normalize(code || currency)
        return amount.to_f if cur == 'GBP'
        factor = Rates.factor(cur, book)
        return nil unless factor.to_f.positive?
        amount.to_f / factor.to_f
      end

      def self.apply_saved_graphics_rates!(table)
        return table unless table && table.respond_to?(:graphics_rates)
        book = Rates.load_for(defined?(Sketchup) && Sketchup.respond_to?(:active_model) ? Sketchup.active_model : nil)
        cur = currency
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
