# frozen_string_literal: true

module Htmseek
  module Files
    # A folder and what is below it. It is the only thing that opens files, and it
    # opens none outside itself: hidden files and links are left alone
    class Folder
      # key      - the path below the folder, with "/"
      # readable - whether this process may read it
      class Found < Data.define(:key, :size, :mtime, :readable)
        # @return [String, nil] why it cannot be read
        def doubt = ("it may not be read" unless readable)
      end

      # complete - false when a folder within could not be read, so that files may be missing
      Walk = Data.define(:files, :complete)

      # @param typed [String] such as "md, .txt pdf"
      # @return [Array<String>] without dots, in lower case
      def self.endings(typed) = typed.to_s.downcase.split(/[\s,;]+/).map { it.delete_prefix(".") }.reject(&:empty?).uniq

      # @param name [String] of a file, as the system gives it
      # @return [String, nil] nil when it is no UTF-8 text, and so cannot be a key
      def self.name_of(name)
        text = name.dup.force_encoding(Encoding::UTF_8)
        text if text.valid_encoding?
      end

      # @return [String] the name of what went wrong, such as "EACCES"
      def self.reason(error) = error.class.name.split("::").last

      # @return [String] as it was given
      attr_reader :path

      # @param path [String]
      # @param endings [Array<String>] of the files that are read
      # @param roots [String, nil] the folders that may be read, see Place
      def initialize(path, endings:, roots: Place.roots)
        @path = path
        @endings = endings
        @roots = roots
      end

      # @return [Walk] the newest first
      # @raise [NoFolder]
      def walk
        files = []
        complete = list(root, "", files)
        raise NoFolder, "The folder is gone" unless there?

        Walk.new(files: files.sort_by { [ -it.mtime.to_r, it.key ] }, complete:)
      end

      # @param key [String]
      # @yield [io, found] the file, open for reading
      # @return [Object] what the block returns
      # @raise [Missing, Unreadable, NoFolder]
      def open(key)
        full = inside(key)
        File.open(full, File::RDONLY | File::NOFOLLOW | File::NONBLOCK, binmode: true) do |io|
          yield io, same(io, full, key)
        end
      rescue Errno::ENOENT, Errno::ENOTDIR, Errno::ELOOP
        raise NoFolder, "The folder is gone" unless there?

        raise Missing, "The file is not there"
      rescue SystemCallError => e
        raise Unreadable, "The file cannot be read (#{Folder.reason(e)})"
      end

      # @return [String] the real path of the folder
      # @raise [NoFolder]
      def root
        @root ||= allowed(File.realpath(path))
      rescue SystemCallError => e
        raise NoFolder, "The folder is not there (#{Folder.reason(e)})"
      end

      private

      # A link may lead elsewhere than when the folder was named, so it is looked at again
      def allowed(real)
        raise NoFolder, "It is not a folder" unless File.directory?(real)
        raise NoFolder, "The installation does not allow this folder to be read" unless Place.allowed?(real, @roots)

        real
      end

      def there? = File.directory?(root)

      # @return [Boolean] whether the name is one of a file or folder that is read
      def seen?(name) = !name.empty? && !name.start_with?(".") && !name.include?("\0")

      def wanted?(name) = @endings.include?(File.extname(name).delete_prefix(".").downcase)

      # Adds the files of one folder, and of those within it
      #
      # @return [Boolean] whether all could be looked at
      def list(folder, below, files)
        Dir.children(folder, encoding: Encoding::BINARY).map do |raw|
          name = Folder.name_of(raw)
          !name || !seen?(name) || look(File.join(folder, name), "#{below}#{name}", files)
        end.all?
      rescue Errno::ENOENT, Errno::ENOTDIR
        true # it went while it was looked at
      rescue SystemCallError => e
        raise NoFolder, "The folder cannot be read (#{Folder.reason(e)})" if below.empty?

        false
      end

      # @return [Boolean] whether it could be looked at
      def look(full, key, files)
        stat = File.lstat(full)
        return list(full, "#{key}/", files) if stat.directory?

        files << found(key, stat, File.readable?(full)) if stat.file? && wanted?(key)
        true
      rescue Errno::ENOENT, Errno::ENOTDIR
        true
      rescue SystemCallError
        false
      end

      def found(key, stat, readable) = Found.new(key:, size: stat.size, mtime: stat.mtime, readable:)

      # @return [String] the path of the file of a key that could have been listed, with no link in it
      # @raise [Missing]
      def inside(key)
        parts = key.split("/", -1)
        full = File.join(root, key) if parts.all? { seen?(it) } && wanted?(key)
        raise Missing, "There is no such file here" unless full && File.realpath(full) == full

        full
      end

      # What was opened must be what is in the folder: not a pipe, and not what a link that
      # was put there in between leads to
      #
      # @return [Found]
      def same(io, full, key)
        stat = io.stat
        raise Missing, "It is not a file" unless stat.file? && File.realpath(full) == full && File.lstat(full).ino == stat.ino

        found(key, stat, true)
      end
    end
  end
end
