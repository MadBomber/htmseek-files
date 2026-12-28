# frozen_string_literal: true

module Htmseek
  module Files
    # The program pdftotext, of poppler. It is given the open file to read, never a
    # name, and is started with a list of arguments, without a shell. It is stopped
    # when it takes too long or writes too much
    class Pdftotext
      # The program is not there
      class Absent < StandardError; end

      COMMAND = %w[pdftotext -q -enc UTF-8 - -].freeze
      SECONDS = 60
      MOST    = 10 * 1024 * 1024 # bytes of text
      CHUNK   = 64 * 1024

      # @param command [Array<String>] the program and its arguments
      def initialize(command: COMMAND, seconds: SECONDS, most: MOST)
        @command = command
        @seconds = seconds
        @most    = most
      end

      # @param path [String] folders to look in, as in PATH
      # @return [Boolean] whether the program can be started
      def available?(path: ENV.fetch("PATH", ""))
        program = @command.first
        files = program.include?("/") ? [ program ] : path.split(File::PATH_SEPARATOR).map { File.join(it, program) }
        files.any? { File.file?(it) && File.executable?(it) }
      end

      # @param io [IO] the PDF
      # @return [String] the bytes of its text
      # @raise [Absent, Nothing, Unreadable]
      def text(io)
        deadline = now + @seconds
        IO.pipe do |out, into|
          pid = start(io, into)
          into.close
          collect(pid, out, deadline)
        end
      end

      private

      # What the program writes, once it has ended well. It is stopped if it has not ended
      #
      # @return [String]
      def collect(pid, out, deadline)
        written = drain(out, deadline)
        status = finish(pid, deadline)
        pid = nil
        raise Nothing, "pdftotext cannot read it; it may be damaged or locked" unless status.success?

        written
      ensure
        stop(pid) if pid
      end

      def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      # In a group of its own, so that whatever it starts is stopped with it
      def start(io, into)
        program, *arguments = @command
        Process.spawn([ program, program ], *arguments, in: io, out: into, err: File::NULL, pgroup: true)
      rescue Errno::ENOENT, Errno::EACCES
        raise Absent, "pdftotext is not installed"
      end

      # @return [String] what it wrote, to the end
      def drain(out, deadline)
        written = "".b
        loop do
          left = deadline - now
          too_long unless left.positive? && out.wait_readable(left)
          chunk = out.read_nonblock(CHUNK, exception: false)
          next if chunk == :wait_readable
          return written unless chunk

          written << chunk
          raise Nothing, "its text is larger than #{@most / (1024 * 1024)} MB" if written.bytesize > @most
        end
      end

      # @return [Process::Status]
      def finish(pid, deadline)
        loop do
          _, status = Process.wait2(pid, Process::WNOHANG)
          return status if status

          too_long if now > deadline
          sleep 0.01
        end
      end

      def too_long = raise(Unreadable, "pdftotext took longer than #{@seconds} seconds")

      def stop(pid)
        Process.kill(:KILL, -pid)
      rescue Errno::ESRCH, Errno::EPERM
        nil # it has ended by itself
      ensure
        Process.wait(pid)
      end
    end
  end
end
