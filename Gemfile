#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

source "https://rubygems.org"

gemspec

group :development, :test do
  gem "rake", "~> 13.0"
  gem "pry", "~> 0.16.0", require: false
  gem "rspec", "~> 3.13", require: false
  gem "rubocop", "~> 1.88.2", require: false
  gem "rubocop-performance", "~> 1.26.1", require: false
  gem "rubocop-thread_safety", "~> 0.7.3", require: false
  gem "simplecov", "~> 0.22", require: false
  gem "simplecov-cobertura", "~> 3.0", require: false
  gem "standard", "~> 1.56.0", require: false
  gem "yard", "~> 0.9.37", require: false
  gem "redcarpet", "~> 3.6.1", require: false
  # Solo per i test: controller/action come nell'app generata e model SQLite
  gem "gli", "~> 2.22", require: false
  gem "switchyard", "~> 7.0", require: false
  gem "sqlite3", "~> 2.9", require: false
end
