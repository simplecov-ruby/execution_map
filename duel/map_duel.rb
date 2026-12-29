# frozen_string_literal: true

require_relative "duel_helper"

# A map of 250 contexts, each of which ran 10 of 200 files.

duel "map: record 250 contexts" do
  once { @recordings = DuelInputs.recordings }
  map = ExecutionMap.new
  @recordings.each { |id, lines| map.record(id, lines) }
end

duel "map: look up a line" do
  once do
    @map = ExecutionMap.from_hash(DuelInputs.saved_map)
    @path = DuelInputs.project_path(0)
  end
  @map.at(@path, 100)
end

duel "map: look up a file it doesn't have" do
  once { @map = ExecutionMap.from_hash(DuelInputs.saved_map) }
  @map.at("/duel/project/lib/unknown.rb", 100)
end

duel "map: save" do
  once { @map = ExecutionMap.from_hash(DuelInputs.saved_map) }
  @map.to_h
end

duel "map: save half of the files" do
  once do
    @map = ExecutionMap.from_hash(DuelInputs.saved_map)
    @paths = Array.new(DuelInputs::FILES / 2) { |index| DuelInputs.project_path(index * 2) }
  end
  @map.to_h(only: @paths)
end

duel "map: one file's bitmaps" do
  once do
    @map = ExecutionMap.from_hash(DuelInputs.saved_map)
    @path = DuelInputs.project_path(0)
  end
  @map.bitmaps(@path)
end

duel "map: restore" do
  once { @saved = DuelInputs.saved_map }
  ExecutionMap.from_hash(@saved)
end

duel "map: merge two processes' maps" do
  once { @maps = ["", "other/"].map { |prefix| ExecutionMap.from_hash(DuelInputs.saved_map(prefix)) } }
  @maps.reduce(ExecutionMap.new) { |merged, map| merged.absorb(map) }
end
