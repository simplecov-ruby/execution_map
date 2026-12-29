# frozen_string_literal: true

require "helper"
require "json"
require "open3"
require "rbconfig"

# Coverage belongs to the whole process, so each recording runs in one of its
# own.
RSpec.describe "Recording a process" do
  around { |example| Dir.mktmpdir { |dir| Dir.chdir(File.realpath(dir)) { example.run } } }

  before do
    File.write("thing.rb", <<~RUBY)
      class Thing
        def positive?(number)
          number > 0
        end

        def label = to_s

        def setup
          :ready
        end
      end
    RUBY
  end

  def record(script)
    File.write("record.rb", <<~RUBY)
      require "execution_map"
      require "json"
      recorder = ExecutionMap.start(root: Dir.pwd)
      #{script}
      puts JSON.generate(recorder.finish&.then { |map| map.contexts.to_h { |id| [id, (1..11).select { |line| map.at("thing.rb", line).include?(id) }] } })
    RUBY
    Open3.capture2e(RbConfig.ruby, "-I", File.expand_path("../lib", __dir__), "record.rb").first
  end

  def recorded(script) = JSON.parse(record(script))

  it "credits each context with the lines it ran" do
    expect(recorded(<<~RUBY)).to eq("a" => [3], "b" => [9])
      require "./thing"
      recorder.track("a") { Thing.new.positive?(1) }
      recorder.track("b") { Thing.new.setup }
    RUBY
  end

  it "credits a context with a one-line method it called", if: defined?(RubyVM::InstructionSequence) do
    expect(recorded(<<~RUBY)).to eq("a" => [6])
      require "./thing"
      recorder.track("a") { Thing.new.label }
    RUBY
  end

  it "credits a context that loads a file with the methods it called, not with loading it" do
    expect(recorded('recorder.track("a") { require "./thing"; Thing.new.setup }')).to eq("a" => [9])
  end

  it "credits what runs outside of the tracked blocks to the context it is given" do
    expect(recorded(<<~RUBY)).to eq("a" => [3], "file" => [9])
      require "./thing"
      recorder.track("a") { Thing.new.positive?(1) }
      recorder.outside("file", loading: false)
      Thing.new.setup
      recorder.outside(nil)
      Thing.new.label
    RUBY
  end

  it "records a context that raises" do
    expect(recorded(<<~RUBY)).to eq("a" => [3])
      require "./thing"
      begin
        recorder.track("a") { Thing.new.positive?(1); raise "failed" }
      rescue RuntimeError
      end
    RUBY
  end

  it "answers no map once contexts overlap across threads, and says why" do
    output = record(<<~RUBY)
      require "./thing"
      recorder.track("a") { Thread.new { recorder.track("b") { Thing.new.setup } }.join }
    RUBY

    expect(output.lines(chomp: true)).to match([/overlapped across threads/, "null"])
  end
end
