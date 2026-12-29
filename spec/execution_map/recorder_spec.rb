# frozen_string_literal: true

require "helper"

RSpec.describe ExecutionMap::Recorder do
  subject(:recorder) { recorder_of(project_root) }

  def project_root = File.expand_path("/proj")

  def lib_file = File.join(project_root, "lib/thing.rb")

  def gem_file = File.expand_path("/gems/rspec/lib/rspec.rb")

  def recorder_of(root)
    described_class.new(root_regex: /\A#{Regexp.escape(root + File::SEPARATOR)}/i, map: ExecutionMap.new)
  end

  def ignoring_errors
    yield
  rescue RuntimeError
    nil
  end

  def stub_peeks(*peeks)
    allow(Coverage).to receive(:peek_result).and_return(*peeks)
  end

  describe "#track" do
    context "with one line of one file grown" do
      let(:idle_file) { File.join(project_root, "lib/idle.rb") }

      before do
        stub_peeks(
          {lib_file => {lines: [1, 0, nil, 5]}, idle_file => {lines: [3]}},
          {lib_file => {lines: [2, 0, nil, 5]}, idle_file => {lines: [3]}}
        )

        recorder.track("spec/thing_spec.rb:1") { :ran }
      end

      it "attributes the grown line to the test" do
        expect(recorder.finish.at(lib_file, 1)).to eq(["spec/thing_spec.rb:1"])
      end

      it "attributes no line that never ran" do
        expect(recorder.finish.at(lib_file, 2)).to eq([])
      end

      it "attributes no line whose count stood still" do
        expect(recorder.finish.at(lib_file, 4)).to eq([])
      end

      it "attributes no line of a file the test never touched" do
        expect(recorder.finish.at(idle_file, 1)).to eq([])
      end
    end

    it "attributes the lines of a file that follows one with no line data" do
      branch_only = File.join(project_root, "lib/branchy.rb")
      stub_peeks({lib_file => {lines: [1]}}, {branch_only => {branches: {}}, lib_file => {lines: [2]}})
      recorder.track("spec/thing_spec.rb:1") { :ran }

      expect(recorder.finish.at(lib_file, 1)).to eq(["spec/thing_spec.rb:1"])
    end

    it "returns the block's value" do
      stub_peeks({}, {})

      expect(recorder.track("spec/thing_spec.rb:1") { :value }).to eq(:value)
    end

    context "when the test raises" do
      before { stub_peeks({lib_file => {lines: [0]}}, {lib_file => {lines: [1]}}) }

      it "lets the error through" do
        expect { recorder.track("spec/thing_spec.rb:1") { raise "boom" } }.to raise_error("boom")
      end

      it "records the failing test's lines on the way down" do
        ignoring_errors { recorder.track("spec/thing_spec.rb:1") { raise "boom" } }

        expect(recorder.finish.at(lib_file, 1)).to eq(["spec/thing_spec.rb:1"])
      end
    end

    it "skips files outside the project root" do
      stub_peeks({gem_file => {lines: [0]}}, {gem_file => {lines: [9]}})

      recorder.track("spec/thing_spec.rb:1") { :ran }

      expect(recorder.finish.at(gem_file, 1)).to eq([])
    end

    context "with a file the test itself loaded" do
      before do
        stub_peeks({}, {lib_file => {lines: [1, nil, 0]}})

        recorder.track("spec/thing_spec.rb:1") { :ran }
      end

      it "attributes every executed line to the test" do
        expect(recorder.finish.at(lib_file, 1)).to eq(["spec/thing_spec.rb:1"])
      end

      it "attributes no unexecuted line to the test" do
        expect(recorder.finish.at(lib_file, 3)).to eq([])
      end
    end

    shared_context "with a Ruby file the test itself loaded" do
      subject(:recorder) { recorder_of(root) }

      let(:root) { File.realpath(Dir.mktmpdir) }
      let(:loaded) { File.join(root, "loaded.rb") }

      before do
        File.write(loaded, <<~RUBY)
          class Loaded
            LIMIT = 3

            def call
              total = LIMIT
              total + 1
            end

            def self.build = new

            def self.pair; [new, new]; end

            def noop
            end

            def outer
              def inner
                :inner
              end
            end
          end
        RUBY
        allow(Prism).to receive(:parse_file).and_call_original
        stub_peeks({}, {loaded => {lines: ran}})

        recorder.track("spec/loaded_spec.rb:1") { :ran }
      end

      after { FileUtils.rm_rf(root) }
    end

    context "with a Ruby file the test itself loaded" do
      include_context "with a Ruby file the test itself loaded"

      let(:ran) { [1, 1, nil, 1, 1, 1, 1, nil, 1, nil, 1, nil, 1, 1, nil, 1, 1, 1, 1, 1, nil] }

      [5, 6, 17, 18, 19].each do |line|
        it "attributes method body line #{line} to the test" do
          expect(recorder.finish.at(loaded, line)).to eq(["spec/loaded_spec.rb:1"])
        end
      end

      [1, 2, 4, 7, 9, 11, 13, 14, 16, 20].each do |line|
        it "leaves line #{line}, which ran as the file loaded, to no test" do
          expect(recorder.finish.at(loaded, line)).to eq([])
        end
      end

      it "parses the file once however often it reappears" do
        recorder.finish
        stub_peeks({}, {loaded => {lines: ran}})
        recorder.track("spec/loaded_spec.rb:9") { :ran }
        recorder.finish

        expect(Prism).to have_received(:parse_file).once
      end
    end

    context "with a Ruby file the test itself loaded and whose one-line methods it called" do
      include_context "with a Ruby file the test itself loaded"

      let(:ran) { [1, 2, nil, 1, 1, 1, 1, nil, 2, nil, 3, nil, 1, 1, nil, 1, 1, 1, 1, 1, nil] }

      [9, 11].each do |line|
        it "attributes one-line method #{line}, which ran again after the file loaded, to the test" do
          expect(recorder.finish.at(loaded, line)).to eq(["spec/loaded_spec.rb:1"])
        end
      end

      it "still leaves a line that ran more than once as the file loaded to no test" do
        expect(recorder.finish.at(loaded, 2)).to eq([])
      end
    end

    context "with a Ruby file the test itself loaded that has grown on disk since" do
      subject(:recorder) { recorder_of(root) }

      let(:root) { File.realpath(Dir.mktmpdir) }
      let(:loaded) { File.join(root, "loaded.rb") }

      before do
        File.write(loaded, "def first = (a || b)\nx = 1\ndef later = (c || d)\n")
        stub_peeks({}, {loaded => {lines: [2, 1]}})
        recorder.track("spec/loaded_spec.rb:1") { :ran }
      end

      after { FileUtils.rm_rf(root) }

      it "attributes the one-line method on the first line, past the lines it ran" do
        expect(recorder.finish.at(loaded, 1)).to eq(["spec/loaded_spec.rb:1"])
      end
    end

    context "with a one-line method inside a method body of a file the test itself loaded" do
      subject(:recorder) { recorder_of(root) }

      let(:root) { File.realpath(Dir.mktmpdir) }
      let(:loaded) { File.join(root, "loaded.rb") }

      before do
        File.write(loaded, "def outer\n  def inner = (a || b)\nend\n")
        stub_peeks({}, {loaded => {lines: [1, 2, nil]}})
        recorder.track("spec/loaded_spec.rb:1") { :ran }
      end

      after { FileUtils.rm_rf(root) }

      it "attributes its line to the test" do
        expect(recorder.finish.at(loaded, 2)).to eq(["spec/loaded_spec.rb:1"])
      end
    end

    context "with a Ruby file loaded before the test began" do
      subject(:recorder) { recorder_of(root) }

      let(:root) { File.realpath(Dir.mktmpdir) }
      let(:loaded) { File.join(root, "loaded.rb") }

      before do
        File.write(loaded, "LIMIT = 3\n")
        stub_peeks({loaded => {lines: [1]}}, {loaded => {lines: [2]}})
        recorder.track("spec/loaded_spec.rb:1") { :ran }
      end

      after { FileUtils.rm_rf(root) }

      it "attributes every grown line to the test, method body or not" do
        expect(recorder.finish.at(loaded, 1)).to eq(["spec/loaded_spec.rb:1"])
      end
    end

    context "with a file the test itself loaded that it cannot read as Ruby" do
      subject(:recorder) { recorder_of(root) }

      let(:root) { File.realpath(Dir.mktmpdir) }

      after { FileUtils.rm_rf(root) }

      def track_loading(name, source)
        path = File.join(root, name)
        File.write(path, source)
        stub_peeks({}, {path => {lines: [1, 1]}})
        recorder.track("spec/loaded_spec.rb:1") { :ran }
        path
      end

      it "attributes every executed line of a template to the test" do
        template = track_loading("card.html.erb", "<% if true %>\n<%= 1 %>\n")

        expect(recorder.finish.at(template, 1)).to eq(["spec/loaded_spec.rb:1"])
      end
    end

    context "with bare line arrays, the shape a foreign lines-only Coverage.start produces" do
      before do
        stub_peeks({lib_file => [0, 1]}, {lib_file => [1, 1]})

        recorder.track("spec/thing_spec.rb:1") { :ran }
      end

      it "attributes the grown line to the test" do
        expect(recorder.finish.at(lib_file, 1)).to eq(["spec/thing_spec.rb:1"])
      end

      it "attributes no line whose count stood still" do
        expect(recorder.finish.at(lib_file, 2)).to eq([])
      end
    end

    it "has nothing to diff for a file that carries no line data at all" do
      other_file = File.join(project_root, "lib/other.rb")
      stub_peeks({lib_file => {branches: {}}}, {lib_file => {branches: {}}, other_file => {methods: {}}})

      recorder.track("spec/thing_spec.rb:1") { :ran }

      expect(recorder.finish.to_h["files"]).to eq({})
    end

    context "with a same-thread nested track" do
      before do
        allow(Coverage).to receive(:peek_result).and_return(
          {lib_file => {lines: [0, 0]}},
          {lib_file => {lines: [1, 0]}},
          {lib_file => {lines: [1, 1]}},
          {lib_file => {lines: [1, 1]}}
        )

        recorder.track("spec/outer_spec.rb:1") do
          recorder.track("spec/inner_spec.rb:2") { :ran }
        end
      end

      it "attributes a line only the outer test reached to it alone" do
        expect(recorder.finish.at(lib_file, 1)).to eq(["spec/outer_spec.rb:1"])
      end

      it "attributes a line the nested test reached to both tests" do
        expect(recorder.finish.at(lib_file, 2)).to eq(["spec/inner_spec.rb:2", "spec/outer_spec.rb:1"])
      end
    end
  end

  describe "segments" do
    context "with two tracks under different ids" do
      before do
        allow(Coverage).to receive(:peek_result).and_return(
          {lib_file => {lines: [0, 0, 0]}},
          {lib_file => {lines: [1, 0, 0]}},
          {lib_file => {lines: [1, 1, 1]}}
        )

        recorder.track("spec/first_spec.rb:1") { :ran }
        recorder.track("spec/second_spec.rb:2") { :ran }
      end

      it "takes one peek per boundary" do
        recorder.finish

        expect(Coverage).to have_received(:peek_result).exactly(3).times
      end

      it "attributes the first segment to the first test" do
        expect(recorder.finish.at(lib_file, 1)).to eq(["spec/first_spec.rb:1"])
      end

      it "attributes the second segment to the second test" do
        expect(recorder.finish.at(lib_file, 2)).to eq(["spec/second_spec.rb:2"])
      end

      it "attributes the gap forward, to the test that followed it" do
        expect(recorder.finish.at(lib_file, 3)).to eq(["spec/second_spec.rb:2"])
      end
    end

    context "with one track and no flush yet" do
      before do
        allow(Coverage).to receive(:peek_result).and_return(
          {lib_file => {lines: [0]}},
          {lib_file => {lines: [1]}}
        )

        recorder.track("spec/first_spec.rb:1") { :ran }
      end

      it "defers recording to the boundary, so the raw map lags" do
        expect(recorder.map.at(lib_file, 1)).to eq([])
      end

      it "records the segment at the flush" do
        expect(recorder.finish.at(lib_file, 1)).to eq(["spec/first_spec.rb:1"])
      end
    end

    context "with consecutive tracks of the same id" do
      before do
        allow(Coverage).to receive(:peek_result).and_return(
          {lib_file => {lines: [0, 0]}},
          {lib_file => {lines: [1, 1]}}
        )

        recorder.track("spec/first_spec.rb:1") { :ran }
        recorder.track("spec/first_spec.rb:1") { :ran }
        recorder.track("spec/first_spec.rb:1") { :ran }
      end

      it "takes no extra peeks" do
        recorder.finish

        expect(Coverage).to have_received(:peek_result).exactly(2).times
      end

      it "keeps one segment open across them" do
        expect(recorder.finish.at(lib_file, 1)).to eq(["spec/first_spec.rb:1"])
      end
    end

    context "with a supplied closing snapshot, the stopped-Coverage exit path" do
      let(:closed_map) { recorder.finish(closing: {lib_file => {lines: [1]}}) }

      before do
        allow(Coverage).to receive(:peek_result).and_return({lib_file => {lines: [0]}})

        recorder.track("spec/first_spec.rb:1") { :ran }
      end

      it "flushes without peeking again" do
        closed_map

        expect(Coverage).to have_received(:peek_result).once
      end

      it "attributes the snapshot's growth to the open segment" do
        expect(closed_map.at(lib_file, 1)).to eq(["spec/first_spec.rb:1"])
      end
    end

    context "when flushed twice" do
      before do
        allow(Coverage).to receive(:peek_result).and_return({lib_file => {lines: [1]}})

        recorder.track("spec/first_spec.rb:1") { :ran }
      end

      it "flushes idempotently" do
        first = recorder.finish.to_h

        expect(recorder.finish.to_h).to eq(first)
      end

      it "takes no peek for the second flush" do
        2.times { recorder.finish }

        expect(Coverage).to have_received(:peek_result).exactly(2).times
      end
    end
  end

  describe "#outside" do
    let(:fresh) { File.join(project_root, "lib/fresh.rb") }

    context "with a file loading while nothing is tracked" do
      before do
        stub_peeks({lib_file => {lines: [0]}}, {fresh => {lines: [1]}, lib_file => {lines: [1]}})
        recorder.outside("spec/a_spec.rb")
      end

      it "credits the id with what ran in files already loaded" do
        expect(recorder.finish.at(lib_file, 1)).to eq(["spec/a_spec.rb"])
      end

      it "credits it with nothing in a file it loaded itself" do
        expect(recorder.finish.at(fresh, 1)).to eq([])
      end
    end

    it "credits the id with a file it loaded itself unless `loading`" do
      stub_peeks({}, {fresh => {lines: [1]}})
      recorder.outside("spec/a_spec.rb", loading: false)

      expect(recorder.finish.at(fresh, 1)).to eq(["spec/a_spec.rb"])
    end

    it "is ignored inside of a track" do
      stub_peeks({lib_file => {lines: [0]}}, {lib_file => {lines: [1]}})
      recorder.track("spec/b_spec.rb:3") { recorder.outside("spec/a_spec.rb") }

      expect(recorder.finish.contexts).to eq(["spec/b_spec.rb:3"])
    end

    it "opens no segment once poisoned" do
      stub_peeks({})
      capture_stderr { recorder.track("a") { Thread.new { recorder.track("b") { :ran } }.value } }
      recorder.outside("c")

      expect(Coverage).to have_received(:peek_result).once
    end

    context "with nil after an id" do
      before do
        stub_peeks({lib_file => {lines: [0, 0]}}, {lib_file => {lines: [1, 0]}}, {lib_file => {lines: [1, 1]}})
        recorder.outside("spec/a_spec.rb")
        recorder.outside(nil)
      end

      it "credits the id with what ran before" do
        expect(recorder.finish.at(lib_file, 1)).to eq(["spec/a_spec.rb"])
      end

      it "credits nothing with what runs after" do
        expect(recorder.finish.at(lib_file, 2)).to eq([])
      end

      it "records no context for nil" do
        expect(recorder.finish.contexts).to eq(["spec/a_spec.rb"])
      end
    end

    it "takes no peek for nil before any segment opened" do
      stub_peeks({})
      recorder.outside(nil)

      expect(Coverage).not_to have_received(:peek_result)
    end

    it "takes no peek for nil twice" do
      stub_peeks({})
      recorder.outside("spec/a_spec.rb")
      2.times { recorder.outside(nil) }

      expect(Coverage).to have_received(:peek_result).twice
    end

    context "with a track of the same id following its loading" do
      before do
        stub_peeks({}, {}, {fresh => {lines: [1]}})
        recorder.outside("spec/a_spec.rb")
        recorder.track("spec/a_spec.rb") { :ran }
      end

      it "opens a fresh segment, which keeps what it ran" do
        expect(recorder.finish.at(fresh, 1)).to eq(["spec/a_spec.rb"])
      end
    end
  end

  describe "tracks that overlap across threads" do
    def overlap
      recorder.track("outer") { Thread.new { recorder.track("inner") { :inner } }.value }
    end

    before { stub_peeks({}) }

    it "still runs every block" do
      capture_stderr { expect(overlap).to eq(:inner) }
    end

    it "poisons the recording" do
      capture_stderr { overlap }

      expect(recorder).to be_poisoned
    end

    it "warns once, however many tracks overlap" do
      expect(capture_stderr { 2.times { overlap } }).to eq(
        "[ExecutionMap]: contexts overlapped across threads, so their lines cannot be told apart. " \
        "Dropping this process's recording.\n"
      )
    end

    context "when tracking goes on" do
      before { capture_stderr { overlap } }

      it "still runs the block" do
        expect(recorder.track("late") { :ran }).to eq(:ran)
      end

      it "stops sampling coverage" do
        recorder.track("late") { :ran }

        expect(Coverage).to have_received(:peek_result).once
      end
    end

    it "records nothing for a nested track poisoned midway" do
      capture_stderr { recorder.track("outer") { recorder.track("nested") { overlap } } }

      expect(recorder.map.contexts).to eq([])
    end
  end

  it "tracks in one thread after another" do
    stub_peeks({})
    %w[a b].each { |id| Thread.new { recorder.track(id) { :ran } }.value }

    expect(recorder.finish.contexts).to eq(%w[a b])
  end

  it "stays unpoisoned by tracks nested one after another" do
    stub_peeks({})
    recorder.track("outer") { %w[a b].each { |id| recorder.track(id) { :ran } } }

    expect(recorder.poisoned?).to be(false)
  end

  it "takes the lock around both halves of a track" do
    stub_peeks({})
    lock = recorder.instance_variable_get(:@lock)
    allow(lock).to receive(:synchronize).and_call_original
    recorder.track("a") { :ran }

    expect(lock).to have_received(:synchronize).twice
  end

  describe "one-line methods", if: defined?(RubyVM::InstructionSequence) do
    subject(:watching) { recorder_of(dir).tap(&:watch_one_liners) }

    let(:dir) { Dir.mktmpdir }
    let(:path) { File.join(dir, "widget.rb") }
    let(:peek) { {path => {lines: [1, 1, 1, nil]}}.freeze }

    before do
      stub_const("TrackedWidget", Class.new)
      File.write(path, "class TrackedWidget\n  def label = :widget\n  def name = :name\nend\n")
      watching
      allow(Coverage).to receive(:peek_result).and_return(peek)
      load path
    end

    after do
      watching.finish(closing: {})
      FileUtils.rm_rf(dir)
    end

    it "credits a test with a one-line method it called" do
      watching.track("spec/widget_spec.rb:1") { TrackedWidget.new.label }

      expect(watching.finish(closing: peek).at(path, 2)).to eq(["spec/widget_spec.rb:1"])
    end

    context "with a nested test" do
      before do
        watching.track("spec/widget_spec.rb:1") do
          TrackedWidget.new.label
          watching.track("spec/widget_spec.rb:2") { TrackedWidget.new.name }
        end
      end

      it "credits it with only the calls made inside it" do
        map = watching.finish(closing: peek)

        expect([map.at(path, 2), map.at(path, 3)])
          .to eq([["spec/widget_spec.rb:1"], ["spec/widget_spec.rb:1", "spec/widget_spec.rb:2"]])
      end
    end

    it "credits a nested test with a method it called in a file it loaded itself" do
      allow(Coverage).to receive(:peek_result).and_return({}, {}, peek)
      watching.track("spec/widget_spec.rb:1") do
        watching.track("spec/widget_spec.rb:2") { TrackedWidget.new.label }
      end

      expect(watching.map.at(path, 2)).to eq(["spec/widget_spec.rb:2"])
    end

    context "with code outside of any test" do
      it "credits it with a method it called in a file loaded before it" do
        watching.outside("spec/widget_spec.rb")
        TrackedWidget.new.label

        expect(watching.finish(closing: peek).at(path, 2)).to eq(["spec/widget_spec.rb"])
      end

      it "does not credit it with a method it called in a file it loaded itself" do
        allow(Coverage).to receive(:peek_result).and_return({})
        watching.outside("spec/widget_spec.rb")
        TrackedWidget.new.label

        expect(watching.finish(closing: peek).at(path, 2)).to be_empty
      end
    end

    it "does not credit a test with a call made before it began" do
      TrackedWidget.new.label
      watching.track("spec/widget_spec.rb:1") { nil }

      expect(watching.finish(closing: peek).at(path, 2)).to be_empty
    end
  end

  describe "#finish" do
    it "stops watching one-line methods" do
      one_liners = recorder.instance_variable_get(:@one_liners)
      allow(one_liners).to receive(:stop)
      recorder.finish

      expect(one_liners).to have_received(:stop)
    end

    it "answers the map it was given" do
      stub_peeks({})
      recorder.track("a") { :ran }

      expect(recorder.finish).to be(recorder.map)
    end

    it "answers no map once poisoned" do
      stub_peeks({})
      capture_stderr { recorder.track("a") { Thread.new { recorder.track("b") { :ran } }.value } }

      expect(recorder.finish).to be_nil
    end

    it "records what the last track ran" do
      stub_peeks({lib_file => {lines: [0]}}, {lib_file => {lines: [1]}})
      recorder.track("a") { :ran }

      expect(recorder.finish.at(lib_file, 1)).to eq(["a"])
    end

    it "takes the closing snapshot it is given" do
      stub_peeks({lib_file => {lines: [0]}})
      recorder.track("a") { :ran }

      expect(recorder.finish(closing: {lib_file => {lines: [1]}}).at(lib_file, 1)).to eq(["a"])
    end
  end
end
