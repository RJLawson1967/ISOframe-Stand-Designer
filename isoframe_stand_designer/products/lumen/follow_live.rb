# frozen_string_literal: true
# Live Lumen follow during a Wave flex / move drag (v0.1.135). Products::Lumen only.
#
# v0.1.134 relied on EntityObserver#onChangeEntity of the docked Wave module. In SketchUp that did
# not fire while the Wave flex tool drags, so the Lumen chain only snapped on at release. This file
# adds several independent LIVE TRIGGERS that all feed the SAME follow engine (Follow.run!(live: true))
# with no Wave edit, no operation opened and no strip ever erased mid-drag (re-pose only):
#
#   :timer    repeating UI timer (~40 ms) - works even when no observer fires
#   :view     ViewObserver#onViewChanged   (the tool invalidates the view on each mouse move)
#   :entities EntitiesObserver#onElementModified on the model
#   :tool     ToolsObserver#onToolStateChanged / onActiveToolChanged
#
# Every trigger first does a cheap read-only check (docked Wave END FRAMES vs the snapshot taken at the
# last commit, and the Lumen pose); the engine only runs when a docked end moved and its Lumen chain
# did not follow yet. Re-entrancy guarded (also against the older onChangeEntity path), rescued, and
# switched off after repeated errors. It does not depend on which tool is active or on whether the tool
# opens one operation or one per mouse move. The commit run (Follow.run_in_operation!) still finishes exactly.
#
# HOW TO SEE WHICH TRIGGER WORKS (Ruby console):
#   ISOframe::StandDesigner::Products::Lumen::FollowLive.debug = true    # remembered between sessions
#   ... flex a docked Wave module ...
#   ISOframe::StandDesigner::Products::Lumen::FollowLive.report
# Console lines look like:  [ISOframe][Lumen live] trigger=timer followed=1 total=7
# `report` prints, per trigger, how often it fired, how often it ran the engine and how often it moved
# something, plus the last tool name/id and the last skip reason.
# Select triggers with FollowLive.triggers = [:timer] (default all four); FollowLive.enabled = false turns it off.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module FollowLive
          module_function

          G = Products::Lumen::Geometry
          D = Products::Lumen::Docking
          F = Products::Lumen::Follow

          ALL_TRIGGERS = %i[timer view entities tool].freeze
          SYNC_TRIGGERS = %i[view entities tool].freeze
          SELECT_TOOL_ID = 21_022
          TICK_SECONDS = 0.016
          MAX_ERRORS = 3
          DEFAULT_KEY = %w[ISOframe lumen_live_debug].freeze

          def stats
            @stats ||= Hash.new { |h, k| h[k] = { fires: 0, ran: 0, moved: 0 } }
          end

          def triggers
            @triggers ||= ALL_TRIGGERS.dup
          end

          def triggers=(list)
            @triggers = Array(list).map(&:to_sym) & ALL_TRIGGERS
          end

          # The synchronous triggers also fire while SketchUp replays Undo / Redo (Select tool); they are
          # held back there. The timer fires between events, never in the middle of an Undo, so it is not
          # gated. FollowLive.gate_select = false removes the gate if a Wave tool ever reports that id.
          def gate_select?
            @gate_select != false
          end

          def gate_select=(flag)
            @gate_select = flag ? true : false
          end

          def select_tool_active?(model)
            id = model.tools.active_tool_id
            @last_tool_id = id
            id == SELECT_TOOL_ID
          rescue StandardError
            false
          end

          def enabled?
            @enabled != false && !@disabled
          end

          def enabled=(flag)
            @enabled = flag ? true : false
            @disabled = false if flag
          end

          def debug?
            return @debug unless @debug.nil?
            @debug = Sketchup.respond_to?(:read_default) &&
                     Sketchup.read_default(DEFAULT_KEY[0], DEFAULT_KEY[1], false) ? true : false
          rescue StandardError
            false
          end

          def debug=(flag)
            @debug = flag ? true : false
            Sketchup.write_default(DEFAULT_KEY[0], DEFAULT_KEY[1], @debug) if Sketchup.respond_to?(:write_default)
            log("debug #{@debug ? 'ON' : 'off'} (triggers: #{triggers.join(', ')})", force: true)
          end

          def log(msg, force: false)
            return unless force || debug?
            puts "[ISOframe][Lumen live] #{msg}"
          end

          def model=(model)
            @model = model
            @dirty = true
          end

          def current_model
            return @model if @model
            Sketchup.respond_to?(:active_model) ? Sketchup.active_model : nil
          end

          def mark_dirty!
            @dirty = true
          end

          # Cached list of [strip, wave, lumen, end] so a tick never scans the whole model.
          def watch_list(model)
            stale = @watch.nil? || @dirty ||
                    @watch.any? { |e| !(G.entity_alive?(e[0]) && G.entity_alive?(e[1]) && G.entity_alive?(e[2])) }
            return @watch unless stale
            @dirty = false
            waves = D.wave_by_pid_map(model)
            @watch = D.strips(model).map do |s|
              w = waves[D.strip_wave_pid(s)]
              l = G.find_module_by_pid(model, D.strip_lumen_pid(s))
              w && l ? [s, w, l, D.strip_wave_end(s)] : nil
            end.compact
          end

          # Read-only: a docked Wave end moved and its Lumen chain is not on the stored relation.
          def needs_follow?(watch)
            watch.any? do |s, w, l, end_sym|
              frame = D.end_frame(w, end_sym)[:frame]
              F.frame_moved?(s, frame) && !F.exact_close?(l.transformation, D.lumen_target(w, end_sym, l))
            end
          end

          def poll!(trigger, _hint = nil)
            return false unless enabled? && triggers.include?(trigger)
            st = stats[trigger]
            st[:fires] += 1
            return false if @busy
            model = current_model
            return skip(:no_model) unless model
            watch = watch_list(model)
            return skip(:nothing_docked) if watch.empty?
            return skip(:select_tool) if SYNC_TRIGGERS.include?(trigger) && gate_select? && select_tool_active?(model)
            return skip(:nothing_moved) unless needs_follow?(watch)
            run_engine(model, trigger, st)
          rescue StandardError => e
            fail_poll(trigger, e)
          end

          def skip(reason)
            @last_skip = reason
            false
          end

          def run_engine(model, trigger, st)
            @busy = true
            held = F.instance_variable_get(:@live_busy)
            F.instance_variable_set(:@live_busy, true)
            st[:ran] += 1
            n = F.run!(model, live: true)
            st[:moved] += n
            @errors = 0
            @total = (@total || 0) + n
            log("trigger=#{trigger} followed=#{n} total=#{@total}") if n.positive?
            n.positive?
          ensure
            F.instance_variable_set(:@live_busy, held)
            @busy = false
          end

          def fail_poll(trigger, err)
            @errors = (@errors || 0) + 1
            @last_error = "#{trigger}: #{err.class}: #{err.message}"
            log("ERROR #{@last_error}", force: true)
            if @errors >= MAX_ERRORS
              @disabled = true
              log('live follow switched off after repeated errors (release still attaches)', force: true)
            end
            false
          end

          def report
            lines = ['[ISOframe][Lumen live] trigger report']
            lines << format('  enabled=%s debug=%s triggers=%s', enabled?, debug?, triggers.join(','))
            ALL_TRIGGERS.each do |t|
              s = stats[t]
              lines << format('  %-9s fired=%-6d ran=%-5d moved=%-5d', t, s[:fires], s[:ran], s[:moved])
            end
            lines << "  last tool: #{@last_tool.inspect}  last active_tool_id: #{@last_tool_id.inspect}  select-gate: #{gate_select?}"
            lines << "  last skip: #{@last_skip.inspect}   last error: #{@last_error.inspect}"
            lines << "  timer armed: #{!@timer_id.nil?}   docked strips watched: #{@watch ? @watch.size : 0}"
            text = lines.join("\n")
            puts text
            text
          end

          def reset_stats!
            @stats = nil
            @total = 0
            @last_skip = nil
            @last_error = nil
          end

          # ------------------------------------------------------------ timer
          def ensure_timer!
            return if @timer_id
            return unless defined?(UI) && UI.respond_to?(:start_timer)
            @timer_id = UI.start_timer(TICK_SECONDS, true) { tick! }
          end

          def stop_timer!
            return unless @timer_id
            UI.stop_timer(@timer_id) if defined?(UI) && UI.respond_to?(:stop_timer)
            @timer_id = nil
          end

          def tick!
            poll!(:timer)
          rescue StandardError
            nil
          end

          # ------------------------------------------------------------ install
          def install!
            return if @installed
            return unless defined?(Sketchup::ModelObserver) && Sketchup.respond_to?(:add_observer)
            @installed = true
            @attached = {}
            Sketchup.add_observer(AppObs.new)
            attach!(Sketchup.active_model) if Sketchup.active_model
            ensure_timer!
          end

          def attach!(model)
            return unless model
            @attached ||= {}
            return if @attached[model.object_id]
            @attached[model.object_id] = true
            @model = model
            @dirty = true
            armed = []
            armed << attach_one(:model) { model.add_observer(CommitObs.new) }
            armed << attach_one(:view) { model.active_view.add_observer(ViewObs.new) }
            armed << attach_one(:entities) { model.entities.add_observer(EntitiesObs.new) }
            armed << attach_one(:tool) { model.tools.add_observer(ToolsObs.new) }
            log("armed: #{armed.compact.join(' ')} + timer(#{(TICK_SECONDS * 1000).round} ms)")
          end

          def attach_one(name)
            yield
            name
          rescue StandardError => e
            log("could not attach #{name} observer: #{e.message}", force: true)
            nil
          end

          def note_tool(name, id)
            @last_tool = [name, id]
            log("active tool: #{name.inspect} id=#{id.inspect}")
          end

          if defined?(Sketchup::ModelObserver)
            class CommitObs < Sketchup::ModelObserver
              def onTransactionCommit(_model)
                FollowLive.mark_dirty!
              rescue StandardError
                nil
              end

              def onTransactionUndo(_model)
                FollowLive.mark_dirty!
              rescue StandardError
                nil
              end

              def onTransactionRedo(_model)
                FollowLive.mark_dirty!
              rescue StandardError
                nil
              end
            end

            class AppObs < Sketchup::AppObserver
              def expectsStartupModelNotifications
                true
              end

              def onNewModel(model)
                FollowLive.attach!(model)
              end

              def onOpenModel(model)
                FollowLive.attach!(model)
              end
            end
          end

          if defined?(Sketchup::ViewObserver)
            class ViewObs < Sketchup::ViewObserver
              def onViewChanged(_view)
                FollowLive.poll!(:view)
              rescue StandardError
                nil
              end
            end
          end

          if defined?(Sketchup::EntitiesObserver)
            class EntitiesObs < Sketchup::EntitiesObserver
              def onElementModified(_entities, entity)
                FollowLive.poll!(:entities, entity)
              rescue StandardError
                nil
              end
            end
          end

          if defined?(Sketchup::ToolsObserver)
            class ToolsObs < Sketchup::ToolsObserver
              def onActiveToolChanged(_tools, name = nil, id = nil, *_rest)
                FollowLive.note_tool(name, id)
                FollowLive.poll!(:tool)
              rescue StandardError
                nil
              end

              def onToolStateChanged(_tools, name = nil, id = nil, *_rest)
                FollowLive.note_tool(name, id) if FollowLive.debug?
                FollowLive.poll!(:tool)
              rescue StandardError
                nil
              end
            end
          end

          install!
        end
      end
    end
  end
end
