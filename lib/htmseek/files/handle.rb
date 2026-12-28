# frozen_string_literal: true

module Htmseek
  module Files
    # Asks the system where an open file or folder is. A path may lead elsewhere a
    # moment after it was looked at; an open handle does not
    module Handle
      F_GETPATH = 50 # of fcntl on macOS
      ROOM      = 4096
      TRIES     = 3 # to be told the right name of a file that has several

      module_function

      # @param fileno [Integer] of an open file or folder
      # @return [String] its path, with no link in it. On macOS in the spelling that it was
      #   last asked for by, so compare it composed
      # @raise [SystemCallError]
      def path(fileno, platform: RUBY_PLATFORM)
        named = platform.include?("darwin") ? asked(fileno) : linked(fileno)
        named.dup.force_encoding(Encoding::UTF_8)
      end

      # @return [String] as Linux tells it
      # @raise [NoFolder] without /proc
      def linked(fileno)
        File.readlink("/proc/self/fd/#{fileno}")
      rescue Errno::ENOENT
        raise NoFolder, "This system cannot tell where an opened file is; /proc is needed"
      end

      # @return [String]
      def asked(fileno)
        room = "\0".b * ROOM
        IO.for_fd(fileno, autoclose: false).fcntl(F_GETPATH, room)
        room[/\A[^\0]*/n]
      end

      # The handle is asked where it is. A file with a second name elsewhere may be told by
      # that one, so it is asked again, and is never taken for gone
      #
      # @param stat [File::Stat] of the handle
      # @raise [Missing, Unreadable]
      def placed!(io, full, stat)
        expected = composed(full)
        TRIES.times do
          return if composed(path(io.fileno)) == expected
          raise Missing, "It is not in the folder" if stat.nlink == 1

          File.lstat(full)
        end
        raise Unreadable, "it has another name elsewhere, so where it is cannot be told"
      end

      # @return [String] as all names are compared and kept
      def composed(text) = text.valid_encoding? ? text.unicode_normalize(:nfc) : text

      # @return [String] of the folder, links followed
      # @raise [SystemCallError]
      def of_folder(path) = Dir.open(path) { self.path(it.fileno) }
    end
  end
end
