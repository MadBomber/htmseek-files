# frozen_string_literal: true

require_relative "source_case"

# What every source promises
class FilesSourceContractTest < Minitest::Test
  include Htmseek::Contracts::Source
  include SourceCase

  def setup
    write("ferns.md", "---\nauthor: Ann Lee\ndate: 2026-01-02\ntags: [shade]\n---\n# Ferns\n\nFerns like shade.\n")
    write("garden/slugs.txt", "Slugs eat hostas.\n")
  end

  def source       = source_of
  def bad_where    = "notes/here"
  def edit!        = write("ferns.md", "Ferns like rain, and much of it.\n")
  def vanish!      = File.delete(File.join(dir, "garden/slugs.txt"))
  def facets       = Htmseek::Files::FACETS
  def vocabularies = [ Htmseek::Files::TAGS ]

  # The folder is removed, and the source still names it
  def down!
    @where = dir
    FileUtils.remove_entry(dir)
    @dir = nil
  end

  def source_of(where = @where || dir, **) = super
end

class FilesVocabularyContractTest < Minitest::Test
  include Htmseek::Contracts::Vocabulary

  def vocabularies = [ Htmseek::Files::TAGS ]
  def terms        = [ Htmseek::Term.new(vocabulary: "file_tags", code: "shade", name: "shade") ]
end

class FilesFacetsContractTest < Minitest::Test
  include Htmseek::Contracts::Facets

  def facets = Htmseek::Files::FACETS

  def documents
    [ Htmseek::Document.new(title: "A", text: "a", facets: { "folder" => "garden" }, people: [ Htmseek::Person.new(name: "Ann Lee") ]) ]
  end
end

class FilesSettingsContractTest < Minitest::Test
  include Htmseek::Contracts::Settings

  def settings_file = Pathname(SourceCase::SETTINGS)
end
