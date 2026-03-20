# frozen_string_literal: true

module Rusa
  module Grammar
    # Terminal symbols are matched by the generated tokenizer.
    class TerminalSymbol < Struct.new(:name, :pattern)
      def initialize(name, pattern)
        normalized_pattern = pattern.is_a?(String) ? Regexp.new(Regexp.escape(pattern)) : pattern
        super(name.to_sym, normalized_pattern)
        freeze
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
    class NonterminalSymbol < Struct.new(:name)
      def initialize(name)
        super(name.to_sym)
        freeze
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
