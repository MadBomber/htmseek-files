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
      # Where a file system keeps what it rescued: only root may look, and nothing in it is anybody's note
      PASSED_OVER = "lost+found"

      # A folder of the walk: its path, its key with "/" at the end, how deep it lies, and
      # what the walk has found so far
      Level = Data.define(:path, :below, :depth, :gathered) do
        def path_of(name) = File.join(path, name)

        def key_of(name) = below + Folder.composed(name)

        # @return [Level] the folder of that name within this one
        def inner(name) = with(path: path_of(name), below: "#{key_of(name)}/", depth: depth + 1)

        def hold(words) = gathered.hold(below, words)

        # @return [Boolean] whether it is gone into
        def admitted?(trouble)
          return hold(trouble) && false if trouble

          gathered.folder(depth)
          true
        end
      end

      # key      - the path below the folder, with "/"
      # readable - whether this process may read it
      # trouble  - what else keeps it from being read, in words, or nil
      class Found < Data.define(:key, :size, :mtime, :readable, :trouble)
        def initialize(trouble: nil, **) = super

        # @return [String, nil] why it cannot be read
        def doubt = trouble || ("it may not be read" unless readable)
      end

      # complete - false when something could not be looked at, so that files may be missing
      # held     - Array of Gathered::Held: what, and why
      Walk = Data.define(:files, :complete, :held)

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

      # @return [Array<String>] the composed names that more than one of the names gives
      def self.clashes(names) = names.map { composed(it) }.tally.filter_map { |name, times| name if times > 1 }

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
        list(Level.new(path: root, below: "", depth: 0, gathered:))
        raise NoFolder, "The folder is gone" unless there?

        held = gathered.held
        Walk.new(files: gathered.files.sort_by { [ -it.mtime.to_r, it.key ] }, complete: held.empty?, held:)
      end

      # @param key [String]
      # @yield [io, found] the file, open for reading
      # @return [Object] what the block returns
      # @raise [Missing, Unreadable, NoFolder]
      def open(key)
        full = inside(key)
        File.open(full, FLAGS, binmode: true) { |io| yield io, same(io, full, key) }
      rescue Missing, Errno::ENOENT, Errno::ENOTDIR, Errno::ELOOP
        absent(full)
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

      # A file that could not be opened as it was listed is gone only when nothing is at its
      # path. Editors, rsync and git save by renaming a new file over the old one
      #
      # @param full [String, nil] nil: the key is none that is read here
      def absent(full)
        raise NoFolder, "The folder is gone" unless there?
        raise Unreadable, "it was changed while it was read" if full && there_still?(full)

        raise Missing, "The file is not there"
      end

      # @return [Boolean] whether a file is at the path, with no link on the way to it
      def there_still?(full)
        File.lstat(full).file? && Folder.composed(File.realpath(full)) == Folder.composed(full)
      rescue SystemCallError
        false
      end

      def root_device = @root_device ||= File.stat(root).dev

      # @return [Boolean] whether the name is one of a file or folder that is read
      def seen?(name) = !name.empty? && !name.start_with?(".") && !name.include?("\0") && name != PASSED_OVER

      def wanted?(name) = @endings.include?(File.extname(name).delete_prefix(".").downcase)

      # Adds the files of one folder, and of those within it. The names are read from the
      # open folder, after it was asked where it is
      def list(level)
        Dir.open(level.path, encoding: Encoding::BINARY) { look_through(it, level) }
      rescue Errno::ENOENT, Errno::ENOTDIR
        nil # it went while it was looked at
      rescue SystemCallError => e
        why = Folder.reason(e)
        raise NoFolder, "The folder cannot be read (#{why})" if level.below.empty?

        level.hold("this folder may not be read (#{why})")
      end

      def look_through(dir, level)
        return level.hold("this folder changed while it was listed") unless Folder.composed(Handle.path(dir.fileno)) == Folder.composed(level.path)

        names = names_in(dir)
        return level.hold("this is an empty folder on another disk") if names.empty? && mount?(dir)

        look_at(level, names)
      end

      # @return [Enumerator] all names in an open folder, as the system gives them
      def children(dir) = dir.each_child

      # @return [Array<String>] those that are read
      def names_in(dir) = children(dir).filter_map { Folder.name_of(it) }.select { seen?(it) }

      # Looks at each name. Of names that differ only in how their accents are written, none
      # is chosen silently
      def look_at(level, names)
        clashes = Folder.clashes(names)
        names.each do |name|
          level.gathered.entry
          trouble = "another name here differs only in how its accents are written; rename one" if clashes.include?(Folder.composed(name))
          look(level, name, trouble)
        end
      end

      # An empty folder on another disk than the one that was attached may be a disk that has
      # not come up: what was in it is not to be taken for deleted
      def mount?(dir) = IO.for_fd(dir.fileno, autoclose: false).stat.dev != root_device

      def look(level, name, trouble)
        full = level.path_of(name)
        stat = File.lstat(full)
        if stat.directory?
          inner = level.inner(name)
          list(inner) if inner.admitted?(trouble)
        elsif stat.file? && wanted?(name)
          level.gathered.file(found(level.key_of(name), stat, File.readable?(full)).with(trouble:))
        end
      rescue Errno::ENOENT, Errno::ENOTDIR
        nil
      rescue SystemCallError => e
        level.hold("a name in this folder may not be looked at (#{Folder.reason(e)})")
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
