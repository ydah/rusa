# frozen_string_literal: true

require "ripper"

module Rusa
  module Grammar
    # Captures Ruby block source so semantic actions can be emitted into generated parsers.
    module ActionCapture
      BLOCK_OPENERS = %i[on_lbrace].freeze
      PUSH_TOKENS = %i[on_lbrace on_lbracket on_lparen].freeze
      POP_TOKENS = %i[on_rbrace on_rbracket on_rparen].freeze
      BLOCK_KEYWORDS = %w[
        do begin case class module def if unless while until for
      ].freeze

      module_function

      #: (Proc) -> String?
      def capture(action)
        file, line = action.source_location
        return nil unless file && line && File.file?(file)

        source = File.readlines(file)[(line - 1)..]&.join
        return nil unless source

        block_source = extract_block(source)
        block_source ? "lambda #{block_source}" : nil
      end

      #: (String) -> String?
      def extract_block(source)
        tokens = Ripper.lex(source)
        opener_index = tokens.index do |token|
          _position, type, text, = token
          block_opener?(type, text)
        end
        return nil unless opener_index

        stack = [] #: Array[[Symbol, String]]
        start_offset = nil
        block_tokens = block_tokens_from(tokens, opener_index)

        block_tokens.each do |token|
          position, type, text, = token
          offset = offset_for(source, position)
          start_offset ||= offset

          case structural_event(type, text)
          when :push
            stack << closing_token_for(type, text)
          when :pop
            expected = stack.last
            next unless expected == [type, text]

            stack.pop
            return source[start_offset...(offset + text.length)] if stack.empty?
          end
        end

        nil
      end

      #: (Symbol, String) -> bool
      def block_opener?(type, text)
        BLOCK_OPENERS.include?(type) || (type == :on_kw && text == "do")
      end

      #: (Symbol, String) -> Symbol?
      def structural_event(type, text)
        return :push if PUSH_TOKENS.include?(type)
        return :push if type == :on_kw && BLOCK_KEYWORDS.include?(text)
        return :pop if POP_TOKENS.include?(type)
        return :pop if type == :on_kw && text == "end"

        nil
      end

      #: (Symbol, String) -> [Symbol, String]
      def closing_token_for(type, text)
        case [type, text]
        when [:on_lbrace, "{"]
          [:on_rbrace, "}"]
        when [:on_lbracket, "["]
          [:on_rbracket, "]"]
        when [:on_lparen, "("]
          [:on_rparen, ")"]
        else
          [:on_kw, "end"]
        end
      end

      #: (String, [Integer, Integer]) -> Integer
      def offset_for(source, position)
        line_number, column = position
        line_offsets = cached_line_offsets(source)

        line_offsets[line_number - 1] + column
      end

      #: (Array[[[Integer, Integer], Symbol, String, Ripper::Lexer::State]], Integer) -> Array[[[Integer, Integer], Symbol, String, Ripper::Lexer::State]]
      def block_tokens_from(tokens, opener_index)
        tokens[opener_index..] || []
      end

      #: (String) -> Array[Integer]
      def cached_line_offsets(source)
        line_offsets_cache[source.object_id] ||= build_line_offsets(source)
      end

      #: () -> Hash[Integer, Array[Integer]]
      def line_offsets_cache
        @line_offsets_cache ||= {} #: Hash[Integer, Array[Integer]]
      end

      #: (String) -> Array[Integer]
      def build_line_offsets(source)
        offsets = [0]

        source.each_line.reduce(0) do |acc, line|
          offsets << acc + line.length
          acc + line.length
        end

        offsets
      end
    end
  end
end
