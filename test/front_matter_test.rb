# frozen_string_literal: true

require_relative "files_case"

class FilesFrontMatterTest < Minitest::Test
  include FolderCase

  def split(text) = FrontMatter.split(text)

  def test_splits_the_head_from_the_body
    meta, body = split("---\nTitle: Ferns\ndate: 2026-01-02\n---\nBody.\n")

    assert_equal({ "title" => "Ferns", "date" => Date.new(2026, 1, 2) }, meta)
    assert_equal "Body.\n", body
  end

  def test_the_head_may_end_with_dots_or_be_empty_or_be_all_there_is
    assert_equal [ { "a" => 1 }, "Body." ], split("---\na: 1\n...\nBody.")
    assert_equal [ {}, "Body." ], split("---\n---\nBody.")
    assert_equal [ { "a" => 1 }, "" ], split("---\na: 1\n---")
  end

  def test_what_is_no_head_stays_in_the_body
    [ "No head.", "---\nnever closed", "Words\n---\na: 1\n---\n", "---\nJust prose.\n---\nMore.", "---\n- a list\n---\n" ].each do |text|
      assert_equal [ {}, text ], split(text)
    end
  end

  def test_nothing_in_it_is_run_or_made_into_an_object
    [ "a: !ruby/object:Object {}", "a: !ruby/sym boom", "a: &x [1]\nb: *x", "a: [unclosed",
      "a: #{"[" * 30_000}" ].each do |yaml|
      text = "---\n#{yaml}\n---\nBody."

      assert_equal [ {}, text ], split(text), yaml[0, 40]
    end
  end

  def test_a_head_that_is_too_large_is_not_read
    text = "---\na: #{"x" * FrontMatter::MOST}\n---\nBody."

    assert_equal [ {}, text ], split(text)
  end
end
