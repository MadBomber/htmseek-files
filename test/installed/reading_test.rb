# frozen_string_literal: true

require "htmseek/contracts/installed"
return unless Htmseek::Contracts::Installed.run?(__FILE__)

require "test_helper"
require_relative "../files_case" # a folder of the test's own

# A folder as a source of a collection: what a second reading does with files that were changed or taken away
class FilesReadingTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include FolderCase

  def attach(**own)
    ::Source.create(collection_id: make_collection.id, kind: "files", name: "Notes", where: dir, every_hours: 24, own_settings: own.transform_keys(&:to_s))
  end

  # @return [Array] what the reading came to: new, changed, gone, failed
  def read(source)
    reading = source.check
    # The files are stored. What the models would do with them is not asked for
    Htmseek::Memory::Steps.stub(:request, 0) { perform_enqueued_jobs(only: [ ReadSourceJob, ImportNextDocumentJob ]) }
    reading.refresh.values.values_at(:added, :changed, :gone, :failed)
  end

  def documents(source) = ::Document.where(collection_id: source.collection_id)
  def keys(source)      = documents(source).live.select_order_map(:key)
  # @return [Integer] new texts that the older ones give way to, once they are in the memory
  def replacing(source) = Version.where(document_id: documents(source).select(:id), replaces: true).count
  def text_of(source, key) = documents(source).first(key:).versions.max_by(&:number).text

  def notes
    write("ferns.md", "# Ferns\n\nFerns like shade, the reading test says.\n")
    write("garden/slugs.txt", "Slugs eat hostas, the reading test says.\n")
  end

  test "new, unchanged, then changed and removed as the source's own defaults say" do
    notes
    source = attach

    assert_equal [ 2, 0, 0, 0 ], read(source)
    assert_equal [ 0, 0, 0, 0 ], read(source)
    write("ferns.md", "# Ferns\n\nFerns like rain, the reading test says now.\n")
    File.delete(File.join(dir, "garden/slugs.txt"))

    assert_equal [ 0, 1, 1, 0 ], read(source)
    assert_equal [ "ferns.md" ], keys(source)
    assert_equal 1, replacing(source)
    assert_match "like rain", text_of(source, "ferns.md")
  end

  test "the settings keep a version and keep what is gone" do
    notes
    source = attach(when_changed: "keep a version", when_deleted: "keep")
    read(source)
    write("ferns.md", "# Ferns\n\nFerns like rain, the reading test says now.\n")
    File.delete(File.join(dir, "garden/slugs.txt"))

    assert_equal [ 0, 1, 1, 0 ], read(source)
    assert_equal [ "ferns.md", "garden/slugs.txt" ], keys(source)
    assert_equal 0, replacing(source)
  end

  def change_ferns(words) = write("ferns.md", "# Ferns\n\nFerns like #{words}, the reading test says now.\n")
  def take_away(key)      = File.delete(File.join(dir, key))

  test "a source whose settings are changed handles the next change and the next removal as they say now" do
    notes
    write("moss.md", "Mosses keep water, the reading test says.\n")
    source = attach
    read(source)
    change_ferns("rain")
    take_away("moss.md")

    assert_equal [ 0, 1, 1, 0 ], read(source)
    assert_equal [ [ "ferns.md", "garden/slugs.txt" ], 1 ], [ keys(source), replacing(source) ]

    source.update(own_settings: { "when_changed" => "keep a version", "when_deleted" => "keep" })
    change_ferns("fog and rain")
    take_away("garden/slugs.txt")

    assert_equal [ 0, 1, 1, 0 ], read(source.refresh)
    assert_equal [ [ "ferns.md", "garden/slugs.txt" ], 1 ], [ keys(source), replacing(source) ], "a version more, and nothing forgotten"
    assert_match "fog and rain", text_of(source, "ferns.md")
  end

  test "the settings of the installation hold for a source that has none of its own, and changing them changes it" do
    Htmseek::Settings.set_all("files", { "when_changed" => "keep a version", "when_deleted" => "keep" }, by: "me@example.org")
    notes
    write("moss.md", "Mosses keep water, the reading test says.\n")
    source = attach
    read(source)
    change_ferns("rain")
    take_away("moss.md")

    assert_equal [ 0, 1, 1, 0 ], read(source)
    assert_equal [ %w[ferns.md garden/slugs.txt moss.md], 0 ], [ keys(source), replacing(source) ]

    Htmseek::Settings.set_all("files", { "when_changed" => "replace", "when_deleted" => "forget" }, by: "me@example.org")
    change_ferns("fog and rain")
    take_away("garden/slugs.txt")
    read(source.refresh)

    refute_includes keys(source), "garden/slugs.txt"
    assert_equal 1, replacing(source)
  end

  # With step 6.2 A the core remembers what brought no document: it is "not taken", with its reason, on the source's page
  test "a file with nothing to keep is told of with its reason and no contents" do
    write("empty.md", "")
    write("blob.txt", "secret\u0000\u0001")
    source = attach

    assert_equal [ 0, 0, 0, 0 ], read(source), "they are not taken, and that is no failure"
    reading = source.last_reading
    reasons = source.refusals_dataset.select_order_map(%i[key what reason])

    assert_equal [ 2, nil ], [ reading.skipped, reading.error ]
    assert_equal %w[blob.txt empty.md], reasons.map(&:first)
    reasons.each { |_, what, reason| assert_match(/no text in it|not a text file/, reason, what) && refute_match(/secret/, reason) }
  end
