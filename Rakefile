# frozen_string_literal: true

require "bundler/gem_tasks"
require "rspec/core/rake_task"

Rake::Task["release"].clear
desc "Build the gem and push the version tag, which the Push Gem workflow publishes"
task release: %w[build release:guard_clean release:source_control_push]

desc "Print the CHANGELOG.md section of a version, the gem's by default"
task :"release:notes", [:version] do |_task, args|
  require_relative "tasks/release_notes"
  require_relative "lib/execution_map/version"
  puts ReleaseNotes.for(args[:version] || ExecutionMap::VERSION)
end

RSpec::Core::RakeTask.new(:spec)

desc "Run the specs, and require full line, branch and method coverage"
task(:coverage) { sh({"COVERAGE" => "1"}, "bundle", "exec", "rspec") }

desc "Check the style with RuboCop"
task(:rubocop) { sh "bundle", "exec", "rubocop" }

desc "Check the style with Standard, which adds standard-rspec"
task(:standard) { sh "bundle", "exec", "standardrb" }

desc "Check the style with RuboCop and Standard"
task lint: %i[rubocop standard]

desc "Check the types"
task :typecheck do
  sh "bundle", "exec", "rbs", "-r", "coverage", "-r", "prism", "-I", "sig", "validate"
  sh "bundle", "exec", "steep", "check"
end

desc "Mutation-test the whole library"
task(:mutant) { sh "bundle", "exec", "mutant", "run" }

task default: %i[coverage lint typecheck mutant]

begin
  require "duel/rake_task"
  Duel::RakeTask.new
rescue LoadError
  warn "Duel is disabled"
end
