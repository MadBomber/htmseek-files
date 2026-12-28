# frozen_string_literal: true

module Htmseek
  module Files
    # The folder that somebody names. roots: the folders of the installation that
    # may be read, joined as in PATH; empty for any. It is the installation's
    # matter, so it comes from its environment and from no page
    module Place
      ROOTS = "HTMSEEK_FILES_ROOTS"

      module_function

      # @return [String, nil]
      def roots(environment = ENV) = environment[ROOTS]

      # @param where [String]
      # @return [Array<String>] what is wrong with it, in sentences
      def problems(where, roots: Place.roots)
        path = where.to_s.strip
        wrong = shape_problem(path) || folder_problem(path) || root_problem(path, roots)
        wrong ? [ wrong ] : []
      end

      # @return [String, nil]
      def shape_problem(path)
        "Give the full path of a folder, such as /home/me/notes." unless path.start_with?("/") && !path.include?("\0")
      end

      # @return [String, nil]
      def folder_problem(path)
        if !File.exist?(path) then "There is no folder at this path."
        elsif !File.directory?(path) then "This path is not a folder."
        elsif !(File.readable?(path) && File.executable?(path)) then "The folder may not be read by the application."
        end
      end

      # @return [String, nil]
      def root_problem(path, roots)
        "Only folders below those that the installation allows can be read." unless allowed?(path, roots)
      end

      # @param path [String] of a folder that is there
      # @return [Boolean] whether it is, links resolved, one of the roots or below one
      def allowed?(path, roots)
        named = roots.to_s.split(File::PATH_SEPARATOR).reject(&:empty?)
        return true if named.empty?

        real = File.realpath(path)
        named.any? { below?(real, it) }
      rescue SystemCallError
        false
      end

      # @return [Boolean]
      def below?(real, root)
        top = File.realpath(root)
        real == top || real.start_with?(File.join(top, ""))
      rescue SystemCallError
        false # a root that is not there allows nothing
      end

      # One folder is written in one way
      #
      # @return [String]
      def tidy(where)
        path = where.to_s.strip
        return path unless path.start_with?("/")

        File.directory?(path) ? File.realpath(path) : File.expand_path(path)
      rescue SystemCallError, ArgumentError
        path
      end
    end
  end
end
