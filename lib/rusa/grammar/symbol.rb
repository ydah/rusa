# frozen_string_literal: true

module Rusa
  module Grammar
    # Terminal symbols are matched by the generated tokenizer.
    class TerminalSymbol
      attr_reader :name #: Symbol
      attr_reader :pattern #: Regexp

      # @rbs name: Symbol | String
      # @rbs pattern: String | Regexp
      # @rbs return: void
      def initialize(name, pattern)
        @name = name.to_sym
        @pattern = pattern.is_a?(String) ? Regexp.new(Regexp.escape(pattern)) : pattern
        freeze
      end

      #: () -> bool
      def terminal?
        true
      end

      #: () -> bool
      def nonterminal?
        false
      end

      # @rbs other: Object
      # @rbs return: bool
      def ==(other)
        other.is_a?(self.class) && other.name == name
      end
      alias eql? ==

      #: () -> Integer
      def hash
        [self.class, name].hash
      end
    end

    # Nonterminal symbols are expanded by grammar productions.
    class NonterminalSymbol
      attr_reader :name #: Symbol

      # @rbs name: Symbol | String
      # @rbs return: void
      def initialize(name)
        @name = name.to_sym
        freeze
      end

      #: () -> bool
      def terminal?
        false
      end

      #: () -> bool
      def nonterminal?
        true
      end

      # @rbs other: Object
      # @rbs return: bool
      def ==(other)
        other.is_a?(self.class) && other.name == name
      end
      alias eql? ==

      #: () -> Integer
      def hash
        [self.class, name].hash
      end
    end
  end
end
