# frozen_string_literal: true

module Rusa
  module Grammar
    # Terminal symbols are matched by the generated tokenizer.
    class TerminalSymbol
      attr_reader :name, :pattern

      def initialize(name, pattern)
        @name = name.to_sym
        @pattern = pattern.is_a?(String) ? Regexp.new(Regexp.escape(pattern)) : pattern
      end

      def terminal?
        true
      end

      def nonterminal?
        false
      end

      def ==(other)
        other.is_a?(self.class) && other.name == name
      end
      alias eql? ==

      def hash
        [self.class, name].hash
      end
    end

    # Nonterminal symbols are expanded by grammar productions.
    class NonterminalSymbol
      attr_reader :name

      def initialize(name)
        @name = name.to_sym
      end

      def terminal?
        false
      end

      def nonterminal?
        true
      end

      def ==(other)
        other.is_a?(self.class) && other.name == name
      end
      alias eql? ==

      def hash
        [self.class, name].hash
      end
    end
  end
end
