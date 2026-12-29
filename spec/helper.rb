# frozen_string_literal: true

if ENV["COVERAGE"]
  require "simplecov"

  SimpleCov.start("strict") { skip "/spec/" }
end

require "fileutils"
require "stringio"
require "tmpdir"
require "execution_map"

module SilencedStderr
  def capture_stderr
    original = $stderr
    $stderr = StringIO.new
    yield
    $stderr.string
  ensure
    $stderr = original
  end
end

RSpec.configure { |config| config.include SilencedStderr }
