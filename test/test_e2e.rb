# frozen_string_literal: true

require "tmpdir"
require_relative "test_helper"

class E2ETest < Minitest::Test
  def test_cli_generates_calc_parser_and_parses_examples
    Dir.mktmpdir do |dir|
      output_path = File.join(dir, "calc_parser.rb")
      status, = run_cli(
        "generate",
        "examples/calc.rb",
        "-o",
        output_path,
        "--class",
        "ExampleCalcParser"
      )

      assert_equal 0, status
      parser = load_generated_parser("ExampleCalcParser", output_path)

      assert_equal [:add, 1, 2], parser.parse("1 + 2")
      assert_equal [:add, 1, [:mul, 2, 3]], parser.parse("1 + 2 * 3")
      assert_equal [:mul, [:add, 1, 2], 3], parser.parse("(1 + 2) * 3")
      assert_equal [:add, [:add, 1, 2], 3], parser.parse("1 + 2 + 3")
    end
  end

  def test_generated_parser_reports_parse_and_lex_errors
    Dir.mktmpdir do |dir|
      output_path = File.join(dir, "calc_parser.rb")
      run_cli(
        "generate",
        "examples/calc.rb",
        "-o",
        output_path,
        "--class",
        "ErrorCalcParser"
      )
      parser = load_generated_parser("ErrorCalcParser", output_path)

      parse_error = assert_raises(ErrorCalcParser::ParseError) { parser.parse("1 + + 2") }
      lex_error = assert_raises(ErrorCalcParser::ParseError) { parser.parse("1 @ 2") }

      assert_includes parse_error.message, "line 1, column 5"
      assert_includes lex_error.message, "Unexpected character"
    end
  end

  def test_epsilon_grammar_parses_optional_prefix
    Dir.mktmpdir do |dir|
      grammar_path = File.join(dir, "optional.rb")
      parser_path = File.join(dir, "optional_parser.rb")

      File.write(grammar_path, <<~RUBY)
        Rusa.grammar do
          token :A, "a"
          token :B, "b"
          skip(/\\s+/)

          start :s

          rule :s do
            alt(:a, :B) { |prefix, b| [prefix, b] }
          end

          rule :a do
            alt(:A) { |a| a }
            alt
          end
        end
      RUBY

      run_cli(
        "generate",
        grammar_path,
        "-o",
        parser_path,
        "--class",
        "OptionalParser"
      )
      parser = load_generated_parser("OptionalParser", parser_path)

      assert_equal ["a", "b"], parser.parse("a b")
      assert_equal [nil, "b"], parser.parse("b")
    end
  end

  def test_report_command_prints_conflict_information
    Dir.mktmpdir do |dir|
      grammar_path = File.join(dir, "dangling_else.rb")
      File.write(grammar_path, <<~RUBY)
        Rusa.grammar do
          token :IF, "if"
          token :THEN, "then"
          token :ELSE, "else"
          token :ID,(/[a-z]+/)
          skip(/\\s+/)

          start :stmt

          rule :stmt do
            alt(:IF, :ID, :THEN, :stmt, :ELSE, :stmt)
            alt(:IF, :ID, :THEN, :stmt)
            alt(:ID)
          end
        end
      RUBY

      status, stdout = run_cli("report", grammar_path)

      assert_equal 0, status
      assert_includes stdout, "Conflict report:"
      assert_includes stdout, "default shift"
    end
  end

  private

  def load_generated_parser(class_name, path)
    Object.send(:remove_const, class_name.to_sym) if Object.const_defined?(class_name, false)
    Object.class_eval(File.read(path), path)
    Object.const_get(class_name).new
  end

  def run_cli(*argv)
    status = nil
    stdout, stderr = capture_io do
      status = Rusa::CLI.new.run(argv)
    end

    [status, stdout, stderr]
  end
end
