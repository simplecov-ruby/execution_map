# ExecutionMap

[![Duel](https://raw.githubusercontent.com/simplecov-ruby/execution_map/duel/badge/badge.svg)](https://github.com/simplecov-ruby/execution_map/actions/workflows/perf.yml)

Records which lines of a Ruby project each labeled block of code executed, and answers which blocks executed a line.

A block can be anything you can call: a test, a request, a job. It is the recording engine behind
[SimpleCov](https://github.com/simplecov-ruby/simplecov)'s `track_tests`.

## Installation

```ruby
gem "execution_map"
```

It needs Ruby 3.3 or later. JRuby and TruffleRuby are supported, with one limit described below, and support for
ZRuby is experimental.

## Usage

```ruby
require "execution_map"

recorder = ExecutionMap.start(root: Dir.pwd)
require "my_project"

recorder.track("a") { run_a }
recorder.track("b") { run_b }

map = recorder.finish
map.at("lib/my_project.rb", 12) # => ["a"]
map.contexts # => ["a", "b"]
map.paths # => ["/path/to/my_project/lib/my_project.rb"]
```

Call `start` before loading your project, because Ruby only counts the lines of files it loads afterwards. Files outside
of `root` are left out.

A block that loads a file is credited with the method bodies it ran in it, not with the class bodies and `def` lines,
which run once on behalf of every later block. One-line methods such as `def label = name.to_s` are recorded too, which
Ruby's line coverage alone misses.

### Between blocks

Code that runs between two tracked blocks is credited to the earlier one. `outside` credits it to something else, or to
nothing:

```ruby
recorder.outside("setup") # what runs from here on belongs to "setup"
recorder.outside(nil) # what runs from here on belongs to nothing
```

Files that load after `outside("setup")` are not credited to it. Pass `loading: false` if they should be, by the same
rules as for a tracked block.

### Saving and merging

`to_h` answers strings, arrays and hashes that are ready for JSON, and `from_hash` restores the map. It answers nil for
data that is malformed or in a format it does not know. `absorb` adds the map of another process:

```ruby
File.write("map.json", JSON.generate(map.to_h))

map = ExecutionMap.from_hash(JSON.parse(File.read("map.json")))
map.absorb(other_map)
```

`bitmaps(path)` answers only one file's part of `to_h`: for each context, by its position in `contexts`, the lines it
executed as a hexadecimal bitmap, where the lowest bit is line 1.

## Limits

* Blocks have to run one at a time. Ruby counts lines for the whole process, so blocks that overlap in threads cannot be
  told apart. The recorder then warns, and `finish` answers nil. Blocks can be nested in one thread.
* If your program starts `Coverage` itself, it has to count lines (`lines: true`, not `oneshot_lines: true`).
* If your program stops `Coverage` first, pass what `Coverage.result` answered to `finish(closing: result)`.
* JRuby, TruffleRuby and ZRuby cannot watch a single method, so calls to some one-line methods are not recorded there.

## Development

`bundle exec rake` runs what CI does: the specs with full line, branch and method coverage, RuboCop, Standard,
Steep, and mutation testing.

To release, set the version in `lib/execution_map/version.rb`, date its section in `CHANGELOG.md`, commit, and run
`bundle exec rake release`. It pushes a tag, and GitHub Actions publishes the gem.
