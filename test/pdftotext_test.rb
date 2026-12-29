# frozen_string_literal: true

require "rbconfig"
require_relative "files_case"

# The program is stood in for by Ruby, but for one test of the real one
class FilesPdftotextTest < Minitest::Test
  include FolderCase

  def program(code, **limits) = Pdftotext.new(command: [ RbConfig.ruby, "--disable-gems", "-e", code ], **limits)

  def run_on(pdftotext, content = "input")
    File.open(write("in.pdf", content), "rb") { pdftotext.text(it) }
  end

  def test_gives_what_the_program_writes_of_what_it_reads
    assert_equal "INPUT", run_on(program("$stdout.write($stdin.read.upcase)"))
  end

  def test_a_program_that_is_not_there
    absent = Pdftotext.new(command: [ "htmseek-no-such-program" ])

    refute absent.available?
    assert_raises(Pdftotext::Absent) { run_on(absent) }
    assert program("").available?
  end

  def test_the_name_of_a_program_is_looked_for_in_the_path
    write("bin/pdftotext", "#!/bin/sh\n").then { File.chmod(0o755, it) }

    assert Pdftotext.new.available?(path: File.join(dir, "bin"))
    refute Pdftotext.new.available?(path: File.join(dir, "no"))
  end

  def test_a_program_that_fails_has_read_nothing_and_its_words_are_not_passed_on
    error = assert_raises(Nothing) { run_on(program("$stderr.puts('secret words'); exit 1")) }

    refute_match(/secret/, error.message)
  end

  def test_too_much_text_is_refused_and_the_program_stopped
    error = assert_raises(Nothing) { run_on(program("loop { $stdout.write('x' * 65536) }", most: 100_000)) }

    assert_match(/text/, error.message)
  end

  def test_a_program_that_takes_too_long_is_stopped
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    assert_raises(Unreadable) { run_on(program("sleep 30", seconds: 0.5)) }
    assert_raises(Unreadable) { run_on(program("$stdout.close; sleep 30", seconds: 0.5)) }
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 10
  end

  def test_a_file_that_is_slow_to_read_does_not_hold_the_reading
    slow = Object.new
    slow.define_singleton_method(:read) { |_| sleep 30 }
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    assert_equal "done", program("print 'done'", seconds: 1).text(slow)
    assert_operator Process.clock_gettime(Process::CLOCK_MONOTONIC) - started, :<, 10
  end

  # Notes in +started+ the processes that the program is started as
  def noting(pdftotext, started)
    pdftotext.define_singleton_method(:start) { |*given| super(*given).tap { started << it } }
    pdftotext
  end

  # Only its own: a worker of the suite has other children (a browser and its driver), and to wait
  # for any child would take one of theirs
  def test_no_process_is_left
    started = []
    run_on(noting(program("print 1"), started))
    assert_raises(Unreadable) { run_on(noting(program("sleep 30", seconds: 0.2), started)) }

    assert_equal 2, started.size
    started.each { |pid| assert_raises(Errno::ECHILD, pid.to_s) { Process.wait(pid, Process::WNOHANG) } }
  end

  def test_the_program_gets_nothing_of_the_applications_environment
    ENV["HTMSEEK_TEST_SECRET"] = "secret"
    names = run_on(program("print ENV.keys.sort.join(','), '|', Dir.pwd, '|', Process.getrlimit(:CPU).first"))
    keys, folder, cpu = names.split("|")

    assert_empty keys.split(",") - %w[PATH LC_ALL __CF_USER_TEXT_ENCODING]
    assert_equal [ "/", Pdftotext::SECONDS ], [ folder, cpu.to_i ]
  ensure
    ENV.delete("HTMSEEK_TEST_SECRET")
  end

  def test_the_real_program_reads_a_pdf
    real = Pdftotext.new
    skip "pdftotext is not installed" unless real.available?

    assert_match "Mosses keep water", File.open(File.join(FIXTURES, "paper.pdf"), "rb") { real.text(it) }
    assert_raises(Nothing) { run_on(real, "no pdf") }
  end
end
