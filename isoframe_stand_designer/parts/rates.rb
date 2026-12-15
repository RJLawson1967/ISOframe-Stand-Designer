# frozen_string_literal: true
# Yearly exchange rates. Richard enters part prices in GBP only.
# EUR and SEK are units of that currency for 1 GBP. Edit exchange_rates.csv
# (or isoframe_exchange_rates.csv next to the .skp). Do not put rates on part rows.

module ISOframe
  module StandDesigner
    module Parts
      module Rates
        module_function

        CURRENCIES = %w[GBP EUR SEK].freeze
        FILE_NAME = 'exchange_rates.csv'
        OVERRIDE_NAME = 'isoframe_exchange_rates.csv'
        # Round yearly starters. Richard replaces these in the rates file.
        DEFAULTS = { 'EUR' => 1.17, 'SEK' => 12.80 }.freeze

        def normalize(code)
          c = code.to_s.strip.upcase
          CURRENCIES.include?(c) ? c : 'GBP'
        end

        def shipped_path
          File.join(File.dirname(__FILE__), FILE_NAME)
        end

        def resolve_path(model_dir = nil)
          if model_dir && !model_dir.to_s.empty?
            cand = File.join(model_dir.to_s, OVERRIDE_NAME)
            return cand if File.file?(cand)
          end
          shipped_path
        end

        def model_dir(model)
          path = model && model.respond_to?(:path) ? model.path.to_s : ''
          path.empty? ? nil : File.dirname(path)
        rescue StandardError
          nil
        end

        def load_for(model = nil)
          path = resolve_path(model_dir(model))
          rates = DEFAULTS.dup
          source = path
          if path && File.file?(path)
            text = File.read(path, encoding: 'bom|utf-8')
            CsvLite.parse(text).each do |row|
              cur = row[0].to_s.strip.upcase
              next if cur.empty? || cur == 'CURRENCY' || cur == 'GBP'
              next unless CURRENCIES.include?(cur)
              n = Float(row[1].to_s.strip.tr(',', '.'))
              rates[cur] = n if n.positive?
            rescue ArgumentError, TypeError
              next
            end
          else
            source = 'built-in yearly rates'
          end
          { rates: rates, source: source.to_s }
        rescue StandardError
          { rates: DEFAULTS.dup, source: 'built-in yearly rates' }
        end

        def factor(code, book = nil)
          c = normalize(code)
          return 1.0 if c == 'GBP'
          book ||= load_for(nil)
          v = book[:rates][c]
          v.is_a?(Numeric) && v.positive? ? v.to_f : DEFAULTS[c].to_f
        end

        # gbp is the entered price. nil stays nil (blank is not zero).
        def convert(gbp, code, book = nil)
          return nil if gbp.nil?
          (gbp.to_f * factor(code, book)).round(2)
        end
      end
    end
  end
end
