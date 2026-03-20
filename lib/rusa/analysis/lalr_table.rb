# frozen_string_literal: true

require "set"

module Rusa
  module Analysis
    # LALRTable merges canonical LR(1) states with the same LR(0) core.
    class LALRTable
      class LR1Item
        attr_reader :production #: Grammar::Production
        attr_reader :dot #: Integer
        attr_reader :lookahead #: Symbol

        # @rbs production: Grammar::Production
        # @rbs dot: Integer
        # @rbs lookahead: Symbol
        # @rbs return: void
        def initialize(production, dot, lookahead)
          @production = production
          @dot = dot
          @lookahead = lookahead
          freeze
        end

        #: () -> Symbol?
        def next_symbol
          production.rhs[dot]
        end

        #: () -> LR1Item
        def advance
          self.class.new(production, dot + 1, lookahead)
        end

        #: () -> bool
        def reduce?
          dot >= production.rhs.length
        end

        #: () -> [Integer?, Integer]
        def core
          [production.id, dot]
        end

        # @rbs other: Object
        # @rbs return: bool
        def ==(other)
          other.is_a?(self.class) &&
            other.production.id == production.id &&
            other.dot == dot &&
            other.lookahead == lookahead
        end
        alias eql? ==

        #: () -> Integer
        def hash
          [production.id, dot, lookahead].hash
        end
      end

      class MergedItem
        attr_reader :production #: Grammar::Production
        attr_reader :dot #: Integer
        attr_reader :lookaheads #: Set[Symbol]

        # @rbs production: Grammar::Production
        # @rbs dot: Integer
        # @rbs lookaheads: Set[Symbol]
        # @rbs return: void
        def initialize(production, dot, lookaheads)
          @production = production
          @dot = dot
          @lookaheads = lookaheads
        end

        #: () -> Symbol?
        def next_symbol
          production.rhs[dot]
        end

        #: () -> bool
        def reduce?
          dot >= production.rhs.length
        end

        #: () -> [Integer?, Integer]
        def core
          [production.id, dot]
        end
      end

      class MergedState
        attr_reader :id #: Integer
        attr_reader :items #: Array[MergedItem]

        # @rbs id: Integer
        # @rbs items: Array[MergedItem]
        # @rbs return: void
        def initialize(id, items)
          @id = id
          @items = items.freeze
          freeze
        end
      end

      attr_reader :action_table #: Hash[Integer, Hash[Symbol, Shift | Reduce | Accept]]
      attr_reader :goto_table #: Hash[Integer, Hash[Symbol, Integer]]
      attr_reader :conflicts #: Array[ConflictReport]
      attr_reader :states #: Array[MergedState]
      attr_reader :transitions #: Hash[Integer, Hash[Symbol, Integer]]

      # @rbs grammar: Grammar::Grammar
      # @rbs first_follow: FirstFollow
      # @rbs return: void
      def initialize(grammar, first_follow: FirstFollow.new(grammar))
        @grammar = grammar
        @first_follow = first_follow
        @resolver = ConflictResolver.new
        @action_table = Hash.new do |hash, key|
          hash[key] = {} #: Hash[Symbol, Shift | Reduce | Accept]
        end
        @goto_table = Hash.new do |hash, key|
          hash[key] = {} #: Hash[Symbol, Integer]
        end
        @conflicts = []
        @states = []
        @transitions = Hash.new do |hash, key|
          hash[key] = {} #: Hash[Symbol, Integer]
        end
        build_tables
      end

      #: () -> String
      def report
        lines = [] #: Array[String]
        lines << "states: #{states.length}"
        conflicts.each do |conflict|
          lines << "state #{conflict.state_id}, lookahead #{conflict.lookahead}: #{conflict.message}"
        end
        lines.join("\n")
      end

      private

      attr_reader :grammar #: Grammar::Grammar
      attr_reader :first_follow #: FirstFollow
      attr_reader :resolver #: ConflictResolver

      #: () -> void
      def build_tables
        canonical_states, canonical_transitions = build_canonical_automaton
        merge_states(canonical_states, canonical_transitions)
        populate_tables
      end

      #: () -> [Array[Set[LR1Item]], Hash[Integer, Hash[Symbol, Integer]]]
      def build_canonical_automaton
        start_item = LR1Item.new(grammar.augmented_production, 0, Grammar::Grammar::END_OF_INPUT)
        state0 = lr1_closure(Set[start_item])

        states = [state0] #: Array[Set[LR1Item]]
        transitions = Hash.new do |hash, key|
          hash[key] = {} #: Hash[Symbol, Integer]
        end #: Hash[Integer, Hash[Symbol, Integer]]
        known = { lr1_state_key(state0) => 0 }
        worklist = [0]

        until worklist.empty?
          state_id = worklist.shift
          state = states[state_id]
          symbols = state.map(&:next_symbol).compact.uniq

          symbols.each do |symbol|
            advanced_items = state.select { |item| item.next_symbol == symbol }.map(&:advance).to_set
            target = lr1_closure(advanced_items)
            key = lr1_state_key(target)
            target_id = known[key]

            unless target_id
              target_id = states.length
              states << target
              known[key] = target_id
              worklist << target_id
            end

            transitions[state_id][symbol] = target_id
          end
        end

        [states, transitions]
      end

      # @rbs items: Enumerable[LR1Item]
      # @rbs return: Set[LR1Item]
      def lr1_closure(items)
        result = items.to_set

        loop do
          changed = false

          result.to_a.each do |item|
            symbol = item.next_symbol
            next unless symbol && grammar.nonterminal?(symbol)

            beta = item.production.rhs[(item.dot + 1)..] || []
            lookaheads = first_follow.first_of_sequence(beta + [item.lookahead]) - Set[FirstFollow::EMPTY]

            grammar.productions_for(symbol).each do |production|
              lookaheads.each do |lookahead|
                candidate = LR1Item.new(production, 0, lookahead)
                next if result.include?(candidate)

                result.add(candidate)
                changed = true
              end
            end
          end

          break unless changed
        end

        result
      end

      # @rbs items: Enumerable[LR1Item]
      # @rbs return: Array[Array[Integer | nil | Symbol]]
      def lr1_state_key(items)
        items.map { |item| [item.production.id, item.dot, item.lookahead] }.sort.freeze
      end

      # @rbs canonical_states: Array[Set[LR1Item]]
      # @rbs canonical_transitions: Hash[Integer, Hash[Symbol, Integer]]
      # @rbs return: void
      def merge_states(canonical_states, canonical_transitions)
        merged_ids = {} #: Hash[Integer, Integer]
        grouped_states = Hash.new do |hash, key|
          hash[key] = [] #: Array[Integer]
        end #: Hash[Array[Array[Integer?]], Array[Integer]]

        canonical_states.each_with_index do |items, index|
          grouped_states[lr0_core_key(items)] << index
        end

        grouped_states.each_with_index do |(_, canonical_indexes), merged_id|
          merged_items = {} #: Hash[[Integer?, Integer], MergedItem]

          canonical_indexes.each do |canonical_id|
            merged_ids[canonical_id] = merged_id
            canonical_states[canonical_id].each do |item|
              merged_items[item.core] ||= MergedItem.new(item.production, item.dot, Set.new)
              merged_items[item.core].lookaheads.add(item.lookahead)
            end
          end

          states << MergedState.new(
            merged_id,
            merged_items.values.sort_by { |item| [item.production.id, item.dot] }
          )
        end

        canonical_transitions.each do |from_id, edges|
          edges.each do |symbol, to_id|
            transitions[merged_ids.fetch(from_id)][symbol] = merged_ids.fetch(to_id)
          end
        end
      end

      # @rbs items: Enumerable[LR1Item]
      # @rbs return: Array[Array[Integer?]]
      def lr0_core_key(items)
        items.map(&:core).sort.freeze
      end

      #: () -> void
      def populate_tables
        productions_by_id = {} #: Hash[Integer?, Grammar::Production]
        grammar.productions.each do |production|
          productions_by_id[production.id] = production
        end

        states.each do |state|
          state.items.each do |item|
            symbol = item.next_symbol

            if symbol && grammar.terminal?(symbol)
              add_action(state.id, symbol, Shift.new(transitions.fetch(state.id).fetch(symbol)), productions_by_id)
              next
            end

            if item.reduce?
              if item.production.lhs == grammar.augmented_start
                add_action(state.id, Grammar::Grammar::END_OF_INPUT, Accept.new, productions_by_id)
              else
                item.lookaheads.each do |lookahead|
                  add_action(state.id, lookahead, Reduce.new(item.production.id), productions_by_id)
                end
              end
            end
          end

          transitions[state.id].each do |symbol, target_state|
            next unless grammar.nonterminal?(symbol)

            goto_table[state.id][symbol] = target_state
          end
        end
      end

      # @rbs state_id: Integer
      # @rbs lookahead: Symbol
      # @rbs action: Shift | Reduce | Accept
      # @rbs productions_by_id: Hash[Integer?, Grammar::Production]
      # @rbs return: void
      def add_action(state_id, lookahead, action, productions_by_id)
        existing = action_table[state_id][lookahead]
        if existing.nil?
          action_table[state_id][lookahead] = action
          return
        end

        return if existing == action

        resolved, report = resolver.resolve(
          existing,
          action,
          lookahead,
          grammar,
          state_id: state_id,
          productions_by_id: productions_by_id
        )
        conflicts << report
        if resolved.nil?
          action_table[state_id].delete(lookahead)
        else
          action_table[state_id][lookahead] = resolved
        end
      end
    end
  end
end
