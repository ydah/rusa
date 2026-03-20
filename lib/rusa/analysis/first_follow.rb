# frozen_string_literal: true

require "set"

module Rusa
  module Analysis
    # FIRST/FOLLOW sets drive lookahead computation for parser construction.
    class FirstFollow
      EMPTY = :$empty

      attr_reader :first_sets, :follow_sets

      def initialize(grammar)
        @grammar = grammar
        @first_sets = {}
        @follow_sets = {}
        initialize_sets
        compute_first_sets
        compute_follow_sets
      end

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

      attr_reader :grammar

      def initialize_sets
        grammar.terminals.each_key do |name|
          first_sets[name] = Set[name]
        end

        grammar.nonterminals.each_key do |name|
          first_sets[name] = Set.new
          follow_sets[name] = Set.new
        end
      end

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

      def compute_follow_sets
        follow_sets[grammar.start_symbol].add(Grammar::Grammar::END_OF_INPUT)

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
