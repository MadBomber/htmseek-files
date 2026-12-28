# frozen_string_literal: true

require "io/wait"

module Htmseek
  module Files
    # Lists the files of a folder, each with a stamp, and reads one as a Note
    class Reader
      # Raised when the same file would be read in another way than before
      VERSION   = 1
      LARGEST   = 100 * 1024 * 1024 # bytes of a file
      MOST_TEXT = 10 * 1024 * 1024  # bytes of a text file, as of the text of a PDF
      MARKDOWN  = %w[md markdown].freeze

      FILE_DATES = false

      # doubt - why it cannot be read, or nil
      class Listed < Data.define(:key, :stamp, :doubt)
        def self.of(found, stamp) = new(key: found.key, stamp:, doubt: found.doubt)
      end

      # complete, held - as Folder::Walk has them
      Listing = Data.define(:files, :complete, :held)

      # @param folder [Folder]
      # @param pdftotext [Pdftotext] or what answers available? and text(io)
      # @param largest [Integer] bytes; a larger file is not read
      # @param file_dates [Boolean] whether a file without a date has that of its last change
      def initialize(folder, pdftotext: Pdftotext.new, largest: LARGEST, file_dates: FILE_DATES)
        @folder     = folder
        @pdftotext  = pdftotext
        @largest    = largest
        @file_dates = file_dates
      end

      # STOPGAP(6.2A): the core asks for new files in this order and cannot say which failed
      # before, so those that cost little come first and those that must fail come last
      #
      # @return [Listing]
      # @raise [NoFolder]
      def listing
        walk = @folder.walk
        files = walk.files.sort_by { |found| turn(**found.to_h) }
        Listing.new(files: files.map { Listed.of(it, stamp(**it.to_h)) }, complete: walk.complete, held: walk.held)
      end

      # @return [Array] what a file is ordered by: text before PDF, small before large
      def turn(key:, size:, readable:, **)
        [ size.zero? || too_large?(size, key) || !readable ? 1 : 0, { "pdf" => 1 }.fetch(ending(key), 0), size, key ]
      end

      # @param key [String]
      # @return [Note]
      # @raise [Missing, Nothing, Unreadable, NoFolder]
      def read(key)
        @folder.open(key) do |io, found|
          too_large(key) if too_large?(found.size, key)
          note = pdf?(key) ? pdf(io, key) : plain(bytes(io, key), key)
          raise Empty, "no text in it" if note.body.empty?

          @file_dates ? note.dated(found.mtime) : note
        end
      end

      # Size and time of change, and what else would have it read differently: what
      # Folder::Found says of a file
      #
      # @return [String]
      def stamp(key:, size:, mtime:, **)
        [ size, mtime.to_i, mtime.nsec, "v#{VERSION}",
          *(program_mark if pdf?(key)),
          *("too-large" if too_large?(size, key)),
          *("file-date" if @file_dates) ].join(":")
      end

      # @return [Integer] bytes that a file of this key may have
      def most(key) = { "pdf" => @largest }.fetch(ending(key)) { [ @largest, MOST_TEXT ].min }

      # Reads no further than may be read, however the file grows meanwhile
      #
      # @return [String]
      def bytes(io, key)
        limit = most(key)
        read = io.read(limit + 1).to_s
        too_large(key) if read.bytesize > limit
        read
      end

      private

      # Whether the program is there, so that PDFs are read again once it is
      def program_mark = @program_mark ||= @pdftotext.available? ? "pdftotext" : "no-pdftotext"

      def too_large?(size, key) = size > most(key)

      def ending(key) = File.extname(key).delete_prefix(".").downcase

      def pdf?(key) = ending(key) == "pdf"

      def too_large(key) = raise(Nothing, "it is larger than #{most(key).fdiv(1024 * 1024).ceil} MB")

      # @return [Note]
      def plain(bytes, key)
        text = Decoding.text(bytes)
        raise Nothing, "it is not a text file" if Decoding.binary?(text)

        Note.from(Decoding.clean(text), name: File.basename(key), markdown: MARKDOWN.include?(ending(key)))
      end

      # The program is given no more than may be read, also of a file that grows
      #
      # @return [Note]
      def pdf(io, key)
        not_installed unless @pdftotext.available?

        source = Bounded.new(io, most(key))
        begin
          text = Decoding.clean(Decoding.text(@pdftotext.text(source)))
        rescue Pdftotext::Absent
          not_installed
        ensure
          too_large(key) if source.over?
        end
        Note.from(text, name: File.basename(key), markdown: false)
      end

      def not_installed = raise(Nothing, "pdftotext is not installed")
    end
  end
end
