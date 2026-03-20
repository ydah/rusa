# frozen_string_literal: true

require_relative "test_helper"

class LalrTableTest < Minitest::Test
  def test_resolves_precedence_and_associativity_for_arithmetic_grammar
    grammar = Rusa.grammar do
      token :NUMBER,(/\d+/)
      token :PLUS, "+"
      token :STAR, "*"
      token :LPAREN, "("
      token :RPAREN, ")"
      skip(/\s+/)

      left :PLUS
      left :STAR

      start :expr

      rule :expr do
        alt(:expr, :PLUS, :expr) { |left, _, right| [:add, left, right] }
        alt(:expr, :STAR, :expr) { |left, _, right| [:mul, left, right] }
        alt(:LPAREN, :expr, :RPAREN) { |_, expression, _| expression }
        alt(:NUMBER) { |number| number.to_i }
      end
    end

    table = Rusa::Analysis::LALRTable.new(grammar)

    refute_empty table.action_table
    refute_empty table.goto_table
    assert(table.conflicts.any? { |conflict| conflict.message.include?("left associativity") })
    assert(table.conflicts.any? { |conflict| conflict.message.include?("higher token precedence") })
    assert(
      table.action_table.values.any? do |actions|
        actions[:PLUS].is_a?(Rusa::Analysis::Reduce) && actions[:STAR].is_a?(Rusa::Analysis::Shift)
      end
    )
  end

  def test_prefers_shift_for_dangling_else
    grammar = Rusa.grammar do
      token :IF, "if"
      token :THEN, "then"
      token :ELSE, "else"
      token :ID,(/[a-z]+/)
      skip(/\s+/)

      start :stmt

      rule :stmt do
        alt(:IF, :ID, :THEN, :stmt, :ELSE, :stmt)
        alt(:IF, :ID, :THEN, :stmt)
        alt(:ID)
      end
    end

    table = Rusa::Analysis::LALRTable.new(grammar)
    conflict = table.conflicts.find { |entry| entry.lookahead == :ELSE }

    refute_nil conflict
    assert_includes conflict.message, "default shift"
  end
end
