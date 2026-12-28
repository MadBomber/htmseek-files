# frozen_string_literal: true

require_relative "files_case"

# Names that macOS writes with their accents apart (NFD) give the same keys as elsewhere
class FilesNamesTest < Minitest::Test
  include FolderCase

  APART    = "re\u0301sume\u0301"
  TOGETHER = "r\u00E9sum\u00E9"

  def test_keys_are_composed_whatever_the_names_on_disk_are
    write("#{APART}.md", "one")
    write("re\u0301s/#{APART}.md", "two")

    assert_equal [ "r\u00E9s/#{TOGETHER}.md", "#{TOGETHER}.md" ], folder.walk.files.map(&:key).sort
    assert folder.walk.complete
  end

  def test_files_under_such_names_are_read
    write("re\u0301s/#{APART}.md", "two")

    assert_equal "two", folder.open("r\u00E9s/#{TOGETHER}.md") { |io, _| io.read }
  end

  # macOS finds a file by either spelling, so the comparison itself is asked too
  def test_both_spellings_compare_alike
    refute_equal APART, TOGETHER
    assert_equal TOGETHER, Folder.composed(APART)
    assert Place.under?("/a/#{APART}/b", "/a/#{TOGETHER}")
  end

  def test_a_folder_named_so_is_read
    write("re\u0301s/a.md", "words")

    assert_equal "words", folder(File.join(dir, "re\u0301s")).open("a.md") { |io, _| io.read }
  end

  def test_the_name_on_disk_is_found_where_the_system_tells_them_apart
    write("#{APART}.md")

    assert_equal "#{APART}.md", Folder.disk_name(dir, "#{TOGETHER}.md", there: ->(_) { false })
    assert_equal "no.md", Folder.disk_name(dir, "no.md", there: ->(_) { false })
  end
end
