# frozen_string_literal: true

class ExecutionMap
  # The lines under the root whose count grew between two coverage snapshots.
  class Delta
    ONE_BIT = "1".ord

    def initialize(root_regex:)
      @root_regex = root_regex
      @in_root = {}
      @method_masks = {}
    end

    # Files outside the root are skipped. A file absent from `before` was loaded
    # by the context itself, which keeps only the method bodies it ran, since
    # the rest ran because the file was loaded and serves every later context
    # as much. While `loading`, it keeps nothing of such a file. The root match
    # is memoized, so it runs once per file.
    def call(before, after, loading: false)
      changed = {} #: Hash[String, Integer]
      after.each do |path, file_coverage|
        in_root = @in_root.fetch(path) { @in_root[path] = @root_regex.match?(path) }
        next unless in_root
        next if loading && !before.key?(path)

        lines = lines_in(file_coverage)
        next unless lines

        bitmap = line_delta(lines_in(before[path]), lines)
        bitmap = own_lines(path, bitmap, lines) unless before.key?(path)
        changed[path] = bitmap unless bitmap.zero?
      end
      changed
    end

    private

    # The lines of a file the context loaded that are its own: the method bodies
    # it ran, and the one-line methods it called, whose line ran once more than
    # loading the file accounts for.
    def own_lines(path, bitmap, lines)
      bodies, one_liners = method_masks(path)
      (bitmap & bodies) | called(bitmap & one_liners, lines)
    end

    def method_masks(path)
      @method_masks.fetch(path) { @method_masks[path] = MethodBodies.masks(path) }
    end

    # Every line in `mask` grew, so its count is an Integer.
    def called(mask, lines)
      (0...mask.bit_length).sum do |index|
        count = lines.fetch(index) #: Integer
        (mask[index].equal?(1) && count > 1) ? 1 << index : 0
      end
    end

    # A peek's per-file data is a criteria Hash when Coverage was started with a
    # criteria hash, and a bare Array under the older lines-only form. No lines
    # at all, from a branch-only or method-only start, means nothing to diff.
    def lines_in(file_coverage)
      case file_coverage
      when Hash then file_coverage[:lines]
      when Array then file_coverage
      end
    end

    # Most contexts never enter most files, and comparing Arrays is much faster
    # than the loop over their lines.
    def line_delta(before_lines, after_lines)
      return 0 if same_lines?(before_lines, after_lines)

      grown_bitmap(before_lines || [], after_lines)
    end

    # mutant:disable -- counts are Integers or nil, which `==` and `eql?`
    # compare alike, but `eql?` takes four times as long on Ruby 3.4.
    def same_lines?(before_lines, after_lines)
      before_lines == after_lines
    end

    # mutant:disable -- every index the loop reads from `after_lines` is in
    # bounds, and `before_lines` past its end reads nil through `[]` and
    # `at` alike, so `at` and `fetch` read the same counts. With them the loop
    # takes up to twice as long under YJIT.
    #
    # Tuned, since it runs per line of every file a context touched. The bitmap
    # is a binary string preallocated as zeros and filled from its far end,
    # because the number reads highest line first, so the arbitrary-precision
    # math happens once per file, with no per-line append, method call, or
    # final reverse. A `before_lines` shorter than `after_lines`, empty for a
    # file the context itself loaded, reads nil past its end, as never executed.
    def grown_bitmap(before_lines, after_lines)
      size = after_lines.size
      bits = "0" * size
      index = 0
      while index < size
        count = after_lines[index]
        bits.setbyte(size - 1 - index, ONE_BIT) if count && count > (before_lines[index] || 0)
        index += 1
      end
      bits.to_i(2)
    end
  end
  private_constant :Delta
end
