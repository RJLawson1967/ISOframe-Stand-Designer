# frozen_string_literal: true
# Parts List dialog (HtmlDialog). Read-only: scans on open / Refresh, shows the
# report, copies it, or writes a CSV. Nothing here touches the model.

require 'json'

module ISOframe
  module StandDesigner
    module Parts
      module PartsDialog
        module_function

        def show!
          if @dialog && @dialog.visible?
            @dialog.bring_to_front
            push!
            return
          end
          begin
            @dialog.close if @dialog
          rescue StandardError
            nil
          end
          @dialog = build_dialog
          @dialog.show
        end

        def build_dialog
          dlg = UI::HtmlDialog.new(
            dialog_title: 'ISOframe Parts List',
            preferences_key: 'ISOframePartsList_v01140',
            scrollable: true,
            resizable: true,
            width: 980,
            height: 720,
            style: UI::HtmlDialog::STYLE_DIALOG
          )
          dlg.add_action_callback('parts_ready') { |*_| guarded { push! } }
          dlg.add_action_callback('parts_refresh') { |*_| guarded { push! } }
          dlg.add_action_callback('parts_export_csv') { |*_| guarded { export_csv! } }
          dlg.add_action_callback('parts_set_currency') { |_, code| guarded { Parts.currency = code; push! } }
          dlg.add_action_callback('parts_set_graphics_rate') { |*args| guarded { set_graphics_rate!(args[1], args[2]); push! } }
          dlg.add_action_callback('parts_set_graphics_rate_currency') { |_, code| guarded { Parts.graphics_rate_currency = code; write_graphics_rates_file!; push! } }
          dlg.add_action_callback('parts_close') { |*_| guarded { dlg.close } }
          dlg.set_file(File.join(File.dirname(__FILE__), 'dialog.html'))
          dlg
        end

        def guarded
          yield
        rescue StandardError => e
          puts "[ISOframe] Parts List failed: #{e.class}: #{e.message}"
          UI.messagebox("ISOframe Parts List failed:\n#{e.message}")
        end

        def report
          Parts.report_for_model(Sketchup.active_model)
        end

        def set_graphics_rate!(payload, value = nil)
          data = if payload.is_a?(Hash)
                   payload
                 elsif !value.nil?
                   { 'kind' => payload.to_s, 'value' => value }
                 else
                   text = payload.to_s
                   text = text.sub(/\A[^\{]*/, '') if text.include?('{')
                   JSON.parse(text)
                 end
          kind = (data['kind'] || data[:kind]).to_s
          kind = 'fabric_lumen' if kind == 'fabric_lumen' || kind == 'fabric'
          kind = 'wave_ripple' unless kind == 'fabric_lumen'
          raw = data.key?('value') ? data['value'] : data[:value]
          Parts.save_graphics_rate(kind, raw)
          write_graphics_rates_file!
        rescue StandardError
          nil
        end

        def write_graphics_rates_file!
          model = Sketchup.active_model
          dir = Rates.model_dir(model) if defined?(Rates)
          return if dir.to_s.empty?
          rollable = Parts.saved_graphics_rate('wave_ripple')
          fabric = Parts.saved_graphics_rate('fabric_lumen')
          shipped = PartsTable.load_graphics_rates(nil)
          rollable = shipped['wave_ripple'] if rollable.nil?
          fabric = shipped['fabric_lumen'] if fabric.nil?
          cur = Parts.graphics_rate_currency
          path = File.join(dir, PartsTable::RATES_OVERRIDE)
          File.write(
            path,
            "kind,rate_per_m2,currency,notes\n" \
            "wave_ripple,#{rollable},#{cur},Wave and Ripple rollable graphics per square metre\n" \
            "fabric_lumen,#{fabric},#{cur},Fabric and Lumen graphics per square metre\n"
          )
        rescue StandardError
          nil
        end

        def push!
          return unless @dialog
          rep = report
          payload = rep.merge(tsv: Report.to_tsv(rep))
          @dialog.execute_script("isoPartsRender(#{JSON.generate(payload)})")
        end

        def default_export_path(model)
          dir = model.path.to_s.empty? ? nil : File.dirname(model.path)
          base = model.path.to_s.empty? ? 'ISOframe' : File.basename(model.path, '.*')
          [dir, "#{base}-parts-list.csv"]
        end

        def export_csv!
          model = Sketchup.active_model
          rep = report
          dir, name = default_export_path(model)
          path = UI.savepanel('Export Parts List (CSV)', dir || '', name)
          return unless path
          path = "#{path}.csv" unless File.extname(path).casecmp('.csv').zero?
          File.write(path, Report.to_csv(rep), mode: 'wb', encoding: 'UTF-8')
          UI.messagebox("Parts List saved:\n#{path}")
        end
      end
    end
  end
end
