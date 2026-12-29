# frozen_string_literal: true

# Whole processes, for what a worker shared with other benchmarks can't measure:
# Coverage and TracePoint act on everything the process runs.

duel_process "process: load the gem", code: %(require "execution_map")

duel_process "process: record 250 blocks over 200 files",
  code: %(load #{File.expand_path("record_blocks.rb", __dir__).inspect})
