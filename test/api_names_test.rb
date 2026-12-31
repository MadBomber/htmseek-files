# frozen_string_literal: true

require_relative "source_case"

# What a plugin may name of the application: this one and its tests keep to the list (docs/writing-plugins/api.md there).
# names_test.rb is about the names of files
class FilesApiNamesTest < Minitest::Test
  include Htmseek::Contracts::Names

  def folder = Pathname(__dir__).join("..").expand_path
  def tests  = Pathname(__dir__)
end
