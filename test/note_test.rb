# frozen_string_literal: true

require "json"
require_relative "files_case"

class FilesNoteTest < Minitest::Test
  include FolderCase

  def note(text, name: "my note.md", markdown: true) = Note.from(text, name:, markdown:)

  def test_the_head_gives_title_date_authors_and_tags
    read = note("---\ntitle: Ferns\ndate: 2026-01-02 10:00:00\nauthors: [Ann Lee, Bo Ek]\ntags: 'a, #b/c d'\n---\nBody.")

    assert_equal "Ferns", read.title
    assert_equal Date.new(2026, 1, 2), read.date
    assert_equal [ "Ann Lee", "Bo Ek" ], read.authors
    assert_equal %w[a b/c d], read.tags
    assert_equal "Body.", read.body
    assert_equal "Ferns", read.meta["title"]
  end

  def test_the_title_is_else_the_first_heading_and_else_the_name_of_the_file
    assert_equal "Ferns", note("Intro.\n\n## **Ferns** ##\nMore.").title
    assert_equal "Ferns and moss", note("# [Ferns](a.md) and `moss`").title
    assert_equal "my note", note("Only words.").title
    assert_equal "my note", note("```\n# not a heading\n```\nWords.").title
    assert_equal "my note", note("#tag is no heading").title
  end

  def test_a_heading_that_opens_the_text_and_is_the_title_is_not_said_twice
    assert_equal "Body.", note("# Ferns\n\nBody.").body
    assert_equal "Body.", note("---\ntitle: Ferns\n---\n\n# Ferns\nBody.").body
    assert_equal "# Moss\nBody.", note("---\ntitle: Ferns\n---\n# Moss\nBody.").body
    assert_equal "Intro.\n# Ferns\nBody.", note("Intro.\n# Ferns\nBody.").body
  end

  def test_a_date_is_only_what_is_one
    assert_equal Date.new(2026, 1, 2), note("---\ndate: '2026-1-2 or so'\n---\nx").date
    [ "date: soon", "date: '2026-02-31'", "date: 7", "x: 1" ].each { assert_nil note("---\n#{it}\n---\nx").date, it }
    assert_nil note("x").date
  end

  def test_odd_values_in_the_head_are_left_out
    read = note("---\ntitle: {a: 1}\nauthor: {name: x}\ntags: [[a], 2026, '']\n---\nx")

    assert_equal "my note", read.title
    assert_equal [], read.authors
    assert_equal %w[2026], read.tags
  end

  def test_a_long_title_is_cut
    assert_equal Note::LONGEST, note("# #{"a" * 1000}").title.length
  end

  def test_values_of_a_head_hold_nothing_that_a_database_or_a_page_would_stumble_on
    read = note(%(---\ntitle: "a\\0b\\ec\\u202Ed"\nauthor: !binary /w9BbGljZQ==\ntags: ["x\\0y", "\\u2066z"]\n---\nBody.))

    assert_equal "abcd", read.title
    assert(read.authors.all? { it.valid_encoding? && it.encoding == Encoding::UTF_8 })
    assert_match(/Alice/, read.authors.first)
    assert_equal %w[xy z], read.tags.first(2)
    assert JSON.generate([ read.title, read.authors, read.tags ])
  end

  def test_the_number_and_length_of_authors_and_tags_are_limited
    read = note("---\nauthor: [#{(1..200).map { "a#{it}" }.join(", ")}]\ntags: [#{(1..500).map { "t#{it}" }.join(", ")}, #{"x" * 1000}]\n---\nx")

    assert_equal Note::MOST.values_at(:authors, :tags), [ read.authors.size, read.tags.size ]
    assert_operator note("---\ntags: [#{"x" * 1000}]\n---\nx").tags.first.length, :<=, Note::LONGEST
  end

  def test_a_day_that_no_database_takes_is_none
    assert_nil note("---\ndate: 0000-01-01\n---\nx").date
  end

  def test_a_title_from_the_name_of_a_file_is_clean_too
    assert_equal "ab", note("x", name: "a\u0001\u202Eb.md").title
  end

  def test_plain_text_has_no_head_and_no_headings
    text = "---\ntitle: x\n---\n# Not a title"
    read = note(text, name: "list.txt", markdown: false)

    assert_equal [ "list", text ], [ read.title, read.body ]
  end
end
