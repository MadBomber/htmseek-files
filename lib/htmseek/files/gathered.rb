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

      # A folder that could not be looked through, and why, in words
      Held = Data.define(:key, :reason)

      def initialize(limits)
        @limits  = limits
        @files   = {}
        @counts  = Hash.new(0)
        @held    = []
      end

      # @return [Array] what was found, one for each key
      def files = @files.values

      # @return [Array<Held>] what keeps the listing from being complete
      attr_reader :held

      # @param key [String] of the folder, with "/" at its end; empty for the one that was attached
      # @param words [String] what is the matter with it
      def hold(key, words)
        key = "./" if key.empty?
        @held << Held.new(key:, reason: "#{words}, so nothing of this source is taken for deleted") unless @held.any? { it.key == key }
      end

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

        within(@counts[:folders] += 1, :folders)
      end

      # @raise [NoFolder]
      def entry = within(@counts[:entries] += 1, :entries)

      private

      def within(count, what)
        most = @limits.public_send(what)
        too_much("holds more than #{most} #{what}") if count > most
      end

      def too_much(words) = raise(NoFolder, "The folder #{words}; attach folders within it instead")
    end
  end
end
