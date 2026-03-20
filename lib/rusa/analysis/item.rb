# frozen_string_literal: true

module Rusa
  module Analysis
    # Item represents a single LR(0) production with a dot position.
    class Item
      attr_reader :production, :dot

      def initialize(production, dot = 0)
        @production = production
        @dot = dot
      end

      def next_symbol
        production.rhs[dot]
      end

      def advance
        self.class.new(production, dot + 1)
      end

      def reduce?
        dot >= production.rhs.length
      end

      def ==(other)
        other.is_a?(self.class) && other.production.id == production.id && other.dot == dot
      end
      alias eql? ==

      def hash
        [production.id, dot].hash
      end

      def to_s
        rhs = production.rhs.dup
        rhs.insert(dot, :"·")
        rendered_rhs = rhs.empty? ? "·" : rhs.join(" ")
        "#{production.lhs} -> #{rendered_rhs}"
      end
    end
  end
end
