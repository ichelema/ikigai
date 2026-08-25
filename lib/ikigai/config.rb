#!/usr/bin/env ruby
# warn_indent: true
# frozen_string_literal: true

module Ikigai
  # Impostazioni lette da <root>/config/config.yml, namespace APP_ENV (tutto il file se APP_ENV non e' impostato)
  class Config < BetterSettings
    # @param file [Pathname, String] file YAML, default <root>/config/config.yml; se manca non solleva
    def self.load(file = Ikigai.root.join("config", "config.yml"))
      source(file.to_s, namespace: ENV.fetch("APP_ENV", false), optional: true)
    end
  end
end
