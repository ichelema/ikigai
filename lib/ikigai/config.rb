#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

require "erb"
require "yaml"

module Ikigai
  # Impostazioni lette da <root>/config/config.yml, namespace APP_ENV (tutto il file se APP_ENV non e' impostato).
  # Ogni chiave diventa un metodo (`Ikigai::Config.app.name`) e il file passa in ERB prima di essere letto
  class Config
    # Chiave che non esiste nel file
    class MissingSetting < StandardError; end

    # Il boot carica la configurazione una volta sola, in un'app single-thread
    # rubocop:disable ThreadSafety/ClassInstanceVariable
    class << self
      # Le chiamate successive aggiungono le loro chiavi a quelle gia' lette
      #
      # @param file [Pathname, String] file YAML, default <root>/config/config.yml; se manca non solleva
      # @raise [MissingSetting] se APP_ENV non compare nel file
      def load(file = Ikigai.root.join("config", "config.yml"))
        return unless File.exist?(file)

        settings = new(YAML.load(ERB.new(File.read(file)).result, aliases: true) || {}, file)
        settings = settings.public_send(ENV["APP_ENV"]) if ENV["APP_ENV"]
        @root_settings = @root_settings ? @root_settings.merge(settings) : settings
        @root_settings.to_h.each_key { |key| define_singleton_method(key) { @root_settings.public_send(key) } }
      end

      def method_missing(name, ...)
        (@root_settings || new({}, "config/config.yml (not loaded)")).public_send(name, ...)
      end

      def respond_to_missing?(*) = false
    end
    # rubocop:enable ThreadSafety/ClassInstanceVariable

    # @param values [Hash] chiavi e valori di questa sezione
    # @param parent [Pathname, String] da dove arrivano, per i messaggi d'errore
    def initialize(values, parent)
      @values = values.freeze
      @parent = parent
      values.each do |key, value|
        setting = wrap(key, value)
        define_singleton_method(key) { setting }
      end
    end

    # @return [Hash]
    def to_h = @values

    # @param other [Config]
    # @return [Config] le due configurazioni unite, sezione per sezione
    def merge(other) = self.class.new(deep_merge(to_h, other.to_h), @parent)

    def method_missing(name, *)
      raise MissingSetting, "Missing setting '#{name}' in #{@parent}"
    end

    def respond_to_missing?(*) = false

    private

    def wrap(key, value)
      case value
      when Hash then self.class.new(value, "the '#{key}' section of #{@parent}")
      when Array then value.map { wrap(key, it) }.freeze
      else value.freeze
      end
    end

    def deep_merge(old, new)
      old.merge(new) { |_key, a, b| (a.is_a?(Hash) && b.is_a?(Hash)) ? deep_merge(a, b) : b }
    end
  end
end
