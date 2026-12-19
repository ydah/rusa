<div align="center">

# Rusa

<p align="center">
  <a href="https://rubygems.org/gems/rusa"><img src="https://img.shields.io/gem/v/rusa?style=flat-square&amp;label=gem&amp;color=319e8c&amp;logo=rubygems&amp;logoColor=white" alt="RubyGems version"></a>
  <a href="https://rubygems.org/gems/rusa"><img src="https://img.shields.io/gem/dt/rusa?style=flat-square&amp;label=downloads&amp;color=4d69af" alt="Total RubyGems downloads"></a>
  <a href="rusa.gemspec"><img src="https://img.shields.io/badge/Ruby-3.1%2B-cc342d?style=flat-square&amp;logo=ruby&amp;logoColor=white" alt="Ruby &gt;= 3.1.0"></a>
  <a href="https://github.com/ydah/rusa/actions/workflows/main.yml"><img src="https://img.shields.io/github/actions/workflow/status/ydah/rusa/main.yml?style=flat-square&amp;branch=main&amp;label=CI" alt="CI status"></a>
  <a href="LICENSE.txt"><img src="https://img.shields.io/badge/license-MIT-356aa0?style=flat-square" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://github.com/ydah/rusa/actions/workflows/codeql.yml"><img src="https://img.shields.io/github/actions/workflow/status/ydah/rusa/codeql.yml?style=flat-square&amp;branch=main&amp;label=CodeQL" alt="CodeQL status"></a>
  <a href="https://github.com/ydah/rusa/actions/workflows/zizmor.yml"><img src="https://img.shields.io/github/actions/workflow/status/ydah/rusa/zizmor.yml?style=flat-square&amp;branch=main&amp;label=zizmor" alt="zizmor status"></a>
  <a href="https://github.com/ydah/rusa/issues"><img src="https://img.shields.io/github/issues/ydah/rusa?style=flat-square&amp;label=issues" alt="Open issues"></a>
</p>

<p align="center">
  <a href="#features">Features</a> · <a href="#installation">Installation</a> · <a href="#quick-start">Quick Start</a> · <a href="#examples">Examples</a> · <a href="#development">Development</a>
</p>

</div>

Rusa is a pure Ruby LALR(1) parser generator. You define a grammar with a Ruby DSL, and Rusa generates a standalone Ruby parser with no runtime gem dependency.

## Features

- Pure Ruby implementation
- Ruby-first DSL for tokens, precedence, and productions
- Standalone parser output as a single `.rb` file
- Conflict reporting for shift/reduce and reduce/reduce cases
- Line and column tracking in generated parse errors

## Installation

Add the gem to your Gemfile:

```ruby
gem "rusa"
```

Or install it directly:

```bash
gem install rusa
```

## Quick Start

Define a grammar:

```ruby
Rusa.grammar do
  token :NUMBER, /\d+/
  token :PLUS, "+"
  token :STAR, "*"
  skip /\s+/

  left :PLUS
  left :STAR

  start :expr

  rule :expr do
    alt(:expr, :PLUS, :expr) { |left, _, right| [:add, left, right] }
    alt(:expr, :STAR, :expr) { |left, _, right| [:mul, left, right] }
    alt(:NUMBER) { |number| number.to_i }
  end
end
```

Generate a parser:

```bash
exe/rusa generate examples/calc.rb -o calc_parser.rb --class CalcParser
```

Use the generated parser:

```ruby
require_relative "calc_parser"

parser = CalcParser.new
parser.parse("1 + 2 * 3")
# => [:add, 1, [:mul, 2, 3]]
```

## DSL Reference

### Tokens and Skips

```ruby
token :NUMBER, /\d+/
token :PLUS, "+"
skip /\s+/
```

- `token(name, pattern)` accepts a literal string or regular expression.
- String literals are escaped and anchored automatically.
- Identifier-like keywords such as `"if"` are emitted with a trailing word boundary.

### Precedence

```ruby
left :PLUS, :MINUS
left :STAR, :SLASH
right :UMINUS
nonassoc :EQ, :NEQ
```

Each call creates one precedence level. Later calls bind tighter.

### Rules

```ruby
start :expr

rule :expr do
  alt(:expr, :PLUS, :expr) { |left, _, right| [:add, left, right] }
  alt(:NUMBER) { |number| number.to_i }
end
```

Empty productions are written as `alt`.

### Semantic Actions

File-backed grammar blocks are embedded into generated code automatically:

```ruby
alt(:NUMBER) { |number| number.to_i }
```

For REPL or eval-driven grammars, use string actions:

```ruby
alt(:NUMBER).action("_1.to_i")
alt(:expr, :PLUS, :expr).action("[:add, _1, _3]")
```

Context precedence is available with `prec`:

```ruby
alt(:MINUS, :expr).prec(:UMINUS).action("[:neg, _2]")
```

## CLI

Generate a parser:

```bash
exe/rusa generate GRAMMAR.rb [-o OUTPUT.rb] [--class NAME] [--compact] [--verbose] [--no-line-tracking]
```

Inspect conflicts and warnings:

```bash
exe/rusa report GRAMMAR.rb
```

Validate a grammar:

```bash
exe/rusa check GRAMMAR.rb
```

## Examples

- `examples/calc.rb`: arithmetic expressions with precedence
- `examples/json.rb`: JSON parser returning Ruby objects
- `examples/mini_lang.rb`: small statement language with `if`, `while`, and assignment

## Development

Run the test suite:

```bash
rake test
```

Refresh generated signatures and run the type checker:

```bash
rake sig:generate
bundle exec steep check
```

Or directly:

```bash
ruby -Ilib -Itest -e "Dir['test/test_*.rb'].sort.each { |f| require_relative f }"
```

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
