# frozen_string_literal: true

source "https://rubygems.org"

gemspec

gem "prism", ENV["PRISM_VERSION"] unless ENV["PRISM_VERSION"].to_s.empty?
gem "rake", "~> 13.0"
gem "rspec", "~> 3.13"

group :development do
  gem "duel", "~> 0.5"
  gem "duel-retained", "~> 0.5"
  gem "mutant-rspec", "~> 0.17.1", platforms: :mri
  gem "rubocop-performance", "~> 1.26"
  gem "rubocop-rake", "~> 0.7"
  gem "rubocop-rspec", "~> 3.7"
  gem "simplecov", "~> 1.4" if RUBY_VERSION >= "3.4"
  gem "standard", "~> 1.50"
  gem "standard-performance", "~> 1.8"
  gem "standard-rspec", "~> 0.5"
  gem "steep", "~> 2.2", platforms: :mri
  gem "stackprof", platforms: :mri
end
