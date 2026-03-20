# frozen_string_literal: true

require_relative "../lib/rusa"

Rusa.grammar do
  token :IF, "if"
  token :THEN, "then"
  token :ELSE, "else"
  token :WHILE, "while"
  token :DO, "do"
  token :END, "end"
  token :IDENT,(/[a-z_]\w*/)
  token :NUMBER,(/\d+/)
  token :ASSIGN, "="
  token :SEMI, ";"
  token :PLUS, "+"
  token :STAR, "*"
  token :LPAREN, "("
  token :RPAREN, ")"

  skip(/\s+/)

  left :PLUS
  left :STAR

  start :program

  rule :program do
    alt(:stmts).action("[:program, _1]")
  end

  rule :stmts do
    alt(:stmt).action("[_1]")
    alt(:stmts, :SEMI, :stmt).action("_1 + [_3]")
  end

  rule :stmt do
    alt(:IDENT, :ASSIGN, :expr).action("[:assign, _1, _3]")
    alt(:IF, :expr, :THEN, :stmts, :END).action("[:if, _2, _4]")
    alt(:IF, :expr, :THEN, :stmts, :ELSE, :stmts, :END).action("[:if, _2, _4, _6]")
    alt(:WHILE, :expr, :DO, :stmts, :END).action("[:while, _2, _4]")
    alt(:expr).action("_1")
  end

  rule :expr do
    alt(:expr, :PLUS, :expr).action("[:add, _1, _3]")
    alt(:expr, :STAR, :expr).action("[:mul, _1, _3]")
    alt(:LPAREN, :expr, :RPAREN).action("_2")
    alt(:NUMBER).action("_1.to_i")
    alt(:IDENT).action("[:var, _1]")
  end
end
