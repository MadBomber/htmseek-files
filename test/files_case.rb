# frozen_string_literal: true

require "minitest/autorun"
require "minitest/mock"
require "fileutils"
require "tmpdir"
require_relative "../../../plugins/files/lib/htmseek/files"

# A folder of its own for a test, and the one that is kept beside the tests
module FolderCase
  FIXTURES = File.join(__dir__, "folder")
  ENDINGS  = %w[md markdown txt text pdf].freeze

  # What stands in for the program that reads PDFs
  class Pdf
    def initialize(text = "Mosses keep water.", available: true, error: nil)
      @text      = text
      @available = available
      @error     = error
    end

    def available? = @available

    def text(_io)
      raise @error if @error

      @text.b
    end
  end

  def self.included(test) = test.include(Htmseek::Files)

  def teardown
    Dir.glob("**/", base: @dir).each { File.chmod(0o755, File.join(@dir, it)) unless File.symlink?(File.join(@dir, it.chomp("/"))) } if @dir
    FileUtils.remove_entry(@dir) if @dir
    super
  end

  # @return [String] an empty folder, by its real path
  def dir = @dir ||= File.realpath(Dir.mktmpdir("htmseek-files"))

  # @return [String] the full path of what was written
  def write(key, content = "Some words.\n", root: dir)
    File.join(root, key).tap do |path|
      FileUtils.mkdir_p(File.dirname(path))
      File.binwrite(path, content)
    end
  end

  # The folder that is kept beside the tests lies in the application, which is never read
  def fixtures = @fixtures ||= File.join(dir, "fixtures").tap { FileUtils.cp_r(FIXTURES, it) }

  def folder(path = dir, endings: ENDINGS) = Htmseek::Files::Folder.new(path, endings:)

  def reader(path = dir, pdftotext: Pdf.new, **options) = Htmseek::Files::Reader.new(folder(path), pdftotext:, **options)

  def as_root? = Process.uid.zero?
end
