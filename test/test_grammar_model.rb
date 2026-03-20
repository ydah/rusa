# frozen_string_literal: true

require_relative "test_helper"

class GrammarModelTest < Minitest::Test
  def test_symbol_types_compare_by_name_and_type
    number_a = Rusa::Grammar::TerminalSymbol.new(:NUMBER, /\d+/)
    number_b = Rusa::Grammar::TerminalSymbol.new(:NUMBER, /\d+/)
    expr = Rusa::Grammar::NonterminalSymbol.new(:expr)

    assert_equal number_a, number_b
    refute_equal number_a, expr
    assert number_a.terminal?
    refute number_a.nonterminal?
    assert expr.nonterminal?
    refute expr.terminal?
  end

  def test_production_uses_context_precedence_or_rightmost_terminal
    grammar = Rusa::Grammar::Grammar.new
    grammar.add_terminal(:PLUS, /\+/)
    grammar.add_terminal(:STAR, /\*/)

    plain = Rusa::Grammar::Production.new(:expr, [:expr, :PLUS, :expr, :STAR])
    explicit = Rusa::Grammar::Production.new(:expr, [:MINUS, :expr], context_precedence: :UMINUS)

    assert_equal :STAR, plain.precedence_token(grammar)
    assert_equal :UMINUS, explicit.precedence_token(grammar)
  end

  def test_grammar_tracks_rules_and_validation
    grammar = Rusa::Grammar::Grammar.new
    grammar.add_terminal(:NUMBER, /\d+/)
    grammar.add_terminal(:PLUS, /\+/)
    grammar.start_symbol = :expr
    grammar.add_nonterminal(:expr)
    grammar.add_nonterminal(:unused)
    grammar.add_production(Rusa::Grammar::Production.new(:expr, [:expr, :PLUS, :expr]))
    grammar.add_production(Rusa::Grammar::Production.new(:expr, [:NUMBER]))

    grammar.augment!
    grammar.validate!

    assert_equal 3, grammar.productions.length
    assert_equal :expr, grammar.start_symbol
    assert_includes grammar.warnings, "nonterminal unused is unreachable from expr"
  end

  def test_validation_raises_for_undefined_symbols
    grammar = Rusa::Grammar::Grammar.new
    grammar.add_terminal(:NUMBER, /\d+/)
    grammar.start_symbol = :expr
    grammar.add_nonterminal(:expr)
    grammar.add_production(Rusa::Grammar::Production.new(:expr, [:NUMBER, :MISSING]))
    grammar.augment!

    error = assert_raises(Rusa::UndefinedSymbolError) { grammar.validate! }
    assert_includes error.message, "MISSING"
  end
end
