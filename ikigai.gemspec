#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

require_relative "lib/ikigai/version"

Gem::Specification.new do |gem|
  gem.name = "ikigai"
  gem.version = Ikigai::VERSION
  gem.authors = ["Boscolo Michele"]
  gem.email = ["miboscol@gmail.com"]
  gem.summary = "Micro-framework MVC per applicazioni da terminale"
  gem.description = "Ikigai organizza un'applicazione da terminale (CLI oggi, TUI domani) " \
    "in controller, action Switchyard, view e model, con log colorato e configurazione YAML per ambiente. " \
    "Non ha dipendenze: usa solo la standard library."
  gem.homepage = "https://github.com/sphynx79/ikigai"
  gem.license = "MIT"
  gem.required_ruby_version = ">= 4.0.0"
  gem.metadata["rubygems_mfa_required"] = "true"

  gem.files = Dir.glob("{lib,exe}/**/*", File::FNM_DOTMATCH).select { File.file?(it) } + %w[README.md CHANGELOG.md LICENSE]
  gem.bindir = "exe"
  gem.executables = ["ikigai"]
  gem.require_paths = ["lib"]
end
