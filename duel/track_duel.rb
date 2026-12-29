# frozen_string_literal: true

require_relative "duel_helper"

duel "track: the context already open" do
  once do
    @recorder = DuelInputs.recorder({})
    @recorder.track("a") { nil }
  end
  @recorder.track("a") { nil }
end

duel "track: two contexts in turn, over 400 files" do
  once do
    before = DuelInputs.peek
    @recorder = DuelInputs.recorder(before, DuelInputs.grown(before))
    2.times { %w[a b].each { |id| @recorder.track(id) { nil } } }
  end
  @recorder.track("a") { nil }
  @recorder.track("b") { nil }
end
