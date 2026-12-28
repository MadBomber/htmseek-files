# frozen_string_literal: true

module Htmseek
  module Files
    FACETS = [
      Facet.new(key: "folder", label: "Folder", type: :text, narrow: true),
      Facet.new(key: "author", label: "Author", type: :list, narrow: true, read: ->(document) { document.people.map(&:name) })
    ].freeze

    # The tags of front matter. They become tags of the memory once the core takes
    # terms that nobody imported
    TAGS = Vocabulary.new(name: "file_tags", title: "Tags", item: "tag", prefix: "files", open: true)

    # A folder on the server, listed whole at every reading
    class Source < Htmseek::Source
      HINT = "The full path of a folder on the server, such as /home/me/notes. Hidden files and links are not read. " \
             "Whether it is there is seen when it is read."
      FIVE_MINUTES = Rational(1, 12) # of an hour
      SETTINGS = File.expand_path("../../../config/settings.yml", __dir__)

      def self.about
        # STOPGAP(6.2A): a new source starts at once a day and cannot be set below 6 hours.
        # Once the core reads shortest and every, a folder is listed every 5 minutes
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
        entries = listing.files.map { Entry.new(key: it.key, stamp: it.stamp, doubt: it.doubt) }
        Listing.new(entries:, complete: listing.complete)
      rescue NoFolder => e
        raise Unavailable, e.message
      end

      # STOPGAP(6.2A): a Skip counts as a failed document and is asked for again at every
      # reading, until the core remembers it with its stamp. An emptied file keeps its old
      # text until then: see skip
      #
      # @param entry [Htmseek::Entry]
      # @return [Htmseek::Document]
      # @raise [Htmseek::Gone, Htmseek::Skip, Htmseek::Unavailable, Later]
      def fetch(entry)
        key = entry.key
        within_budget { Source.document(key, reader.read(key)) }
      rescue Missing => e
        raise Gone, e.message
      rescue Nothing => e
        raise Source.skip(e.message, keep: !e.is_a?(Empty))
      rescue NoFolder => e
        raise Unavailable, e.message
      end

      # STOPGAP(6.2A): Skip takes keep: once batch A is merged. false: what was kept of the
      # document is to be withdrawn
      #
      # @return [StandardError] the Skip to raise
      def self.skip(reason, keep:, kind: Htmseek::Skip)
        kind.method_defined?(:keep?) ? kind.new(reason, keep:) : kind.new(reason)
      end

 # @param key [String]
 # @param note
 [ Note ]
      # @return [Htmseek::Document]
      def self.document(key, note)
        folder = File.dirname(key)
        Document.new(title: note.title, text: note.body, date: note.date,
                     facets: folder == "." ? {} : { "folder" => Decoding.line(folder, Note::LONGEST) },
                     people: note.authors.map { Person.new(name: it) },
                     terms: note.tags.map { Term.new(vocabulary: TAGS.name, code: it, name: it) },
                     details: { "path" => key })
      end

      private

      def check_endings
        refused = Folder.refused_endings(endings)
        return if refused.empty?

        raise Unavailable, "Files ending in #{refused.map { ".#{it}" }.join(", ")} are never read; take that out of the endings. " \
                           "Read are #{Folder::KINDS.join(", ")}."
      end

      # STOPGAP(6.2A): see Budget. What is left fails for this reading, as the contract has
      # nothing that says "later"; its stamp is not noted, so it is asked for again
      #
      # @yieldreturn [Htmseek::Document]
      def within_budget
        raise Later, "left for the next reading: this one has taken enough" if budget.spent?

        yield.tap { budget.spend(it.text.bytesize) }
      end

      def budget = @budget ||= Budget.new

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
