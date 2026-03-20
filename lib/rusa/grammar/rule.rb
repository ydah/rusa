# frozen_string_literal: true

module Rusa
  module Grammar
    # Production rules connect one nonterminal with a sequence of symbols.
    class Production
      attr_accessor :id #: Integer?
      attr_accessor :lhs #: Symbol
      attr_accessor :rhs #: Array[Symbol]
      attr_accessor :action #: untyped
      attr_accessor :context_precedence #: Symbol?
      attr_accessor :action_source #: String?

      # @rbs lhs: Symbol | String
      # @rbs rhs: Array[Symbol | String]
      # @rbs action: untyped
      # @rbs context_precedence: Symbol | String?
      # @rbs action_source: String?
      # @rbs return: void
      def initialize(lhs, rhs, action = nil, context_precedence: nil, action_source: nil)
        @lhs = lhs.to_sym
        @rhs = rhs.map(&:to_sym).freeze
        @action = action
        @context_precedence = context_precedence&.to_sym
        @action_source = action_source
        @id = nil
      end

      # @rbs grammar: Grammar
      # @rbs return: Symbol?
      def precedence_token(grammar)
        return context_precedence if context_precedence

        rhs.reverse.find { |symbol| grammar.terminal?(symbol) }
      end

      # @rbs grammar: Grammar
      # @rbs return: Precedence?
      def precedence(grammar)
        token = precedence_token(grammar)
        token ? grammar.precedence_for(token) : nil
      end

      #: () -> bool
      def empty?
        rhs.empty?
      end

      #: () -> String
      def to_s
        rendered_rhs = rhs.empty? ? "ε" : rhs.join(" ")
        "#{lhs} -> #{rendered_rhs}"
      end
    end
  end
end
