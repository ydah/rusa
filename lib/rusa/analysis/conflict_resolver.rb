# frozen_string_literal: true

module Rusa
  module Analysis
    ConflictReport = Struct.new(
      :state_id,
      :lookahead,
      :existing_action,
      :new_action,
      :resolved_action,
      :message,
      keyword_init: true
    )

    # ConflictResolver applies precedence and associativity rules to ACTION conflicts.
    class ConflictResolver
      def resolve(existing_action, new_action, lookahead, grammar, state_id:, productions_by_id:)
        report =
          if shift?(existing_action) && reduce?(new_action)
            resolve_shift_reduce(existing_action, new_action, lookahead, grammar, productions_by_id, state_id)
          elsif reduce?(existing_action) && shift?(new_action)
            resolve_shift_reduce(new_action, existing_action, lookahead, grammar, productions_by_id, state_id)
          elsif reduce?(existing_action) && reduce?(new_action)
            resolve_reduce_reduce(existing_action, new_action, lookahead, state_id)
          else
            ConflictReport.new(
              state_id: state_id,
              lookahead: lookahead,
              existing_action: existing_action,
              new_action: new_action,
              resolved_action: existing_action,
              message: "duplicate action kept for #{lookahead}"
            )
          end

        [report.resolved_action, report]
      end

      private

      def resolve_shift_reduce(shift_action, reduce_action, lookahead, grammar, productions_by_id, state_id)
        shift_precedence = grammar.precedence_for(lookahead)
        reduce_production = productions_by_id.fetch(reduce_action.production_id)
        reduce_precedence = reduce_production.precedence(grammar)

        resolved_action, message =
          if shift_precedence && reduce_precedence
            compare_precedences(shift_action, reduce_action, shift_precedence, reduce_precedence)
          else
            [shift_action, "shift/reduce conflict on #{lookahead} resolved by default shift"]
          end

        ConflictReport.new(
          state_id: state_id,
          lookahead: lookahead,
          existing_action: shift_action,
          new_action: reduce_action,
          resolved_action: resolved_action,
          message: message
        )
      end

      def compare_precedences(shift_action, reduce_action, shift_precedence, reduce_precedence)
        return [shift_action, "shift/reduce conflict resolved by higher token precedence"] if shift_precedence.level > reduce_precedence.level
        return [reduce_action, "shift/reduce conflict resolved by higher production precedence"] if shift_precedence.level < reduce_precedence.level

        case shift_precedence.associativity
        when :left
          [reduce_action, "shift/reduce conflict resolved by left associativity"]
        when :right
          [shift_action, "shift/reduce conflict resolved by right associativity"]
        when :nonassoc
          [nil, "shift/reduce conflict resolved to syntax error by nonassociativity"]
        else
          [shift_action, "shift/reduce conflict resolved by default shift"]
        end
      end

      def resolve_reduce_reduce(existing_action, new_action, lookahead, state_id)
        resolved_action = [existing_action, new_action].min_by(&:production_id)

        ConflictReport.new(
          state_id: state_id,
          lookahead: lookahead,
          existing_action: existing_action,
          new_action: new_action,
          resolved_action: resolved_action,
          message: "reduce/reduce conflict on #{lookahead} resolved by earlier production"
        )
      end

      def shift?(action)
        action.is_a?(Shift)
      end

      def reduce?(action)
        action.is_a?(Reduce)
      end
    end
  end
end
