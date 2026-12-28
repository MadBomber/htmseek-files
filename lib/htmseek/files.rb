# frozen_string_literal: true

module Htmseek
  # A folder of Markdown, plain text and PDF files. What is here reads the folder
  # and its files, and needs nothing of the core: a plugin that reads other
  # folders of notes can build on it
  module Files
    # The file is not there, or is none that is read here
    class Missing < StandardError; end

    # There is nothing to keep of this file, as long as it stays as it is
    class Nothing < StandardError; end

    # ... and nothing that was kept of it should stay: it has no text now
    class Empty < Nothing; end

    # This reading has taken enough: the file is left for the next one
    class Later < StandardError; end

    # The file cannot be read just now
    class Unreadable < StandardError; end

    # The folder cannot be read
    class NoFolder < StandardError; end
  end
end

require_relative "files/decoding"
require_relative "files/front_matter"
require_relative "files/note"
require_relative "files/handle"
require_relative "files/gathered"
require_relative "files/folder"
require_relative "files/bounded"
require_relative "files/budget"
require_relative "files/place"
require_relative "files/pdftotext"
require_relative "files/reader"
