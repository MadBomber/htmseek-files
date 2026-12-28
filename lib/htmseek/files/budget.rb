# frozen_string_literal: true

module Htmseek
  module Files
    # STOPGAP(6.2A): what one reading may take, until the core keeps the budget of a
    # reading itself (reading_minutes and reading_megabytes of a source). Then this goes
    class Budget
      BYTES   = 25 * 1024 * 1024 # of text, held by the core until all is fetched
      SECONDS = 600
      # What may be taken at most
      Most    = Data.define(:bytes, :seconds)

      def initialize(bytes: BYTES, seconds: SECONDS, clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
        @most    = Most.new(bytes:, seconds:)
        @clock   = clock
        @used    = 0
        @started = nil
      end

      # The time runs from the first time that this is asked
      def spent?
        now = @clock.call
        @started ||= now
        @used >= @most.bytes || now - @started >= @most.seconds
      end

      def spend(bytes)
        @used += bytes
      end
    end
  end
end