end

# A disk that is not mounted: the schedule goes on, and nothing is changed
class FilesAwayTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include FolderCase

  def attach(name, collection)
    ::Source.create(collection_id: collection.id, kind: "files", name:, where: File.join(dir, name), every_hours: 24)
  end

  def quietly(&) = Htmseek::Memory::Steps.stub(:request, 0, &)

  def run_jobs = quietly { perform_enqueued_jobs(only: [ ReadSourceJob, ImportNextDocumentJob ]) }

  test "tick, Read now and Pause work when the folder of a source is gone, and the others are read" do
    write("away/a.md", "Words of the folder that goes away, the away test says.\n")
    write("here/b.md", "Words of the folder that stays, the away test says.\n")
    collection = make_collection
    away, here = %w[away here].map { attach(it, collection) }
    away.check
    run_jobs
    FileUtils.remove_entry(File.join(dir, "away"))
    [ away, here ].each { it.update(next_read_at: 1.hour.ago) }

    quietly { TickJob.perform_now }
    run_jobs

    assert_equal "failed", away.last_reading.state
    assert_match "no folder at this path", away.last_reading.error
    assert_equal "finished", here.last_reading.state
    assert_equal 1, ::Document.live.where(collection_id: collection.id, key: "a.md").count, "nothing is taken for deleted"
    assert away.refresh.check(trigger: "manual")
    run_jobs
    away.refresh.pause
    away.resume

    refute away.paused?
  end

  test "what a head says with escapes is stored" do
    write("away/a.md", %(---\ntitle: "Odd\\0 title \\u202E the away test"\nauthor: !binary /w9BbGljZQ==\ntags: ["x\\0y"]\ndate: 0000-01-01\n---\nBody of the odd note, the away test says.\n))
    source = attach("away", make_collection)
    reading = source.check
    run_jobs

    assert_equal [ "finished", 1, 0 ], reading.refresh.values.values_at(:state, :added, :failed)
    assert_equal "Odd title the away test", ::Document.first(collection_id: source.collection_id).title
  end
end

