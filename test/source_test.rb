# frozen_string_literal: true

require_relative "source_case"

class FilesSourceTest < Minitest::Test
  include SourceCase

  def entry(key, source = source_of) = source.list.entries.find { it.key == key }

  def fetch(key, source = source_of) = source.fetch(Htmseek::Entry.new(key:))

  def about = Htmseek::Files::Source.about

  def test_says_what_it_is
    assert_empty about.problems
    assert_equal [ "files", :source, "replace", "forget", :markdown ], [ about.kind, about.key_scope, about.when_changed, about.when_deleted, about.format ]
    assert_equal Rational(1, 12), about.shortest
  end

  def test_lists_everything_with_stamps
    write("a.md")
    listing = source_of.list

    assert listing.complete
    assert_equal [ [ "a.md", nil ] ], listing.entries.map { [ it.key, it.doubt ] }
    assert_kind_of String, listing.entries.first.stamp
    assert_empty listing.entries.flat_map(&:problems)
  end

  def test_an_unreadable_file_is_in_doubt
    skip "root reads everything" if as_root?
    File.chmod(0, write("a.md"))

    assert_equal "it may not be read", entry("a.md").doubt
    assert_raises(Htmseek::Files::Unreadable) { fetch("a.md") }
  end

  def test_gives_a_note_as_a_document
    write("garden/ferns.md", "---\ndate: 2026-01-02\nauthor: Ann Lee\ntags: a/b, c\n---\n# Ferns\n\nShade.\n")
    document = fetch("garden/ferns.md")

    assert_equal [ "Ferns", "Shade.", Date.new(2026, 1, 2), nil ], [ document.title, document.text, document.date, document.address ]
    assert_equal({ "folder" => "garden" }, document.facets)
    assert_equal [ "Ann Lee" ], document.people.map(&:name)
    assert_equal %w[a/b c], document.terms.map(&:code)
    assert_equal [ "file_tags" ], document.terms.map(&:vocabulary).uniq
    assert_equal({ "path" => "garden/ferns.md" }, document.details)
  end

  def test_a_file_at_the_top_has_no_folder
    write("a.md")

    assert_equal({}, fetch("a.md").facets)
  end

  def test_what_has_nothing_to_keep_is_skipped_with_the_reason
    write("a.md", "")

    assert_equal "no text in it", assert_raises(Htmseek::Skip) { fetch("a.md") }.message
  end

  def test_a_file_that_is_gone_is_gone
    write("a.md")
    reading = source_of
    reading.list
    File.delete(File.join(dir, "a.md"))

    assert_raises(Htmseek::Gone) { fetch("a.md", reading) }
  end

  def test_a_folder_that_is_gone_is_unavailable_also_between_listing_and_fetching
    write("notes/a.md")
    reading = source_of(File.join(dir, "notes"))
    reading.list
    FileUtils.remove_entry(File.join(dir, "notes"))

    assert_raises(Htmseek::Unavailable) { fetch("a.md", reading) }
    assert_match(/folder/i, assert_raises(Htmseek::Unavailable) { source_of(File.join(dir, "notes")).list }.message)
  end

  def test_reads_the_endings_that_are_set
    write("a.md")
    write("b.org")

    assert_equal %w[b.org], source_of(endings: "org").list.entries.map(&:key)
  end

  def test_the_largest_file_is_a_setting
    write("a.pdf", "x" * (2 * 1024 * 1024))

    assert_match(/larger than 1 MB/, assert_raises(Htmseek::Skip) { fetch("a.pdf", source_of(largest_mb: 1)) }.message)
  end

  def test_the_date_of_the_file_is_a_setting
    write("a.md")

    assert_nil fetch("a.md").date
    assert_equal Date.today, fetch("a.md", source_of(file_dates: true)).date
  end

  def test_an_ending_that_is_no_text_stops_the_reading_and_says_so
    write("a.md")

    assert_match(/\.key/, assert_raises(Htmseek::Unavailable) { source_of(endings: "md, key").list }.message)
  end

  # STOPGAP(6.2A): until the core keeps the budget of a reading itself
  def test_one_reading_takes_only_so_much_and_leaves_the_rest
    3.times { write("#{it}.md", "words #{it} " * 10) }
    source = source_of
    source.instance_variable_set(:@budgets, { rest: Htmseek::Files::Budget.new(bytes: 100, seconds: 60) })
    keys = source.list.entries.map(&:key).sort

    assert_equal 2, keys.first(2).map { source.fetch(Htmseek::Entry.new(key: it)) }.size
    error = assert_raises(Htmseek::Files::Later) { source.fetch(Htmseek::Entry.new(key: keys.last)) }

    assert_match(/next reading/, error.message)
  end

  def test_a_budget_ends_with_its_time_too
    time = 0
    budget = Htmseek::Files::Budget.new(bytes: 100, seconds: 10, clock: -> { time })

    refute budget.spent?
    time = 10
    assert budget.spent?
  end

  def test_says_whether_the_old_text_is_to_stay_once_the_core_can_be_told
    newer = Class.new(StandardError) do
      attr_reader :keep
      def initialize(reason, keep: true) = super(reason).then { @keep = keep }
      def keep? = keep
    end

    assert_equal false, Htmseek::Files::Source.skip("no text in it", keep: false, kind: newer).keep
    assert_equal "too large", Htmseek::Files::Source.skip("too large", keep: true, kind: Htmseek::Skip).message
  end

  def test_refuses_what_is_no_folder_in_words
    assert_equal [], Htmseek::Files::Source.check(dir)
    refute_empty Htmseek::Files::Source.check("notes")
  end

  def test_the_installation_names_the_folders_that_may_be_read
    inside = File.join(dir, "allowed").tap { Dir.mkdir(it) }
    write("allowed/a.md")
    outside = File.join(dir, "other").tap { Dir.mkdir(it) }

    with_roots(inside) do
      assert_equal [], Htmseek::Files::Source.check(inside)
      refute_empty Htmseek::Files::Source.check(outside)
      assert_equal %w[a.md], source_of(inside).list.entries.map(&:key)
      assert_raises(Htmseek::Unavailable) { source_of(outside).list }
    end
  end

  def with_roots(roots)
    before = ENV.fetch("HTMSEEK_FILES_ROOTS", nil)
    ENV["HTMSEEK_FILES_ROOTS"] = roots
    yield
  ensure
    ENV["HTMSEEK_FILES_ROOTS"] = before
  end

  def test_two_spellings_of_a_folder_are_one_place
    assert_equal dir, Htmseek::Files::Source.place("#{dir}/")
  end
end
