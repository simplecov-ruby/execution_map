# frozen_string_literal: true

class ExecutionMap
  # Notes calls to the in-root one-line methods that line coverage misses.
  # A body such as `def label = name.to_s` fires no line event, so its line's
  # count stands still when it is called. Each such method is watched by a
  # TracePoint targeted at it alone, which costs nothing anywhere else, where
  # method coverage would make every peek copy every method of every file.
  class OneLiners
    # The lines of the methods called from one mark to the next, a bitmap by
    # path, and the span after it. A span refers only to later ones, so those
    # no snapshot can ask about any more are garbage.
    Span = Struct.new(:called, :following)
    private_constant :Span

    def initialize(root_regex:)
      @root_regex = root_regex
      @span = new_span
      @watches = []
    end

    # Watches the files compiled from now on. Only CRuby has TracePoint and
    # instruction sequences to target, so the others watch nothing.
    def start
      return unless defined?(RubyVM::InstructionSequence) && defined?(TracePoint)

      compiled = TracePoint.new(:script_compiled) { |tp| watch(tp.instruction_sequence) }
      compiled.enable
      @compiled = compiled
    end

    def stop
      @compiled&.disable
      @watches.each(&:disable)
    end

    # A moment that `add_called` can measure from: the span that begins here.
    # While nothing was called since the last mark, it is that one.
    def mark
      @span = @span.following = new_span unless @span.called.empty?
      @span
    end

    # Sets the lines of the methods called since the mark `span` in `changed`,
    # a bitmap of lines by path, for the files that `files` has.
    def add_called(changed, span, files)
      while span
        span.called.each do |path, lines|
          changed[path] = changed.fetch(path, 0) | lines if files.key?(path)
        end
        span = span.following #: Span
      end
      changed
    end

    # Watches the one-line methods of a compiled file.
    def watch(iseq)
      path = iseq.path
      return unless @root_regex.match?(path)

      # One block for all of a file's methods, since a project has thousands.
      call_noted = ->(call) { note(path, call.lineno) } #: ^(TracePoint) -> void
      each_unseen_one_liner(iseq) do |method|
        watch = TracePoint.new(:call, &call_noted)
        watch.enable(target: method)
        @watches << watch
      end
    end

    def note(path, line)
      called = @span.called
      called[path] = called.fetch(path, 0) | (1 << (line - 1))
    end

    private

    def new_span
      Span.new({})
    end

    # A method's events start with `:call`, where a block's start with
    # `:b_call`. One that starts and returns on its first line and has no
    # `:line` event of its own is one whose calls line coverage does not
    # count.
    def each_unseen_one_liner(iseq, &)
      iseq.each_child do |child| # steep:ignore UnexpectedBlockGiven
        events = child.trace_points
        line, event = events.first
        yield child if event.equal?(:call) && events.all? { |at, kind| at.equal?(line) && !kind.equal?(:line) }
        each_unseen_one_liner(child, &)
      end
    end
  end
  private_constant :OneLiners
end
