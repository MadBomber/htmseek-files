# frozen_string_literal: true

module Htmseek
  module Files
    # Makes UTF-8 of the bytes of a file, whatever they are. It never raises
    module Decoding
      MARK    = "\xEF\xBB\xBF".b
      MARKS   = { "\xFF\xFE".b => Encoding::UTF_16LE, "\xFE\xFF".b => Encoding::UTF_16BE }.freeze
      SAMPLE  = 4000 # bytes that are looked at to tell UTF-16 without a mark
      CONTROL = /[\u0000-\u0008\u000B\u000E-\u001F\u007F]/
      # Control characters, and the marks that turn the direction of writing
      UNSEEN  = /[\p{Cc}\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069\uFEFF]/

      module_function

      # @param bytes [String]
      # @return [String] valid UTF-8, without a byte order mark
      def text(bytes)
        bytes = bytes.b
        return scrubbed(bytes.byteslice(MARK.bytesize..)) if bytes.start_with?(MARK)

        mark, wide = MARKS.find { |mark, _| bytes.start_with?(mark) }
        return from(bytes.byteslice(mark.bytesize..), wide) if mark

        wide = unmarked(bytes)
        wide ? from(bytes, wide) : guessed(bytes)
      end

      # @param text [String] as text gives it
      # @return [Boolean] whether it is something else than a text
      def binary?(text) = text.include?("\u0000")

      # @param text [String] valid UTF-8
      # @return [String] with "\n" between lines, and without control characters
      def clean(text) = text.gsub(/\r\n?/, "\n").gsub("\f", "\n\n").gsub(CONTROL, "")

      # @return [String] as a path is shown: without the characters that are not seen
      def shown(path) = path.scrub("\uFFFD").gsub(UNSEEN, "")

      # One line that a database takes and a page can show: a head may say anything with escapes
      #
      # @return [String] valid UTF-8 without unseen characters, at most so long
      def line(value, most)
        value.to_s.dup.force_encoding(Encoding::UTF_8).scrub("").gsub(/[[:space:]]+/, " ").gsub(UNSEEN, "").strip[0, most].rstrip
      end

      # @return [String]
      def from(bytes, encoding) = bytes.dup.force_encoding(encoding).encode(Encoding::UTF_8, invalid: :replace, undef: :replace)

      # @return [String] with a sign in the place of each bad byte
      def scrubbed(bytes) = bytes.dup.force_encoding(Encoding::UTF_8).scrub("\uFFFD")

      # UTF-16 of a western text has a zero in every other byte
      #
      # @return [Encoding, nil]
      def unmarked(bytes)
        sample = bytes.byteslice(0, SAMPLE).bytes
        pairs = sample.size / 2
        return if pairs.zero? || bytes.bytesize.odd?

        first, second = sample.first(pairs * 2).each_slice(2).to_a.transpose.map { |half| half.count(0).fdiv(pairs) }
        if second > 0.6 && first < 0.05 then Encoding::UTF_16LE
        elsif first > 0.6 && second < 0.05 then Encoding::UTF_16BE
        end
      end

      # UTF-8, or else what was written before it: Latin-1 as Windows extends it
      #
      # @return [String]
      def guessed(bytes)
        text = bytes.dup.force_encoding(Encoding::UTF_8)
        return text if text.valid_encoding?

        mostly_utf8?(text) ? scrubbed(bytes) : from(bytes, Encoding::Windows_1252)
      end

      # @param text [String] marked as UTF-8, and not valid
      # @return [Boolean] whether it has more characters of several bytes than bad bytes
      def mostly_utf8?(text)
        bad = 0
        good = text.scrub { bad += 1; "" }.each_char.count { !it.ascii_only? }
        good > bad
      end
    end
  end
end
