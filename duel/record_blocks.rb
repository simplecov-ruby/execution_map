# frozen_string_literal: true

require "tmpdir"
require "execution_map"

# Half of each file's methods are one-line methods, which take a TracePoint each.
def source(index)
  methods = Array.new(6) do |method|
    <<~RUBY
      def label_#{method} = @value.to_s
      def total_#{method}(other)
        return other unless other.positive?

        @value + other
      end
    RUBY
  end
  "class DuelModel#{index}\n  def initialize(value) = @value = value\n#{methods.join}end\n"
end

Dir.mktmpdir do |dir|
  root = File.realpath(dir)
  recorder = ExecutionMap.start(root: root)
  models = Array.new(200) do |index|
    path = File.join(root, "model_#{index}.rb")
    File.write(path, source(index))
    require path
    Object.const_get(:"DuelModel#{index}")
  end
  250.times do |block|
    recorder.track("block #{block}") do
      10.times do |file|
        model = models.fetch(((block * 7) + (file * 20)) % 200).new(block)
        model.label_0
        model.total_1(file)
      end
    end
  end
  recorder.finish || abort("nothing recorded")
end
