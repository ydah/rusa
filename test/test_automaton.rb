# frozen_string_literal: true

require_relative "test_helper"

class AutomatonTest < Minitest::Test
  def test_builds_lr0_states_for_balanced_parens_grammar
    grammar = Rusa.grammar do
      token :LPAREN, "("
      token :RPAREN, ")"
      token :ID, "id"

      start :s

      rule :s do
        alt(:LPAREN, :s, :RPAREN)
        alt(:ID)
      end
    end

    automaton = Rusa::Analysis::Automaton.new(grammar)

    assert_equal 6, automaton.states.length
    assert_equal({ s: 1, LPAREN: 2, ID: 3 }, automaton.transitions[0])
    assert automaton.states.any? { |state| state.items.any? { |item| item.to_s == "s -> LPAREN s · RPAREN" } }
    assert automaton.states.any? { |state| state.items.any? { |item| item.to_s == "s -> ID ·" } }
  end
end
