#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

require "logger"
require "dry/inflector"
require "better_settings"
require "pastel"
require "ikigai/version"

# Micro-framework MVC per applicazioni da terminale (CLI e TUI)
module Ikigai
  autoload :Log, "ikigai/log"
  autoload :Config, "ikigai/config"
  autoload :Initialization, "ikigai/initialization"
  autoload :Application, "ikigai/application"
  autoload :BaseController, "ikigai/base_controller"
  autoload :BaseModel, "ikigai/base_model"
  autoload :BaseView, "ikigai/base_view"
  autoload :Generator, "ikigai/generator"

  # Stato globale del framework (root e inflector): l'app da terminale e' single-thread,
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

    # "hello_world" => "HelloWorld"
    #
    # @param name [String] nome in snake_case
    # @return [String] nome in CamelCase
    def camelize(name)
      (@inflector ||= Dry::Inflector.new).camelize(name)
    end
  end
  # rubocop:enable ThreadSafety/ClassInstanceVariable
end
