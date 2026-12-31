# frozen_string_literal: true

require_relative "lib/htmseek/files/version"

Gem::Specification.new do |spec|
  spec.name        = "htmseek-files"
  spec.version     = Htmseek::Files::VERSION
  spec.authors     = [ "Dewayne VanHoozer" ]
  spec.summary     = "Folders as a source for HTMseek"
  spec.description = "A plugin for HTMseek, a Rails application on the HTM gem. It reads the Markdown, text and PDF files of a folder " \
                     "on the server into a collection: without following links or leaving the folder, with the title, date, author and tags of a file's head."
  spec.homepage    = "https://github.com/MadBomber/htmseek-files"
  spec.license     = "MIT"

  # As the application. HTMseek is an application and no gem, so it is no dependency here: README.md says which
  # state of it this version is built against.
  spec.required_ruby_version = ">= 4.1"

  spec.metadata = {
    "source_code_uri"       => spec.homepage,
    "changelog_uri"         => "#{spec.homepage}/blob/main/CHANGELOG.md",
    "rubygems_mfa_required" => "true",
    "allowed_push_host"     => "https://rubygems.org"
  }

  spec.requirements << "pdftotext of Poppler, to read PDF files"

  # test/ is in it, with the folder of files that is no Ruby and one whose name begins with a dot: the application's
  # own tests of a folder in a collection use test/files_case.rb, and the tests that go with the gem read test/folder
  spec.files = Dir.chdir(__dir__) do
    Dir.glob(%w[lib/**/*.rb config/**/*.yml test/**/* docs/manual.md README.md CHANGELOG.md LICENSE], File::FNM_DOTMATCH).select { File.file?(it) }
  end
  spec.require_paths = [ "lib" ]
end
