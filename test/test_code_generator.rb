# frozen_string_literal: true

require "tmpdir"
require_relative "test_helper"

class CodeGeneratorTest < Minitest::Test
  def test_generates_parser_from_file_backed_block_actions
    Dir.mktmpdir do |dir|
      grammar_path = File.join(dir, "calc.rb")
      File.write(grammar_path, <<~RUBY)
        Rusa.grammar do
          token :NUMBER,(/\\d+/)
          token :PLUS, "+"
          token :STAR, "*"
          skip(/\\s+/)

          left :PLUS
          left :STAR

          start :expr

          rule :expr do
            alt(:expr, :PLUS, :expr) { |left, _, right| [:add, left, right] }
            alt(:expr, :STAR, :expr) { |left, _, right| [:mul, left, right] }
            alt(:NUMBER) { |number| number.to_i }
          end
        end
      RUBY

      grammar = Rusa::CLI.new.send(:load_grammar, grammar_path)
      table = Rusa::Analysis::LALRTable.new(grammar)
      code = Rusa::Generator::CodeGenerator.new(grammar, table, class_name: "GeneratedCalcParser").generate
      parser = build_parser("GeneratedCalcParser", code)

      assert_equal [:add, 3, [:mul, 4, 5]], parser.parse("3 + 4 * 5")
    end
  end

  def test_generates_compact_parser_from_action_strings
    grammar = Rusa.grammar do
      token :NUMBER,(/\d+/)
      token :PLUS, "+"
      skip(/\s+/)

      left :PLUS
      start :expr

      rule :expr do
        alt(:expr, :PLUS, :expr).action("[:add, _1, _3]")
        alt(:NUMBER).action("_1.to_i")
      end
    end

    table = Rusa::Analysis::LALRTable.new(grammar)
    code = Rusa::Generator::CodeGenerator.new(
      grammar,
      table,
      class_name: "CompactExprParser",
      compact: true
    ).generate
    parser = build_parser("CompactExprParser", code)

    assert_includes code, "Base64.decode64"
    assert_equal [:add, [:add, 1, 2], 3], parser.parse("1 + 2 + 3")
  end

  private

  def build_parser(class_name, code)
    Object.send(:remove_const, class_name.to_sym) if Object.const_defined?(class_name, false)
    Object.class_eval(code)
    Object.const_get(class_name).new
  end
end
