# frozen_string_literal: true

module Rusa
  module Grammar
    # Operator precedence metadata used to resolve parser conflicts.
    class Precedence
      attr_reader :level, :associativity

      def initialize(level, associativity)
        @level = level
        @associativity = associativity
      end

      def ==(other)
        other.is_a?(self.class) &&
          other.level == level &&
          other.associativity == associativity
      end
      alias eql? ==

      def hash
        [level, associativity].hash
      end
    end
  end
end
