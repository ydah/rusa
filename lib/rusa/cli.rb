# frozen_string_literal: true

require "optparse"

module Rusa
  # CLI wires grammar loading, table generation, and code output.
  class CLI
    # @rbs argv: Array[String]
    # @rbs return: Integer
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

    # @rbs argv: Array[String]
    # @rbs return: Integer
    def generate(argv)
      options = { compact: false, line_tracking: true, verbose: false }
      parser = OptionParser.new do |opts|
        opts.on("-o FILE") { |value| options[:output] = value }
        opts.on("--class NAME") { |value| options[:class_name] = value }
        opts.on("--compact") { options[:compact] = true }
        opts.on("--verbose") { options[:verbose] = true }
        opts.on("--no-line-tracking") { options[:line_tracking] = false }
      end
      parser.parse!(argv)

      grammar_file = argv.first or raise ArgumentError, "grammar file is required"
      grammar, table = build(grammar_file)
      class_name = options[:class_name]
      generator = Generator::CodeGenerator.new(
        grammar,
        table,
        class_name: class_name.is_a?(String) ? class_name : default_class_name(grammar_file),
        compact: options[:compact],
        line_tracking: options[:line_tracking]
      )
      output = options[:output]
      output_path = output.is_a?(String) ? output : default_output_path(grammar_file)
      File.write(output_path, generator.generate)
      puts "generated #{output_path}"
      puts table.report if options[:verbose]
      0
    end

    # @rbs argv: Array[String]
    # @rbs return: Integer
    def report(argv)
      grammar_file = argv.first or raise ArgumentError, "grammar file is required"
      grammar, table = build(grammar_file)
      puts "Grammar warnings:"
      if grammar.warnings.empty?
        puts "  none"
      else
        grammar.warnings.each { |warning| puts "  #{warning}" }
      end
      puts
      puts "Conflict report:"
      if table.conflicts.empty?
        puts "  none"
      else
        table.conflicts.each do |conflict|
          puts "  state #{conflict.state_id}, lookahead #{conflict.lookahead}: #{conflict.message}"
        end
      end
      puts
      puts table.report
      0
    end

    # @rbs argv: Array[String]
    # @rbs return: Integer
    def check(argv)
      grammar_file = argv.first or raise ArgumentError, "grammar file is required"
      grammar, table = build(grammar_file)
      puts "ok: #{grammar_file}"
      puts "warnings: #{grammar.warnings.length}"
      puts "conflicts: #{table.conflicts.length}"
      0
    end

    # @rbs grammar_file: String
    # @rbs return: [Grammar::Grammar, Analysis::LALRTable]
    def build(grammar_file)
      grammar = load_grammar(grammar_file)
      table = Analysis::LALRTable.new(grammar)
      [grammar, table]
    end

    # @rbs path: String
    # @rbs return: Grammar::Grammar
    def load_grammar(path)
      source = File.read(path)
      result = TOPLEVEL_BINDING.eval(source, path)
      return result if result.is_a?(Grammar::Grammar)

      raise ArgumentError, "#{path} did not evaluate to a Rusa grammar"
    end

    # @rbs grammar_file: String
    # @rbs return: String
    def default_output_path(grammar_file)
      base = File.basename(grammar_file, File.extname(grammar_file))
      "#{base}_parser.rb"
    end

    # @rbs grammar_file: String
    # @rbs return: String
    def default_class_name(grammar_file)
      base = File.basename(grammar_file, File.extname(grammar_file))
      base.split(/[^a-zA-Z0-9]+/).reject(&:empty?).map(&:capitalize).join + "Parser"
    end

    #: () -> String
    def usage
      <<~TEXT
        Usage:
          rusa generate GRAMMAR.rb [-o OUTPUT.rb] [--class NAME] [--compact] [--verbose] [--no-line-tracking]
          rusa report GRAMMAR.rb
          rusa check GRAMMAR.rb
      TEXT
    end
  end
end
