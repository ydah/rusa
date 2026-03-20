# frozen_string_literal: true

require "set"

module Rusa
  module Analysis
    # FIRST/FOLLOW sets drive lookahead computation for parser construction.
    class FirstFollow
      EMPTY = :$empty

      attr_reader :first_sets #: Hash[Symbol, Set[Symbol]]
      attr_reader :follow_sets #: Hash[Symbol, Set[Symbol]]

      # @rbs grammar: Grammar::Grammar
      # @rbs return: void
      def initialize(grammar)
        @grammar = grammar
        @first_sets = {} #: Hash[Symbol, Set[Symbol]]
        @follow_sets = {} #: Hash[Symbol, Set[Symbol]]
        initialize_sets
        compute_first_sets
        compute_follow_sets
      end

      # @rbs symbols: Array[Symbol]
      # @rbs return: Set[Symbol]
      def first_of_sequence(symbols)
        return Set[EMPTY] if symbols.empty?

        result = Set.new

        symbols.each do |symbol|
          first = first_sets.fetch(symbol) { Set[symbol] }
          result.merge(first - Set[EMPTY])
          return result unless first.include?(EMPTY)
        end

        result.add(EMPTY)
        result
      end

      private

      attr_reader :grammar #: Grammar::Grammar

      #: () -> void
      def initialize_sets
        grammar.terminals.each_key do |name|
          first_sets[name] = Set[name]
        end

        grammar.nonterminals.each_key do |name|
          first_sets[name] = Set.new
          follow_sets[name] = Set.new
        end
      end

      #: () -> void
      def compute_first_sets
        loop do
          changed = false

          grammar.productions.each do |production|
            additions = if production.empty?
                          Set[EMPTY]
                        else
                          first_of_sequence(production.rhs)
                        end

            before = first_sets[production.lhs].dup
            first_sets[production.lhs].merge(additions)
            changed ||= before != first_sets[production.lhs]
          end

          break unless changed
        end
      end

      #: () -> void
      def compute_follow_sets
        start_symbol = grammar.start_symbol or raise NoStartSymbolError, "start symbol is not set"
        follow_sets[start_symbol].add(Grammar::Grammar::END_OF_INPUT)

        loop do
          changed = false

          grammar.productions.each do |production|
            production.rhs.each_with_index do |symbol, index|
              next unless grammar.nonterminal?(symbol)

              suffix = production.rhs[(index + 1)..] || []
              suffix_first = first_of_sequence(suffix)

              before = follow_sets[symbol].dup
              follow_sets[symbol].merge(suffix_first - Set[EMPTY])
              if suffix.empty? || suffix_first.include?(EMPTY)
                follow_sets[symbol].merge(follow_sets[production.lhs])
              end
              changed ||= before != follow_sets[symbol]
            end
          end

          break unless changed
        end
      end
    end
  end
end
