# frozen_string_literal: true

require_relative "htmseek/files"
require_relative "htmseek/files/source"

Htmseek.register "htmseek-files", title: "Folders", role: "The Markdown, text and PDF files of a folder on the server" do |plugin|
  plugin.source       Htmseek::Files::Source
  plugin.facets       *Htmseek::Files::FACETS
  plugin.vocabularies Htmseek::Files::TAGS
  plugin.settings     Pathname(__dir__).join("../config/settings.yml").expand_path
end
