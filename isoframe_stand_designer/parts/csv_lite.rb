# frozen_string_literal: true
# Minimal CSV reader/writer (no `csv` gem: it is no longer a default gem in
# newer Rubies). Handles quoted fields, embedded commas/quotes/newlines, BOM.

module ISOframe
  module StandDesigner
    module Parts
      module CsvLite
        module_function

        def parse(text)
          text = text.to_s.sub(/\A\uFEFF/, '')
          rows = []
          row = []
          field = +''
          in_quotes = false
          i = 0
          n = text.length
          while i < n
            c = text[i]
            if in_quotes
              if c == '"'
                if text[i + 1] == '"'
                  field << '"'
                  i += 1
                else
                  in_quotes = false
                end
              else
                field << c
              end
            elsif c == '"'
              in_quotes = true
            elsif c == ','
              row << field
              field = +''
            elsif c == "\n" || c == "\r"
              i += 1 if c == "\r" && text[i + 1] == "\n"
              row << field
              rows << row unless row.all? { |f| f.strip.empty? }
              row = []
              field = +''
            else
              field << c
            end
            i += 1
          end
          unless field.empty? && row.empty?
            row << field
            rows << row unless row.all? { |f| f.strip.empty? }
          end
          rows
        end

        def quote(value)
          s = value.to_s
          return s unless s =~ /[",\r\n]/ || s != s.strip
          %("#{s.gsub('"', '""')}")
        end

        def generate(rows, bom: true, eol: "\r\n")
          body = rows.map { |r| r.map { |f| quote(f) }.join(',') }.join(eol) + eol
          bom ? "\uFEFF#{body}" : body
        end
      end
    end
  end
end
