# frozen_string_literal: true

require "set"

module Rusa
  module Analysis
    # ItemSet is a parser state identified by its LR(0) kernel items.
    class ItemSet
      attr_reader :id, :items, :kernel_items

      def initialize(id, kernel_items, grammar)
        @id = id
        @kernel_items = kernel_items.to_set.freeze
        @items = self.class.closure(@kernel_items, grammar).freeze
      end

      def ==(other)
        other.is_a?(self.class) && other.kernel_items == kernel_items
      end
      alias eql? ==

      def hash
        kernel_items.hash
      end

      def to_s
        lines = items.to_a.sort_by { |item| [item.production.id, item.dot] }.map(&:to_s)
        "State #{id}\n#{lines.join("\n")}"
      end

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
