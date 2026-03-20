# frozen_string_literal: true

require "set"

module Rusa
  module Analysis
    # ItemSet is a parser state identified by its LR(0) kernel items.
    class ItemSet
      attr_reader :id #: Integer
      attr_reader :items #: Set[Item]
      attr_reader :kernel_items #: Set[Item]

      # @rbs id: Integer
      # @rbs kernel_items: Enumerable[Item]
      # @rbs grammar: Grammar::Grammar
      # @rbs return: void
      def initialize(id, kernel_items, grammar)
        @id = id
        @kernel_items = kernel_items.to_set.freeze
        @items = self.class.closure(@kernel_items, grammar).freeze
      end

      # @rbs other: Object
      # @rbs return: bool
      def ==(other)
        other.is_a?(self.class) && other.kernel_items == kernel_items
      end
      alias eql? ==

      #: () -> Integer
      def hash
        kernel_items.hash
      end

      #: () -> String
      def to_s
        lines = items.to_a.sort_by { |item| [item.production.id, item.dot] }.map(&:to_s)
        "State #{id}\n#{lines.join("\n")}"
      end

      # @rbs kernel_items: Enumerable[Item]
      # @rbs grammar: Grammar::Grammar
      # @rbs return: Set[Item]
      def self.closure(kernel_items, grammar)
        result = kernel_items.to_a.to_set

        loop do
          changed = false

          result.to_a.each do |item|
            symbol = item.next_symbol
            next unless symbol && grammar.nonterminal?(symbol)

            grammar.productions_for(symbol).each do |production|
              candidate = Item.new(production, 0)
              next if result.include?(candidate)

              result.add(candidate)
              changed = true
            end
          end

          break unless changed
        end

        result
      end
    end
  end
end
