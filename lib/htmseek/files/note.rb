# frozen_string_literal: true

require "date"

module Htmseek
  module Files
    # What one file says: its title, date, authors, tags and text
    #
    # meta     - Hash of its front matter, as written, keys in lower case
    # markdown - whether the body is Markdown
    class Note < Data.define(:title, :date, :authors, :tags, :body, :meta, :markdown)
      LONGEST = 300 # characters of a title
      HEADING = /\A {0,3}\#{1,6}[ \t]+(.*?)(?:[ \t]+#+)?[ \t]*\z/
      FENCE   = /\A {0,3}(```|~~~)/
      DAY     = /\A\s*(\d{4})-(\d\d?)-(\d\d?)(?!\d)/
      MOST    = { authors: 50, tags: 100 }.freeze

      # @param text [String] the whole file, as Decoding.clean gives it
      # @param name [String] of the file, for a title when the text has none
      # @return [Note]
      def self.from(text, name:, markdown:)
        meta, body = markdown ? FrontMatter.split(text) : [ {}, text ]
        heading = (first_heading(body) if markdown)
        title = title_of(meta["title"], heading, name)
        body = without_heading(body, title) if heading
        new(title:, date: day(meta["date"]), authors: texts(meta.values_at("author", "authors")).first(MOST[:authors]),
            tags: tags_of(meta.values_at("tags", "tag")), body: body.strip, meta:, markdown:)
      end

      # @return [Note] with the day of that time, when it has no date of its own
      def dated(time) = date ? self : with(date: time.to_date)

      # @return [String]
      def self.title_of(said, heading, name)
        texts([ *texts(said), heading, File.basename(name, ".*"), name ]).first.to_s
      end

      # @return [String, nil] the words of the first heading that is not in code
      def self.first_heading(body)
        fence = nil
        body.each_line(chomp: true) do |line|
          mark = line[FENCE, 1]
          fence = mark == fence ? nil : fence || mark if mark
          words = (plain(line[HEADING, 1].to_s) unless fence)
          return words if words && !words.empty?
        end
        nil
      end

      # @return [String] without the marks of links and emphasis
      def self.plain(words)
        words.gsub(/!?\[([^\[\]]*)\]\([^()]*\)/, '\1').gsub(/\*\*|__|`|(?<!\w)[*_]|[*_](?!\w)/, "").strip
      end

      # The title is stored before the text, so a heading that says it and opens the text is left out
      #
      # @return [String]
      def self.without_heading(body, title)
        body = body.sub(/\A(?:[ \t]*\n)+/, "")
        first, rest = body.split("\n", 2)
        said = first && plain(first[HEADING, 1].to_s)[0, LONGEST] == title
        said ? rest.to_s : body
      end

      # @param value [Object] of a head: one value or a list of them
      # @return [Array<String>] those that are words, numbers or dates, each clean and not too long
      def self.texts(value)
        [ value ].flatten(2).filter_map { Decoding.line(it, LONGEST) if it.is_a?(String) || it.is_a?(Numeric) || it.is_a?(Date) }.reject(&:empty?).uniq
      end

      # Tags are a list, or one text with commas or blanks between them
      #
      # @return [Array<String>] without "#"
      def self.tags_of(value)
        texts(value).flat_map { it.split(/[,\s]+/) }.map { it.delete_prefix("#") }.reject(&:empty?).uniq.first(MOST[:tags])
      end

      # @return [Date, nil] nil also for a year before 1, which no database takes
      def self.day(value)
        day = case value
        when Date then value
        when Time then value.to_date
        when String then day_of(value)
        end
        day if day&.year&.positive?
      end

      # @return [Date, nil]
      def self.day_of(value)
        year, month, day = value.match(DAY)&.captures&.map(&:to_i)
        Date.new(year, month, day) if year && Date.valid_date?(year, month, day)
      end
    end
  end
end
