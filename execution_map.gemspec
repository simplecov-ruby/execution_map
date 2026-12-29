# frozen_string_literal: true

require_relative "lib/execution_map/version"

Gem::Specification.new do |gem|
  gem.name = "execution_map"
  gem.version = ExecutionMap::VERSION
  gem.authors = ["Erik Berlin"]
  gem.email = ["sferik@gmail.com"]
  gem.summary = "Records which lines each labeled block of code executed"
  gem.homepage = "https://github.com/simplecov-ruby/execution_map"
  gem.license = "MIT"
  gem.metadata = {
    "allowed_push_host" => "https://rubygems.org",
    "bug_tracker_uri" => "https://github.com/simplecov-ruby/execution_map/issues",
    "changelog_uri" => "https://github.com/simplecov-ruby/execution_map/blob/main/CHANGELOG.md",
    "rubygems_mfa_required" => "true",
    "source_code_uri" => "https://github.com/simplecov-ruby/execution_map/tree/v#{gem.version}"
  }
  gem.required_ruby_version = ">= 3.3"
  gem.files = Dir["lib/**/*.rb", "sig/**/*.{rbs,yaml}"] + %w[LICENSE README.md]
  gem.add_dependency "prism", ">= 1.5", "< 3"
end
