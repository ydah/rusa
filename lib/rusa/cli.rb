# frozen_string_literal: true

require "optparse"

module Rusa
  # CLI wires grammar loading, table generation, and code output.
  class CLI
    #: (Array[String]) -> Integer
    def run(argv)
      command = argv.shift

      case command
      when "generate"
        generate(argv)
      when "report"
        report(argv)
      when "check"
        check(argv)
      else
        $stderr.puts(usage)
        1
      end
    end

    private

    #: (Array[String]) -> Integer
    def generate(argv)
      options = parse_generate_options(argv)
      grammar_file = required_grammar_file(argv)
      grammar, table = build(grammar_file)
      generator = Generator::CodeGenerator.new(
        grammar,
        table,
        class_name: generator_class_name(options, grammar_file),
        compact: compact_option(options),
        line_tracking: line_tracking_option(options)
      )
      output_path = output_path_for(options, grammar_file)
      File.write(output_path, generator.generate)
      puts "generated #{output_path}"
      puts table.report if verbose_option(options)
      0
    end

    #: (Array[String]) -> Integer
    def report(argv)
      grammar_file = required_grammar_file(argv)
      grammar, table = build(grammar_file)
      print_section("Grammar warnings:", grammar.warnings)
      puts
      print_section("Conflict report:", conflict_messages(table))
      puts
      puts table.report
      0
    end

    #: (Array[String]) -> Integer
    def check(argv)
      grammar_file = required_grammar_file(argv)
      grammar, table = build(grammar_file)
      puts "ok: #{grammar_file}"
      puts "warnings: #{grammar.warnings.length}"
      puts "conflicts: #{table.conflicts.length}"
      0
    end

    #: (String) -> [Grammar::Grammar, Analysis::LALRTable]
    def build(grammar_file)
      grammar = load_grammar(grammar_file)
      [grammar, Analysis::LALRTable.new(grammar)]
    end

    #: (String) -> Grammar::Grammar
    def load_grammar(path)
      source = File.read(path)
      result = TOPLEVEL_BINDING.eval(source, path)
      return result if result.is_a?(Grammar::Grammar)

      raise ArgumentError, "#{path} did not evaluate to a Rusa grammar"
    end

    #: (String) -> String
    def default_output_path(grammar_file)
      base = File.basename(grammar_file, File.extname(grammar_file))
      "#{base}_parser.rb"
    end

    #: (String) -> String
    def default_class_name(grammar_file)
      base = File.basename(grammar_file, File.extname(grammar_file))
      classify(base) + "Parser"
    end

    #: () -> String
    def usage
      <<~TEXT
        Usage:
          rusa generate GRAMMAR.rb [-o OUTPUT.rb] [--class NAME]
            [--compact] [--verbose] [--no-line-tracking]
          rusa report GRAMMAR.rb
          rusa check GRAMMAR.rb
      TEXT
    end

    #: (Array[String]) -> Hash[Symbol, bool | String]
    def parse_generate_options(argv)
      options = default_generate_options
      OptionParser.new do |opts|
        opts.on("-o FILE") { |value| options[:output] = value }
        opts.on("--class NAME") { |value| options[:class_name] = value }
        opts.on("--compact") { options[:compact] = true }
        opts.on("--verbose") { options[:verbose] = true }
        opts.on("--no-line-tracking") { options[:line_tracking] = false }
      end.parse!(argv)
      options
    end

    #: () -> Hash[Symbol, bool | String]
    def default_generate_options
      {
        compact: false,
        line_tracking: true,
        verbose: false
      }
    end

    #: (Array[String]) -> String
    def required_grammar_file(argv)
      argv.first or raise ArgumentError, "grammar file is required"
    end

    #: (Hash[Symbol, bool | String], String) -> String
    def generator_class_name(options, grammar_file)
      class_name = options[:class_name]
      return class_name if class_name.is_a?(String)

      default_class_name(grammar_file)
    end

    #: (Hash[Symbol, bool | String], String) -> String
    def output_path_for(options, grammar_file)
      output = options[:output]
      return output if output.is_a?(String)

      default_output_path(grammar_file)
    end

    #: (Hash[Symbol, bool | String]) -> bool
    def compact_option(options)
      options[:compact] == true
    end

    #: (Hash[Symbol, bool | String]) -> bool
    def line_tracking_option(options)
      options[:line_tracking] != false
    end

    #: (Hash[Symbol, bool | String]) -> bool
    def verbose_option(options)
      options[:verbose] == true
    end

    #: (String, Array[String]) -> void
    def print_section(title, items)
      puts title
      return puts("  none") if items.empty?

      items.each { |item| puts "  #{item}" }
    end

    #: (Analysis::LALRTable) -> Array[String]
    def conflict_messages(table)
      table.conflicts.map do |conflict|
        "state #{conflict.state_id}, lookahead #{conflict.lookahead}: #{conflict.message}"
      end
    end

    #: (String) -> String
    def classify(text)
      text
        .split(/[^a-zA-Z0-9]+/)
        .reject(&:empty?)
        .map(&:capitalize)
        .join
    end
  end
end
