# frozen_string_literal: true

module Rusa
  module Grammar
    # Operator precedence metadata used to resolve parser conflicts.
    class Precedence
      attr_reader :level #: Integer
      attr_reader :associativity #: Symbol

      # @rbs level: Integer
      # @rbs associativity: Symbol
      # @rbs return: void
      def initialize(level, associativity)
        @level = level
        @associativity = associativity
        freeze
      end

      # @rbs other: Object
      # @rbs return: bool
      def ==(other)
        other.is_a?(self.class) && other.level == level && other.associativity == associativity
      end
      alias eql? ==

      #: () -> Integer
      def hash
        [level, associativity].hash
      end
    end
  end
end
