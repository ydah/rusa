# frozen_string_literal: true

module Rusa
  module Analysis
    # Automaton builds the canonical LR(0) state graph.
    class Automaton
      attr_reader :states #: Array[ItemSet]
      attr_reader :transitions #: Hash[Integer, Hash[Symbol, Integer]]

      # @rbs grammar: Grammar::Grammar
      # @rbs return: void
      def initialize(grammar)
        @grammar = grammar
        @states = []
        @transitions = Hash.new do |hash, key|
          hash[key] = {} #: Hash[Symbol, Integer]
        end
        build
      end

      private

      attr_reader :grammar #: Grammar::Grammar

      #: () -> void
      def build
        start_item = Item.new(grammar.augmented_production, 0)
        state0 = ItemSet.new(0, [start_item], grammar)
        @states << state0

        known_states = { kernel_key(state0.kernel_items) => state0 }
        worklist = [state0]

        until worklist.empty?
          current = worklist.shift
          symbols = current.items.map(&:next_symbol).compact.uniq

          symbols.each do |symbol|
            kernel_items = current.items.select { |item| item.next_symbol == symbol }.map(&:advance)
            key = kernel_key(kernel_items)
            target = known_states[key]

            unless target
              target = ItemSet.new(states.length, kernel_items, grammar)
              known_states[key] = target
              states << target
              worklist << target
            end

            transitions[current.id][symbol] = target.id
          end
        end
      end

      # @rbs items: Enumerable[Item]
      # @rbs return: Array[Array[Integer?]]
      def kernel_key(items)
        items.map { |item| [item.production.id, item.dot] }.sort.freeze
      end
    end
  end
end
