# frozen_string_literal: true

require_relative "files_case"

class FilesFolderTest < Minitest::Test
  include FolderCase

  def keys(walk = folder.walk) = walk.files.map(&:key).sort

  def test_lists_the_files_below_it_that_have_a_wanted_ending
    walk = folder(fixtures).walk

    assert_equal %w[ferns.md garden/list.txt garden/slugs.md paper.pdf scan.pdf], keys(walk)
    assert walk.complete
    assert walk.files.all?(&:readable)
  end

  def test_lists_the_newest_first
    older = write("older.md")
    write("newer.md")
    File.utime(Time.at(1_000), Time.at(1_000), older)

    assert_equal %w[newer.md older.md], folder.walk.files.map(&:key)
  end

  def test_an_ending_is_matched_whatever_its_case
    write("LOUD.MD")
    write("quiet.rst")

    assert_equal %w[LOUD.MD], keys
    assert_equal %w[quiet.rst], keys(folder(endings: %w[rst]).walk)
  end

  def test_endings_are_read_from_what_somebody_typed
    assert_equal %w[md txt pdf], Folder.endings(" .MD, txt;pdf  md ")
    assert_equal [], Folder.endings("")
  end

  def test_leaves_out_hidden_files_and_folders
    write(".secret.md")
    write(".git/notes.md")
    write("seen.md")

    assert_equal %w[seen.md], keys
  end

  def test_follows_no_link_out_of_the_folder
    outside = Dir.mktmpdir("outside")
    write("private.md", "secret", root: outside)
    File.symlink(File.join(outside, "private.md"), File.join(dir, "file.md"))
    File.symlink(outside, File.join(dir, "folder"))
    write("own.md")

    assert_equal %w[own.md], keys
    assert_raises(Missing) { folder.open("file.md") { flunk } }
    assert_raises(Missing) { folder.open("folder/private.md") { flunk } }
  ensure
    FileUtils.remove_entry(outside)
  end

  def test_opens_nothing_outside_the_folder
    write("inner/a.md")
    write("secret.md")
    inner = folder(File.join(dir, "inner"))

    [ "../secret.md", File.join(dir, "secret.md"), "", ".", "a.md/..", "x//a.md", "a\0.md" ].each do |key|
      assert_raises(Missing, key.inspect) { inner.open(key) { flunk } }
    end
  end

  def test_opens_only_what_it_would_list
    write(".secret.md")
    write("picture.png")

    assert_raises(Missing) { folder.open(".secret.md") { flunk } }
    assert_raises(Missing) { folder.open("picture.png") { flunk } }
  end

  def test_opens_a_file_and_says_what_it_found
    write("a/b.md", "words")

    assert_equal [ "words", "a/b.md", 5 ], folder.open("a/b.md") { |io, found| [ io.read, found.key, found.size ] }
  end

  def test_a_file_that_has_vanished_is_missing
    assert_raises(Missing) { folder.open("gone.md") { flunk } }
  end

  def test_a_file_that_vanishes_while_listing_is_left_out
    write("a.md")
    going = folder
    File.stub(:lstat, ->(_) { raise Errno::ENOENT }) { assert_equal [ [], true ], going.walk.then { [ it.files, it.complete ] } }
  end

  def test_a_pipe_is_no_file
    File.mkfifo(File.join(dir, "pipe.md"))

    assert_equal [], keys
    assert_raises(Missing) { folder.open("pipe.md") { flunk } }
  end

  def test_a_name_that_is_no_text_is_left_out
    assert_nil Folder.name_of("Café.md".encode("ISO-8859-1").b)
    assert_equal "café.md", Folder.name_of("café.md".b)
  end

  def test_a_file_that_may_not_be_read_is_listed_as_such
    skip "root reads everything" if as_root?
    File.chmod(0, write("locked.md"))

    assert_equal [ false ], folder.walk.files.map(&:readable)
    assert_raises(Unreadable) { folder.open("locked.md") { flunk } }
  end

  def test_a_folder_within_that_may_not_be_read_makes_the_listing_incomplete
    skip "root reads everything" if as_root?
    write("open.md")
    write("shut/a.md")
    File.chmod(0, File.join(dir, "shut"))
    walk = folder.walk

    assert_equal [ %w[open.md], false ], [ keys(walk), walk.complete ]
  end

  def test_a_folder_that_is_not_there_is_no_folder
    [ File.join(dir, "no"), write("file.md") ].each { |path| assert_raises(NoFolder) { folder(path).walk } }
  end

  def test_a_folder_that_may_not_be_read_is_no_folder
    skip "root reads everything" if as_root?
    File.chmod(0, dir)

    assert_raises(NoFolder) { folder.walk }
  end

  def test_a_folder_that_goes_while_it_is_listed_is_no_folder
    write("a.md")
    going = folder
    going.define_singleton_method(:there?) { false }

    assert_raises(NoFolder) { going.walk }
  end

  def test_the_folder_itself_may_be_a_link
    write("real/a.md")
    File.symlink(File.join(dir, "real"), File.join(dir, "link"))

    assert_equal %w[a.md], keys(folder(File.join(dir, "link")).walk)
  end
end
