# frozen_string_literal: true

require_relative "files_case"

class FilesDecodingTest < Minitest::Test
  include FolderCase

  WORDS = "Café – naïve ferns.\n"

  def read(bytes) = Decoding.text(bytes.b)

  def test_utf8_with_and_without_a_mark
    assert_equal WORDS, read(WORDS)
    assert_equal WORDS, read("\xEF\xBB\xBF".b + WORDS.b)
  end

  def test_utf16_with_a_mark_either_way_round
    assert_equal WORDS, read("\xFF\xFE".b + WORDS.encode("UTF-16LE").b)
    assert_equal WORDS, read("\xFE\xFF".b + WORDS.encode("UTF-16BE").b)
  end

  def test_utf16_without_a_mark
    assert_equal WORDS, read(WORDS.encode("UTF-16LE").b)
    assert_equal WORDS, read(WORDS.encode("UTF-16BE").b)
  end

  def test_latin1_is_guessed
    assert_equal "Café naïve.", read("Café naïve.".encode("ISO-8859-1").b)
    assert_equal "“quoted”", read("\x93quoted\x94".b)
  end

  def test_a_few_bad_bytes_in_utf8_do_not_make_it_latin1
    assert_equal "Café – naïve \uFFFD.", read("Café – naïve ".b + "\xFF.".b)
  end

  def test_invalid_bytes_never_raise
    random = Random.new(1)
    samples = [ "", "\xFF\xFE\x00".b, "\xFE\xFF\xD8".b, "\x81\x8D\x8F\x90\x9D".b, random.bytes(5000), "\xC3".b ]

    samples.each do |bytes|
      text = read(bytes)

      assert text.valid_encoding?, bytes.inspect
      assert_equal Encoding::UTF_8, text.encoding
    end
  end

  def test_line_ends_and_control_characters_are_tidied
    assert_equal "a\nb\nc\td\n\ne", Decoding.clean("a\r\nb\rc\td\fe\u0001\u007F")
  end

  def test_what_has_zero_bytes_is_not_a_text
    assert Decoding.binary?(read("\x89PNG\r\n\x1A\n\x00\x00\x00\x0DIHDR\x00\x00".b))
    refute Decoding.binary?(read(WORDS))
  end
end
