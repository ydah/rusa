# frozen_string_literal: true

module Rusa
  module Grammar
    # Operator precedence metadata used to resolve parser conflicts.
    class Precedence < Struct.new(:level, :associativity)
      def initialize(level, associativity)
        super(level, associativity)
        freeze
      end
    end
  end
end
