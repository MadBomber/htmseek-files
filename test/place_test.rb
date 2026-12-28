# frozen_string_literal: true

require_relative "files_case"

# What is judged of the folder that somebody names. It is asked at every save of the
# source, so nothing of the disk is looked at: what is missing is told by the reading
class FilesPlaceTest < Minitest::Test
  include FolderCase

  def refused(where, **options) = Place.problems(where, **options).first

  def test_a_full_path_has_no_problem_whether_the_folder_is_there_or_not
    assert_nil refused(dir)
    assert_nil refused("  #{dir}/ ")
    assert_nil refused("/no/such/folder")
  end

  def test_says_what_is_wrong_in_sentences
    [ "", "notes/here", "~/notes", "/tmp/a\0b" ].each { assert_match(/full path/, refused(it), it.inspect) }
  end

  def test_nothing_of_the_disk_is_touched
    asked = ->(*) { flunk "the disk was asked" }
    File.stub(:exist?, asked) do
      File.stub(:realpath, asked) do
        File.stub(:directory?, asked) do
          Dir.stub(:open, asked) do
            assert_nil refused("/srv/notes", roots: "/srv")
            assert_equal "/srv/notes", Place.tidy(" /srv//notes/ ")
          end
        end
      end
    end
  end

  def test_the_system_and_hidden_folders_are_never_read
    [ "/", "/etc", "/etc/nginx", "/proc/self", "/sys", "/dev/shm", "/var/lib/postgresql", "/var/lib", "/var", "/run/secrets",
      "/root", "/home/me/.ssh", "/home/me/.config/notes", "/home/me/notes/../.." ].each do |where|
      assert_match(/never read/, refused(where), where)
    end
  end

  def test_the_application_and_what_holds_it_are_never_read
    own = File.realpath(File.join(__dir__, "../../../plugins/files"))

    [ own, File.join(own, "lib"), File.dirname(own), File.dirname(own, 2) ].each { assert_match(/never read/, refused(it), it) }
  end

  def test_only_folders_below_an_allowed_root_are_taken_when_roots_are_named
    roots = [ "/srv/notes", "/no/such/root" ].join(File::PATH_SEPARATOR)

    assert_nil refused("/srv/notes", roots:)
    assert_nil refused("/srv/notes/a", roots:)
    [ "/srv", "/srv/notes-other", "/home/me" ].each { assert_match(/installation allows/, refused(it, roots:), it) }
  end

  def test_whether_a_folder_outside_the_roots_exists_is_not_told
    roots = File.join(dir, "allowed")

    assert_equal refused(File.join(dir, "allowed/../there").tap { Dir.mkdir(File.join(dir, "there")) }, roots:),
                 refused(File.join(dir, "allowed/../nowhere"), roots:)
    assert_equal refused(File.join(dir, "there"), roots:), refused(File.join(dir, "nowhere"), roots:)
  end

  def test_without_roots_any_other_folder_is_allowed
    [ "", nil ].each { assert_nil refused("/srv/notes", roots: it) }
  end

  def test_an_empty_variable_is_as_none
    [ "", File::PATH_SEPARATOR ].each { assert Place.allowed?("/anywhere", it), it.inspect }
  end

  def test_two_spellings_of_one_path_are_one_place
    assert_equal "/no/such", Place.tidy("/no/./such/")
    assert_equal "notes", Place.tidy(" notes ")
  end

  def test_the_folder_that_is_read_is_judged_by_where_it_really_is
    write("allowed/a.md")
    write("other/a.md")
    File.symlink(File.join(dir, "other"), link = File.join(dir, "allowed/link"))
    roots = File.join(dir, "allowed")

    assert_nil Place.problems(link, roots:).first, "a save asks nothing of the disk"
    assert_match(/installation/, assert_raises(NoFolder) { Folder.new(link, endings: ENDINGS, roots:).walk }.message)
    File.symlink("/etc", etc = File.join(dir, "etc-link"))

    assert_match(/never read/, assert_raises(NoFolder) { Folder.new(etc, endings: ENDINGS).walk }.message)
  end
end
