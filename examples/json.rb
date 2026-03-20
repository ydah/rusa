# frozen_string_literal: true

require_relative "../lib/rusa"

Rusa.grammar do
  token :LBRACE, "{"
  token :RBRACE, "}"
  token :LBRACKET, "["
  token :RBRACKET, "]"
  token :COLON, ":"
  token :COMMA, ","
  token :TRUE, "true"
  token :FALSE, "false"
  token :NULL, "null"
  token :STRING,(/"(?:\\.|[^"\\])*"/)
  token :NUMBER,(/-?(?:0|[1-9]\d*)(?:\.\d+)?(?:[eE][+-]?\d+)?/)

  skip(/\s+/)

  start :value

  rule :value do
    alt(:object).action("_1")
    alt(:array).action("_1")
    alt(:STRING).action("_1[1..-2]")
    alt(:NUMBER).action("_1.match?(/[.eE]/) ? _1.to_f : _1.to_i")
    alt(:TRUE).action("true")
    alt(:FALSE).action("false")
    alt(:NULL).action("nil")
  end

  rule :object do
    alt(:LBRACE, :members, :RBRACE).action("_2")
    alt(:LBRACE, :RBRACE).action("{}")
  end

  rule :members do
    alt(:pair).action("{ _1[0] => _1[1] }")
    alt(:members, :COMMA, :pair).action("_1.merge(_3[0] => _3[1])")
  end

  rule :pair do
    alt(:STRING, :COLON, :value).action("[_1[1..-2], _3]")
  end

  rule :array do
    alt(:LBRACKET, :elements, :RBRACKET).action("_2")
    alt(:LBRACKET, :RBRACKET).action("[]")
  end

  rule :elements do
    alt(:value).action("[_1]")
    alt(:elements, :COMMA, :value).action("_1 + [_3]")
  end
end
