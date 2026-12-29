# frozen_string_literal: true

require "coverage"
require_relative "execution_map/version"
require_relative "execution_map/method_bodies"
require_relative "execution_map/delta"
require_relative "execution_map/one_liners"
require_relative "execution_map/recorder"

# Records which context executed which line. A context is any labeled block of
# code, such as a test, a request or a job.
#
# Each context's lines within a file are one Integer bitmap, with bit N set when
# line N+1 was executed. That packs a thousand-line file into about 125 bytes,
# and makes the union of two recordings a bitwise OR.
class ExecutionMap
  # Bumped on any change an older reader could misread, so `.from_hash` can
  # treat a future format as absent instead of answering from it wrongly.
  FORMAT_VERSION = 1

  # Starts line coverage, unless it is running, and answers a recorder of the
  # files under `root` loaded from here on.
  def self.start(root: Dir.pwd)
    Coverage.start(lines: true) unless Coverage.running?

    Recorder.new(root_regex: root_regex(root), map: new).tap(&:watch_one_liners)
  end

  # Ignores case, since on Windows and macOS a path's case can differ from the
  # root's.
  def self.root_regex(root)
    /\A#{Regexp.escape(root.chomp(File::SEPARATOR) + File::SEPARATOR)}/i
  end
  private_class_method :root_regex

  def initialize
    @contexts = []
    @indices = {}
    @files = {}
  end

  # Adds the lines a context executed, a bitmap by path. A context that executed
  # none is listed all the same, which tells it apart from one never recorded.
  def record(context_id, lines_by_file)
    index = intern(context_id)
    lines_by_file.each do |path, bitmap|
      next if bitmap.zero?

      table = (@files[path] ||= {})
      table[index] = (table[index] || 0) | bitmap
    end
    self
  end

  # The contexts that executed a line, sorted. A relative path is resolved
  # against the working directory.
  #
  # A line number below 1 needs no guard: it shifts the bit off the end of the
  # bitmap, and no line matches.
  def at(path, line)
    table = @files[File.expand_path(path)]
    return [] unless table

    bit = 1 << (line - 1)
    table.filter_map { |index, bitmap| @contexts.fetch(index) if bitmap.anybits?(bit) }.sort
  end

  def contexts
    @contexts.dup
  end

  def empty?
    @contexts.empty?
  end

  def include?(context_id)
    @indices.key?(context_id)
  end

  # Adds the recording of another process. A context both maps have keeps the
  # lines of both.
  def absorb(other)
    remap = other.interned_contexts.map { |context_id| intern(context_id) }
    other.file_tables.each do |path, table|
      target = (@files[path] ||= {})
      table.each do |index, bitmap|
        key = remap.fetch(index)
        target[key] = (target[key] || 0) | bitmap
      end
    end
    self
  end

  def paths
    @files.keys
  end

  # The map as strings, arrays and hashes, ready for JSON. `only:` lists the
  # paths of the files to include. It leaves the contexts alone.
  def to_h(only: nil)
    tables = only ? @files.slice(*only) : @files
    serialized = tables.transform_values { |table| serialize_table(table) }
    {"version" => FORMAT_VERSION, "contexts" => @contexts.dup, "files" => serialized}
  end

  # The lines each context executed in a file, as `to_h` writes them: a
  # hexadecimal bitmap by the position of the context in `contexts`.
  def bitmaps(path)
    serialize_table(@files[File.expand_path(path)] || {})
  end

  class << self
    # Restores a map from its `to_h`, or answers nil when any of it is malformed
    # or of another format version. A map restored in part would leave contexts
    # out of `at` without a word.
    def from_hash(data)
      return nil unless data.instance_of?(Hash) && data["version"].eql?(FORMAT_VERSION)

      contexts = data["contexts"]
      files = data["files"]
      return nil unless contexts.instance_of?(Array) && contexts.all?(String) && files.instance_of?(Hash)

      build(contexts, files)
    end

    private

    def build(contexts, files)
      map = new
      contexts.each { |context_id| map.record(context_id, {}) }
      files.each do |path, table|
        return nil unless path.instance_of?(String) && table.instance_of?(Hash)
        return nil unless record_table(map, contexts, path, table)
      end
      map
    end

    def record_table(map, contexts, path, table)
      table.all? do |index, encoded|
        position = parse_index(index, contexts.size)
        bitmap = parse_bitmap(encoded)
        map.record(contexts.fetch(position), path => bitmap) if position && bitmap
      end
    end

    def parse_index(index, size)
      return nil unless index.instance_of?(String) && index.match?(/\A\d+\z/)

      value = index.to_i
      value if value < size
    end

    def parse_bitmap(encoded)
      return nil unless encoded.instance_of?(String) && encoded.match?(/\A\h+\z/)

      encoded.to_i(16)
    end
  end

  private

  def intern(context_id)
    @indices[context_id] ||= begin
      @contexts << context_id
      @contexts.size - 1
    end
  end

  # Sorted, because the order of recording varies between runs.
  def serialize_table(table)
    table.sort.to_h { |index, bitmap| [index.to_s, bitmap.to_s(16)] }
  end

  protected

  def interned_contexts
    @contexts
  end

  def file_tables
    @files
  end
end
