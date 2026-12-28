# frozen_string_literal: true

require_relative "files_case"

# What a listing and a reading may take, and what is never read
class FilesBoundsTest < Minitest::Test
  include FolderCase

  def limited(**limits) = Folder.new(dir, endings: ENDINGS, limits: Folder::Limits.new(**limits))

  def test_a_tree_that_is_too_large_is_refused_with_a_plain_message
    3.times { write("#{it}/a.md") }

    assert_match(/more than 2 files/, assert_raises(NoFolder) { limited(files: 2).walk }.message)
    assert_match(/more than 2 folders/, assert_raises(NoFolder) { limited(folders: 2).walk }.message)
    assert_match(/more than 2 entries/, assert_raises(NoFolder) { limited(entries: 2).walk }.message)
    assert_equal 3, limited(files: 3, folders: 3, entries: 6).walk.files.size
  end

  def test_a_tree_that_is_too_deep_is_refused
    write("a/b/c/d.md")

    assert_match(/deeper than 2/, assert_raises(NoFolder) { limited(depth: 2).walk }.message)
    assert_equal 1, limited(depth: 3).walk.files.size
  end

  def test_an_empty_folder_on_another_disk_makes_the_listing_incomplete
    Dir.mkdir(File.join(dir, "mounted"))
    write("a.md")
    elsewhere = folder
    elsewhere.define_singleton_method(:root_device) { -1 }

    refute elsewhere.walk.complete
    assert folder.walk.complete, "an empty folder on the same disk is only that"
    write("mounted/b.md")

    assert elsewhere.walk.complete, "a disk that is there and has files is listed"
  end

  def test_only_endings_of_text_are_ever_read
    write("a.md")
    write("master.key")
    write("b.env")
    reading = folder(endings: %w[md key env])

    assert_equal %w[a.md], reading.walk.files.map(&:key)
    assert_raises(Missing) { reading.open("master.key") { flunk } }
    assert_equal %w[key env], Folder.refused_endings(%w[md key rst env])
  end
end
