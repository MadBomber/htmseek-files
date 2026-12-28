# frozen_string_literal: true

require "webmock/minitest"
require_relative "files_case"
require_relative "../../../lib/htmseek/contracts"
require_relative "../../../plugins/files/lib/htmseek-files"

# A source of the test's own folder
module SourceCase
  def self.included(test) = test.include(FolderCase)

  # @param settings [Hash] of the source, beside what the file of settings says
  def source_of(where = dir, **settings)
    defaults = Htmseek::Section.load(SourceCase::SETTINGS).keys.to_h { [ it.key, it.default ] }
    attached = Htmseek::Attached.new(id: 1, name: "Notes", where:, settings: defaults.merge(settings.transform_keys(&:to_s)))
    Htmseek::Files::Source.new(attached)
  end

  SETTINGS = File.join(__dir__, "../../../plugins/files/config/settings.yml")
end
