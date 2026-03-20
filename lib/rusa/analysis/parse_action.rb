# frozen_string_literal: true

module Rusa
  module Analysis
    # Parse actions populate ACTION tables.
    class Shift
      attr_reader :state #: Integer

      # @rbs state: Integer
      # @rbs return: void
      def initialize(state)
        @state = state
        freeze
      end

      #: () -> Array[Integer | Symbol]
      def to_a
        [:shift, state]
      end

      #: (untyped) -> bool
      def ==(other)
        other.is_a?(self.class) && other.state == state
      end
      alias eql? ==

      #: () -> Integer
      def hash
        [self.class, state].hash
      end
    end

    class Reduce
      attr_reader :production_id #: Integer?

      # @rbs production_id: Integer?
      # @rbs return: void
      def initialize(production_id)
        @production_id = production_id
        freeze
      end

      #: () -> Array[Integer | Symbol | nil]
      def to_a
        [:reduce, production_id]
      end

      #: (untyped) -> bool
      def ==(other)
        other.is_a?(self.class) && other.production_id == production_id
      end
      alias eql? ==

      #: () -> Integer
      def hash
        [self.class, production_id].hash
      end
    end

    class Accept
      #: () -> void
      def initialize
        freeze
      end

      #: () -> Array[Symbol]
      def to_a
        [:accept]
      end

      #: (untyped) -> bool
      def ==(other)
        other.is_a?(self.class)
      end
      alias eql? ==

      #: () -> Integer
      def hash
        self.class.hash
      end
    end
  end
end
