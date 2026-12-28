# frozen_string_literal: true

module Htmseek
  module Files
    # What one walk through a folder has found, held in memory, and therefore limited
    class Gathered
      # entries - names of all kinds, read or not
      # depth   - folders one below the other
      Limits = Data.define(:files, :folders, :entries, :depth) do
        def initialize(files: 50_000, folders: 10_000, entries: 200_000, depth: 32) = super
      end

      def initialize(limits)
        @limits  = limits
        @files   = {}
        @folders = 0
        @entries = 0
      end

      # @return [Array] what was found, one for each key
      def files = @files.values

      # Of two names that give one key, the first stays
      #
      # @raise [NoFolder]
      def file(found)
        @files[found.key] ||= found
        within(@files.size, :files)
      end

      # @param depth [Integer] of this folder below the one that was attached
      # @raise [NoFolder]
      def folder(depth)
        deepest = @limits.depth
        too_much("goes deeper than #{deepest} folders") if depth > deepest

        within(@folders += 1, :folders)
      end

      # @raise [NoFolder]
      def entry = within(@entries += 1, :entries)

      private

      def within(count, what)
        most = @limits.public_send(what)
        too_much("holds more than #{most} #{what}") if count > most
      end

      def too_much(words) = raise(NoFolder, "The folder #{words}; attach folders within it instead")
    end
  end
end
