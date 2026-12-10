# frozen_string_literal: true
# Lumen follows its Wave host (v0.1.133). Products::Lumen only - it never edits Wave
# code or Wave files; it only READS Wave module poses after a commit.
#
# Wave flex (and any hand move of Wave modules) is committed by the Wave tools like
# any other operation, and the Wave modules end up with new transformations. A
# Lumen chain docked to a Wave module end (see Docking, one strip per docked end)
# keeps the stored relation  Lumen pose = Wave end frame * rel  (rel is constant:
# 20 mm out, 18.5 mm behind), exactly like a table follows its host Wave module.
#
# After each committed operation (ModelObserver, same pattern as Constraints) a
# deferred run compares the Wave modules' poses with the last snapshot:
#   - a docked Wave module that MOVED (and whose Lumen chain did not) pulls its whole
#     Lumen chain (modules + Internal 90 posts) rigidly to the stored relation;
#   - that chain then pulls any further Wave row docked on its other end, and so on,
#     so a wall Wave - Lumen chain - Wave moves as one piece;
#   - the follow is one transparent operation merged into the flex undo step.
# A Lumen chain that moved by itself (Join / hand move) never drags its Wave host:
# the Docking sync erases strips that no longer match.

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

          def poses
            @poses ||= {}
          end

          def tracked(model)
            model.active_entities.grep(Sketchup::ComponentInstance).select do |e|
              D.wave_module?(e) || G.lumen_module?(e)
            end
          end

          def snapshot!(model)
            @poses = {}
            tracked(model).each { |e| @poses[e.entityID] = e.transformation }
            @poses
          end

          def same_pose?(a, b)
            return false unless a && b
            return false unless a.origin.distance(b.origin) <= POSE_TOL_MM.mm
            dx = a.xaxis.x * b.xaxis.x + a.xaxis.y * b.xaxis.y + a.xaxis.z * b.xaxis.z
            dy = a.yaxis.x * b.yaxis.x + a.yaxis.y * b.yaxis.y + a.yaxis.z * b.yaxis.z
            dx > 0.9999999 && dy > 0.9999999
          end

          # Only entities that were in the last snapshot count as moved.
          def moved?(ent)
            old = poses[ent.entityID]
            old && !same_pose?(old, ent.transformation)
          end

          # Returns the number of blocks (Lumen chains / Wave rows) that followed.
          def run!(model)
            return 0 unless model
            strips = D.strips(model)
            if strips.empty? || poses.empty?
              snapshot!(model)
              return 0
            end
            waves = {}
            D.wave_instances(model).each { |w| waves[G.persistent_id_str(w)] = w }
            moved_wave = waves.values.select { |w| moved?(w) }
            moved_lumen = G.lumen_instances(model).select { |l| G.lumen_module?(l) && moved?(l) }
            if moved_wave.empty?
              snapshot!(model)
              return 0
            end
            done = {}
            moved_wave.each { |w| done[w.entityID] = true }
            moved_lumen.each { |l| done[l.entityID] = true }
            followed = 0
            12.times do
              progress = false
              D.strips(model).each do |s|
                w = waves[D.strip_wave_pid(s)]
                l = G.find_module_by_pid(model, D.strip_lumen_pid(s))
                next unless w && l && G.entity_alive?(w) && G.entity_alive?(l)
                end_sym = D.strip_wave_end(s)
                target = D.lumen_target(w, end_sym, l)
                next if D.pose_close?(l.transformation, target)
                graph = CH.build_graph(model)
                group = CH.component(graph, l)
                if done[w.entityID] && group.none? { |m| done[m.entityID] }
                  D.move_lumen_group!(graph, group, l, target)
                  group.each { |m| done[m.entityID] = true }
                  followed += 1
                  progress = true
                elsif group.any? { |m| done[m.entityID] }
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
            D.sync!(model)
            snapshot!(model)
            followed
          end

          # Runs the follow as ONE transparent operation (merged into the flex undo
          # step). Called from a timer, never from inside the observer callback.
          def pending?(model)
            return false if poses.empty? || D.strips(model).empty?
            D.wave_instances(model).any? { |w| moved?(w) }
          end

          def run_in_operation!(model)
            return 0 unless model
            unless pending?(model)
              snapshot!(model)
              return 0
            end
            if model.respond_to?(:start_operation)
              model.start_operation('Lumen follows Wave', true, false, true)
              begin
                n = run!(model)
                model.commit_operation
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
            else
              run!(model)
            end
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

              def onTransactionUndo(model)
                Follow.snapshot!(model)
              rescue StandardError
                nil
              end

              def onTransactionRedo(model)
                Follow.snapshot!(model)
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

          install!
        end
      end
    end
  end
end
