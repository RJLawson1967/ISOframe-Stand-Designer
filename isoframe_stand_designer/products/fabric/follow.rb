# frozen_string_literal: true
# When a Fabric wall is moved, every accessory already attached to it moves
# with it: side feet, mid feet, base supports, screens, shelves, lights,
# and ceilings. The follow runs after the Move operation closes so Ctrl+Z
# still undoes the move as one step.

module ISOframe
  module StandDesigner
    module Products
      module Fabric
        module Follow
          module_function

          def install!(model = nil)
            model ||= (Sketchup.active_model if defined?(Sketchup))
            return unless model
            @observers ||= {}
            return if @observers[model.object_id]
            obs = ModelObs.new
            model.add_observer(obs)
            @observers[model.object_id] = obs
            remember_poses!(model)
          rescue StandardError => e
            puts "[ISOframe][Fabric] follow install failed: #{e.message}"
          end

          def follow_all!(model)
            return unless model
            return if @following
            hosts = moved_hosts(model)
            joins_moved = carry_join_posts!(model)
            remember_poses!(model)
            return if hosts.empty? && !joins_moved
            @following = true
            hosts.each { |wall| sync_host!(wall) }
          rescue StandardError => e
            puts "[ISOframe][Fabric] accessory follow failed: #{e.message}"
          ensure
            @following = false
          end

          def remember_poses!(model)
            @last_host_tr = {}
            @last_join_tr = {}
            accessory_hosts(model).each { |wall| @last_host_tr[host_key(wall)] = wall.transformation }
            fabric_joins(model).each { |join| @last_join_tr[host_key(join)] = join.transformation }
          rescue StandardError
            nil
          end

          # A joining corner post is its own instance. When the stand moves,
          # both walls at that corner move together and the post stays on the
          # corner. A copy sitting away from the corner is left where it is.
          def carry_join_posts!(model)
            @last_join_tr ||= {}
            @last_host_tr ||= {}
            return false if @last_join_tr.empty? && @last_host_tr.empty?
            moved_any = false
            fabric_joins(model).each do |join|
              key = host_key(join)
              old_join = @last_join_tr[key]
              a, b = join_partners(model, join)
              next unless a && b && old_join
              oa = @last_host_tr[host_key(a)]
              ob = @last_host_tr[host_key(b)]
              next unless oa && ob
              next if same_pose?(a.transformation, oa) || same_pose?(b.transformation, ob)
              da = a.transformation * oa.inverse
              db = b.transformation * ob.inverse
              next unless same_motion?(da, db)
              next unless join_was_at_corner?(old_join, oa, ob, a, b)
              want = da * old_join
              next if same_pose?(join.transformation, want)
              join.transformation = want
              Constraints.snap_floor_sitting_to_floor!(join) if defined?(Constraints)
              moved_any = true
            end
            moved_any
          rescue StandardError => e
            puts "[ISOframe][Fabric] join post carry failed: #{e.message}"
            false
          end

          def fabric_joins(model)
            found = []
            [model.entities, model.active_entities].each do |ents|
              next unless ents
              ents.grep(Sketchup::ComponentInstance).each do |ent|
                next unless ent && ent.valid?
                next unless fabric_join?(ent)
                found << ent unless found.include?(ent)
              end
            end
            found
          rescue StandardError
            []
          end

          def fabric_join?(ent)
            return false unless ent && ent.valid?
            type = Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s
            return true if type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN
            defn = ent.respond_to?(:definition) && ent.definition ? ent.definition.name.to_s : ''
            return true if defn.start_with?('ISOframe Fabric Join Post')
            ent.name.to_s.start_with?('ISOframe Fabric Join')
          rescue StandardError
            false
          end

          def join_partners(model, join)
            return [nil, nil] unless defined?(Geometry)
            walls = Geometry.partner_walls_for_join(join)
            [walls[0], walls[1]]
          rescue StandardError
            [nil, nil]
          end

          def join_was_at_corner?(old_join, oa, ob, wall_a, wall_b)
            origin = old_join.origin
            tips = []
            [wall_a, wall_b].each_with_index do |wall, i|
              tr = i.zero? ? oa : ob
              next unless wall && tr
              w = Geometry.wall_local_width_mm(wall)
              tips << Geom::Point3d.new(0, 0, 0).transform(tr)
              tips << Geom::Point3d.new(w.to_f.mm, 0, 0).transform(tr)
            end
            tips.any? { |tip| tip.distance(origin) <= 80.mm }
          rescue StandardError
            false
          end

          def same_pose?(a, b)
            return false unless a && b
            a.origin.distance(b.origin) <= 0.1.mm &&
              a.xaxis.samedirection?(b.xaxis) &&
              a.yaxis.samedirection?(b.yaxis)
          rescue StandardError
            false
          end

          def same_motion?(da, db)
            return false unless da && db
            return false if da.origin.distance(db.origin) > 2.mm
            da.xaxis.samedirection?(db.xaxis) && da.yaxis.samedirection?(db.yaxis)
          rescue StandardError
            false
          end

          def accessory_hosts(model)
            out = []
            model.active_entities.grep(Sketchup::ComponentInstance).each do |ent|
              next unless ent && ent.valid?
              out << ent if host?(ent)
            end
            out
          rescue StandardError
            []
          end

          def moved_hosts(model)
            @last_tr ||= {}
            seen = {}
            moved = []
            accessory_hosts(model).each do |wall|
              key = host_key(wall)
              next if key.empty?
              tr = transform_key(wall)
              seen[key] = tr
              moved << wall if @last_tr[key] != tr
            end
            @last_tr = seen
            moved
          rescue StandardError
            accessory_hosts(model)
          end

          def host_key(ent)
            return '' unless ent
            ent.respond_to?(:persistent_id) ? ent.persistent_id.to_s : ent.entityID.to_s
          rescue StandardError
            ''
          end

          def transform_key(ent)
            ent.transformation.to_a
          rescue StandardError
            nil
          end

          ACCESSORY_FLAGS = %w[
            fabric_side_foot fabric_mid_foot fabric_screen_holder fabric_floodlight
            fabric_shelf fabric_ceiling lumen_ceiling fabric_screen_foot
          ].freeze

          def host?(ent)
            return false unless ent && ent.valid?
            ACCESSORY_FLAGS.each do |flag|
              return false if Attributes.get(ent, flag).to_s == '1'
            end
            return true if defined?(LeftReturn) && LeftReturn.respond_to?(:return_module?) && LeftReturn.return_module?(ent)
            type = Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_TYPE).to_s
            return true if type == ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_WALL
            range = Attributes.get(ent, ::ISOframe::StandDesigner::Constants::KEY_RANGE).to_s
            range == ::ISOframe::StandDesigner::Constants::RANGE_FABRIC &&
              type != ::ISOframe::StandDesigner::Constants::TYPE_FABRIC_JOIN &&
              type != 'fabric_counter'
          rescue StandardError
            false
          end

          def sync_host!(wall)
            return unless wall && wall.valid?
            SideFeet.sync_wall!(wall) if defined?(SideFeet) && SideFeet.respond_to?(:sync_wall!)
            MidFeet.sync_wall!(wall) if defined?(MidFeet) && MidFeet.respond_to?(:sync_wall!)
            ScreenHolders.sync_wall!(wall) if defined?(ScreenHolders) && ScreenHolders.respond_to?(:sync_wall!)
            Floodlight.sync_wall!(wall) if defined?(Floodlight) && Floodlight.respond_to?(:sync_wall!)
            Shelf.sync_wall!(wall) if defined?(Shelf) && Shelf.respond_to?(:sync_wall!)
            Ceiling.sync_wall!(wall) if defined?(Ceiling) && Ceiling.respond_to?(:sync_wall!)
            LumenCeiling.sync_wall!(wall) if defined?(LumenCeiling) && LumenCeiling.respond_to?(:sync_wall!)
          rescue StandardError => e
            puts "[ISOframe][Fabric] host follow failed: #{e.message}"
          end

          class ModelObs < Sketchup::ModelObserver
            def onTransactionCommit(model)
              Follow.schedule!(model)
            rescue StandardError
              nil
            end

            def onTransactionUndo(model)
              Follow.schedule!(model)
            rescue StandardError
              nil
            end

            def onTransactionRedo(model)
              Follow.schedule!(model)
            rescue StandardError
              nil
            end
          end

          def schedule!(model)
            return unless model
            return if @following
            if defined?(Constraints) && Constraints.respond_to?(:defer_undoable!)
              Constraints.defer_undoable!(model) { follow_all!(model) }
            else
              return if @scheduled
              @scheduled = true
              UI.start_timer(0.0, false) do
                @scheduled = false
                follow_all!(model)
              end
            end
          rescue StandardError
            @scheduled = false
          end
        end
      end
    end
  end
end
