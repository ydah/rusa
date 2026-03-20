# frozen_string_literal: true

require_relative "../lib/rusa"

Rusa.grammar do
  token :NUMBER,(/\d+(?:\.\d+)?/)
  token :PLUS, "+"
  token :MINUS, "-"
  token :STAR, "*"
  token :SLASH, "/"
  token :LPAREN, "("
  token :RPAREN, ")"

  skip(/\s+/)

  left :PLUS, :MINUS
  left :STAR, :SLASH

  start :expr

  rule :expr do
    alt(:expr, :PLUS, :expr) { |left, _, right| [:add, left, right] }
    alt(:expr, :MINUS, :expr) { |left, _, right| [:sub, left, right] }
    alt(:expr, :STAR, :expr) { |left, _, right| [:mul, left, right] }
    alt(:expr, :SLASH, :expr) { |left, _, right| [:div, left, right] }
    alt(:LPAREN, :expr, :RPAREN) { |_, expression, _| expression }
    alt(:NUMBER) { |number| number.include?(".") ? number.to_f : number.to_i }
  end
end
