# frozen_string_literal: true

module Rusa
  module Analysis
    # Item represents a single LR(0) production with a dot position.
    class Item
      attr_reader :production #: Grammar::Production
      attr_reader :dot #: Integer

      # @rbs production: Grammar::Production
      # @rbs dot: Integer
      # @rbs return: void
      def initialize(production, dot = 0)
        @production = production
        @dot = dot
      end

      #: () -> Symbol?
      def next_symbol
        production.rhs[dot]
      end

      #: () -> Item
      def advance
        self.class.new(production, dot + 1)
      end

      #: () -> bool
      def reduce?
        dot >= production.rhs.length
      end

      # @rbs other: Object
      # @rbs return: bool
      def ==(other)
        other.is_a?(self.class) && other.production.id == production.id && other.dot == dot
      end
      alias eql? ==

      #: () -> Integer
      def hash
        [production.id, dot].hash
      end

      #: () -> String
      def to_s
        rhs = production.rhs.dup
        rhs.insert(dot, :"·")
        rendered_rhs = rhs.empty? ? "·" : rhs.join(" ")
        "#{production.lhs} -> #{rendered_rhs}"
      end
    end
  end
end
