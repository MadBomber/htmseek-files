# frozen_string_literal: true

module Htmseek
  module Files
    # A folder and what is below it. It is the only thing that opens files, and it
    # opens none outside itself: hidden files and links are left alone. A key is a
    # path below the folder, composed (NFC), so that it is the same on every system
    class Folder
      # The endings that are read: all of them of text, or PDF. No setting adds one,
      # so that nobody can have a file of keys or passwords read
      KINDS = %w[md markdown txt text pdf rst org adoc asciidoc tex].freeze
      FLAGS = File::RDONLY | File::NOFOLLOW | File::NONBLOCK
      Limits = Gathered::Limits

      # key      - the path below the folder, with "/"
      # readable - whether this process may read it
      class Found < Data.define(:key, :size, :mtime, :readable)
        # @return [String, nil] why it cannot be read
        def doubt = ("it may not be read" unless readable)
      end

      # complete - false when something could not be looked at, so that files may be missing
      Walk = Data.define(:files, :complete)

      # @param typed [String] such as "md, .txt pdf"
      # @return [Array<String>] without dots, in lower case
      def self.endings(typed) = typed.to_s.downcase.split(/[\s,;]+/).map { it.delete_prefix(".") }.reject(&:empty?).uniq

      # @return [Array<String>] those of the endings that are never read
      def self.refused_endings(endings) = endings - KINDS

      # @param name [String] of a file, as the system gives it
      # @return [String, nil] nil when it is no UTF-8 text, and so cannot be a key
      def self.name_of(name)
        text = name.dup.force_encoding(Encoding::UTF_8)
        text if text.valid_encoding?
      end

      # @return [String] as all names are compared and kept
      def self.composed(text) = Handle.composed(text)

      # @return [String] the name of what went wrong, such as "EACCES"
      def self.reason(error) = error.class.name.split("::").last

      # @return [String] what the file system calls a name, which may be written apart there
      def self.disk_name(folder, name, there: ->(path) { File.symlink?(path) || File.exist?(path) })
        return name if there.call(File.join(folder, name))

        Dir.children(folder, encoding: Encoding::BINARY).filter_map { name_of(it) }.find { composed(it) == name } || name
      rescue SystemCallError
        name
      end

      # @return [String] as it was given
      attr_reader :path

      # @param path [String]
      # @param endings [Array<String>] of the files that are read; others than KINDS are left out
      # @param roots [String, nil] the folders that may be read, see Place
      def initialize(path, endings:, roots: Place.roots, limits: Limits.new)
        @path = path
        @endings = endings & KINDS
        @roots = roots
        @limits = limits
      end

      # @return [Walk] the newest first
      # @raise [NoFolder]
      def walk
        gathered = Gathered.new(@limits)
        complete = list(root, "", 0, gathered)
        raise NoFolder, "The folder is gone" unless there?

        Walk.new(files: gathered.files.sort_by { [ -it.mtime.to_r, it.key ] }, complete:)
      end

      # @param key [String]
      # @yield [io, found] the file, open for reading
      # @return [Object] what the block returns
      # @raise [Missing, Unreadable, NoFolder]
      def open(key)
        full = inside(key)
        File.open(full, FLAGS, binmode: true) { |io| yield io, same(io, full, key) }
      rescue Errno::ENOENT, Errno::ENOTDIR, Errno::ELOOP
        raise NoFolder, "The folder is gone" unless there?

        raise Missing, "The file is not there"
      rescue SystemCallError => e
        raise Unreadable, "The file cannot be read (#{Folder.reason(e)})"
      end

      # @return [String] the real path of the folder, which the installation allows
      # @raise [NoFolder]
      def root
        @root ||= allowed(Handle.of_folder(path))
      rescue Errno::ENOENT
        raise NoFolder, "There is no folder at this path"
      rescue Errno::ENOTDIR
        raise NoFolder, "This path is not a folder"
      rescue SystemCallError => e
        raise NoFolder, "The folder may not be read (#{Folder.reason(e)})"
      end

      private

      # A link may lead elsewhere than when the folder was named, so it is judged at every reading
      def allowed(real)
        refusal = Place.refusal(real, roots: @roots, finding: Place.method(:real))
        raise NoFolder, refusal if refusal

        real
      end

      def there? = File.directory?(root)

      def root_device = @root_device ||= File.stat(root).dev

      # @return [Boolean] whether the name is one of a file or folder that is read
      def seen?(name) = !name.empty? && !name.start_with?(".") && !name.include?("\0")

      def wanted?(name) = @endings.include?(File.extname(name).delete_prefix(".").downcase)

      # Adds the files of one folder, and of those within it. The names are read from the
      # open folder, after it was asked where it is
      #
      # @return [Boolean] whether all could be looked at
      def list(folder, below, depth, gathered)
        Dir.open(folder, encoding: Encoding::BINARY) do |dir|
          next false unless Folder.composed(Handle.path(dir.fileno)) == Folder.composed(folder)

          names = names_in(dir, gathered)
          next false if names.empty? && mount?(dir)

          names.map { look(folder, it, below, depth, gathered) }.all?
        end
      rescue Errno::ENOENT, Errno::ENOTDIR
        true # it went while it was looked at
      rescue SystemCallError => e
        raise NoFolder, "The folder cannot be read (#{Folder.reason(e)})" if below.empty?

        false
      end

      # @return [Array<String>] those that are read, composed spellings first
      def names_in(dir, gathered)
        names = dir.each_child.filter_map do |raw|
          gathered.entry
          name = Folder.name_of(raw)
          name if name && seen?(name)
        end
        names.sort_by { Folder.composed(it) == it ? 0 : 1 }
      end

      # An empty folder on another disk than the one that was attached may be a disk that has
      # not come up: what was in it is not to be taken for deleted
      def mount?(dir) = IO.for_fd(dir.fileno, autoclose: false).stat.dev != root_device

      # @return [Boolean] whether it could be looked at
      def look(folder, name, below, depth, gathered)
        full = File.join(folder, name)
        key = below + Folder.composed(name)
        stat = File.lstat(full)
        if stat.directory?
          deeper = depth + 1
          gathered.folder(deeper)
          return list(full, "#{key}/", deeper, gathered)
        end

        gathered.file(found(key, stat, File.readable?(full))) if stat.file? && wanted?(key)
        true
      rescue Errno::ENOENT, Errno::ENOTDIR
        true
      rescue SystemCallError
        false
      end

      def found(key, stat, readable) = Found.new(key:, size: stat.size, mtime: stat.mtime, readable:)

      # @return [String] the path of the file of a key that could have been listed
      # @raise [Missing]
      def inside(key)
        parts = key.split("/", -1)
        raise Missing, "There is no such file here" unless parts.all? { seen?(it) } && wanted?(key)

        parts.reduce(root) { |folder, name| File.join(folder, Folder.disk_name(folder, name)) }
      end

      # What was opened must be the file at that place in the folder: not a pipe, and not
      # what a link that was put there in between leads to
      #
      # @return [Found]
      def same(io, full, key)
        stat = io.stat
        raise Missing, "It is not a file" unless stat.file?

        Handle.placed!(io, full, stat)
        seen = File.lstat(full)
        raise Missing, "The file has changed its place" unless [ seen.dev, seen.ino ] == [ stat.dev, stat.ino ]

        found(Folder.composed(key), stat, true)
      end
    end
  end
end
