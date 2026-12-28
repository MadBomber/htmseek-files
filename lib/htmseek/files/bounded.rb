# frozen_string_literal: true

module Htmseek
  module Files
    # Gives no more than so many bytes of an open file, however it grows meanwhile
    class Bounded
      def initialize(io, limit)
        @io    = io
        @left  = limit
        @over  = false
      end

      # @return [Boolean] whether there was more than may be given
      def over? = @over

      # @return [String, nil] as IO#read(length) gives it
      def read(length)
        if @left.zero?
          @over ||= !@io.read(1).nil?
          return
        end

        chunk = @io.read([ length, @left ].min)
        @left -= chunk.bytesize if chunk
        chunk
      end
    end
  end
end
