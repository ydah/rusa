# frozen_string_literal: true

module Rusa
  class Error < StandardError; end

  class GrammarError < Error; end
  class DuplicateTokenError < GrammarError; end
  class DuplicateRuleError < GrammarError; end
  class UndefinedSymbolError < GrammarError; end
  class NoStartSymbolError < GrammarError; end
  class InvalidGrammarError < GrammarError; end
end
