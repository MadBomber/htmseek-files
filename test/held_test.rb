# frozen_string_literal: true

require_relative "source_case"

# What holds the listing incomplete is named, and what is replaced or clashes is not taken for deleted
class FilesHeldTest < Minitest::Test
  include SourceCase

  def shut(name = "shut")
    write("#{name}/a.md")
    File.chmod(0, File.join(dir, name))
  end

  def test_lost_and_found_is_passed_over_by_its_name
    write("a.md")
    shut("lost+found")
    walk = folder.walk

    assert_equal [ %w[a.md], true, [] ], [ walk.files.map(&:key), walk.complete, walk.held ]
  end

  def test_a_folder_that_may_not_be_read_is_named_with_the_reason
    skip "root reads everything" if as_root?
    shut
    walk = folder.walk

    refute walk.complete
    assert_equal %w[shut/], walk.held.map(&:key)
    assert_match(/may not be read .*nothing of this source is taken for deleted/, walk.held.first.reason)
  end

  def test_an_empty_folder_on_another_disk_is_named_too
    Dir.mkdir(File.join(dir, "mounted"))
    elsewhere = folder
    elsewhere.define_singleton_method(:root_device) { -1 }

    assert_match(/empty folder on another disk.*nothing of this source/, elsewhere.walk.held.first.reason)
  end

  def test_the_source_lists_what_is_held_first_and_in_doubt_and_says_it_when_asked
    skip "root reads everything" if as_root?
    write("a.md")
    shut
    source = source_of
    listing = source.list
    held = listing.entries.first

    assert_equal [ "shut/", false ], [ held.key, listing.complete ]
    assert_empty listing.entries.flat_map(&:problems)
    assert_equal held.doubt, assert_raises(Htmseek::Files::Unreadable) { source.fetch(held) }.message
  end

  # A new file is renamed over the one that was opened, as editors, rsync and git save
  def test_a_file_that_is_replaced_while_it_is_read_is_not_gone
    path = write("a.md", "old")
    other = write("a.tmp", "new")
    reading = folder
    reading.define_singleton_method(:same) { |*given| File.rename(other, path).then { super(*given) } }

    assert_raises(Unreadable) { reading.open("a.md") { flunk } }
  end

  def test_a_file_that_is_removed_while_it_is_read_is_gone
    path = write("a.md")
    reading = folder
    reading.define_singleton_method(:same) { |*given| File.delete(path).then { super(*given) } }

    assert_raises(Missing) { reading.open("a.md") { flunk } }
  end

  def test_names_that_compose_alike_are_told_apart_from_others
    assert_equal [ "r\u00E9" ], Folder.clashes([ "r\u00E9", "re\u0301", "plain" ])
    assert_equal [], Folder.clashes(%w[a b])
  end

  # macOS keeps one of two such names, so the folder is told that it has both
  def test_two_names_that_compose_alike_are_in_doubt_and_not_chosen_between
    write("r\u00E9.md")
    Dir.mkdir(File.join(dir, "d\u00E9"))
    reading = folder
    reading.define_singleton_method(:children) { |opened| super(opened).map { Folder.name_of(it) }.flat_map { it.ascii_only? ? it : [ it, it.unicode_normalize(:nfd) ] } }
    walk = reading.walk

    assert_equal [ "r\u00E9.md" ], walk.files.map(&:key)
    assert_match(/accents/, walk.files.first.doubt)
    assert_equal [ "d\u00E9/" ], walk.held.map(&:key)
    refute walk.complete
  end

  def test_the_path_that_is_shown_has_no_unseen_characters
    write("a\u202Eb.md", "words")

    assert_equal "ab.md", source_of.fetch(Htmseek::Entry.new(key: "a\u202Eb.md")).details["path"]
  end

  def test_the_newest_files_are_listed_first_whatever_they_are
    File.utime(Time.at(1000), Time.at(1000), write("old.md"))
    File.utime(Time.at(3000), Time.at(3000), write("new.pdf", "x"))
    File.utime(Time.at(2000), Time.at(2000), write("empty.md", ""))

    assert_equal %w[new.pdf empty.md old.md], source_of.list.entries.map(&:key)
  end

  def test_the_plugin_keeps_no_budget_of_its_own
    refute Htmseek::Files.const_defined?(:Budget)
    refute Htmseek::Files.const_defined?(:Later)
  end
end
