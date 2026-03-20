# frozen_string_literal: true

module Rusa
  module Grammar
    # Grammar keeps the normalized internal representation of the DSL.
    class Grammar
      AUGMENTED_START = :"$start"
      END_OF_INPUT = :"$end"

      attr_accessor :start_symbol #: Symbol?
      attr_reader :terminals #: Hash[Symbol, TerminalSymbol]
      attr_reader :nonterminals #: Hash[Symbol, NonterminalSymbol]
      attr_reader :productions #: Array[Production]
      attr_reader :precedences #: Hash[Symbol, Precedence]
      attr_reader :skip_patterns #: Array[Regexp]
      attr_reader :warnings #: Array[String]

      #: () -> void
      def initialize
        @terminals = {} #: Hash[Symbol, TerminalSymbol]
        @nonterminals = {} #: Hash[Symbol, NonterminalSymbol]
        @productions = [] #: Array[Production]
        @precedences = {} #: Hash[Symbol, Precedence]
        @skip_patterns = [] #: Array[Regexp]
        @warnings = [] #: Array[String]
        @start_symbol = nil
        @augmented = false
      end

      #: (Symbol | String, String | Regexp) -> TerminalSymbol
      def add_terminal(name, pattern)
        name = name.to_sym
        raise DuplicateTokenError, "terminal #{name} is already defined" if terminals.key?(name)
        raise DuplicateTokenError, duplicate_nonterminal_message(name) if nonterminals.key?(name)

        terminals[name] = TerminalSymbol.new(name, pattern)
      end

      #: (Symbol | String) -> NonterminalSymbol
      def add_nonterminal(name)
        name = name.to_sym
        raise DuplicateRuleError, "#{name} is already defined as a terminal" if terminals.key?(name)

        nonterminals[name] ||= NonterminalSymbol.new(name)
      end

      #: (Production) -> Production
      def add_production(production)
        add_nonterminal(production.lhs)
        production.id = productions.length
        productions << production
        production
      end

      #: (Regexp) -> Regexp
      def add_skip_pattern(pattern)
        skip_patterns << pattern
        pattern
      end

      #: (Symbol | String, Integer, Symbol) -> Precedence
      def set_precedence(token, level, associativity)
        precedence = Precedence.new(level, associativity)
        precedences[token.to_sym] = precedence
      end

      #: (Symbol | String) -> Precedence?
      def precedence_for(token)
        precedences[token.to_sym]
      end

      #: (Symbol | String) -> Array[Production]
      def productions_for(nonterminal)
        productions.select { |production| production.lhs == nonterminal.to_sym }
      end

      #: () -> self
      def augment!
        return self if @augmented
        current_start_symbol = required_start_symbol

        add_nonterminal(current_start_symbol)
        add_nonterminal(AUGMENTED_START)
        terminals[END_OF_INPUT] ||= TerminalSymbol.new(END_OF_INPUT, /\z/)

        augmented = Production.new(AUGMENTED_START, [current_start_symbol])
        @productions.unshift(augmented)
        reindex_productions!
        @augmented = true
        self
      end

      #: () -> self
      def validate!
        required_start_symbol

        undefined = undefined_symbols
        raise UndefinedSymbolError, "undefined symbols: #{undefined.join(', ')}" if undefined.any?

        @warnings = unreachable_warnings

        self
      end

      #: () -> Symbol
      def augmented_start
        AUGMENTED_START
      end

      #: () -> Production
      def augmented_production
        productions.find { |production| production.lhs == AUGMENTED_START } ||
          raise(InvalidGrammarError, "grammar is not augmented")
      end

      #: () -> Hash[Symbol, TerminalSymbol | NonterminalSymbol]
      def symbols
        terminals.merge(nonterminals)
      end

      #: (Symbol | String) -> bool
      def terminal?(name)
        terminals.key?(name.to_sym)
      end

      #: (Symbol | String) -> bool
      def nonterminal?(name)
        nonterminals.key?(name.to_sym)
      end

      #: () -> String
      def dump
        productions.map { |production| "[#{production.id}] #{production}" }.join("\n")
      end

      private

      #: (Symbol) -> String
      def duplicate_nonterminal_message(name)
        "#{name} is already defined as a nonterminal"
      end

      #: () -> Symbol
      def required_start_symbol
        raise NoStartSymbolError, "start symbol is not set" unless start_symbol

        start_symbol
      end

      #: () -> Array[Symbol]
      def undefined_symbols
        productions
          .flat_map { |production| undefined_symbols_in(production) }
          .uniq
      end

      #: (Production) -> Array[Symbol]
      def undefined_symbols_in(production)
        production.rhs.reject { |symbol| defined_symbol?(symbol) }
      end

      #: (Symbol) -> bool
      def defined_symbol?(symbol)
        symbol == END_OF_INPUT || terminal?(symbol) || nonterminal?(symbol)
      end

      #: () -> Array[String]
      def unreachable_warnings
        current_start_symbol = required_start_symbol

        unreachable_nonterminals.map do |name|
          "nonterminal #{name} is unreachable from #{current_start_symbol}"
        end
      end

      #: () -> Array[Production]
      def reindex_productions!
        productions.each_with_index do |production, index|
          production.id = index
        end
      end

      #: () -> Array[Symbol]
      def unreachable_nonterminals
        return [] unless start_symbol

        reachable = [start_symbol.to_sym]
        queue = reachable.dup

        until queue.empty?
          current = queue.shift
          next_reachable_nonterminals(current, reachable).each do |symbol|
            reachable << symbol
            queue << symbol
          end
        end

        nonterminals.keys.reject do |symbol|
          symbol == AUGMENTED_START || reachable.include?(symbol)
        end
      end

      #: (Symbol, Array[Symbol]) -> Array[Symbol]
      def next_reachable_nonterminals(current, reachable)
        productions_for(current)
          .flat_map(&:rhs)
          .select { |symbol| nonterminal?(symbol) }
          .reject { |symbol| reachable.include?(symbol) }
      end
    end
  end
end
