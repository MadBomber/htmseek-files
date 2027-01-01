# frozen_string_literal: true

module Htmseek
  module Files
    FACETS = [
      Facet.new(key: "folder", label: "Folder", type: :text, narrow: true),
      Facet.new(key: "authors", label: "Authors", type: :list, narrow: true, read: ->(document) { document.people.map(&:name) })
    ].freeze

    # The tags of front matter. They become tags of the memory once the core takes
    # terms that nobody imported
    TAGS = Vocabulary.new(name: "file_tags", title: "Tags", item: "tag", prefix: "files", open: true)

    # A folder on the server, listed whole at every reading
    class Source < Htmseek::Source
      HINT = "The full path of a folder on the server, such as /home/me/notes. Hidden files and links are not read. " \
             "Whether it is there is seen when it is read."
      FIVE_MINUTES = Rational(1, 12) # of an hour
      MOST_HELD = 10 # folders that are named as in doubt
      SETTINGS = File.expand_path("../../../config/settings.yml", __dir__)

      def self.about
        SourceInfo.new(kind: "files", title: "Folder", description: "The Markdown, text and PDF files of a folder on the server",
                       noun: "folders", where_label: "Folder", where_hint: HINT, key_scope: :source,
                       when_changed: "replace", when_deleted: "forget", every: FIVE_MINUTES, shortest: FIVE_MINUTES,
                       format: :markdown, limit_setting: "limit", text: "file")
      end

      def self.check(where) = Place.problems(where)

      def self.place(where) = Place.tidy(where)

      # @return [Htmseek::Listing]
      # @raise [Htmseek::Unavailable] when the folder cannot be read
      def list
        check_endings
        listing = reader.listing
        held = listing.held.first(MOST_HELD).map { |folder| Entry.new(key: folder.key, doubt: folder.reason) }
        entries = held + listing.files.map { Entry.new(key: it.key, stamp: it.stamp, doubt: it.doubt) }
        Listing.new(entries:, complete: listing.complete)
      rescue NoFolder => e
        raise Unavailable, e.message
      end

      # What has nothing to keep is a Skip: the core remembers it with its stamp and asks
      # again when the file has changed. A file that lost its text is not kept either
      #
      # @param entry [Htmseek::Entry]
      # @return [Htmseek::Document]
      # @raise [Htmseek::Gone, Htmseek::Skip, Htmseek::Unavailable]
      def fetch(entry)
        doubt = entry.doubt
        raise Unreadable, doubt if doubt

        read(entry.key)
      rescue Missing => e
        raise Gone, e.message
      rescue Nothing => e
        raise Skip.new(e.message, keep: !e.is_a?(Empty))
      rescue NoFolder => e
        raise Unavailable, e.message
      end

      # @param key [String]
      # @param note [Note]
      # @return [Htmseek::Document]
      def self.document(key, note)
        folder = File.dirname(key)
        Document.new(title: note.title, text: note.body, date: note.date,
                     facets: folder == "." ? {} : { "folder" => Decoding.line(folder, Note::LONGEST) },
                     people: note.authors.map { Person.new(name: it) },
                     terms: note.tags.map { Term.new(vocabulary: TAGS.name, code: it, name: it) },
                     details: { "path" => Decoding.shown(key) })
      end

      private

      def read(key) = Source.document(key, reader.read(key))

      def check_endings
        refused = Folder.refused_endings(endings)
        return if refused.empty?

        raise Unavailable, "Files ending in #{refused.map { ".#{it}" }.join(", ")} are never read; take that out of the endings. " \
                           "Read are #{Folder::KINDS.join(", ")}."
      end

      def endings = Folder.endings(setting("endings"))

      def reader
        @reader ||= Reader.new(Folder.new(attached.where, endings:),
                               pdftotext:, largest: setting("largest_mb") * 1024 * 1024, file_dates: setting("file_dates"))
      end

      def pdftotext = Pdftotext.new

      def setting(key) = attached.settings.fetch(key) { Section.load(SETTINGS).setting(key).default }
    end
  end
end
