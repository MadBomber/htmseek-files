# frozen_string_literal: true

require_relative "files_case"

# Nothing outside the folder is read, also when links are put in place while it is read
class FilesOutsideTest < Minitest::Test
  include FolderCase

  def setup
    write("in/sub/a.md", "own words")
    write("out/a.md", "OUTSIDE")
    write("out/other.md", "OUTSIDE")
    @sub  = File.join(dir, "in/sub")
    @away = File.join(dir, "away")
  end

  def inner = folder(File.join(dir, "in"))

  # The folder within becomes a link to the one outside, or is itself again
  def swap_in  = !File.symlink?(@sub) && File.rename(@sub, @away).then { File.symlink(File.join(dir, "out"), @sub) }
  def swap_out = File.symlink?(@sub) && File.delete(@sub).then { File.rename(@away, @sub) }

  # What is read of the key, or nil when it is refused
  def read(reading)
    reading.open("sub/a.md") { |io, _| io.read }
  rescue Htmseek::Files::Missing, Htmseek::Files::Unreadable
    nil
  end

  def test_a_parent_swapped_between_check_open_and_check
    test    = self
    reading = inner
    reading.define_singleton_method(:inside) { |key| super(key).tap { test.swap_in } }
    reading.define_singleton_method(:same) { |*given| test.swap_out.then { super(*given) } }

    assert_includes [ nil, "own words" ], read(reading)
  end

  def test_a_parent_swapped_back_and_forth_between_the_checks_after_opening
    reading  = inner
    opened   = false
    realpath = File.method(:realpath)
    lstat    = File.method(:lstat)
    reading.root
    test = self
    reading.define_singleton_method(:inside) { |key| super(key).tap { test.swap_in; opened = true } }
    File.stub(:realpath, ->(*given) { swap_out if opened; realpath.(*given) }) do
      File.stub(:lstat, ->(path) { swap_in if opened && path.end_with?("a.md"); lstat.(path) }) do
        refute_equal "OUTSIDE", read(reading)
      end
    end
  end

  def test_the_handle_that_was_opened_is_what_is_judged
    reading = inner
    test = self
    reading.define_singleton_method(:inside) { |key| super(key).tap { test.swap_in } }

    assert_nil read(reading)
  end

  def test_a_parent_swapped_while_it_is_listed_gives_no_name_from_outside
    lstat = File.method(:lstat)
    reading = inner
    reading.root
    File.stub(:lstat, ->(path) { lstat.(path).tap { swap_in if path == @sub } }) do
      walk = reading.walk

      refute_includes walk.files.map(&:key), "sub/other.md"
      refute walk.complete
    end
  end

  def test_a_file_with_a_second_name_elsewhere_is_read_or_in_doubt_never_gone
    write("in/own.md", "linked words")
    File.link(File.join(dir, "in/own.md"), File.join(dir, "out/second.md"))

    3.times do
      File.stat(File.join(dir, "out/second.md"))
      assert_equal "linked words", inner.open("own.md") { |io, _| io.read }
    end
  end

  def test_a_linux_without_proc_is_told_as_it_is
    File.stub(:readlink, ->(_) { raise Errno::ENOENT }) do
      assert_match(%r{/proc is needed}, assert_raises(NoFolder) { Handle.path(7, platform: "x86_64-linux") }.message)
    end
  end

  def test_the_path_of_a_handle_is_asked_for_on_linux_too
    File.stub(:readlink, ->(path) { "/named/by#{path}".b }) do
      assert_equal "/named/by/proc/self/fd/7", Handle.path(7, platform: "x86_64-linux")
    end
  end
end
