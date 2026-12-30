#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

require "ikigai/version"

# Micro-framework MVC per applicazioni da terminale (CLI e TUI)
module Ikigai
  autoload :CLI, "ikigai/cli"
  autoload :Log, "ikigai/log"
  autoload :Logger, "ikigai/logger"
  autoload :Config, "ikigai/config"
  autoload :Initialization, "ikigai/initialization"
  autoload :Application, "ikigai/application"
  autoload :BaseController, "ikigai/base_controller"
  autoload :BaseModel, "ikigai/base_model"
  autoload :BaseView, "ikigai/base_view"
  autoload :Generator, "ikigai/generator"

  # Parole che nei nomi delle classi restano acronimi: sono quelle predefinite di dry-inflector
  ACRONYMS = %w[API CSRF CSV DB HMAC HTTP JSON OpenSSL].to_h { [it.downcase, it] }.freeze

  # Stato globale del framework (root): l'app da terminale e' single-thread,
  # il cop sulla thread safety non si applica
  # rubocop:disable ThreadSafety/ClassInstanceVariable
  class << self
    # Radice dell'applicazione (cartella che contiene app/ e config/)
    #
    # @return [Pathname, nil]
    attr_reader :root

    # @param path [String, Pathname] cartella dell'app, viene espansa in path assoluto
    def root=(path)
      @root = Pathname.new(path).expand_path
    end

    # "hello_world" => "HelloWorld", "read_db" => "ReadDB"
    #
    # @param name [String] nome in snake_case
    # @return [String] nome in CamelCase
    def camelize(name)
      name.to_s.split("_").map { |word| ACRONYMS.fetch(word) { word.sub(/\A./, &:upcase) } }.join
    end
  end
  # rubocop:enable ThreadSafety/ClassInstanceVariable
end
