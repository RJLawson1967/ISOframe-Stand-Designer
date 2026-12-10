# frozen_string_literal: true
# Lumen follows its Wave host + strip clean-up (v0.1.133 / v0.1.134). Products::Lumen
# only - it never edits Wave code or Wave files; it only READS Wave poses / flex.
#
# A Lumen chain docked to a Wave module end (see Docking, one strip per docked end)
# keeps the stored relation  Lumen pose = Wave END FRAME * rel  (20 mm out, 18.5 mm
# behind, the end frame includes the free-end flex yaw), like a table follows its host.
#
# What counts as "the Wave end moved" is the END FRAME of the docked end, not the
# module's own transformation: flexing a module with its hinge fixed leaves the
# instance transformation unchanged and only moves its free end (the v0.1.133 gap).
#
# Two triggers, same engine (run!):
#   * LIVE   - an EntityObserver on docked Wave modules runs the follow during the Flex /
#              Move drag (no operation is opened: the tool's own operation is open). Strips
#              are only re-posed there, never erased. Disabled with LIVE_FOLLOW = false.
#   * COMMIT - ModelObserver#onTransactionCommit schedules a deferred run (timer, never
#              inside the callback) that finishes the follow exactly, erases strips whose
#              Wave or Lumen module is deleted / moved away / duplicated, and rebuilds legacy
#              strips. It is ONE transparent operation merged into the user's undo step
#              (so Undo / Redo of the delete or the flex restores strip and modules
#              together). No operation is opened when nothing needs doing.
#
# A Lumen chain that moved by itself (Join / hand move) never drags its Wave host:
# the commit run erases a strip that no longer matches.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module Follow
          module_function

          G = Products::Lumen::Geometry
          D = Products::Lumen::Docking
          CH = Products::Lumen::Chains

          POSE_TOL_MM = 0.05
          EXACT_TOL_MM = 0.01
          LIVE_FOLLOW = true
          SELECT_TOOL_ID = 21_022

          def poses
            @poses ||= {}
          end

          def frames
            @frames ||= {}
          end

          def tracked(model)
            model.active_entities.grep(Sketchup::ComponentInstance).select { |e| G.lumen_module?(e) }
          end

          def frame_key(strip)
            [D.strip_wave_pid(strip), D.strip_wave_end(strip)]
          end

          def current_frame(strip, waves)
            w = waves[D.strip_wave_pid(strip)]
            return nil unless w && G.entity_alive?(w)
            D.end_frame(w, D.strip_wave_end(strip))[:frame]
          end

          # Poses of every Lumen module + the Wave end frame of every strip.
          def snapshot!(model)
            @poses = {}
            tracked(model).each { |e| @poses[e.entityID] = e.transformation }
            @frames = {}
            waves = D.wave_by_pid_map(model)
            D.strips(model).each do |s|
              f = current_frame(s, waves)
              @frames[frame_key(s)] = f if f
            end
            true
          end

          def same_pose?(a, b, tol_mm = POSE_TOL_MM)
            return false unless a && b
            return false unless a.origin.distance(b.origin) <= tol_mm.mm
            dx = a.xaxis.x * b.xaxis.x + a.xaxis.y * b.xaxis.y + a.xaxis.z * b.xaxis.z
            dy = a.yaxis.x * b.yaxis.x + a.yaxis.y * b.yaxis.y + a.yaxis.z * b.yaxis.z
            dx > 0.99999999 && dy > 0.99999999
          end

          def exact_close?(a, b)
            same_pose?(a, b, EXACT_TOL_MM)
          end

          def lumen_moved?(ent)
            old = poses[ent.entityID]
            old && !same_pose?(old, ent.transformation)
          end

          def frame_moved?(strip, frame)
            old = frames[frame_key(strip)]
            old && frame && !same_pose?(old, frame)
          end

          def remember_pose!(mods)
            mods.each { |m| poses[m.entityID] = m.transformation if G.entity_alive?(m) }
          end

          # The follow engine. live: true = observer call during a drag (poses only, no
          # erase, host-frame snapshot kept). Returns the number of blocks that followed.
          def run!(model, live: false)
            return 0 unless model
            if D.strips(model).empty?
              snapshot!(model) unless live
              return 0
            end
            waves = D.wave_by_pid_map(model)
            self_moved = {}
            tracked(model).each { |l| self_moved[l.entityID] = true if lumen_moved?(l) }
            done = {}
            followed = 0
            12.times do
              progress = false
              D.strips(model).each do |s|
                w = waves[D.strip_wave_pid(s)]
                l = G.find_module_by_pid(model, D.strip_lumen_pid(s))
                next unless w && l && G.entity_alive?(w) && G.entity_alive?(l)
                end_sym = D.strip_wave_end(s)
                target = D.lumen_target(w, end_sym, l)
                next if exact_close?(l.transformation, target)
                graph = CH.build_graph(model)
                group = CH.component(graph, l)
                lumen_busy = group.any? { |m| done[m.entityID] }
                if frame_moved?(s, D.end_frame(w, end_sym)[:frame]) && !lumen_busy &&
                   group.none? { |m| self_moved[m.entityID] }
                  D.move_lumen_group!(graph, group, l, target)
                  group.each { |m| done[m.entityID] = true }
                  remember_pose!(group)
                  followed += 1
                  progress = true
                elsif lumen_busy
                  row = D.wave_row(model, w)
                  next if row.any? { |m| done[m.entityID] }
                  D.move_wave_row!(row, w, end_sym, l)
                  row.each { |m| done[m.entityID] = true }
                  followed += 1
                  progress = true
                end
              end
              break unless progress
            end
            if live
              D.sync!(model, erase: false) if followed.positive?
            else
              D.sync!(model)
              snapshot!(model)
            end
            followed
          end

          # Read-only: does a commit run have anything to do?
          def pending?(model)
            return false if D.strips(model).empty?
            return true if D.strips_stale?(model)
            waves = D.wave_by_pid_map(model)
            D.strips(model).any? do |s|
              w = waves[D.strip_wave_pid(s)]
              l = G.find_module_by_pid(model, D.strip_lumen_pid(s))
              next false unless w && l
              end_sym = D.strip_wave_end(s)
              frame_moved?(s, D.end_frame(w, end_sym)[:frame]) &&
                !exact_close?(l.transformation, D.lumen_target(w, end_sym, l))
            end
          rescue StandardError
            false
          end

          # Runs the commit work as ONE transparent operation (merged into the previous
          # undo step). Called from a timer, never from inside an observer callback.
          def run_in_operation!(model)
            return 0 unless model
            unless pending?(model)
              snapshot!(model)
              watch_waves!(model)
              return 0
            end
            return finish_without_operation!(model) unless model.respond_to?(:start_operation)
            model.start_operation('Lumen strip / follow', true, false, true)
            begin
              n = run!(model)
              model.commit_operation
              watch_waves!(model)
              n
            rescue StandardError => e
              begin
                model.abort_operation
              rescue StandardError
                nil
              end
              puts "[ISOframe][Lumen] follow failed: #{e.message}"
              snapshot!(model)
              0
            end
          end

          def finish_without_operation!(model)
            n = run!(model)
            watch_waves!(model)
            n
          end

          def schedule!(model)
            return if @running || @pending
            @pending = true
            UI.start_timer(0.0, false) do
              @pending = false
              begin
                @running = true
                run_in_operation!(model)
              ensure
                @running = false
              end
            end
          end

          def live_tool_ok?(model)
            id = model.tools.active_tool_id
            id && id != SELECT_TOOL_ID
          rescue StandardError
            false
          end

          # Called from the Wave instance observer while a tool is dragging. The whole
          # path is rescued; one failure switches the live follow off for the session
          # (the commit run still finishes the job on release).
          def live!(entity)
            return unless LIVE_FOLLOW && !@live_failed
            return if @live_busy || @running
            return unless G.entity_alive?(entity)
            model = entity.model
            return unless model && live_tool_ok?(model)
            @live_busy = true
            run!(model, live: true)
          rescue StandardError => e
            @live_failed = true
            puts "[ISOframe][Lumen] live follow disabled: #{e.message}"
          ensure
            @live_busy = false
          end

          def watch_waves!(model)
            return unless defined?(WaveObserver)
            @wave_watch ||= {}
            waves = D.wave_by_pid_map(model)
            D.strips(model).each do |s|
              w = waves[D.strip_wave_pid(s)]
              next unless w && G.entity_alive?(w)
              next if @wave_watch[w.entityID]
              w.add_observer(WaveObserver.new)
              @wave_watch[w.entityID] = true
            end
          rescue StandardError => e
            puts "[ISOframe][Lumen] watch failed: #{e.message}"
          end

          def install!
            return if @installed
            return unless defined?(Sketchup::ModelObserver) && Sketchup.respond_to?(:add_observer)
            @installed = true
            @attached = {}
            Sketchup.add_observer(AppObs.new)
            attach!(Sketchup.active_model) if Sketchup.active_model
          end

          def attach!(model)
            return unless model
            @attached ||= {}
            return if @attached[model.object_id]
            @attached[model.object_id] = true
            model.add_observer(CommitObserver.new)
            snapshot!(model)
            watch_waves!(model)
          rescue StandardError => e
            puts "[ISOframe][Lumen] follow attach failed: #{e.message}"
          end

          if defined?(Sketchup::ModelObserver)
            class CommitObserver < Sketchup::ModelObserver
              def onTransactionCommit(model)
                Follow.schedule!(model)
              rescue StandardError
                nil
              end

              # Undo / Redo replay user steps together with their merged clean-up. Only
              # refresh the snapshot; a clean-up op is opened only if a stray strip is left.
              def onTransactionUndo(model)
                Follow.snapshot!(model)
                Follow.schedule!(model)
              rescue StandardError
                nil
              end

              def onTransactionRedo(model)
                Follow.snapshot!(model)
                Follow.schedule!(model)
              rescue StandardError
                nil
              end
            end

            class AppObs < Sketchup::AppObserver
              def expectsStartupModelNotifications
                true
              end

              def onNewModel(model)
                Follow.attach!(model)
              end

              def onOpenModel(model)
                Follow.attach!(model)
              end
            end
          end

          if defined?(Sketchup::EntityObserver)
            class WaveObserver < Sketchup::EntityObserver
              def onChangeEntity(entity)
                Follow.live!(entity)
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
