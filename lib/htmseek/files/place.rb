# frozen_string_literal: true

module Htmseek
  module Files
    # Which folders may be read. roots: the folders of the installation that may be
    # read, joined as in PATH; empty for any. It is the installation's matter, so it
    # comes from its environment and from no page.
    #
    # What somebody types is judged by its words alone: it is judged again at every
    # save of the source, which must not fail when a disk is away. Where the folder
    # really is, links followed, is judged at every reading
    module Place
      ROOTS = "HTMSEEK_FILES_ROOTS"

      # What holds the system's own files, secrets and databases. Neither these, nor
      # what is in them, nor what holds them is read
      SYSTEM = [ "/etc", "/proc", "/sys", "/dev", "/run/secrets", "/root", "/var/lib", "/var/log", "/var/db", "/var/root",
                 "/private/etc", "/private/var/db", "/private/var/log", "/private/var/root",
                 "/opt/homebrew/var", "/usr/local/var" ].freeze

      module_function

      # @return [String, nil]
      def roots(environment = ENV) = environment[ROOTS]

      # Nothing of the disk is looked at
      #
      # @param where [String]
      # @return [Array<String>] what is wrong with it, in sentences
      def problems(where, roots: Place.roots)
        path = where.to_s.strip
        wrong = shape_problem(path) || refusal(path, roots:)
        wrong ? [ wrong ] : []
      end

      # @return [String, nil]
      def shape_problem(path)
        "Give the full path of a folder, such as /home/me/notes." unless path.start_with?("/") && !path.include?("\0")
      end

      # @param path [String] a full one
      # @param finding [#call] makes of a root what the path is held against: its words, or where it is
      # @return [String, nil] why it is never read, or is not allowed
      def refusal(path, roots:, finding: File.method(:expand_path))
        full = File.expand_path(path)
        if hidden?(path) then "Hidden folders are never read, nor a path with .. in it."
        elsif forbidden?(full) then "This folder is never read: it is the system's or the application's, or holds one of these."
        elsif !allowed?(full, roots, finding:) then "Only folders below those that the installation allows can be read."
        end
      end

      def hidden?(path) = path.split("/").any? { it.start_with?(".") && it != "." }

      # @return [Array<String>] the application's own folders
      def own
        rails = (::Rails if defined?(::Rails.root))
        [ File.expand_path("../../..", __dir__), rails&.root&.to_s ].compact
      end

      # @return [Boolean] whether it is, is in, or holds what is never read
      def forbidden?(path, never: SYSTEM + own) = never.any? { under?(path, it) || under?(it, path) }

      # @return [Boolean] whether it is one of the roots or below one
      def allowed?(path, roots, finding: File.method(:expand_path))
        named = roots.to_s.split(File::PATH_SEPARATOR).reject(&:empty?)
        named.empty? || named.any? do |root|
          found = finding.call(root)
          found && under?(path, found)
        end
      end

      # @return [String, nil] where a root is; nil: it is not there, and allows nothing
      def real(root)
        Handle.of_folder(root)
      rescue SystemCallError
        nil
      end

      # @return [Boolean] whether path is top or below it
      def under?(path, top)
        path, top = [ path, top ].map { Folder.composed(it) }
        path == top || path.start_with?(File.join(top, ""))
      end

      # One folder is written in one way, as far as its words say
      #
      # @return [String]
      def tidy(where)
        path = where.to_s.strip
        path.start_with?("/") && !path.include?("\0") ? File.expand_path(path) : path
      end
    end
  end
end
