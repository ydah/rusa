# frozen_string_literal: true

module Rusa
  module Analysis
    # Parse actions populate ACTION tables.
    Shift = Struct.new(:state) do
      def to_a
        [:shift, state]
      end
    end

    Reduce = Struct.new(:production_id) do
      def to_a
        [:reduce, production_id]
      end
    end

    Accept = Struct.new(:_) do
      def initialize(*)
        super(nil)
      end

      def to_a
        [:accept]
      end
    end
  end
end
