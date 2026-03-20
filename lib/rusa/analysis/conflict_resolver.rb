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

      #: (state_id: Integer, lookahead: Symbol, existing_action: Shift | Reduce | Accept, new_action: Shift | Reduce | Accept, resolved_action: Shift | Reduce | Accept | nil, message: String) -> void
      def initialize(
        state_id:,
        lookahead:,
        existing_action:,
        new_action:,
        resolved_action:,
        message:
      )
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
      #: (Shift | Reduce | Accept, Shift | Reduce | Accept, Symbol, Grammar::Grammar, state_id: Integer, productions_by_id: Hash[Integer?, Grammar::Production]) -> [Shift | Reduce | Accept | nil, ConflictReport]
      def resolve(existing_action, new_action, lookahead, grammar, state_id:, productions_by_id:)
        report = build_report(
          existing_action,
          new_action,
          lookahead,
          grammar,
          state_id: state_id,
          productions_by_id: productions_by_id
        )

        [report.resolved_action, report]
      end

      private

      #: (Shift | Reduce | Accept, Shift | Reduce | Accept, Symbol, Grammar::Grammar, state_id: Integer, productions_by_id: Hash[Integer?, Grammar::Production]) -> ConflictReport
      def build_report(
        existing_action,
        new_action,
        lookahead,
        grammar,
        state_id:,
        productions_by_id:
      )
        return resolve_shift_reduce(
          existing_action,
          new_action,
          lookahead,
          grammar,
          productions_by_id,
          state_id
        ) if existing_action.is_a?(Shift) && new_action.is_a?(Reduce)

        return resolve_shift_reduce(
          new_action,
          existing_action,
          lookahead,
          grammar,
          productions_by_id,
          state_id
        ) if existing_action.is_a?(Reduce) && new_action.is_a?(Shift)

        return resolve_reduce_reduce(
          existing_action,
          new_action,
          lookahead,
          state_id
        ) if existing_action.is_a?(Reduce) && new_action.is_a?(Reduce)

        duplicate_action_report(
          state_id,
          lookahead,
          existing_action,
          new_action
        )
      end

      #: (Shift, Reduce, Symbol, Grammar::Grammar, Hash[Integer?, Grammar::Production], Integer) -> ConflictReport
      def resolve_shift_reduce(
        shift_action,
        reduce_action,
        lookahead,
        grammar,
        productions_by_id,
        state_id
      )
        shift_precedence = grammar.precedence_for(lookahead)
        reduce_production = productions_by_id.fetch(reduce_action.production_id)
        reduce_precedence = reduce_production.precedence(grammar)

        resolved_action, message = if shift_precedence && reduce_precedence
                                     compare_precedences(
                                       shift_action,
                                       reduce_action,
                                       shift_precedence,
                                       reduce_precedence
                                     )
                                   else
                                     default_shift_resolution(shift_action, lookahead)
                                   end

        build_conflict_report(
          state_id: state_id,
          lookahead: lookahead,
          existing_action: shift_action,
          new_action: reduce_action,
          resolved_action: resolved_action,
          message: message
        )
      end

      #: (Shift, Reduce, Grammar::Precedence, Grammar::Precedence) -> [Shift | Reduce | nil, String]
      def compare_precedences(shift_action, reduce_action, shift_precedence, reduce_precedence)
        if shift_precedence.level > reduce_precedence.level
          return higher_token_precedence_result(shift_action)
        end

        if shift_precedence.level < reduce_precedence.level
          return higher_production_precedence_result(reduce_action)
        end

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

      #: (Reduce, Reduce, Symbol, Integer) -> ConflictReport
      def resolve_reduce_reduce(existing_action, new_action, lookahead, state_id)
        resolved_action = [existing_action, new_action].min_by do |action|
          action.production_id || -1
        end

        build_conflict_report(
          state_id: state_id,
          lookahead: lookahead,
          existing_action: existing_action,
          new_action: new_action,
          resolved_action: resolved_action,
          message: "reduce/reduce conflict on #{lookahead} resolved by earlier production"
        )
      end

      #: (Integer, Symbol, Shift | Reduce | Accept, Shift | Reduce | Accept) -> ConflictReport
      def duplicate_action_report(state_id, lookahead, existing_action, new_action)
        build_conflict_report(
          state_id: state_id,
          lookahead: lookahead,
          existing_action: existing_action,
          new_action: new_action,
          resolved_action: existing_action,
          message: "duplicate action kept for #{lookahead}"
        )
      end

      #: (Shift, Symbol) -> [Shift, String]
      def default_shift_resolution(shift_action, lookahead)
        [shift_action, "shift/reduce conflict on #{lookahead} resolved by default shift"]
      end

      #: (Shift) -> [Shift, String]
      def higher_token_precedence_result(shift_action)
        [shift_action, "shift/reduce conflict resolved by higher token precedence"]
      end

      #: (Reduce) -> [Reduce, String]
      def higher_production_precedence_result(reduce_action)
        [reduce_action, "shift/reduce conflict resolved by higher production precedence"]
      end

      #: (state_id: Integer, lookahead: Symbol, existing_action: Shift | Reduce | Accept, new_action: Shift | Reduce | Accept, resolved_action: Shift | Reduce | Accept | nil, message: String) -> ConflictReport
      def build_conflict_report(
        state_id:,
        lookahead:,
        existing_action:,
        new_action:,
        resolved_action:,
        message:
      )
        ConflictReport.new(
          state_id: state_id,
          lookahead: lookahead,
          existing_action: existing_action,
          new_action: new_action,
          resolved_action: resolved_action,
          message: message
        )
      end
    end
  end
end
