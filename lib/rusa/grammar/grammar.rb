# frozen_string_literal: true

module Rusa
  module Grammar
    # Grammar keeps the normalized internal representation of the DSL.
    class Grammar
      AUGMENTED_START = :"$start"
      END_OF_INPUT = :"$end"

      attr_accessor :start_symbol
      attr_reader :terminals, :nonterminals, :productions, :precedences, :skip_patterns, :warnings

      def initialize
        @terminals = {}
        @nonterminals = {}
        @productions = []
        @precedences = {}
        @skip_patterns = []
        @warnings = []
        @start_symbol = nil
        @augmented = false
      end

      def add_terminal(name, pattern)
        name = name.to_sym
        raise DuplicateTokenError, "terminal #{name} is already defined" if terminals.key?(name)
        raise DuplicateTokenError, "#{name} is already defined as a nonterminal" if nonterminals.key?(name)

        terminals[name] = TerminalSymbol.new(name, pattern)
      end

      def add_nonterminal(name)
        name = name.to_sym
        raise DuplicateRuleError, "#{name} is already defined as a terminal" if terminals.key?(name)

        nonterminals[name] ||= NonterminalSymbol.new(name)
      end

      def add_production(production)
        add_nonterminal(production.lhs)
        production.id = productions.length
        productions << production
      end

      def add_skip_pattern(pattern)
        skip_patterns << pattern
      end

      def set_precedence(token, level, associativity)
        precedences[token.to_sym] = Precedence.new(level, associativity)
      end

      def precedence_for(token)
        precedences[token.to_sym]
      end

      def productions_for(nonterminal)
        productions.select { |production| production.lhs == nonterminal.to_sym }
      end

      def augment!
        return self if @augmented
        raise NoStartSymbolError, "start symbol is not set" unless start_symbol

        add_nonterminal(start_symbol)
        add_nonterminal(AUGMENTED_START)
        terminals[END_OF_INPUT] ||= TerminalSymbol.new(END_OF_INPUT, /\z/)

        augmented = Production.new(AUGMENTED_START, [start_symbol])
        @productions.unshift(augmented)
        reindex_productions!
        @augmented = true
        self
      end

      def validate!
        raise NoStartSymbolError, "start symbol is not set" unless start_symbol

        undefined = productions.flat_map do |production|
          production.rhs.reject do |symbol|
            symbol == END_OF_INPUT || terminals.key?(symbol) || nonterminals.key?(symbol)
          end
        end.uniq
        raise UndefinedSymbolError, "undefined symbols: #{undefined.join(', ')}" if undefined.any?

        @warnings = unreachable_nonterminals.map do |name|
          "nonterminal #{name} is unreachable from #{start_symbol}"
        end

        self
      end

      def augmented_start
        AUGMENTED_START
      end

      def augmented_production
        productions.find { |production| production.lhs == AUGMENTED_START }
      end

      def symbols
        terminals.merge(nonterminals)
      end

      def terminal?(name)
        terminals.key?(name.to_sym)
      end

      def nonterminal?(name)
        nonterminals.key?(name.to_sym)
      end

      def dump
        productions.map { |production| "[#{production.id}] #{production}" }.join("\n")
      end

      private

      def reindex_productions!
        productions.each_with_index do |production, index|
          production.id = index
        end
      end

      def unreachable_nonterminals
        return [] unless start_symbol

        reachable = [start_symbol.to_sym]
        queue = [start_symbol.to_sym]

        until queue.empty?
          current = queue.shift
          productions_for(current).each do |production|
            production.rhs.each do |symbol|
              next unless nonterminal?(symbol)
              next if reachable.include?(symbol)

              reachable << symbol
              queue << symbol
            end
          end
        end

        nonterminals.keys.reject do |symbol|
          symbol == AUGMENTED_START || reachable.include?(symbol)
        end
      end
    end
  end
end
