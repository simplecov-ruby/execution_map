# frozen_string_literal: true

require "fileutils"

# Inputs for the benchmarks. Each is built from a fixed seed, without the gem's
# own code, so both versions are given the same work.
module DuelInputs
  extend self

  SEED = 42
  ROOT = "/duel/project"
  ROOT_REGEX = %r{\A#{ROOT}/}
  FILES = 200
  CONTEXTS = 250

  # The files whose lines one context runs.
  FILES_A_CONTEXT = 10

  # Line counts of a project's files and of as many gems' files outside the
  # root, since a peek covers every file loaded. Two in five lines hold no code.
  def peek
    rng = Random.new(SEED)
    paths = Array.new(FILES) { |index| project_path(index) } + Array.new(FILES) { |index| "/duel/gems/#{index}.rb" }
    paths.to_h { |path| [path, {lines: Array.new(rng.rand(20..400)) { (rng.rand(5) < 2) ? nil : rng.rand(50) }}] }
  end

  # The next peek, after a context ran every fifth line of some files. It shares
  # no Array with the one before, as Coverage's do not.
  def grown(peek)
    touched = Array.new(FILES_A_CONTEXT) { |index| project_path(index * FILES / FILES_A_CONTEXT) }
    peek.to_h do |path, coverage|
      step = touched.include?(path) ? 1 : 0
      [path, {lines: coverage[:lines].each_with_index.map { |count, index| (count && (index % 5).zero?) ? count + step : count }}]
    end
  end

  def project_path(index) = "#{ROOT}/lib/file_#{index}.rb"

  # The lines each context ran, as `record` takes them.
  def recordings
    rng = Random.new(SEED)
    Array.new(CONTEXTS) do |context|
      files = (0...FILES).to_a.sample(FILES_A_CONTEXT, random: rng)
      ["spec/thing_spec.rb[1:#{context}]", files.to_h { |index| [project_path(index), rng.rand(1..(1 << 300))] }]
    end
  end

  # The same recordings, as `to_h` answers them.
  def saved_map(prefix = "")
    files = Hash.new { |tables, path| tables[path] = {} }
    recordings.each_with_index do |(_, lines), context|
      lines.each { |path, bitmap| files[path][context.to_s] = bitmap.to_s(16) }
    end
    {"version" => 1, "contexts" => recordings.map { |id, _| prefix + id }, "files" => files.to_a.to_h}
  end

  # A recorder that takes the peeks it is given in turn, over and over, since
  # Coverage would count the lines of every other benchmark too.
  def recorder(*peeks)
    turns = peeks.cycle
    Class.new(ExecutionMap::Recorder) do
      define_method(:peek) { |coverage = turns.next| super(coverage) }
      private :peek
    end.new(root_regex: ROOT_REGEX, map: ExecutionMap.new)
  end

  def delta = ExecutionMap.const_get(:Delta).new(root_regex: ROOT_REGEX)
end
