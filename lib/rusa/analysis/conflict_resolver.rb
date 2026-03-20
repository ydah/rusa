# frozen_string_literal: true

module Rusa
  module Analysis
    class ConflictReport
      attr_reader :state_id #: Integer
      attr_reader :lookahead #: Symbol
      attr_reader :existing_action #: Shift | Reduce | Accept
      attr_reader :new_action #: Shift | Reduce | Accept
      attr_reader :resolved_action #: Shift | Reduce | Accept | nil
      attr_reader :message #: String

      # @rbs state_id: Integer
      # @rbs lookahead: Symbol
      # @rbs existing_action: Shift | Reduce | Accept
      # @rbs new_action: Shift | Reduce | Accept
      # @rbs resolved_action: Shift | Reduce | Accept | nil
      # @rbs message: String
      # @rbs return: void
      def initialize(state_id:, lookahead:, existing_action:, new_action:, resolved_action:, message:)
        @state_id = state_id
        @lookahead = lookahead
        @existing_action = existing_action
        @new_action = new_action
        @resolved_action = resolved_action
        @message = message
        freeze
      end
    end

    # ConflictResolver applies precedence and associativity rules to ACTION conflicts.
    class ConflictResolver
      # @rbs existing_action: Shift | Reduce | Accept
      # @rbs new_action: Shift | Reduce | Accept
      # @rbs lookahead: Symbol
      # @rbs grammar: Grammar::Grammar
      # @rbs state_id: Integer
      # @rbs productions_by_id: Hash[Integer?, Grammar::Production]
      # @rbs return: [Shift | Reduce | Accept | nil, ConflictReport]
      def resolve(existing_action, new_action, lookahead, grammar, state_id:, productions_by_id:)
        report =
          if existing_action.is_a?(Shift) && new_action.is_a?(Reduce)
            resolve_shift_reduce(existing_action, new_action, lookahead, grammar, productions_by_id, state_id)
          elsif existing_action.is_a?(Reduce) && new_action.is_a?(Shift)
            resolve_shift_reduce(new_action, existing_action, lookahead, grammar, productions_by_id, state_id)
          elsif existing_action.is_a?(Reduce) && new_action.is_a?(Reduce)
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

      # @rbs shift_action: Shift
      # @rbs reduce_action: Reduce
      # @rbs lookahead: Symbol
      # @rbs grammar: Grammar::Grammar
      # @rbs productions_by_id: Hash[Integer?, Grammar::Production]
      # @rbs state_id: Integer
      # @rbs return: ConflictReport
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

      # @rbs shift_action: Shift
      # @rbs reduce_action: Reduce
      # @rbs shift_precedence: Grammar::Precedence
      # @rbs reduce_precedence: Grammar::Precedence
      # @rbs return: [Shift | Reduce | nil, String]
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

      # @rbs existing_action: Reduce
      # @rbs new_action: Reduce
      # @rbs lookahead: Symbol
      # @rbs state_id: Integer
      # @rbs return: ConflictReport
      def resolve_reduce_reduce(existing_action, new_action, lookahead, state_id)
        resolved_action = [existing_action, new_action].min_by { |action| action.production_id || -1 }

        ConflictReport.new(
          state_id: state_id,
          lookahead: lookahead,
          existing_action: existing_action,
          new_action: new_action,
          resolved_action: resolved_action,
          message: "reduce/reduce conflict on #{lookahead} resolved by earlier production"
        )
      end

    end
  end
end
