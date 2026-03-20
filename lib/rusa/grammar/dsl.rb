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

      # @rbs name: Symbol | String
      # @rbs pattern: String | Regexp
      # @rbs return: TerminalSymbol
      def token(name, pattern)
        grammar.add_terminal(name, normalize_token_pattern(pattern))
      end

      # @rbs pattern: Regexp
      # @rbs return: Regexp
      def skip(pattern)
        grammar.add_skip_pattern(anchor_regexp(pattern))
      end

      # @rbs tokens: Array[Symbol | String]
      # @rbs return: Array[Symbol | String]
      def left(*tokens)
        register_precedence(:left, tokens)
      end

      # @rbs tokens: Array[Symbol | String]
      # @rbs return: Array[Symbol | String]
      def right(*tokens)
        register_precedence(:right, tokens)
      end

      # @rbs tokens: Array[Symbol | String]
      # @rbs return: Array[Symbol | String]
      def nonassoc(*tokens)
        register_precedence(:nonassoc, tokens)
      end

      # @rbs symbol: Symbol | String
      # @rbs return: NonterminalSymbol
      def start(symbol)
        grammar.start_symbol = symbol.to_sym
        grammar.add_nonterminal(symbol)
      end

      # @rbs name: Symbol | String
      # @rbs &block: ?() -> untyped
      # @rbs return: void
      def rule(name, &block)
        raise InvalidGrammarError, "nested rule declarations are not supported" if @current_rule

        @current_rule = name.to_sym
        grammar.add_nonterminal(@current_rule)
        rule_body = block #: untyped
        instance_eval(&rule_body)
      ensure
        @current_rule = nil
      end

      # @rbs symbols: Array[Symbol | String]
      # @rbs &action: ?(*untyped) -> untyped
      # @rbs return: AltBuilder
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

      # @rbs associativity: Symbol
      # @rbs tokens: Array[Symbol | String]
      # @rbs return: Array[Symbol | String]
      def register_precedence(associativity, tokens)
        @precedence_level += 1
        tokens.each do |token|
          grammar.set_precedence(token, @precedence_level, associativity)
        end
        tokens
      end

      # @rbs pattern: String | Regexp
      # @rbs return: Regexp
      def normalize_token_pattern(pattern)
        if pattern.is_a?(String)
          source = "\\A#{Regexp.escape(pattern)}"
          source = "#{source}\\b" if pattern.match?(/\A[a-zA-Z_]\w*\z/)
          Regexp.new(source)
        else
          anchor_regexp(pattern)
        end
      end

      # @rbs pattern: Regexp
      # @rbs return: Regexp
      def anchor_regexp(pattern)
        return pattern if pattern.source.start_with?("\\A")

        Regexp.new("\\A(?:#{pattern.source})", pattern.options)
      end
    end

    # AltBuilder allows precedence and source overrides to be chained from alt.
    class AltBuilder
      # @rbs production: Production
      # @rbs return: void
      def initialize(production)
        @production = production
      end

      # @rbs token: Symbol | String
      # @rbs return: self
      def prec(token)
        @production.context_precedence = token.to_sym
        self
      end

      # @rbs source: String
      # @rbs return: self
      def action(source)
        @production.action_source = source
        self
      end
    end
  end
end
