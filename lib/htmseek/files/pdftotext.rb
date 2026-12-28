# frozen_string_literal: true

module Htmseek
  module Files
    # The program pdftotext, of poppler. It reads files that nobody has checked, so it
    # is given little: the bytes of one file through a pipe, never a name, a list of
    # arguments without a shell, nothing of this process's environment but PATH. It
    # is stopped when it takes too long or writes too much
    class Pdftotext
      # The program is not there
      class Absent < StandardError; end

      COMMAND = %w[pdftotext -q -enc UTF-8 - -].freeze
      SECONDS = 60
      MOST    = 10 * 1024 * 1024 # bytes of text
      CHUNK   = 64 * 1024
      MEMORY  = 1024 * 1024 * 1024 # bytes of address space, where the system limits it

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
        IO.pipe(binmode: true) do |source, feed|
          run(source, deadline) { pour(io, feed) }
        end
      end

      private

      # Starts the program on what the block writes, while what it writes is read
      #
      # @param source [IO] what the program reads
      # @return [String]
      def run(source, deadline, &pouring)
        IO.pipe do |out, into|
          pid = start(source, into)
          [ source, into ].each(&:close)
          feeder = Thread.new(&pouring)
          begin
            collect(pid, out, deadline)
          ensure
            # A file on a disk that does not answer must not hold the reading
            feeder.join([ deadline - now, 0 ].max) || feeder.kill.join
          end
        end
      end

      # Writes the file into the program, until it ends or the program stops reading
      def pour(io, feed)
        while (chunk = io.read(CHUNK))
          feed.write(chunk)
        end
      rescue Errno::EPIPE
        nil # it has read what it wanted, or was stopped
      ensure
        feed.close
      end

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
      def start(input, into)
        program, *arguments = @command
        Process.spawn(environment, [ program, program ], *arguments, in: input, out: into, err: File::NULL, **confines)
      rescue Errno::ENOENT, Errno::EACCES
        raise Absent, "pdftotext is not installed"
      end

      def environment = { "PATH" => ENV.fetch("PATH", ""), "LC_ALL" => "C" }

      # @return [Hash] options of Process.spawn
      def confines(platform: RUBY_PLATFORM)
        limits = { pgroup: true, chdir: "/", unsetenv_others: true, rlimit_cpu: @seconds.ceil }
        platform.include?("linux") ? limits.merge(rlimit_as: MEMORY) : limits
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
