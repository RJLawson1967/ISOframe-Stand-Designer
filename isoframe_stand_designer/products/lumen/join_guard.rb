# frozen_string_literal: true
# Keep a Wave <-> Lumen join stable (v0.1.136). Products::Lumen only.
#
# v0.1.135's live follow (follow_live.rb, locked) and the commit-time strip clean-up
# (follow.rb, locked) both go through Follow.run! / FollowLive.poll!. Those fire on
# the entity changes a join makes, and the clean-up opens its own operation. Either
# one, running in the middle of Docking.join!, can move the Lumen module off the dock
# pose or erase the strip join! is placing (a strip is deleted when the pair is no
# longer on that pose).
#
# While Docking.join! is on the stack, poll! and run! do nothing and a clean-up is
# only remembered. It runs from a 0-second timer, so it happens after the Join tool
# has committed, so it cannot open a second operation or delete the new strip.
# follow_live.rb, follow.rb and docking.rb are not edited; the wrappers are aliases.
# Flex is unaffected: the guard is raised only around Docking.join!.

module ISOframe
  module StandDesigner
    module Products
      module Lumen
        module JoinGuard
          module_function

          def active?
            @depth.to_i.positive?
          end

          def activate
            @depth = @depth.to_i + 1
            begin
              yield
            ensure
              @depth -= 1
              flush! if @depth.zero?
            end
          end

          def defer!(model)
            @deferred_model = model
          end

          # After the join returns. A timer, so this does not run inside the Join
          # tool's still-open operation and does not open a second one.
          def flush!
            model = @deferred_model
            @deferred_model = nil
            return unless model
            fire = proc do
              next if active?
              Follow.run_in_operation!(model)
            end
            if defined?(UI) && UI.respond_to?(:start_timer)
              UI.start_timer(0.0, false, &fire)
            else
              fire.call
            end
          end
        end

        class << FollowLive
          alias_method :poll_outside_guard!, :poll!
          def poll!(trigger, hint = nil)
            return false if JoinGuard.active?
            poll_outside_guard!(trigger, hint)
          end
        end

        class << Follow
          alias_method :run_outside_join!, :run!
          def run!(model, live: false)
            return 0 if JoinGuard.active?
            run_outside_join!(model, live: live)
          end

          alias_method :run_in_operation_outside_join!, :run_in_operation!
          def run_in_operation!(model)
            if JoinGuard.active?
              JoinGuard.defer!(model)
              return 0
            end
            run_in_operation_outside_join!(model)
          end
        end

        class << Docking
          alias_method :join_outside_guard!, :join!
          def join!(wave, wave_end, lumen)
            JoinGuard.activate { join_outside_guard!(wave, wave_end, lumen) }
          end
        end
      end
    end
  end
end
