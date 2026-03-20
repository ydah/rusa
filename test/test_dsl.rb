# frozen_string_literal: true

require_relative "test_helper"

class DslTest < Minitest::Test
  def test_dsl_builds_grammar_and_augments_it
    grammar = Rusa.grammar do
      token :NUMBER,(/\d+/)
      token :PLUS, "+"
      skip(/\s+/)
      left :PLUS

      start :expr

      rule :expr do
        alt(:expr, :PLUS, :expr) { |l, _, r| [:add, l, r] }
        alt(:NUMBER) { |n| n.to_i }
      end
    end

    assert grammar.terminals.key?(:NUMBER)
    assert grammar.terminals.key?(:PLUS)
    assert grammar.nonterminals.key?(:expr)
    assert grammar.nonterminals.key?(:"$start")
    assert_equal 3, grammar.productions.length
    assert_equal Rusa::Grammar::Precedence.new(1, :left), grammar.precedence_for(:PLUS)
    assert_equal :expr, grammar.start_symbol
    assert_equal 1, grammar.skip_patterns.length
    assert_match(/\Alambda /, grammar.productions[1].action_source)
  end

  def test_keyword_literals_are_bounded_and_regexes_are_anchored
    grammar = Rusa.grammar do
      token :IF, "if"
      token :IDENT,(/[a-z_]\w*/)
      skip(/\s+/)
      start :expr

      rule :expr do
        alt(:IDENT) { |value| value }
      end
    end

    assert_equal "\\Aif\\b", grammar.terminals[:IF].pattern.source
    assert_equal "\\A(?:[a-z_]\\w*)", grammar.terminals[:IDENT].pattern.source
    assert_equal "\\A(?:\\s+)", grammar.skip_patterns.first.source
  end
end
