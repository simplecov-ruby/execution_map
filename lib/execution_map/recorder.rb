# frozen_string_literal: true

class ExecutionMap
  # Credits a context with the lines a block of code executed.
  #
  # It compares `Coverage.peek_result` snapshots, so Coverage has to run with
  # execution counts (`lines: true`, not `oneshot_lines`). The counts belong to
  # the whole process, so contexts that overlap across threads cannot be told
  # apart, and the first overlap poisons the recording.
  class Recorder
    # The context id everything since the last boundary belongs to (nil for
    # code no context owns), the peek that boundary took, and whether it
    # records a file loading.
    Segment = Struct.new(:id, :opening, :loading)
    private_constant :Segment

    # Coverage's peek at a moment, and OneLiners' mark of the same one.
    Snapshot = Struct.new(:coverage, :mark)
    private_constant :Snapshot

    attr_reader :map

    def initialize(root_regex:, map:)
      @map = map
      @delta = Delta.new(root_regex: root_regex)
      @one_liners = OneLiners.new(root_regex: root_regex)
      @lock = Mutex.new
      @depth = 0
      @poisoned = false
    end

    # Records the lines the block executed as covered by `id`, also when the
    # block raises.
    def track(id)
      nested_opening = begin_track(id)
      begin
        yield
      ensure
        settle(id, nested_opening)
      end
    end

    # Credits `id`, or nothing when nil, with what runs until the next
    # boundary. Ignored inside of `track`. While `loading`, files loaded for
    # the first time are left to no context.
    def outside(id, loading: true)
      open_segment(id, loading: loading) if @depth.zero? && !@poisoned
    end

    def poisoned?
      @poisoned
    end

    # Ends the recording and answers the map of every finished track, or nil
    # once poisoned. After `Coverage.result` stopped the measurement, pass its
    # answer as `closing`.
    def finish(closing: nil)
      return nil if poisoned?

      flush_segment(closing)
      @map
    ensure
      @one_liners.stop
    end

    # Starts noting calls to the one-line methods of the files compiled from
    # now on, which line coverage misses.
    def watch_one_liners
      @one_liners.start
    end

    private

    def warn_poisoned
      warn "[ExecutionMap]: contexts overlapped across threads, so their lines cannot be told apart. " \
           "Dropping this process's recording."
    end

    def peek(coverage = Coverage.peek_result)
      Snapshot.new(coverage, @one_liners.mark)
    end

    # The lines that ran between two snapshots, the closing one just taken. While
    # `loading`, that leaves out files the opening snapshot does not have.
    def grown(opening, closing, loading:)
      changed = @delta.call(opening.coverage, closing.coverage, loading: loading)
      files = loading ? opening.coverage : closing.coverage
      @one_liners.add_called(changed, opening.mark, files)
    end

    # Nesting in one thread is fine, since a line the inner block executed was
    # executed by the outer one too. A second thread is not: its lines cannot be
    # told from the first one's, so recording stops rather than guess.
    def begin_track(id)
      outermost = note_entry
      return nil if @poisoned
      return peek unless outermost

      open_segment(id)
      nil
    end

    def note_entry
      @lock.synchronize do
        if @depth.zero?
          @owner = Thread.current
        elsif !@owner.equal?(Thread.current)
          poison
        end
        @depth += 1
        @depth.equal?(1)
      end
    end

    # A nested track records immediately against its own opening peek. An
    # outermost one leaves its segment open for the next boundary. The owner
    # needs no clearing: the next track to find the depth back at zero takes
    # ownership itself.
    def settle(id, nested_opening)
      @map.record(id, grown(nested_opening, peek, loading: false)) if nested_opening && !@poisoned
    ensure
      @lock.synchronize { @depth -= 1 }
    end

    # A peek copies the counts of every loaded file, which is most of the cost of
    # recording. So it is taken at boundaries only: consecutive tracks of one
    # context share an open segment, and what runs between two tracks goes to
    # the earlier one, unless `outside` marks a boundary first.
    def open_segment(id, loading: false)
      return if same_segment?(id, loading)

      boundary = peek
      close_segment(boundary)
      @segment = Segment.new(id, boundary, loading)
    end

    # With no segment open, everything so far already belongs to no context.
    def same_segment?(id, loading)
      segment = @segment
      return id.nil? unless segment

      segment.id.eql?(id) && segment.loading.equal?(loading)
    end

    def close_segment(closing)
      segment = @segment
      return unless segment

      id = segment.id
      @map.record(id, grown(segment.opening, closing, loading: segment.loading)) if id
    end

    def flush_segment(closing)
      return unless @segment

      close_segment(closing ? peek(closing) : peek)
      @segment = nil
    end

    def poison
      return if @poisoned

      @poisoned = true
      warn_poisoned
    end
  end
end
