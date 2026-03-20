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

      # @rbs name: Symbol | String
      # @rbs pattern: String | Regexp
      # @rbs return: TerminalSymbol
      def add_terminal(name, pattern)
        name = name.to_sym
        raise DuplicateTokenError, "terminal #{name} is already defined" if terminals.key?(name)
        raise DuplicateTokenError, "#{name} is already defined as a nonterminal" if nonterminals.key?(name)

        terminals[name] = TerminalSymbol.new(name, pattern)
      end

      # @rbs name: Symbol | String
      # @rbs return: NonterminalSymbol
      def add_nonterminal(name)
        name = name.to_sym
        raise DuplicateRuleError, "#{name} is already defined as a terminal" if terminals.key?(name)

        nonterminals[name] ||= NonterminalSymbol.new(name)
      end

      # @rbs production: Production
      # @rbs return: Production
      def add_production(production)
        add_nonterminal(production.lhs)
        production.id = productions.length
        productions << production
        production
      end

      # @rbs pattern: Regexp
      # @rbs return: Regexp
      def add_skip_pattern(pattern)
        skip_patterns << pattern
        pattern
      end

      # @rbs token: Symbol | String
      # @rbs level: Integer
      # @rbs associativity: Symbol
      # @rbs return: Precedence
      def set_precedence(token, level, associativity)
        precedence = Precedence.new(level, associativity)
        precedences[token.to_sym] = precedence
      end

      # @rbs token: Symbol | String
      # @rbs return: Precedence?
      def precedence_for(token)
        precedences[token.to_sym]
      end

      # @rbs nonterminal: Symbol | String
      # @rbs return: Array[Production]
      def productions_for(nonterminal)
        productions.select { |production| production.lhs == nonterminal.to_sym }
      end

      #: () -> self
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

      #: () -> self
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

      #: () -> Symbol
      def augmented_start
        AUGMENTED_START
      end

      #: () -> Production
      def augmented_production
        productions.find { |production| production.lhs == AUGMENTED_START } or
          raise InvalidGrammarError, "grammar is not augmented"
      end

      #: () -> Hash[Symbol, TerminalSymbol | NonterminalSymbol]
      def symbols
        terminals.merge(nonterminals)
      end

      # @rbs name: Symbol | String
      # @rbs return: bool
      def terminal?(name)
        terminals.key?(name.to_sym)
      end

      # @rbs name: Symbol | String
      # @rbs return: bool
      def nonterminal?(name)
        nonterminals.key?(name.to_sym)
      end

      #: () -> String
      def dump
        productions.map { |production| "[#{production.id}] #{production}" }.join("\n")
      end

      private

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