# The core keeps the budget of a reading, and remembers what brought no document: the plugin has no say in either
class FilesBudgetReadingTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include FolderCase

  MEGABYTE = 1_000_000

  def attach(**own)
    ::Source.create(collection_id: make_collection.id, kind: "files", name: "Notes", where: dir, every_hours: 24, own_settings: own.transform_keys(&:to_s))
  end

  # Reads it, and stores no document in the memory
  #
  # @return [Reading]
  def read(source)
    reading = source.refresh.check(trigger: "manual")
    perform_enqueued_jobs(only: ReadSourceJob)
    reading.refresh
  end

  def counts(reading) = reading.values.values_at(:added, :left_over, :skipped, :failed, :error)

  test "a folder larger than a reading's budget arrives over several readings, and nothing is held against what was left" do
    8.times { |number| write("note#{number}.txt", "words of the note #{number} ".ljust(45, ".") * (MEGABYTE / 10)) } # 4.5 MB each, 36 in all
    source = attach(reading_megabytes: 30)
    first  = read(source)

    assert_equal [ 7, 1, 0, 0, nil ], counts(first), "the one that goes beyond 30 MB is still taken"
    assert_equal 0, source.refusals_dataset.count, "what is left for the next reading is no refusal"
    assert_predicate first, :complete
    assert_equal [ 1, 0, 0, 0, nil ], counts(read(source))
    assert_equal [ 0, 0, 0, 0, nil ], counts(read(source))
    assert_equal [ 8, 0, 0 ], [ ::Document.live.where(collection_id: source.collection_id).count, source.refusals_dataset.count, source.refresh.failures ]
  end

  test "an empty note is asked for once, and again when it has changed" do
    write("empty.md", "")
    write("ferns.md", "Ferns like shade, the budget test says.\n")
    source = attach
    asked  = []
    whole  = Htmseek::Files::Reader.instance_method(:read)
    Htmseek::Files::Reader.define_method(:read) { |key| asked << key and whole.bind_call(self, key) }

    assert_equal [ 1, 0, 1, 0, nil ], counts(read(source))
    assert_equal [ 0, 0, 1, 0, nil ], counts(read(source))
    assert_equal %w[empty.md ferns.md], asked.sort, "not a second time"
    assert_equal [ [ "empty.md", "no text in it" ] ], source.refusals_dataset.select_map(%i[key reason])

    write("empty.md", "It has words now, the budget test says.\n")
    assert_equal [ 1, 0, 0, 0, nil ], counts(read(source))
    assert_equal 0, source.refusals_dataset.count
  ensure
    Htmseek::Files::Reader.define_method(:read, whole)
  end

  test "a note that was emptied is withdrawn, as its source's settings say" do
    write("ferns.md", "Ferns like shade, the budget test says.\n")
    source = attach
    read(source)
    write("ferns.md", "")
    emptied = read(source)

    assert_equal [ 1, 0 ], [ emptied.gone, emptied.failed ]
    assert_equal 0, ::Document.live.where(collection_id: source.collection_id).count
  end

  test "a new folder is read every five minutes, and can be" do
    source = ::Source.new(kind: "files").paced

    assert_equal [ 5, "every 5 minutes" ], [ source.every_minutes, source.interval_choices.key(5) ]
  end
end

# What holds a listing incomplete is told where an operator looks: among what the source's page lists as
# not taken, as an entry in doubt (step 6.2 A; until then the reading named it as a failure)
class FilesHeldReadingTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include FolderCase

  test "a folder that may not be read is named as in doubt, and nothing is forgotten" do
    skip "root reads everything" if as_root?
    write("a.md", "Words that stay, the held test says.\n")
    write("shut/b.md", "Words behind a door, the held test says.\n")
    source = ::Source.create(collection_id: make_collection.id, kind: "files", name: "Notes", where: dir, every_hours: 24)
    Htmseek::Memory::Steps.stub(:request, 0) do
      source.check and perform_enqueued_jobs(only: [ ReadSourceJob, ImportNextDocumentJob ])
      File.chmod(0, File.join(dir, "shut"))
      source.refresh.check and perform_enqueued_jobs(only: [ ReadSourceJob, ImportNextDocumentJob ])
    end

    key, what, reason = source.refusals_dataset.select_map(%i[key what reason]).first
    reading = source.last_reading

    assert_equal [ "shut/", "doubt" ], [ key, what ]
    assert_match(/may not be read.*taken for deleted/, reason)
    assert_equal [ false, 1, 0, nil ], reading.values.values_at(:complete, :skipped, :failed, :error), "a doubt is no failure of the reading"
    assert_equal 2, ::Document.live.where(collection_id: source.collection_id).count
  end
end

# Who may make a folder a source
class FilesSourcePageTest < ActionDispatch::IntegrationTest
  include FolderCase

  test "an administrator attaches a folder, and sees what is wrong with a path" do
    sign_in
    collection = make_collection

    get new_collection_source_path(collection, kind: "files")
    assert_select "label", "Folder"

    post collection_sources_path(collection), params: { source: { kind: "files", name: "Notes", where: "relative/path", every_hours: 24, limit: 200 } }
    assert_response :unprocessable_content
    assert_select ".errors li", /full path of a folder/
  end

  test "who is no administrator makes no source" do
    collection = make_collection
    User.create!(email_address: "other@example.org", password: "long enough", admin: false)
    post session_path, params: { email_address: "other@example.org", password: "long enough" }

    post collection_sources_path(collection), params: { source: { kind: "files", name: "Notes", where: dir, every_hours: 24, limit: 200 } }

    assert_response :forbidden
    assert_equal 0, ::Source.where(collection_id: collection.id).count
  end
end
