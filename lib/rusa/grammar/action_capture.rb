# frozen_string_literal: true

require "ripper"

module Rusa
  module Grammar
    # Captures Ruby block source so semantic actions can be emitted into generated parsers.
    module ActionCapture
      module_function

      # @rbs action: Proc
      # @rbs return: String?
      def capture(action)
        file, line = action.source_location
        return nil unless file && line && File.file?(file)

        source = File.readlines(file)[(line - 1)..]&.join
        return nil unless source

        block_source = extract_block(source)
        block_source ? "lambda #{block_source}" : nil
      end

      # @rbs source: String
      # @rbs return: String?
      def extract_block(source)
        tokens = Ripper.lex(source)
        opener_index = tokens.index do |token|
          _position, type, text, = token
          block_opener?(type, text)
        end
        return nil unless opener_index

        stack = [] #: Array[[Symbol, String]]
        start_offset = nil
        block_tokens = tokens[opener_index..] || [] #: Array[[[Integer, Integer], Symbol, String, Ripper::Lexer::State]]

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

      # @rbs type: Symbol
      # @rbs text: String
      # @rbs return: bool
      def block_opener?(type, text)
        type == :on_lbrace || (type == :on_kw && text == "do")
      end

      # @rbs type: Symbol
      # @rbs text: String
      # @rbs return: Symbol?
      def structural_event(type, text)
        return :push if [:on_lbrace, :on_lbracket, :on_lparen].include?(type)
        return :push if type == :on_kw && ["do", "begin", "case", "class", "module", "def", "if", "unless", "while", "until", "for"].include?(text)
        return :pop if [:on_rbrace, :on_rbracket, :on_rparen].include?(type)
        return :pop if type == :on_kw && text == "end"

        nil
      end

      # @rbs type: Symbol
      # @rbs text: String
      # @rbs return: [Symbol, String]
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

      # @rbs source: String
      # @rbs position: [Integer, Integer]
      # @rbs return: Integer
      def offset_for(source, position)
        line_number, column = position
        line_offsets = (@line_offsets_cache ||= {}) #: Hash[Integer, Array[Integer]]
        line_offsets[source.object_id] ||= begin
          offsets = [0]
          source.each_line.reduce(0) do |acc, line|
            offsets << acc + line.length
            acc + line.length
          end
          offsets
        end

        line_offsets[source.object_id][line_number - 1] + column
      end
    end
  end
end
