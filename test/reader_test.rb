# frozen_string_literal: true

require_relative "files_case"

class FilesReaderTest < Minitest::Test
  include FolderCase

  def listed(reading = reader) = reading.listing.then { |listing| listing.files.to_h { [ it.key, it ] } }

  def stamp(key = "a.md", **options) = listed(reader(**options)).fetch(key).stamp

  def reason(key, **options) = assert_raises(Nothing) { reader(**options).read(key) }.message

  def test_reads_the_folder_that_is_kept_beside_the_tests
    reading = reader(fixtures)
    notes = listed(reading).keys.to_h { [ it, reading.read(it) ] }

    assert_equal [ "Ferns in shade", Date.new(2026, 3, 4), [ "Ann Lee" ], %w[plants shade], true ],
                 notes["ferns.md"].then { [ it.title, it.date, it.authors, it.tags, it.markdown ] }
    assert_equal "Slugs", notes["garden/slugs.md"].title
    assert_equal [ "list", false, nil ], notes["garden/list.txt"].then { [ it.title, it.markdown, it.date ] }
    assert_equal [ "paper", "Mosses keep water.", false ], notes["paper.pdf"].then { [ it.title, it.body, it.markdown ] }
  end

  def test_the_listing_says_whether_it_is_complete_and_which_files_cannot_be_read
    skip "root reads everything" if as_root?
    File.chmod(0, write("locked.md"))
    write("open.md")
    listing = reader.listing

    assert listing.complete
    assert_equal({ "locked.md" => "it may not be read", "open.md" => nil }, listing.files.to_h { [ it.key, it.doubt ] })
  end

  def test_the_stamp_is_the_same_until_the_file_changes
    path = write("a.md")
    File.utime(Time.at(1_000), Time.at(1_000), path)
    first = stamp

    assert_equal first, stamp
    File.utime(Time.at(1_000), Time.at(1_001), path)
    refute_equal first, later = stamp
    write("a.md", "Other and longer words.\n")
    File.utime(Time.at(1_000), Time.at(1_001), path)

    refute_equal later, stamp
  end

  def test_the_stamp_says_what_it_was_read_with
    write("a.md")
    write("a.pdf")

    assert_equal stamp, stamp(pdftotext: Pdf.new(available: false))
    refute_equal stamp("a.pdf"), stamp("a.pdf", pdftotext: Pdf.new(available: false))
    refute_equal stamp, stamp(file_dates: true)
    assert_includes stamp.split(":"), "v#{Reader::VERSION}"
  end

  def test_a_file_that_is_too_large_is_stamped_so_that_a_higher_limit_reads_it
    write("a.md", "x" * 100)

    refute_equal stamp(largest: 10), stamp(largest: 1000)
    assert_equal stamp(largest: 200), stamp(largest: 1000)
    assert_match(/larger than/, reason("a.md", largest: 10))
  end

  def test_a_text_file_is_never_larger_than_the_text_that_is_kept
    write("a.md")

    assert_equal Reader::MOST_TEXT, reader.most("a.md")
    assert_equal 200 * 1024 * 1024, reader(largest: 200 * 1024 * 1024).most("a.pdf")
  end

  def test_what_grows_while_it_is_read_is_not_read_to_its_end
    endless = Class.new { def read(length) = "x" * length }.new

    assert_raises(Nothing) { reader(largest: 10).bytes(endless, "a.md") }
  end

  def test_the_program_is_given_no_more_than_may_be_read_however_the_file_grows
    path  = write("a.pdf", "x" * 1000)
    given = +""
    growing = Object.new
    growing.define_singleton_method(:available?) { true }
    growing.define_singleton_method(:text) do |io|
      File.write(path, "y" * 100_000, mode: "a")
      while (chunk = io.read(512)) do given << chunk end
      "words".b
    end

    assert_match(/larger than/, reason("a.pdf", pdftotext: growing, largest: 2000))
    assert_equal 2000, given.bytesize
  end

  def test_only_what_has_no_text_withdraws_what_was_kept_of_it
    write("empty.md", "")
    write("binary.md", "a\u0000\u0001")

    assert_instance_of Empty, assert_raises(Nothing) { reader.read("empty.md") }
    assert_instance_of Nothing, assert_raises(Nothing) { reader.read("binary.md") }
  end

  def test_a_file_that_is_no_text_is_nothing_to_keep
    write("a.md", "\x89PNG\x00\x00\x00\x01\x02".b)
    write("b.txt", "")
    write("c.md", "# Only a title\n")
    write("d.md", "---\ntitle: x\n---\n \n")

    assert_match(/not a text/, reason("a.md"))
    %w[b.txt c.md d.md].each { assert_equal "no text in it", reason(it) }
  end

  def test_a_pdf_without_the_program_or_without_text
    write("a.pdf")

    assert_equal "pdftotext is not installed", reason("a.pdf", pdftotext: Pdf.new(available: false))
    assert_equal "pdftotext is not installed", reason("a.pdf", pdftotext: Pdf.new(error: Pdftotext::Absent))
    assert_equal "no text in it", reason("a.pdf", pdftotext: Pdf.new("\f \n\f"))
  end

  def test_the_date_is_the_files_only_when_that_is_wanted
    File.utime(Time.local(2025, 5, 6, 12), Time.local(2025, 5, 6, 12), write("a.md"))
    write("b.md", "---\ndate: 2026-01-02\n---\nx")

    assert_nil reader.read("a.md").date
    assert_equal Date.new(2025, 5, 6), reader(file_dates: true).read("a.md").date
    assert_equal Date.new(2026, 1, 2), reader(file_dates: true).read("b.md").date
  end

  def test_a_file_that_has_vanished_is_missing
    assert_raises(Missing) { reader.read("gone.md") }
  end

  def test_other_endings_are_read_as_plain_text
    write("a.rst", "# x")
    reading = Reader.new(folder(endings: %w[rst]), pdftotext: Pdf.new)

    assert_equal [ "a", "# x" ], reading.read("a.rst").then { [ it.title, it.body ] }
  end

  def test_a_latin1_file_is_read
    write("a.md", "# Café\n\nNaïve.".encode("ISO-8859-1").b)

    assert_equal [ "Café", "Naïve." ], reader.read("a.md").then { [ it.title, it.body ] }
  end
end
