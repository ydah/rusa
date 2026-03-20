# frozen_string_literal: true

require_relative "rusa/version"
require_relative "rusa/errors"
require_relative "rusa/grammar/symbol"
require_relative "rusa/grammar/rule"
require_relative "rusa/grammar/precedence"
require_relative "rusa/grammar/grammar"
require_relative "rusa/grammar/action_capture"
require_relative "rusa/grammar/dsl"
require_relative "rusa/analysis/first_follow"
require_relative "rusa/analysis/item"
require_relative "rusa/analysis/item_set"
require_relative "rusa/analysis/automaton"
require_relative "rusa/analysis/parse_action"
require_relative "rusa/analysis/conflict_resolver"
require_relative "rusa/analysis/lalr_table"
require_relative "rusa/generator/code_generator"
require_relative "rusa/cli"

module Rusa
  # @rbs &block: ?() -> untyped
  # @rbs return: Grammar::Grammar
  def self.grammar(&block)
    dsl = Grammar::DSL.new
    grammar_definition = block #: untyped
    dsl.instance_eval(&grammar_definition)
    grammar = dsl.grammar
    grammar.augment!
    grammar.validate!
    grammar
  end
end
