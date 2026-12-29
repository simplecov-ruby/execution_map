# frozen_string_literal: true

require_relative "duel_helper"

# Finding the lines that ran between two peeks, which happens at every boundary
# and looks at every file loaded.

duel "diff: 400 files, 10 of them run" do
  once do
    @before = DuelInputs.peek
    @after = DuelInputs.grown(@before)
    @delta = DuelInputs.delta
    @delta.call(@before, @after)
  end
  @delta.call(@before, @after)
end

duel "diff: 400 files, none of them run" do
  once do
    @before = DuelInputs.peek
    @after = @before.transform_values { |coverage| {lines: coverage[:lines].map(&:itself)} }
    @delta = DuelInputs.delta
    @delta.call(@before, @after)
  end
  @delta.call(@before, @after)
end

duel "diff: a file the block loaded" do
  once do
    path = File.join(__dir__, "fixtures", "report.rb")
    @after = {path => {lines: File.foreach(path).map { |line| line.strip.empty? ? nil : 2 }}}
    @delta = ExecutionMap.const_get(:Delta).new(root_regex: //)
    @delta.call({}, @after)
  end
  @delta.call({}, @after)
end

duel "methods: find a file's method bodies" do
  once { @path = File.join(__dir__, "fixtures", "report.rb") }
  ExecutionMap.const_get(:MethodBodies).masks(@path)
end
