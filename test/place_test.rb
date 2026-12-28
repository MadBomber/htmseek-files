# frozen_string_literal: true

require_relative "files_case"

class FilesPlaceTest < Minitest::Test
  include FolderCase

  def test_a_folder_that_can_be_read_has_no_problem
    assert_equal [], Place.problems(dir)
    assert_equal [], Place.problems("  #{dir}/ ")
  end

  def test_says_what_is_wrong_in_sentences
    skip "root reads everything" if as_root?
    locked = File.join(dir, "locked").tap { Dir.mkdir(it, 0) }
    [ "", "notes/here", "~/notes", File.join(dir, "no"), write("a.md"), locked, "/tmp/a\0b" ].each do |where|
      problems = Place.problems(where)

      assert_equal 1, problems.size, where.inspect
      assert_match(/\w \w/, problems.first)
    end
  end

  def test_only_folders_below_an_allowed_root_are_taken_when_roots_are_named
    inside = File.join(dir, "notes").tap { Dir.mkdir(it) }
    other  = File.join(dir, "notes-other").tap { Dir.mkdir(it) }
    File.symlink(other, File.join(inside, "link"))
    roots = [ inside, "/no/such/root" ].join(File::PATH_SEPARATOR)

    assert_equal [], Place.problems(inside, roots:)
    [ other, dir, File.join(inside, "link"), "#{inside}/../notes-other" ].each do |where|
      refute_empty Place.problems(where, roots:), where
    end
  end

  def test_without_roots_any_folder_is_allowed
    assert Place.allowed?(dir, "")
    assert Place.allowed?(dir, nil)
    assert Place.allowed?(dir, "/")
  end

  def test_two_spellings_of_one_folder_are_one_place
    File.symlink(dir, link = "#{dir}-link")

    assert_equal dir, Place.tidy("#{link}/")
    assert_equal "/no/such", Place.tidy("/no/./such/")
    assert_equal "notes", Place.tidy(" notes ")
  ensure
    File.delete(link)
  end
end
