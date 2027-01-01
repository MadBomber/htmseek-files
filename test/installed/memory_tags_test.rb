# frozen_string_literal: true

require "htmseek/contracts/installed"
return unless Htmseek::Contracts::Installed.run?(__FILE__)

require "test_helper"
require "support/shelves"
require_relative "../files_case" # a folder of the test's own

# The tags of a file's head are tags of its memory: the plugin gives them as they are written, as terms of
# its open vocabulary, and the core files them below the vocabulary's prefix (step 6.2, batch C)
class FilesMemoryTagsTest < ActiveSupport::TestCase
  include Shelves
  include FolderCase

  def tags_of(document)
    HTM.db[:node_tags].join(:tags, id: :tag_id).where(node_id: document.node_ids, Sequel[:node_tags][:deleted_at] => nil).distinct.select_order_map(:name)
  end

  test "a file's tags are found in the search as they are written, and go when the file has them no more" do
    write("ferns.md", "---\ntags: [Projekt/Größe, shade, c++]\n---\n# Ferns\n\nFerns like shade, the tags test says.\n")
    write("moss.md", "---\ntags: shade\n---\n# Moss\n\nMoss likes shade too, the tags test says.\n")
    collection = make_collection
    source     = ::Source.create(collection_id: collection.id, kind: "files", name: "Notes", where: dir, every_hours: 24)
    read(source)
    ferns, moss = %w[ferns.md moss.md].map { ::Document.first(collection_id: collection.id, key: it) }

    assert_equal [ "files:#{Htmseek::TagPath.fold("c++")}", "files:projekt:grosse", "files:shade" ], tags_of(ferns)
    assert_equal %w[files:shade], tags_of(moss)
    column = Htmseek::ResultSet.new(Htmseek::Query.new, collection.refresh).counts.terms.find { it.label == "Tags" }
    assert_equal({ "shade" => 2, "Projekt" => 1, "c++" => 1 }, column.values.to_h { [ it.text, it.count ] })

    write("ferns.md", "---\ntags: [Projekt/Größe]\n---\n# Ferns\n\nFerns like shade, the tags test says.\n")
    File.utime(Time.now + 60, Time.now + 60, File.join(dir, "ferns.md"))
    read(source)
    assert_equal [ %w[files:projekt:grosse], 1 ], [ tags_of(ferns.refresh), Htmseek::ResultSet.new(Htmseek::Query.read("f=term..files%3Ashade"), collection.refresh).total ]
  end

  test "a folder that was read before its tags were tags gets them without being read again" do
    write("moss.md", "---\ntags: shade\n---\n# Moss\n\nMoss likes shade, the older tags test says.\n")
    collection = make_collection
    source     = ::Source.create(collection_id: collection.id, kind: "files", name: "Notes", where: dir, every_hours: 24)
    read(source)
    moss = ::Document.first(collection_id: collection.id, key: "moss.md")
    HTM.db[:htmseek_filings].where(document_id: moss.id).delete
    HTM.db[:node_tags].where(node_id: moss.node_ids).delete
    read(source)
    assert_empty tags_of(moss), "the file is as it was"

    assert_equal 1, Htmseek::Memory::Refiling.new(collection).call
    assert_equal %w[files:shade], tags_of(moss)
  end

  test "a collection without a folder leaves the prefix to the models" do
    notes, other = make_collection("Notes"), make_collection("No folder")
    ::Source.create(collection_id: notes.id, kind: "files", name: "Notes", where: dir, every_hours: 24)

    assert_equal [ "Only documents have tags there", nil ], [ notes, other ].map { |one| one.within { HTM::TagService.tag_problem("files:pdf") } }
  end
end
