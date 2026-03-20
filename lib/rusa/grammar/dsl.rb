# frozen_string_literal: true

module Rusa
  module Grammar
    # DSL evaluates the Ruby grammar definition and builds a Grammar object.
    class DSL
      attr_reader :grammar #: Grammar

      #: () -> void
      def initialize
        @grammar = Grammar.new
        @current_rule = nil
        @precedence_level = 0
      end

      #: (Symbol | String, String | Regexp) -> TerminalSymbol
      def token(name, pattern)
        grammar.add_terminal(name, normalize_token_pattern(pattern))
      end

      #: (Regexp) -> Regexp
      def skip(pattern)
        grammar.add_skip_pattern(anchor_regexp(pattern))
      end

      #: (*Symbol | String) -> Array[Symbol | String]
      def left(*tokens)
        register_precedence(:left, tokens)
      end

      #: (*Symbol | String) -> Array[Symbol | String]
      def right(*tokens)
        register_precedence(:right, tokens)
      end

      #: (*Symbol | String) -> Array[Symbol | String]
      def nonassoc(*tokens)
        register_precedence(:nonassoc, tokens)
      end

      #: (Symbol | String) -> NonterminalSymbol
      def start(symbol)
        grammar.start_symbol = symbol.to_sym
        grammar.add_nonterminal(symbol)
      end

      #: (Symbol | String) { (self) [self: self] -> void } -> void
      def rule(name, &block)
        raise InvalidGrammarError, "nested rule declarations are not supported" if @current_rule

        @current_rule = name.to_sym
        grammar.add_nonterminal(@current_rule)
        instance_eval(&(block or raise ArgumentError, "block is required"))
      ensure
        @current_rule = nil
      end

      #: (*Symbol | String) -> AltBuilder
      #: (*Symbol | String) { (*Object) -> Object } -> AltBuilder
      def alt(*symbols, &action)
        raise InvalidGrammarError, "alt must be declared inside rule" unless @current_rule

        production = Production.new(
          @current_rule,
          symbols,
          action,
          action_source: action ? ActionCapture.capture(action) : nil
        )
        grammar.add_production(production)
        AltBuilder.new(production)
      end

      private

      #: (Symbol, Array[Symbol | String]) -> Array[Symbol | String]
      def register_precedence(associativity, tokens)
        @precedence_level += 1
        tokens.each do |token|
          grammar.set_precedence(token, @precedence_level, associativity)
        end
        tokens
      end

      #: (String | Regexp) -> Regexp
      def normalize_token_pattern(pattern)
        if pattern.is_a?(String)
          source = "\\A#{Regexp.escape(pattern)}"
          source = "#{source}\\b" if pattern.match?(/\A[a-zA-Z_]\w*\z/)
          Regexp.new(source)
        else
          anchor_regexp(pattern)
        end
      end

      #: (Regexp) -> Regexp
      def anchor_regexp(pattern)
        return pattern if pattern.source.start_with?("\\A")

        Regexp.new("\\A(?:#{pattern.source})", pattern.options)
      end
    end

    # AltBuilder allows precedence and source overrides to be chained from alt.
    class AltBuilder
      #: (Production) -> void
      def initialize(production)
        @production = production
      end

      #: (Symbol | String) -> self
      def prec(token)
        @production.context_precedence = token.to_sym
        self
      end

      #: (String) -> self
      def action(source)
        @production.action_source = source
        self
      end
    end
  end
end
