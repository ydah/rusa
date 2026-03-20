# frozen_string_literal: true

require_relative "test_helper"

class FirstFollowTest < Minitest::Test
  def test_expression_first_and_follow_sets
    grammar = Rusa.grammar do
      token :ID, "id"
      token :PLUS, "+"
      token :STAR, "*"
      token :LPAREN, "("
      token :RPAREN, ")"

      start :e

      rule :e do
        alt(:e, :PLUS, :t)
        alt(:t)
      end

      rule :t do
        alt(:t, :STAR, :f)
        alt(:f)
      end

      rule :f do
        alt(:LPAREN, :e, :RPAREN)
        alt(:ID)
      end
    end

    first_follow = Rusa::Analysis::FirstFollow.new(grammar)

    assert_equal Set[:LPAREN, :ID], first_follow.first_sets[:f]
    assert_equal Set[:LPAREN, :ID], first_follow.first_sets[:t]
    assert_equal Set[:LPAREN, :ID], first_follow.first_sets[:e]
    assert_equal Set[:$end, :PLUS, :RPAREN], first_follow.follow_sets[:e]
    assert_equal Set[:$end, :PLUS, :STAR, :RPAREN], first_follow.follow_sets[:t]
    assert_equal Set[:$end, :PLUS, :STAR, :RPAREN], first_follow.follow_sets[:f]
  end

  def test_epsilon_productions_flow_through_sequence_first_sets
    grammar = Rusa.grammar do
      token :A, "a"
      token :B, "b"

      start :s

      rule :s do
        alt(:a, :b)
      end

      rule :a do
        alt(:A)
        alt
      end

      rule :b do
        alt(:B)
        alt
      end
    end

    first_follow = Rusa::Analysis::FirstFollow.new(grammar)

    assert_equal Set[:A, :B, Rusa::Analysis::FirstFollow::EMPTY], first_follow.first_sets[:s]
    assert_equal Set[:B, :$end], first_follow.follow_sets[:a]
    assert_equal Set[:$end], first_follow.follow_sets[:b]
  end
end
