# frozen_string_literal: true

require "set"

module Rusa
  module Analysis
    # LALRTable merges canonical LR(1) states with the same LR(0) core.
    class LALRTable
      LR1Item = Struct.new(:production, :dot, :lookahead) do
        def next_symbol
          production.rhs[dot]
        end

        def advance
          self.class.new(production, dot + 1, lookahead)
        end

        def reduce?
          dot >= production.rhs.length
        end

        def core
          [production.id, dot]
        end
      end

      MergedItem = Struct.new(:production, :dot, :lookaheads) do
        def next_symbol
          production.rhs[dot]
        end

        def reduce?
          dot >= production.rhs.length
        end

        def core
          [production.id, dot]
        end
      end

      MergedState = Struct.new(:id, :items)

      attr_reader :action_table, :goto_table, :conflicts, :states, :transitions

      def initialize(grammar, automaton = Automaton.new(grammar), first_follow = FirstFollow.new(grammar))
        @grammar = grammar
        @automaton = automaton
        @first_follow = first_follow
        @resolver = ConflictResolver.new
        @action_table = Hash.new { |hash, key| hash[key] = {} }
        @goto_table = Hash.new { |hash, key| hash[key] = {} }
        @conflicts = []
        @states = []
        @transitions = Hash.new { |hash, key| hash[key] = {} }
        build_tables
      end

      def report
        lines = []
        lines << "states: #{states.length}"
        conflicts.each do |conflict|
          lines << "state #{conflict.state_id}, lookahead #{conflict.lookahead}: #{conflict.message}"
        end
        lines.join("\n")
      end

      private

      attr_reader :grammar, :automaton, :first_follow, :resolver

      def build_tables
        canonical_states, canonical_transitions = build_canonical_automaton
        merge_states(canonical_states, canonical_transitions)
        populate_tables
      end

      def build_canonical_automaton
        start_item = LR1Item.new(grammar.augmented_production, 0, Grammar::Grammar::END_OF_INPUT)
        state0 = lr1_closure(Set[start_item])

        states = [state0]
        transitions = Hash.new { |hash, key| hash[key] = {} }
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

      def lr1_state_key(items)
        items.map { |item| [item.production.id, item.dot, item.lookahead] }.sort.freeze
      end

      def merge_states(canonical_states, canonical_transitions)
        merged_ids = {}
        grouped_states = Hash.new { |hash, key| hash[key] = [] }

        canonical_states.each_with_index do |items, index|
          grouped_states[lr0_core_key(items)] << index
        end

        grouped_states.each_with_index do |(_, canonical_indexes), merged_id|
          merged_items = {}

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

      def lr0_core_key(items)
        items.map(&:core).sort.freeze
      end

      def populate_tables
        productions_by_id = grammar.productions.each_with_object({}) do |production, index|
          index[production.id] = production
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
