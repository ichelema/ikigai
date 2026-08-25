#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

if ENV["RUN_COVERAGE_REPORT"]
  require "simplecov"

  SimpleCov.start { add_filter "/spec/" }
  SimpleCov.minimum_coverage 90

  require "simplecov-cobertura"
  SimpleCov.formatter = SimpleCov::Formatter::CoberturaFormatter
end

require "ikigai"
require "switchyard"
require "stringio"
require "tmpdir"
require "fileutils"

# Helper condivisi dalle spec
module SpecHelpers
  # Punta il log su uno StringIO e lo restituisce
  #
  # @return [StringIO]
  def silence_log
    @log_io = StringIO.new
    Ikigai::Log.log_destination = @log_io
    @log_io
  end

  # Log catturato da silence_log, senza i codici colore ANSI
  #
  # @return [String]
  def log_output
    @log_io.string.gsub(/\e\[[\d;]*m/, "")
  end

  # Scrive un file (creando le cartelle) sotto la root temporanea del test
  #
  # @return [String] path assoluto del file
  def write_file(root, relative, content)
    path = File.join(root, relative)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content)
    path
  end

  # Cartella temporanea per l'app di prova. BetterSettings legge il YAML con
  # File.open(...).read senza chiudere l'handle: su Windows la rimozione della
  # cartella fallirebbe con EACCES, quindi prima si chiudono i file rimasti aperti
  def with_tmpdir
    Dir.mktmpdir do |dir|
      yield dir
    ensure
      ObjectSpace.each_object(File) { |f| f.close if !f.closed? && f.path.start_with?(dir) }
    end
  end
end

RSpec.configure do |config|
  config.include SpecHelpers

  # Stato globale azzerato tra un test e l'altro
  config.before do
    Ikigai.instance_variable_set(:@root, nil)
    ENV.delete("APP_ENV")
    Ikigai::Config.remove_instance_variable(:@root_settings) if Ikigai::Config.instance_variable_defined?(:@root_settings)
  end

  config.after do
    Ikigai::Log.level = Logger::INFO
    Ikigai::Log.log_destination = $stdout
    Ikigai::Log.formatter = Ikigai::Log.colored_formatter
  end
end
