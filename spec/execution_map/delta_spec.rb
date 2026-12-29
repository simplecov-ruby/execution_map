# frozen_string_literal: true

require "helper"

RSpec.describe ExecutionMap.const_get(:Delta) do
  subject(:delta) { described_class.new(root_regex: /\A#{Regexp.escape("/app")}/) }

  let(:walker) { described_class.new(root_regex: /\A#{Regexp.escape("/app")}/) }

  def lines(counts) = {lines: counts}

  it "sets a bit for each line whose count grew, lowest line as the lowest bit" do
    before = {"/app/a.rb" => lines([1, 0, nil, 2])}
    after = {"/app/a.rb" => lines([1, 1, nil, 5])}

    expect(delta.call(before, after)).to eq("/app/a.rb" => 0b1010)
  end

  it "leaves out a file no line of which grew" do
    unchanged = {"/app/a.rb" => lines([1, 2, 3])}

    expect(delta.call(unchanged, unchanged)).to eq({})
  end

  it "claims every executed line of a file the test loaded itself" do
    after = {"/app/a.rb" => lines([1, 0, nil, 3])}

    expect(delta.call({}, after)).to eq("/app/a.rb" => 0b1001)
  end

  it "ignores files outside the root" do
    before = {"/elsewhere/a.rb" => lines([0])}
    after = {"/elsewhere/a.rb" => lines([1])}

    expect(delta.call(before, after)).to eq({})
  end

  it "keeps reading past a file outside the root" do
    before = {"/elsewhere/a.rb" => lines([0]), "/app/a.rb" => lines([0])}
    after = {"/elsewhere/a.rb" => lines([1]), "/app/a.rb" => lines([1])}

    expect(delta.call(before, after)).to eq("/app/a.rb" => 0b1)
  end

  it "asks the root regex about a file once, however many tests it appears in" do
    asked = []
    memoizing = described_class.new(root_regex: regex_recording_into(asked))

    2.times { memoizing.call({}, {"/app/a.rb" => lines([1])}) }

    expect(asked).to eq(["/app/a.rb"])
  end

  it "does not walk the lines of a file nothing touched" do
    before = {"/app/a.rb" => lines([1, 2, 3])}
    after = {"/app/a.rb" => lines([1, 2, 3])}
    allow(walker).to receive(:grown_bitmap).and_call_original

    walker.call(before, after)

    expect(walker).not_to have_received(:grown_bitmap)
  end

  it "walks the lines of a file a test touched" do
    allow(walker).to receive(:grown_bitmap).and_call_original

    walker.call({"/app/a.rb" => lines([0])}, {"/app/a.rb" => lines([1])})

    expect(walker).to have_received(:grown_bitmap)
  end

  it "places a grown line past the 64th at its own bit" do
    grown = Array.new(100, 0)
    grown[99] = 1

    before = {"/app/a.rb" => lines(Array.new(100, 0))}
    after = {"/app/a.rb" => lines(grown)}

    expect(delta.call(before, after)).to eq("/app/a.rb" => 1 << 99)
  end

  it "reads a bare line array as per-file coverage" do
    expect(delta.call({"/app/a.rb" => [0]}, {"/app/a.rb" => [1]})).to eq("/app/a.rb" => 0b1)
  end

  it "reads a lines-keyed hash as per-file coverage" do
    expect(delta.call({"/app/a.rb" => lines([0])}, {"/app/a.rb" => lines([1])})).to eq("/app/a.rb" => 0b1)
  end

  def regex_recording_into(asked)
    Object.new.tap do |regex|
      regex.define_singleton_method(:match?) do |path|
        asked << path
        path.start_with?("/app")
      end
    end
  end

  it "finds nothing to diff when the run measured no lines at all" do
    expect(delta.call({"/app/a.rb" => {branches: {}}}, {"/app/a.rb" => {branches: {}}})).to eq({})
  end

  it "keeps reading past a file that measured no lines" do
    after = {"/app/a.rb" => {branches: {}}, "/app/b.rb" => lines([1])}

    expect(delta.call({"/app/b.rb" => lines([0])}, after)).to eq("/app/b.rb" => 0b1)
  end

  it "treats a line that stopped being executable as not grown" do
    expect(delta.call({"/app/a.rb" => lines([1, 1])}, {"/app/a.rb" => lines([1, nil])})).to eq({})
  end

  it "treats a count that fell as not grown" do
    expect(delta.call({"/app/a.rb" => lines([5])}, {"/app/a.rb" => lines([2])})).to eq({})
  end

  it "handles a file whose lines are all zero without producing an entry" do
    expect(delta.call({}, {"/app/a.rb" => lines([0, 0])})).to eq({})
  end

  it "handles a file with no lines at all" do
    expect(delta.call({}, {"/app/a.rb" => lines([])})).to eq({})
  end

  it "reads a shorter earlier peek as having nothing on the lines it lacks" do
    expect(delta.call({"/app/a.rb" => lines([1])}, {"/app/a.rb" => lines([1, 2])}))
      .to eq("/app/a.rb" => 0b10)
  end

  it "finds nothing to diff when only the earlier peek measured lines" do
    expect(delta.call({"/app/a.rb" => lines([1])}, {"/app/a.rb" => {branches: {}}})).to eq({})
  end

  context "with a Ruby file that is not in the earlier peek" do
    let(:dir) { File.realpath(Dir.mktmpdir) }
    let(:path) { File.join(dir, "loaded.rb") }
    let(:delta) { described_class.new(root_regex: /\A#{Regexp.escape(dir)}/) }

    before do
      File.write(path, <<~RUBY)
        LIMIT = 3
        def call
          LIMIT
        end
        def first = LIMIT
        def second = LIMIT
      RUBY
    end

    after { FileUtils.rm_rf(dir) }

    def loaded(*counts) = delta.call({}, {path => lines(counts)})

    it "claims the lines that ran inside of method bodies" do
      expect(loaded(1, 1, 1, nil, 1, 1)).to eq(path => 0b100)
    end

    it "claims a one-line method that ran more than once" do
      expect(loaded(2, 1, 0, nil, 1, 2)).to eq(path => 0b100000)
    end

    it "claims every one-line method that ran more than once, beside method bodies" do
      expect(loaded(1, 1, 1, nil, 3, 2)).to eq(path => 0b110100)
    end

    it "claims a one-line method in a file that has grown since" do
      expect(loaded(1, 1, 0, nil, 2)).to eq(path => 0b10000)
    end

    it "leaves out a file it claims nothing of" do
      expect(loaded(1, 1, 0, nil, 1, 1)).to eq({})
    end

    it "claims nothing of it while a test file loads" do
      expect(delta.call({}, {path => lines([1, 1, 1, nil, 2, 2])}, loading: true)).to eq({})
    end

    it "claims a file loaded earlier while a test file loads" do
      expect(delta.call({path => lines([1])}, {path => lines([2])}, loading: true)).to eq(path => 0b1)
    end

    it "keeps reading past it while a test file loads" do
      earlier = File.join(dir, "earlier.rb")
      after = {path => lines([1]), earlier => lines([1])}

      expect(delta.call({earlier => lines([0])}, after, loading: true)).to eq(earlier => 0b1)
    end

    it "parses each file once" do
      allow(ExecutionMap.const_get(:MethodBodies)).to receive(:masks).and_call_original
      2.times { loaded(1, 1, 1, nil, 1, 1) }

      expect(ExecutionMap.const_get(:MethodBodies)).to have_received(:masks).with(path).once
    end

    it "claims a one-line method inside of a method body" do
      File.write(path, "def outer\n  def inner = LIMIT\nend\n")

      expect(loaded(1, 2, nil)).to eq(path => 0b10)
    end

    it "tells files apart" do
      other = File.join(dir, "other.rb")
      File.write(other, "def only = LIMIT\n")
      loaded(1, 1, 1, nil, 1, 1)

      expect(delta.call({}, {other => lines([2])})).to eq(other => 0b1)
    end
  end
end
